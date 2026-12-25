<?php
declare(strict_types=1);

namespace UmreApi\Modules\Sohbet;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Services;

/**
 * Mesajlaşma (firestore.rules "MESAJLAŞMA" ve "ARKADAŞ MESAJLAŞMASI" bölümlerinin karşılığı).
 *
 * Sohbet kimlikleri Firestore'daki gibi: grup `ag_<acente>`, acente içi birebir `dm_<a>_<b>`,
 * arkadaş `ar_<a>_<b>` (a < b, bayt sırası). Okuma:
 *   - grup: acentesi olan, esnaf olmayan, aynı acenteden herkes,
 *   - dm: aynı koşul + iki üyeden biri,
 *   - arkadas: esnaf olmayan üye (arkadaşlık bitse de eski sohbet okunur kalır).
 * Yazma: okuyabilen; arkadaş sohbetinde ayrıca arkadaşlık `kabul` olmalı.
 * Silme: kendi mesajı; grup/dm'de acente admini her mesajı.
 * son_mesaj ve guncellendi mesajla AYNI işlemde sunucu yazar (istemci zamanı yok).
 *
 * Gerçek zaman: sohbet:<id> (mesaj_yeni, mesaj_silindi, okundu, arkadaslik); dm/arkadas
 * üyelerine ayrıca user:<uid> sohbet_guncellendi (liste ve rozet).
 * Zaman damgaları milisaniyeli ISO-8601 (okundu bilgisi mesaj zamanıyla karşılaştırılır).
 */
final class SohbetService
{
    public const MAX_TEXT = 2000;
    public const MAX_PREVIEW = 300;

    public function __construct(private Services $s)
    {
    }

    private function db(): Db
    {
        return $this->s->db();
    }

    // ------------------------------------------------------------------ kimlikler

    /** Bayt sırası (Dart/JS String.compareTo ile aynı, ASCII kimliklerde). */
    public static function pair(string $x, string $y): array
    {
        return strcmp($x, $y) < 0 ? [$x, $y] : [$y, $x];
    }

    public static function dmId(string $x, string $y): string
    {
        [$a, $b] = self::pair($x, $y);
        return "dm_{$a}_{$b}";
    }

    public static function arId(string $x, string $y): string
    {
        [$a, $b] = self::pair($x, $y);
        return "ar_{$a}_{$b}";
    }

    public static function grupId(string $ag): string
    {
        return 'ag_' . $ag;
    }

    /** ar_<a>_<b> -> fr_<a>_<b>. */
    public static function frOf(string $sohbetId): string
    {
        return 'fr_' . substr($sohbetId, 3);
    }

    public static function validId(string $id): bool
    {
        return preg_match('/^(ag|dm|ar)_[A-Za-z0-9_.-]{1,125}$/D', $id) === 1;
    }

    /** firestore.rules ciftteyim(): kimlik bu kişiyi içeriyor mu (olmayan belge için). */
    public static function ciftteyim(string $id, string $onek, string $uid): bool
    {
        return str_starts_with($id, $onek . '_' . $uid . '_') || (str_starts_with($id, $onek . '_') && str_ends_with($id, '_' . $uid));
    }

    // ------------------------------------------------------------------ yetki

    public static function uyeAcente(Ctx $c): bool
    {
        return $c->agency !== null && $c->role !== 'esnaf';
    }

    public static function arkadasKullanici(Ctx $c): bool
    {
        return $c->role !== 'esnaf';
    }

    /** @param array<string,mixed> $row sohbetler satırı */
    public function canRead(Ctx $c, array $row, ?bool $member = null): bool
    {
        $tur = $row['tur'];
        if ($tur === 'grup') {
            return self::uyeAcente($c) && $row['agency_id'] === $c->agency;
        }
        $member ??= $this->isMember((string)$row['id'], $c->uid);
        if ($tur === 'dm') {
            return self::uyeAcente($c) && $row['agency_id'] === $c->agency && $member;
        }
        return self::arkadasKullanici($c) && $member;
    }

    public function isMember(string $sid, string $uid): bool
    {
        return $this->db()->value('SELECT 1 FROM sohbet_uyeleri WHERE sohbet_id = ? AND user_id = ?', [$sid, $uid]) !== null;
    }

    public function friendsOk(Db $d, string $sohbetId): bool
    {
        return $d->value("SELECT 1 FROM arkadasliklar WHERE id = ? AND durum = 'kabul'", [self::frOf($sohbetId)]) !== null;
    }

    /** Kanal yetkisi (sohbet:<id>). Olmayan sohbet: kimlik kalıbı yeter (bir şey sızdırmaz). */
    public function canWatch(Ctx $c, string $id): bool
    {
        if (!self::validId($id)) {
            return false;
        }
        $row = $this->db()->one('SELECT id, tur, agency_id FROM sohbetler WHERE id = ?', [$id]);
        if ($row !== null) {
            return $this->canRead($c, $row);
        }
        return match (substr($id, 0, 2)) {
            'ag' => self::uyeAcente($c) && $id === self::grupId((string)$c->agency),
            'dm' => self::uyeAcente($c) && self::ciftteyim($id, 'dm', $c->uid),
            default => self::arkadasKullanici($c) && self::ciftteyim($id, 'ar', $c->uid),
        };
    }

    private function readable(Ctx $c, string $id): array
    {
        if (!self::validId($id)) {
            throw new ApiException(404, 'not_found', 'Sohbet bulunamadı.');
        }
        $row = $this->db()->one('SELECT * FROM sohbetler WHERE id = ?', [$id]);
        if ($row === null || !$this->canRead($c, $row)) {
            throw new ApiException(404, 'not_found', 'Sohbet bulunamadı.');
        }
        return $row;
    }

    // ------------------------------------------------------------------ okuma

    /** @return list<array<string,mixed>> */
    public function list(Ctx $c, ?string $tur): array
    {
        if ($tur !== null && !in_array($tur, ['grup', 'dm', 'arkadas'], true)) {
            throw new ApiException(400, 'invalid_request', 'tur grup, dm ya da arkadas olmalı.');
        }
        $ua = self::uyeAcente($c);
        $rows = $this->db()->all(
            "SELECT s.*, me.okundu_at AS my_okundu_at, me.okundu_seq AS my_okundu_seq,
                    (s.tur <> 'arkadas' OR EXISTS (SELECT 1 FROM arkadasliklar f WHERE f.id = 'fr_' || substr(s.id, 4) AND f.durum = 'kabul')) AS yazilabilir,
                    (SELECT count(*) FROM (SELECT 1 FROM mesajlar m WHERE m.sohbet_id = s.id AND m.seq > COALESCE(me.okundu_seq, 0)
                        AND m.gonderen IS DISTINCT FROM ? LIMIT 100) x) AS okunmamis
             FROM sohbetler s
             LEFT JOIN sohbet_uyeleri me ON me.sohbet_id = s.id AND me.user_id = ?
             WHERE ((s.tur = 'grup' AND ? AND s.id = ?)
                 OR (s.tur = 'dm' AND ? AND s.agency_id = ? AND me.user_id IS NOT NULL)
                 OR (s.tur = 'arkadas' AND ? AND me.user_id IS NOT NULL))
               AND (?::text IS NULL OR s.tur = ?::text)
             ORDER BY s.guncellendi DESC, s.id LIMIT 300",
            [$c->uid, $c->uid, $ua, self::grupId((string)$c->agency), $ua, $c->agency, self::arkadasKullanici($c), $tur, $tur]
        );
        return $this->dtos($c, $rows);
    }

    public function get(Ctx $c, string $id): array
    {
        $this->readable($c, $id);
        $rows = $this->db()->all(
            "SELECT s.*, me.okundu_at AS my_okundu_at, me.okundu_seq AS my_okundu_seq,
                    (s.tur <> 'arkadas' OR EXISTS (SELECT 1 FROM arkadasliklar f WHERE f.id = 'fr_' || substr(s.id, 4) AND f.durum = 'kabul')) AS yazilabilir,
                    (SELECT count(*) FROM (SELECT 1 FROM mesajlar m WHERE m.sohbet_id = s.id AND m.seq > COALESCE(me.okundu_seq, 0)
                        AND m.gonderen IS DISTINCT FROM ? LIMIT 100) x) AS okunmamis
             FROM sohbetler s LEFT JOIN sohbet_uyeleri me ON me.sohbet_id = s.id AND me.user_id = ?
             WHERE s.id = ?",
            [$c->uid, $c->uid, $id]
        );
        return $this->dtos($c, $rows)[0];
    }

    /** @param list<array<string,mixed>> $rows @return list<array<string,mixed>> */
    private function dtos(Ctx $c, array $rows): array
    {
        $pairIds = [];
        foreach ($rows as $r) {
            if ($r['tur'] !== 'grup') {
                $pairIds[] = (string)$r['id'];
            }
        }
        $uyeler = [];
        if ($pairIds !== []) {
            foreach ($this->db()->all(
                'SELECT sohbet_id, user_id, ad, okundu_at FROM sohbet_uyeleri WHERE sohbet_id = ANY(?::text[]) ORDER BY user_id COLLATE "C"',
                [self::textArray($pairIds)]
            ) as $u) {
                $uyeler[$u['sohbet_id']][] = $u;
            }
        }
        $out = [];
        foreach ($rows as $r) {
            $ids = $adlar = $okundu = [];
            if ($r['tur'] === 'grup') {
                if ($r['my_okundu_at'] !== null) {
                    $okundu[$c->uid] = self::isoMs($r['my_okundu_at']);
                }
            } else {
                foreach ($uyeler[$r['id']] ?? [] as $u) {
                    $ids[] = (string)$u['user_id'];
                    $adlar[(string)$u['user_id']] = (string)($u['ad'] ?? '');
                    if ($u['okundu_at'] !== null) {
                        $okundu[(string)$u['user_id']] = self::isoMs($u['okundu_at']);
                    }
                }
            }
            $out[] = [
                'id' => (string)$r['id'],
                'tur' => (string)$r['tur'],
                'agency_id' => (string)($r['agency_id'] ?? ''),
                'uyeler' => $ids,
                'adlar' => $adlar === [] ? new \stdClass() : $adlar,
                'son_mesaj' => [
                    'metin' => (string)$r['son_mesaj_metin'],
                    'gonderen' => (string)($r['son_mesaj_gonderen'] ?? ''),
                    'seq' => $r['son_mesaj_seq'] === null ? null : (int)$r['son_mesaj_seq'],
                ],
                'guncellendi' => self::isoMs($r['guncellendi']),
                'okundu' => $okundu === [] ? new \stdClass() : $okundu,
                'okundu_seq' => $r['my_okundu_seq'] === null ? null : (int)$r['my_okundu_seq'],
                'okunmamis' => (int)$r['okunmamis'],
                'yazilabilir' => $r['yazilabilir'] === true,
            ];
        }
        return $out;
    }

    /** @return list<array<string,mixed>> en yeni üstte */
    public function messages(Ctx $c, string $id, ?int $after, ?int $before, int $limit): array
    {
        $this->readable($c, $id);
        $limit = max(1, min(200, $limit));
        $rows = $this->db()->all(
            'SELECT * FROM mesajlar WHERE sohbet_id = ? AND silindi_at IS NULL
               AND (?::bigint IS NULL OR seq > ?::bigint) AND (?::bigint IS NULL OR seq < ?::bigint)
             ORDER BY seq DESC LIMIT ?',
            [$id, $after, $after, $before, $before, $limit]
        );
        return array_map(static fn(array $m): array => self::msgDto($m), $rows);
    }

    public static function msgDto(array $m): array
    {
        return [
            'id' => (string)$m['id'],
            'seq' => (int)$m['seq'],
            'gonderen' => (string)($m['gonderen'] ?? ''),
            'gonderen_ad' => (string)$m['gonderen_ad'],
            'tur' => (string)$m['tur'],
            'metin' => (string)$m['metin'],
            'lat' => $m['lat'] === null ? null : (float)$m['lat'],
            'lng' => $m['lng'] === null ? null : (float)$m['lng'],
            'zaman' => self::isoMs($m['zaman']),
            'istemci_id' => $m['istemci_id'],
        ];
    }

    // ------------------------------------------------------------------ yazma

    /** POST /v1/sohbetler: grup, dm ya da arkadaş sohbetini (yoksa) açar. */
    public function open(Ctx $c, string $tur, ?string $karsi): array
    {
        if ($tur === 'grup') {
            Policy::require(self::uyeAcente($c));
            $id = self::grupId((string)$c->agency);
            $this->db()->exec("INSERT INTO sohbetler (id, tur, agency_id) VALUES (?, 'grup', ?) ON CONFLICT (id) DO NOTHING", [$id, $c->agency]);
            return $this->get($c, $id);
        }
        if (!is_string($karsi) || preg_match('/^[A-Za-z0-9_.-]{1,60}$/D', $karsi) !== 1 || $karsi === $c->uid) {
            throw new ApiException(400, 'invalid_request', 'karsi_uid geçersiz.');
        }
        if ($tur === 'dm') {
            Policy::require(self::uyeAcente($c));
            $u = $this->db()->one('SELECT id, user_name, agency_id FROM users WHERE id = ? AND deleted_at IS NULL', [$karsi]);
            // Başka acentedeki kişinin varlığı sızdırılmaz.
            if ($u === null || $u['agency_id'] !== $c->agency) {
                throw new ApiException(404, 'not_found', 'Kişi bulunamadı.');
            }
            $id = self::dmId($c->uid, $karsi);
            $this->db()->tx(function (Db $d) use ($c, $id, $u) {
                if ($d->exec("INSERT INTO sohbetler (id, tur, agency_id) VALUES (?, 'dm', ?) ON CONFLICT (id) DO NOTHING", [$id, $c->agency]) === 1) {
                    $d->exec('INSERT INTO sohbet_uyeleri (sohbet_id, user_id, ad) VALUES (?, ?, ?), (?, ?, ?)', [
                        $id, $c->uid, self::cut($c->name(), 80), $id, $u['id'], self::cut((string)$u['user_name'], 80),
                    ]);
                    RtEvents::publish($d, 'user:' . $u['id'], 'sohbet_guncellendi', $id);
                }
            });
            return $this->get($c, $id);
        }
        if ($tur === 'arkadas') {
            Policy::require(self::arkadasKullanici($c));
            [$a, $b] = self::pair($c->uid, $karsi);
            $f = $this->db()->one("SELECT * FROM arkadasliklar WHERE id = ? AND durum = 'kabul'", ["fr_{$a}_{$b}"]);
            if ($f === null) {
                throw new ApiException(403, 'not_friends', 'Bu kişiyle arkadaş değilsiniz.');
            }
            $id = "ar_{$a}_{$b}";
            $this->db()->tx(function (Db $d) use ($id, $f, $karsi) {
                if ($d->exec("INSERT INTO sohbetler (id, tur) VALUES (?, 'arkadas') ON CONFLICT (id) DO NOTHING", [$id]) === 1) {
                    $d->exec('INSERT INTO sohbet_uyeleri (sohbet_id, user_id, ad) VALUES (?, ?, ?), (?, ?, ?)', [
                        $id, $f['uye_a'], $f['ad_a'], $id, $f['uye_b'], $f['ad_b'],
                    ]);
                    RtEvents::publish($d, 'user:' . $karsi, 'sohbet_guncellendi', $id);
                }
            });
            return $this->get($c, $id);
        }
        throw new ApiException(400, 'invalid_request', 'tur grup, dm ya da arkadas olmalı.');
    }

    /** @param array<string,mixed> $b @return array{0:array<string,mixed>,1:bool} [mesaj, yeni mi] */
    public function send(Ctx $c, string $id, array $b): array
    {
        if (!self::validId($id)) {
            throw new ApiException(404, 'not_found', 'Sohbet bulunamadı.');
        }
        $tur = $b['tur'] ?? 'yazi';
        $metin = $b['metin'] ?? null;
        if (!in_array($tur, ['yazi', 'konum'], true)) {
            throw new ApiException(400, 'invalid_request', 'tur yazi ya da konum olmalı.');
        }
        if (!is_string($metin) || trim($metin) === '' || mb_strlen($metin) > self::MAX_TEXT) {
            throw new ApiException(400, 'invalid_request', 'Mesaj 1-2000 karakter olmalı.');
        }
        $lat = $b['lat'] ?? null;
        $lng = $b['lng'] ?? null;
        if ($tur === 'konum') {
            if (!is_int($lat) && !is_float($lat) || !is_int($lng) && !is_float($lng) || abs($lat) > 90 || abs($lng) > 180) {
                throw new ApiException(400, 'invalid_request', 'Konum mesajında lat/lng sayı olmalı.');
            }
        } elseif ($lat !== null || $lng !== null) {
            throw new ApiException(400, 'invalid_request', 'Yazı mesajında konum olmaz.');
        }
        $cid = $b['istemci_id'] ?? null;
        if ($cid !== null && (!is_string($cid) || preg_match('/^[A-Za-z0-9_-]{8,64}$/D', $cid) !== 1)) {
            throw new ApiException(400, 'invalid_request', 'istemci_id geçersiz.');
        }
        $oniz = $b['onizleme'] ?? null;
        if ($oniz !== null && !is_string($oniz)) {
            throw new ApiException(400, 'invalid_request', 'onizleme metin olmalı.');
        }
        $oniz = self::cut(trim($oniz ?? $metin), self::MAX_PREVIEW);
        $this->s->throttle('sohbet_msg:' . $c->uid, 60, 60);

        return $this->db()->tx(function (Db $d) use ($c, $id, $tur, $metin, $lat, $lng, $cid, $oniz) {
            if ($id === self::grupId((string)$c->agency) && self::uyeAcente($c)) {
                // Acente grubu ilk mesajda (yoksa) oluşur.
                $d->exec("INSERT INTO sohbetler (id, tur, agency_id) VALUES (?, 'grup', ?) ON CONFLICT (id) DO NOTHING", [$id, $c->agency]);
            }
            $row = $d->one('SELECT * FROM sohbetler WHERE id = ? FOR UPDATE', [$id]);
            if ($row === null || !$this->canRead($c, $row)) {
                throw new ApiException(404, 'not_found', 'Sohbet bulunamadı.');
            }
            if ($row['tur'] === 'arkadas' && !$this->friendsOk($d, $id)) {
                throw new ApiException(403, 'not_friends', 'Arkadaşlık sona erdiği için bu sohbete yazılamaz.');
            }
            if ($cid !== null) {
                $old = $d->one('SELECT * FROM mesajlar WHERE sohbet_id = ? AND gonderen = ? AND istemci_id = ?', [$id, $c->uid, $cid]);
                if ($old !== null) {
                    return [self::msgDto($old), false];
                }
            }
            $m = $d->one(
                'INSERT INTO mesajlar (sohbet_id, gonderen, gonderen_ad, tur, metin, lat, lng, istemci_id, zaman)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?, clock_timestamp()) RETURNING *',
                [$id, $c->uid, self::cut($c->name(), 80), $tur, $metin, $tur === 'konum' ? (float)$lat : null, $tur === 'konum' ? (float)$lng : null, $cid]
            );
            $d->exec(
                'UPDATE sohbetler SET son_mesaj_metin = ?, son_mesaj_gonderen = ?, son_mesaj_seq = ?, guncellendi = ? WHERE id = ?',
                [$oniz, $c->uid, (int)$m['seq'], $m['zaman'], $id]
            );
            // Gönderen kendi mesajını okumuş sayılır.
            $d->exec(
                'INSERT INTO sohbet_uyeleri (sohbet_id, user_id, ad, okundu_at, okundu_seq) VALUES (?, ?, ?, ?, ?)
                 ON CONFLICT (sohbet_id, user_id) DO UPDATE SET okundu_at = EXCLUDED.okundu_at,
                     okundu_seq = GREATEST(COALESCE(sohbet_uyeleri.okundu_seq, 0), EXCLUDED.okundu_seq)',
                [$id, $c->uid, self::cut($c->name(), 80), $m['zaman'], (int)$m['seq']]
            );
            RtEvents::publish($d, 'sohbet:' . $id, 'mesaj_yeni', (string)$m['id']);
            if ($row['tur'] !== 'grup') {
                foreach ($d->all('SELECT user_id FROM sohbet_uyeleri WHERE sohbet_id = ?', [$id]) as $u) {
                    RtEvents::publish($d, 'user:' . $u['user_id'], 'sohbet_guncellendi', $id);
                }
            }
            return [self::msgDto($m), true];
        });
    }

    public function deleteMessage(Ctx $c, string $id, string $mid): void
    {
        $row = $this->readable($c, $id);
        $m = $this->db()->one('SELECT id, gonderen FROM mesajlar WHERE id = ? AND sohbet_id = ?', [$mid, $id]);
        if ($m === null) {
            throw new ApiException(404, 'not_found', 'Mesaj bulunamadı.');
        }
        // Arkadaş sohbetinde acente yetkisi geçmez.
        Policy::require($m['gonderen'] === $c->uid || ($row['tur'] !== 'arkadas' && $c->isAgencyAdmin()));
        $this->db()->tx(function (Db $d) use ($id, $mid) {
            $d->exec('DELETE FROM mesajlar WHERE id = ? AND sohbet_id = ?', [$mid, $id]);
            RtEvents::publish($d, 'sohbet:' . $id, 'mesaj_silindi', $mid);
        });
    }

    /** Okundu: kendi satırı; arkadaşlık bitse de yazılabilir. Değişmediyse olay yayılmaz. */
    public function markRead(Ctx $c, string $id, ?int $seq): array
    {
        $row = $this->readable($c, $id);
        $last = $row['son_mesaj_seq'] === null ? 0 : (int)$row['son_mesaj_seq'];
        $to = $seq === null ? $last : min($seq, $last);
        $this->db()->tx(function (Db $d) use ($c, $id, $row, $to) {
            $cur = $d->one('SELECT okundu_seq, okundu_at FROM sohbet_uyeleri WHERE sohbet_id = ? AND user_id = ? FOR UPDATE', [$id, $c->uid]);
            if ($cur !== null && $cur['okundu_at'] !== null && (int)($cur['okundu_seq'] ?? 0) >= $to) {
                return;
            }
            $d->exec(
                'INSERT INTO sohbet_uyeleri (sohbet_id, user_id, ad, okundu_at, okundu_seq) VALUES (?, ?, ?, clock_timestamp(), ?)
                 ON CONFLICT (sohbet_id, user_id) DO UPDATE SET okundu_at = EXCLUDED.okundu_at,
                     okundu_seq = GREATEST(COALESCE(sohbet_uyeleri.okundu_seq, 0), EXCLUDED.okundu_seq)',
                [$id, $c->uid, self::cut($c->name(), 80), $to]
            );
            if ($row['tur'] !== 'grup') {
                RtEvents::publish($d, 'sohbet:' . $id, 'okundu', $c->uid);
            }
            RtEvents::publish($d, 'user:' . $c->uid, 'sohbet_okundu', $id);
        });
        return $this->get($c, $id);
    }

    // ------------------------------------------------------------------ yardımcılar

    public static function cut(string $s, int $max): string
    {
        return mb_strlen($s) > $max ? mb_substr($s, 0, $max) : $s;
    }

    /** timestamptz (PDO metni) -> '2026-12-25T10:15:00.123Z'. */
    public static function isoMs(mixed $v): ?string
    {
        if ($v === null || $v === '') {
            return null;
        }
        try {
            $d = new \DateTimeImmutable((string)$v);
        } catch (\Exception) {
            return null;
        }
        return $d->setTimezone(new \DateTimeZone('UTC'))->format('Y-m-d\TH:i:s.v\Z');
    }

    /** @param list<string> $ids doğrulanmış kimlikler */
    public static function textArray(array $ids): string
    {
        return '{' . implode(',', array_map(static fn(string $x): string => '"' . $x . '"', $ids)) . '}';
    }
}
