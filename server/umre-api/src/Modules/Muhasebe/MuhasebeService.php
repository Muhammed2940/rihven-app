<?php
declare(strict_types=1);

namespace UmreApi\Modules\Muhasebe;

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Shops\P3;
use UmreApi\Request;
use UmreApi\Services;

/**
 * Web muhasebe (`muhasebe_hareketleri`, `acente_ucretleri`). Tutarlar kuruş (int). Kurallar:
 *  - webMuhasebe() = süper/muhasebe (devre dışı hesap zaten giriş yapamaz): okur, ekler, siler.
 *  - acente admini yalnız kendi acentesinin borç/tahsilat kayıtlarını ve ücret belgesini okur.
 *  - dönem borcu (acente_borcu) kimliği acente_<id>_<YYYY|YYYY-MM>; tutar ücret belgesindekiyle aynı
 *    olmalı (aynı dönem iki kez borçlandırılamaz: PK).
 *  - yalnız 'borc' kaydında ödenen tutar artırılabilir (≤ tutar).
 *  - ücret belgesini yalnız süper admin yazar.
 */
final class MuhasebeService
{
    private const TURLER = ['gelir', 'gider', 'borc', 'acente_borcu', 'acente_tahsilati'];
    private const KATEGORILER = ['diger', 'vergi', 'calisan'];
    private const MAX = 100_000_000_000;

    public function __construct(private Services $s)
    {
    }

    private function db(): Db
    {
        return $this->s->db();
    }

    private static function web(Ctx $c): bool
    {
        return P3::superOrFinance($c);
    }

    private static function amount(array $b, string $k, int $min = 1): int
    {
        $v = $b[$k] ?? null;
        if (!is_int($v) || $v < $min || $v > self::MAX) {
            throw P3::bad("Geçersiz tutar (kuruş, tam sayı): $k.");
        }
        return $v;
    }

    private static function date(array $b, string $k, bool $required = true): ?string
    {
        $v = $b[$k] ?? null;
        if (($v === null || $v === '') && !$required) {
            return null;
        }
        if (!is_string($v) || preg_match('/^([0-9]{4})-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$/D', $v, $m) !== 1 || !checkdate((int)$m[2], (int)$m[3], (int)$m[1])) {
            throw P3::bad("Geçersiz tarih (YYYY-AA-GG): $k.");
        }
        return $v;
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    private static function dto(array $r): array
    {
        return [
            'id' => $r['id'], 'tur' => $r['tur'], 'kategori' => $r['kategori'], 'acente_id' => $r['acente_id'] ?? '',
            'aciklama' => $r['aciklama'], 'tutar' => (int)$r['tutar'], 'tarih' => (string)$r['tarih'], 'odenen' => (int)$r['odenen'],
            'ekleyen_uid' => $r['ekleyen_uid'] ?? '', 'ekleyen_ad' => $r['ekleyen_ad'] ?? '', 'olusturuldu' => Db::iso($r['olusturuldu']),
            'guncelleyen_uid' => $r['guncelleyen_uid'] ?? '', 'guncelleyen_ad' => $r['guncelleyen_ad'] ?? '', 'guncellendi' => Db::iso($r['guncellendi']),
        ];
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    private static function ucretDto(array $r): array
    {
        return [
            'agency_id' => $r['agency_id'], 'donem' => $r['donem'], 'tutar' => (int)$r['tutar'],
            'kisi_basi' => $r['kisi_basi'] === null ? null : (int)$r['kisi_basi'], 'baslangic' => $r['baslangic'] === null ? '' : (string)$r['baslangic'],
            'not' => $r['notu'] ?? '', 'duzenleyen_uid' => $r['duzenleyen_uid'] ?? '', 'zaman' => Db::iso($r['zaman']),
        ];
    }

    /** ?acente_id ?tur ?from ?to (YYYY-AA-GG) ?limit @return list<array<string,mixed>> */
    public function list(Ctx $c, Request $q): array
    {
        $w = ['true'];
        $p = [];
        $ag = P3::qStr($q, 'acente_id');
        $tur = P3::qStr($q, 'tur');
        if (self::web($c)) {
            if ($ag !== null) {
                $w[] = 'acente_id = ?';
                $p[] = $ag;
            }
        } else {
            Policy::require($c->isAgencyAdmin() && $c->agency !== null && ($ag === null || $ag === $c->agency));
            $w[] = 'acente_id = ?';
            $p[] = $c->agency;
            $w[] = "tur IN ('acente_borcu', 'acente_tahsilati')";
        }
        if ($tur !== null) {
            if (!in_array($tur, self::TURLER, true)) {
                throw P3::bad('Geçersiz tür.');
            }
            $w[] = 'tur = ?';
            $p[] = $tur;
        }
        foreach (['from' => '>=', 'to' => '<='] as $k => $op) {
            $v = $q->query[$k] ?? null;
            if ($v !== null && $v !== '') {
                $w[] = "tarih $op ?";
                $p[] = self::date([$k => $v], $k);
            }
        }
        $limit = P3::limit($q, 1000, 5000);
        return array_map([self::class, 'dto'], $this->db()->all('SELECT * FROM muhasebe_hareketleri WHERE ' . implode(' AND ', $w) . " ORDER BY tarih DESC, olusturuldu DESC LIMIT $limit", $p));
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function create(Ctx $c, array $b): array
    {
        Policy::require(self::web($c));
        Json::only($b, ['tur', 'kategori', 'acente_id', 'aciklama', 'tutar', 'tarih']);
        $tur = $b['tur'] ?? null;
        $kat = $b['kategori'] ?? 'diger';
        if (!in_array($tur, self::TURLER, true) || !in_array($kat, self::KATEGORILER, true)) {
            throw P3::bad('Geçersiz tür ya da kategori.');
        }
        $aciklama = (string)P3::str($b, 'aciklama', 240, null, 1);
        $tutar = self::amount($b, 'tutar');
        $tarih = (string)self::date($b, 'tarih');
        $acenteli = in_array($tur, ['acente_borcu', 'acente_tahsilati'], true);
        $ag = null;
        $id = P3::newId(10);
        if ($acenteli) {
            $ag = P3::id($b['acente_id'] ?? null, 'acente_id');
            if ($kat !== 'diger' || $this->db()->value('SELECT 1 FROM agencies WHERE id = ?', [$ag]) === null) {
                throw P3::bad('Acente bulunamadı ya da kategori diger değil.');
            }
            if ($tur === 'acente_borcu') {
                $u = $this->db()->one('SELECT donem, tutar FROM acente_ucretleri WHERE agency_id = ?', [$ag]);
                if ($u === null || !in_array($u['donem'], ['aylik', 'yillik'], true) || (int)$u['tutar'] !== $tutar) {
                    throw P3::bad('Dönem borcu acentenin ücret belgesindeki tutarla aynı olmalı.');
                }
                $id = 'acente_' . $ag . '_' . ($u['donem'] === 'yillik' ? substr($tarih, 0, 4) : substr($tarih, 0, 7));
            }
        } elseif (($b['acente_id'] ?? '') !== '' && ($b['acente_id'] ?? null) !== null) {
            throw P3::bad('Bu türde acente seçilmez.');
        }
        try {
            $r = $this->db()->one(
                'INSERT INTO muhasebe_hareketleri (id, tur, kategori, acente_id, aciklama, tutar, tarih, odenen, ekleyen_uid, ekleyen_ad, olusturuldu)
                 VALUES (?, ?, ?, ?, ?, ?, ?, 0, ?, ?, ?) RETURNING *',
                [$id, $tur, $kat, $ag, $aciklama, $tutar, $tarih, $c->uid, $c->name(), Db::ts($this->s->clock->now())]
            );
        } catch (\PDOException $e) {
            if (Db::isUniqueViolation($e)) {
                throw P3::conflict('conflict', 'Bu dönem için acente borcu zaten kayıtlı.');
            }
            throw $e;
        }
        $this->s->audit()->record($c->actor(), 'muhasebe_create', 'muhasebe_hareketi', $id, ['tur' => $tur, 'tutar' => $tutar, 'acente_id' => $ag ?? '']);
        return self::dto($r);
    }

    /** Borç ödemesi: odenen yalnız artar, tutarı aşmaz. @param array<string,mixed> $b @return array<string,mixed> */
    public function pay(Ctx $c, string $id, array $b): array
    {
        Policy::require(self::web($c));
        Json::only($b, ['odenen']);
        $odenen = self::amount($b, 'odenen');
        $r = $this->db()->tx(function (Db $d) use ($c, $id, $odenen): array {
            $h = $d->one('SELECT * FROM muhasebe_hareketleri WHERE id = ? FOR UPDATE', [$id]);
            if ($h === null) {
                throw P3::notFound('Hareket bulunamadı.');
            }
            if ($h['tur'] !== 'borc' || $odenen <= (int)$h['odenen'] || $odenen > (int)$h['tutar']) {
                throw P3::conflict('conflict', 'Yalnız borç kaydında ödenen tutar artırılabilir (≤ tutar).');
            }
            return $d->one('UPDATE muhasebe_hareketleri SET odenen = ?, guncelleyen_uid = ?, guncelleyen_ad = ?, guncellendi = ? WHERE id = ? RETURNING *',
                [$odenen, $c->uid, $c->name(), Db::ts($this->s->clock->now()), $id]);
        });
        $this->s->audit()->record($c->actor(), 'muhasebe_pay', 'muhasebe_hareketi', $id, ['odenen' => $odenen]);
        return self::dto($r);
    }

    public function delete(Ctx $c, string $id): void
    {
        Policy::require(self::web($c));
        $r = $this->db()->one('DELETE FROM muhasebe_hareketleri WHERE id = ? RETURNING tur, tutar', [$id]);
        if ($r === null) {
            throw P3::notFound('Hareket bulunamadı.');
        }
        $this->s->audit()->record($c->actor(), 'muhasebe_delete', 'muhasebe_hareketi', $id, ['tur' => $r['tur'], 'tutar' => (int)$r['tutar']]);
    }

    /** @return list<array<string,mixed>> */
    public function fees(Ctx $c): array
    {
        if (self::web($c)) {
            return array_map([self::class, 'ucretDto'], $this->db()->all('SELECT * FROM acente_ucretleri ORDER BY agency_id'));
        }
        Policy::require($c->isAgencyAdmin() && $c->agency !== null);
        return array_map([self::class, 'ucretDto'], $this->db()->all('SELECT * FROM acente_ucretleri WHERE agency_id = ?', [$c->agency]));
    }

    /** @return array<string,mixed>|null */
    public function fee(Ctx $c, string $agency): ?array
    {
        Policy::require(self::web($c) || ($c->isAgencyAdmin() && $c->agency === $agency));
        $r = $this->db()->one('SELECT * FROM acente_ucretleri WHERE agency_id = ?', [$agency]);
        return $r === null ? null : self::ucretDto($r);
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function setFee(Ctx $c, string $agency, array $b): array
    {
        Policy::require($c->isSuper());
        Json::only($b, ['donem', 'tutar', 'kisi_basi', 'baslangic', 'not']);
        $donem = $b['donem'] ?? null;
        if (!in_array($donem, ['aylik', 'yillik', 'yok'], true)) {
            throw P3::bad('Geçersiz dönem.');
        }
        $tutar = $donem === 'yok' ? self::amount($b + ['tutar' => 0], 'tutar', 0) : self::amount($b, 'tutar');
        if ($donem === 'yok' && $tutar !== 0) {
            throw P3::bad('Dönem yok ise tutar 0 olmalı.');
        }
        $kisi = array_key_exists('kisi_basi', $b) && $b['kisi_basi'] !== null ? self::amount($b, 'kisi_basi', 0) : null;
        $bas = self::date($b, 'baslangic', false);
        $not = P3::str($b, 'not', 240, '');
        if ($this->db()->value('SELECT 1 FROM agencies WHERE id = ?', [$agency]) === null) {
            throw P3::notFound('Acente bulunamadı.');
        }
        $r = $this->db()->one(
            'INSERT INTO acente_ucretleri (agency_id, donem, tutar, kisi_basi, baslangic, notu, duzenleyen_uid, zaman) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT (agency_id) DO UPDATE SET donem = EXCLUDED.donem, tutar = EXCLUDED.tutar, kisi_basi = EXCLUDED.kisi_basi,
                 baslangic = EXCLUDED.baslangic, notu = EXCLUDED.notu, duzenleyen_uid = EXCLUDED.duzenleyen_uid, zaman = EXCLUDED.zaman
             RETURNING *',
            [$agency, $donem, $tutar, $kisi, $bas, $not, $c->uid, Db::ts($this->s->clock->now())]
        );
        $this->s->audit()->record($c->actor(), 'acente_ucret_set', 'agency', $agency, ['donem' => $donem, 'tutar' => $tutar]);
        return self::ucretDto($r);
    }
}
