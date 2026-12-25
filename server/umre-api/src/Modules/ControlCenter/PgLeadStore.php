<?php
declare(strict_types=1);

namespace UmreApi\Modules\ControlCenter;

use UmreApi\Db;
use UmreApi\FirestoreClient;
use UmreApi\Ts;

/**
 * LeadService ve MailQueue'nun PostgreSQL arka ucu: iki sınıf DEĞİŞMEDEN çalışsın diye FirestoreClient
 * arayüzünün yalnız kullandıkları yolları SQL'e çevirir:
 *   add('leads'), add('leads/<id>/olaylar'), add('email_outbox'), get('leads/<id>'), patch('leads/<id>'),
 *   queryEquals('email_outbox', 'durum', …), patchIfUnchanged('email_outbox/<id>', …), get/patch('email_outbox/<id>').
 * patchIfUnchanged'in "updateTime" ön koşulu burada satırın o anki durum + hata değeridir; güncelleme
 * `WHERE durum = ? AND hata = ?` ile atomik olduğundan iki çalışma aynı e-postayı alamaz.
 * Bağlantı (pg-sunucu): Api::webLead ve bin/mail_gonder.php pg modunda `new PgLeadStore($db)` verir.
 */
final class PgLeadStore implements FirestoreClient
{
    private const LEAD_COLS = ['tur', 'durum', 'ad', 'eposta', 'telefon', 'firma', 'sehir', 'mesaj', 'alanlar', 'dil', 'okundu',
        'atanan_uid', 'atanan_ad', 'son_islem', 'belge', 'created_at', 'updated_at'];
    private const OUTBOX_COLS = ['kime', 'kime_ad', 'konu', 'govde', 'lead_id', 'durum', 'hata', 'olusturan_uid', 'olusturan_ad',
        'gonderen_uid', 'created_at', 'gonderildi_at'];

    public function __construct(private Db $db)
    {
    }

    private static function v(mixed $v): mixed
    {
        if ($v instanceof Ts) {
            return Db::ts($v->t);
        }
        return $v;
    }

    /** @param array<string,mixed> $data @param list<string> $allowed @return array<string,mixed> */
    private static function cols(array $data, array $allowed): array
    {
        $o = [];
        foreach ($data as $k => $v) {
            if (!in_array($k, $allowed, true)) {
                throw new \LogicException('PgLeadStore: bilinmeyen alan ' . $k);
            }
            $o[$k] = self::v($v);
        }
        // Firestore'da '' olan kimlik alanları PG'de NULL (FK).
        foreach (['atanan_uid', 'lead_id', 'olusturan_uid', 'gonderen_uid'] as $k) {
            if (array_key_exists($k, $o) && ($o[$k] === '' || $o[$k] === 'sistem')) {
                $o[$k] = null;
            }
        }
        return $o;
    }

    private function insert(string $table, array $row, bool $idDefault = true): string
    {
        if ($idDefault) {
            $row = ['id' => bin2hex(random_bytes(10))] + $row;
        }
        $cols = array_keys($row);
        $id = $this->db->value('INSERT INTO ' . $table . ' (' . implode(', ', $cols) . ') VALUES ('
            . implode(', ', array_map(static fn($c) => in_array($c, ['alanlar', 'belge'], true) ? '?::jsonb' : '?', $cols)) . ') RETURNING id',
            array_values($row));
        return (string)$id;
    }

    public function add(string $collection, array $data): string
    {
        if ($collection === 'leads') {
            return $this->insert('leads', self::cols($data, self::LEAD_COLS));
        }
        if ($collection === 'email_outbox') {
            return $this->insert('email_outbox', self::cols($data, self::OUTBOX_COLS));
        }
        if (preg_match('#^leads/([A-Za-z0-9_.-]{1,128})/olaylar$#D', $collection, $m) === 1) {
            $row = ['lead_id' => $m[1]];
            foreach (['tip', 'metin', 'yazan_uid', 'yazan_ad', 'zaman'] as $k) {
                if (array_key_exists($k, $data)) {
                    $row[$k] = self::v($data[$k]);
                }
            }
            if (($row['yazan_uid'] ?? '') === '') {
                $row['yazan_uid'] = null;
            }
            return $this->insert('lead_olaylar', $row, false);
        }
        throw new \LogicException('PgLeadStore: desteklenmeyen koleksiyon ' . $collection);
    }

    /** @return array{0:string,1:string} [tablo, id] */
    private static function doc(string $path): array
    {
        if (preg_match('#^(leads|email_outbox)/([A-Za-z0-9_.-]{1,128})$#D', $path, $m) !== 1) {
            throw new \LogicException('PgLeadStore: desteklenmeyen yol ' . $path);
        }
        return [$m[1], $m[2]];
    }

    public function get(string $path): ?array
    {
        [$t, $id] = self::doc($path);
        return $this->db->one("SELECT * FROM $t WHERE id = ?", [$id]);
    }

    public function patch(string $path, array $data): void
    {
        [$t, $id] = self::doc($path);
        $v = self::cols($data, $t === 'leads' ? self::LEAD_COLS : self::OUTBOX_COLS);
        if ($v === []) {
            return;
        }
        $set = implode(', ', array_map(static fn($k) => in_array($k, ['alanlar', 'belge'], true) ? "$k = ?::jsonb" : "$k = ?", array_keys($v)));
        $this->db->exec("UPDATE $t SET $set WHERE id = ?", [...array_values($v), $id]);
    }

    public function queryEquals(string $collection, string $field, string $value, int $limit): array
    {
        if ($collection !== 'email_outbox' || $field !== 'durum') {
            throw new \LogicException('PgLeadStore: desteklenmeyen sorgu');
        }
        $out = [];
        foreach ($this->db->all('SELECT * FROM email_outbox WHERE durum = ? ORDER BY created_at, id LIMIT ' . max(1, min(500, $limit)), [$value]) as $r) {
            $fields = $r;
            $fields['lead_id'] = $r['lead_id'] ?? '';
            $out['email_outbox/' . $r['id']] = ['fields' => $fields, 'updateTime' => $r['durum'] . '|' . $r['hata']];
        }
        return $out;
    }

    public function patchIfUnchanged(string $path, array $data, string $updateTime): bool
    {
        [$t, $id] = self::doc($path);
        if ($t !== 'email_outbox') {
            throw new \LogicException('PgLeadStore: patchIfUnchanged yalnız email_outbox');
        }
        [$durum, $hata] = array_pad(explode('|', $updateTime, 2), 2, '');
        $v = self::cols($data, self::OUTBOX_COLS);
        $set = implode(', ', array_map(static fn($k) => "$k = ?", array_keys($v)));
        return $this->db->exec("UPDATE email_outbox SET $set WHERE id = ? AND durum = ? AND hata = ?", [...array_values($v), $id, $durum, $hata]) === 1;
    }

    public function create(string $path, array $data): bool
    {
        throw new \LogicException('PgLeadStore: create desteklenmiyor');
    }

    public function delete(string $path): void
    {
        [$t, $id] = self::doc($path);
        $this->db->exec("DELETE FROM $t WHERE id = ?", [$id]);
    }

    public function increment(string $path, string $field, int $by = 1, array $set = []): int
    {
        throw new \LogicException('PgLeadStore: increment desteklenmiyor');
    }

    public function listAll(string $collection, array $fields = []): array
    {
        throw new \LogicException('PgLeadStore: listAll desteklenmiyor');
    }
}
