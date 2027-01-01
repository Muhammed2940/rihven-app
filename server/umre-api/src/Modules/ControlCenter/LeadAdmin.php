<?php
declare(strict_types=1);

namespace UmreApi\Modules\ControlCenter;

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Shops\P3;
use UmreApi\Request;
use UmreApi\Services;

/**
 * Web başvuruları (leads, lead_olaylar) ve giden e-posta kuyruğu (email_outbox) yönetimi. Kurallar:
 * HQ (süper, yönetici, destek) okur, durum/atama günceller, not ekler, e-posta kuyruğa koyar; yalnız süper siler.
 * Başvuru oluşturma web formundan (Api::webLead → LeadService + PgLeadStore), gönderim bin/mail_gonder.php.
 */
final class LeadAdmin
{
    public const DURUMLAR = ['yeni', 'inceleniyor', 'iletisimde', 'olumlu', 'olumsuz', 'kapandi'];

    public function __construct(private Services $s)
    {
    }

    private function db(): Db
    {
        return $this->s->db();
    }

    private function now(): string
    {
        return Db::ts($this->s->clock->now());
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    private static function dto(array $r): array
    {
        return [
            'id' => $r['id'], 'tur' => $r['tur'], 'durum' => $r['durum'], 'ad' => $r['ad'], 'eposta' => $r['eposta'],
            'telefon' => $r['telefon'], 'firma' => $r['firma'], 'sehir' => $r['sehir'], 'mesaj' => $r['mesaj'],
            'alanlar' => json_decode((string)$r['alanlar'], true) ?: new \stdClass(), 'dil' => $r['dil'],
            'belge' => $r['belge'] === null ? null : json_decode((string)$r['belge'], true), 'okundu' => $r['okundu'] === true,
            'atanan_uid' => $r['atanan_uid'] ?? '', 'atanan_ad' => $r['atanan_ad'], 'son_islem' => $r['son_islem'],
            'created_at' => Db::iso($r['created_at']), 'updated_at' => Db::iso($r['updated_at']),
        ];
    }

    /** @return list<array<string,mixed>> */
    public function list(Ctx $c, Request $q): array
    {
        Policy::require($c->isHq());
        $d = P3::qStr($q, 'durum');
        $limit = P3::limit($q, 300, 1000);
        return array_map([self::class, 'dto'], $this->db()->all(
            "SELECT * FROM leads WHERE (?::text IS NULL OR durum = ?) ORDER BY created_at DESC LIMIT $limit", [$d, $d]));
    }

    /** @return array<string,mixed> */
    public function get(Ctx $c, string $id): array
    {
        Policy::require($c->isHq());
        $r = $this->db()->one('SELECT * FROM leads WHERE id = ?', [$id]);
        if ($r === null) {
            throw P3::notFound('Başvuru bulunamadı.');
        }
        $ev = $this->db()->all('SELECT * FROM lead_olaylar WHERE lead_id = ? ORDER BY zaman, id', [$id]);
        return self::dto($r) + ['olaylar' => array_map(static fn($e) => [
            'id' => (string)$e['id'], 'tip' => $e['tip'], 'metin' => $e['metin'], 'yazan_uid' => $e['yazan_uid'] ?? '',
            'yazan_ad' => $e['yazan_ad'], 'zaman' => Db::iso($e['zaman']),
        ], $ev)];
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function patch(Ctx $c, string $id, array $b): array
    {
        Policy::require($c->isHq());
        Json::only($b, ['durum', 'okundu', 'atanan_uid', 'atanan_ad', 'son_islem']);
        $v = [];
        if (array_key_exists('durum', $b)) {
            if (!in_array($b['durum'], self::DURUMLAR, true)) {
                throw P3::bad('Geçersiz durum.');
            }
            $v['durum'] = $b['durum'];
        }
        if (array_key_exists('okundu', $b)) {
            $v['okundu'] = P3::bool($b, 'okundu');
        }
        if (array_key_exists('atanan_uid', $b)) {
            $v['atanan_uid'] = $b['atanan_uid'] === '' || $b['atanan_uid'] === null ? null : P3::id($b['atanan_uid'], 'atanan_uid');
        }
        foreach (['atanan_ad' => 120, 'son_islem' => 200] as $k => $max) {
            if (array_key_exists($k, $b)) {
                $v[$k] = P3::str($b, $k, $max, '');
            }
        }
        $v['updated_at'] = $this->now();
        $set = implode(', ', array_map(static fn($k) => "$k = ?", array_keys($v)));
        if ($this->db()->exec("UPDATE leads SET $set WHERE id = ?", [...array_values($v), $id]) === 0) {
            throw P3::notFound('Başvuru bulunamadı.');
        }
        return $this->get($c, $id);
    }

    /** @param array<string,mixed> $b */
    public function addEvent(Ctx $c, string $id, array $b): void
    {
        Policy::require($c->isHq());
        Json::only($b, ['tip', 'metin']);
        if (!in_array($b['tip'] ?? null, ['not', 'durum', 'eposta'], true)) {
            throw P3::bad('Geçersiz olay türü.');
        }
        $metin = (string)P3::str($b, 'metin', 4000, null, 1);
        if ($this->db()->value('SELECT 1 FROM leads WHERE id = ?', [$id]) === null) {
            throw P3::notFound('Başvuru bulunamadı.');
        }
        $this->db()->exec('INSERT INTO lead_olaylar (lead_id, tip, metin, yazan_uid, yazan_ad, zaman) VALUES (?, ?, ?, ?, ?, ?)',
            [$id, $b['tip'], $metin, $c->uid, mb_substr($c->name(), 0, 120), $this->now()]);
    }

    public function delete(Ctx $c, string $id): void
    {
        Policy::require($c->isSuper());
        if ($this->db()->exec('DELETE FROM leads WHERE id = ?', [$id]) === 0) {
            throw P3::notFound('Başvuru bulunamadı.');
        }
        $this->s->audit()->record($c->actor(), 'lead_delete', 'lead', $id);
    }

    /** @return list<array<string,mixed>> */
    public function outbox(Ctx $c, Request $q): array
    {
        Policy::require($c->isHq());
        $limit = P3::limit($q, 200, 1000);
        return array_map(static fn($r) => [
            'id' => $r['id'], 'kime' => $r['kime'], 'kime_ad' => $r['kime_ad'], 'konu' => $r['konu'], 'govde' => $r['govde'], 'lead_id' => $r['lead_id'] ?? '',
            'durum' => $r['durum'], 'hata' => $r['hata'], 'olusturan_uid' => $r['olusturan_uid'] ?? '', 'olusturan_ad' => $r['olusturan_ad'],
            'created_at' => Db::iso($r['created_at']), 'gonderildi_at' => Db::iso($r['gonderildi_at']),
        ], $this->db()->all("SELECT * FROM email_outbox ORDER BY created_at DESC LIMIT $limit"));
    }

    /** Hatalı e-postayı yeniden kuyruğa alır (hata → bekliyor). @return array{ok:true} */
    public function retry(Ctx $c, string $id): array
    {
        Policy::require($c->isHq());
        if ($this->db()->exec("UPDATE email_outbox SET durum = 'bekliyor', hata = '' WHERE id = ? AND durum = 'hata'", [$id]) === 0) {
            throw new \UmreApi\ApiException(409, 'conflict', 'Kayıt yok ya da hata durumunda değil.');
        }
        return ['ok' => true];
    }

    /** @param array<string,mixed> $b @return array{id:string} */
    public function enqueue(Ctx $c, array $b): array
    {
        Policy::require($c->isHq());
        Json::only($b, ['kime', 'kime_ad', 'konu', 'govde', 'lead_id']);
        $kime = (string)P3::str($b, 'kime', 254, null, 3);
        if (preg_match('/^[^@ ]+@[^@ ]+[.][^@ ]+$/D', $kime) !== 1) {
            throw P3::bad('Geçersiz e-posta adresi.');
        }
        $lead = P3::str($b, 'lead_id', 128, '');
        if ($lead !== '' && $this->db()->value('SELECT 1 FROM leads WHERE id = ?', [$lead]) === null) {
            throw P3::notFound('Başvuru bulunamadı.');
        }
        $this->s->throttle('email_outbox:' . $c->uid, 60, 3600);
        $id = (string)$this->db()->value(
            'INSERT INTO email_outbox (id, kime, kime_ad, konu, govde, lead_id, durum, hata, olusturan_uid, olusturan_ad, created_at)
             VALUES (?, ?, ?, ?, ?, ?, \'bekliyor\', \'\', ?, ?, ?) RETURNING id',
            [P3::newId(10), $kime, P3::str($b, 'kime_ad', 120, ''), P3::str($b, 'konu', 200, null, 1), P3::str($b, 'govde', 20000, null, 1),
             $lead === '' ? null : $lead, $c->uid, mb_substr($c->name(), 0, 120), $this->now()]
        );
        return ['id' => $id];
    }
}
