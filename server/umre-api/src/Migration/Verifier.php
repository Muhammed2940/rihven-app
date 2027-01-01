<?php
declare(strict_types=1);

namespace UmreApi\Migration;

use UmreApi\Db;

/**
 * Taşıma doğrulaması (bin/pg_verify.php): dökümdeki her belge PG'de var mı (koleksiyon başına
 * eksik sayısı ve örnekler), örneklem alan eşitliği (ad/tür gibi düz metin alanlar), bağlantısız
 * kullanıcı atamaları (FK'siz sefer/otel/oda alanları) ve şifresi taşınmayan hesaplar.
 */
final class Verifier
{
    /** Koleksiyon → [tablo, kimlik sütunu, karşılaştırılacak alanlar]. */
    private const CHECKS = [
        'agencies' => ['agencies', 'id', ['name']],
        'users' => ['users', 'id', ['user_name', 'user_type', 'agency_id']],
        'trips' => ['trips', 'id', ['name', 'agency_id']],
        'hotels' => ['hotels', 'id', ['name']],
        'rooms' => ['rooms', 'id', ['room_number', 'hotel_id']],
        'events' => ['events', 'id', ['title']],
        'currencies' => ['currencies', 'id', ['name']],
        'notifications' => ['notifications', 'id', ['title']],
        'shops' => ['shops', 'id', ['name']],
        'coupons' => ['coupons', 'id', ['title']],
        'shop_transactions' => ['shop_transactions', 'id', ['status']],
        'entitlements' => ['entitlements', 'user_id', ['paket']],
        'genel_bildirimler' => ['genel_bildirimler', 'id', ['title']],
        'rehber_gorseller' => ['rehber_gorseller', 'id', ['mekan_id']],
        'email_outbox' => ['email_outbox', 'id', ['konu']],
        'hatim_groups' => ['hatim_groups', 'id', ['name']],
        'sohbetler' => ['sohbetler', 'id', []],
        'arkadasliklar' => ['arkadasliklar', 'id', []],
        'tracking_links' => ['tracking_links', 'hash', []],
        'auth_secrets' => ['auth_secrets', 'user_id', ['hash']],
    ];

    /** RTDB/Auth hedef tabloları → kimlik sütunları. */
    private const KEYS = [
        'user_locations' => ['user_id'], 'guide_assignments' => ['rehber_id', 'haci_id'],
        'friend_invites' => ['owner_uid', 'invite_id'], 'friend_codes' => ['code'],
        'friend_requests' => ['owner_uid', 'requester_uid'], 'friend_links' => ['owner_uid', 'friend_uid'],
        'friend_keys' => ['recipient_uid', 'sender_uid'], 'friend_fixes' => ['user_id'],
        'friend_msgs' => ['recipient_uid', 'msg_id'], 'sos_relay' => ['tag', 'pid'], 'sos_pubs' => ['user_id'],
        'chat_pubs' => ['user_id'], 'auth_identities' => ['provider', 'subject'], 'auth_secrets' => ['user_id'],
    ];

    /** Kullanıcıya bağlı sütunlar: kullanıcı dökümde yoksa satır yetimdir, beklenmez. */
    private const OWNERS = ['user_id', 'owner_uid', 'friend_uid', 'recipient_uid', 'sender_uid', 'requester_uid',
        'rehber_id', 'haci_id', 'from_uid', 'by_uid'];

    public function __construct(private Db $db)
    {
    }

    /** @return array{ok:bool,collections:array<string,array{exported:int,missing:int,mismatch:int,examples:list<string>}>,orphan_assignments:array<string,int>,no_secret_accounts:int} */
    public function run(string $dir, string $rootUid = ''): array
    {
        $out = ['ok' => true, 'collections' => [], 'orphan_assignments' => [], 'no_secret_accounts' => 0];
        // İçe aktarmanın "bağlantısı silinmiş" diye atladığı belgeler beklenmez (sayıları raporda).
        $rapor = rtrim($dir, '/\\') . '/import_rapor.json';
        $yetim = is_file($rapor) ? array_flip((array)(json_decode((string)file_get_contents($rapor), true)['orphans'] ?? [])) : [];
        foreach (self::CHECKS as $col => [$table, $idCol, $fields]) {
            $docs = [];
            foreach (Ndjson::read(Ndjson::file($dir, $col)) as $d) {
                if (isset($yetim["$col/{$d['id']}"])) {
                    continue;
                }
                $docs[$d['id']] = $d['data'];
            }
            $r = ['exported' => count($docs), 'missing' => 0, 'mismatch' => 0, 'examples' => []];
            foreach (array_chunk(array_keys($docs), 500) as $ids) {
                $sel = implode(', ', array_unique([$idCol, ...$fields]));
                $have = [];
                foreach ($this->db->all("SELECT $sel FROM $table WHERE $idCol::text = ANY(?::text[])", [self::arr($ids)]) as $row) {
                    $have[(string)$row[$idCol]] = $row;
                }
                foreach ($ids as $id) {
                    $id = (string)$id;
                    if (!isset($have[$id])) {
                        $r['missing']++;
                        if (count($r['examples']) < 5) {
                            $r['examples'][] = "eksik: $id";
                        }
                        continue;
                    }
                    foreach ($fields as $f) {
                        $a = $docs[$id][$f] ?? null;
                        $b = $have[$id][$f];
                        $a = ($a === '' || $a === 'all') ? null : (is_scalar($a) ? (string)$a : null);
                        if ($a !== null && $a !== (string)$b) {
                            $r['mismatch']++;
                            if (count($r['examples']) < 5) {
                                $r['examples'][] = "$id.$f: '$a' ≠ '" . (string)$b . "'";
                            }
                        }
                    }
                }
            }
            if ($r['missing'] > 0 || $r['mismatch'] > 0) {
                $out['ok'] = false;
            }
            $out['collections'][$col] = $r;
        }
        foreach ([
            'mekke_seferi_id' => 'trips', 'medine_seferi_id' => 'trips', 'mekke_otel_id' => 'hotels',
            'medine_otel_id' => 'hotels', 'mekke_oda_id' => 'rooms', 'medine_oda_id' => 'rooms',
        ] as $c => $t) {
            $out['orphan_assignments'][$c] = (int)$this->db->value(
                "SELECT count(*) FROM users u WHERE u.deleted_at IS NULL AND u.$c IS NOT NULL AND u.$c <> ''
                    AND NOT EXISTS (SELECT 1 FROM $t x WHERE x.id = u.$c)"
            );
        }
        // RTDB ve Auth kaynakları: sahibi dökümde olan her satır tabloda olmalı.
        $uids = [];
        foreach (Ndjson::read(Ndjson::file($dir, 'users')) as $d) {
            $uids[$d['id']] = (string)($d['data']['user_type'] ?? 'misafir');
        }
        $extra = [];
        foreach (Ndjson::read(Ndjson::file($dir, 'rtdb')) as $doc) {
            array_push($extra, ...Plan::rtdb($doc['id'], $doc['data']));
        }
        $auth = rtrim($dir, '/\\') . '/firebase_auth.json';
        if (is_file($auth)) {
            array_push($extra, ...Plan::authExport((array)json_decode((string)file_get_contents($auth), true), $uids, $rootUid));
        }
        foreach ($extra as [$table, $row]) {
            $table = str_replace('yoksa:', '', $table);
            $keys = self::KEYS[$table] ?? null;
            if ($keys === null) {
                continue; // patch: satırları (tracking_public)
            }
            $out['collections'][$table] ??= ['exported' => 0, 'missing' => 0, 'mismatch' => 0, 'examples' => []];
            foreach (self::OWNERS as $c) {
                if (isset($row[$c]) && !isset($uids[(string)$row[$c]])) {
                    continue 2;
                }
            }
            $out['collections'][$table]['exported']++;
            $w = implode(' AND ', array_map(static fn($c) => "$c = ?", $keys));
            if ($this->db->value("SELECT 1 FROM $table WHERE $w", array_map(static fn($c) => (string)$row[$c], $keys)) === null) {
                $out['collections'][$table]['missing']++;
                $out['ok'] = false;
            }
        }
        // Giriş yapabilecek yolu olmayan standart hesaplar: PIN/şifre özeti de sosyal kimlik de yok
        // (eski TC=şifre ya da Firebase kimlik modu; §6.2: yeni PIN ilk_sifreler ile dağıtılır).
        $out['no_secret_accounts'] = (int)$this->db->value(
            "SELECT count(*) FROM users u WHERE u.deleted_at IS NULL AND NOT u.disabled
                AND NOT EXISTS (SELECT 1 FROM auth_secrets s WHERE s.user_id = u.id)
                AND NOT EXISTS (SELECT 1 FROM auth_identities i WHERE i.user_id = u.id)"
        );
        return $out;
    }

    /** @param list<int|string> $ids */
    private static function arr(array $ids): string
    {
        return '{' . implode(',', array_map(static fn($x) => '"' . addcslashes((string)$x, '"\\') . '"', $ids)) . '}';
    }
}
