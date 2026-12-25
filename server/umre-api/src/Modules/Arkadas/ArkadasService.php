<?php
declare(strict_types=1);

namespace UmreApi\Modules\Arkadas;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Sohbet\SohbetService;
use UmreApi\Services;

/**
 * Arkadaş kodu ve arkadaşlık (firestore.rules "ARKADAŞ MESAJLAŞMASI": arkadas_kodlari, arkadasliklar).
 *   - Kod 8 karakter (0/O, 1/I/L yok), kişi başına bir kod. Kodu bilen sahibini (uid, ad) bulur;
 *     kodlar listelenemez. Esnaf kod açamaz/istek atamaz.
 *   - İstek yalnız karşı tarafın koduyla; ad sunucuda users.user_name'den alınır (sahte ad yok).
 *   - Kabul yalnız karşı taraf; silme (ret / geri çekme / arkadaşlıktan çıkma) iki taraf.
 *   - Arkadaşlık silinince arkadaş sohbeti okunur kalır, yazılamaz (SohbetService::send).
 * Gerçek zaman: user:<uid> arkadaslik (liste/rozet), sohbet:ar_<a>_<b> arkadaslik (yazılabilirlik).
 */
final class ArkadasService
{
    public const ALFABE = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

    public function __construct(private Services $s)
    {
    }

    private function db(): Db
    {
        return $this->s->db();
    }

    private static function requireUser(Ctx $c): void
    {
        Policy::require(SohbetService::arkadasKullanici($c), 'Bu hesap türü arkadaş ekleyemez.');
    }

    public static function newCode(): string
    {
        $k = '';
        for ($i = 0; $i < 8; $i++) {
            $k .= self::ALFABE[random_int(0, strlen(self::ALFABE) - 1)];
        }
        return $k;
    }

    public static function validCode(string $k): bool
    {
        return preg_match('/^[A-HJKMNP-Z2-9]{8}$/D', $k) === 1;
    }

    // ------------------------------------------------------------------ kod

    public function myCode(Ctx $c): ?array
    {
        $r = $this->db()->one('SELECT kod, ad FROM arkadas_kodlari WHERE uid = ?', [$c->uid]);
        return $r === null ? null : ['kod' => (string)$r['kod'], 'ad' => (string)$r['ad']];
    }

    /** Kodum (yoksa üretir; adım değiştiyse koddaki adı günceller). $renew: eskisini iptal edip yenisini üret. */
    public function ensureCode(Ctx $c, bool $renew): array
    {
        self::requireUser($c);
        $ad = self::myName($c);
        if ($renew) {
            $this->s->throttle('arkadas_kod_yenile:' . $c->uid, 10, 3600);
        }
        return $this->db()->tx(function (Db $d) use ($c, $ad, $renew) {
            for ($i = 0; $i < 8; $i++) {
                $cur = $d->one('SELECT kod, ad FROM arkadas_kodlari WHERE uid = ? FOR UPDATE', [$c->uid]);
                if ($cur !== null && !$renew) {
                    if ($cur['ad'] !== $ad) {
                        $d->exec('UPDATE arkadas_kodlari SET ad = ? WHERE kod = ?', [$ad, $cur['kod']]);
                    }
                    return ['kod' => (string)$cur['kod'], 'ad' => $ad];
                }
                if ($cur !== null) {
                    $d->exec('DELETE FROM arkadas_kodlari WHERE kod = ?', [$cur['kod']]);
                    $renew = false; // eski silindi; bu turda yeni kod yazılacak
                }
                $kod = self::newCode();
                $ok = $d->value(
                    'INSERT INTO arkadas_kodlari (kod, uid, ad, olusturuldu) VALUES (?, ?, ?, ?) ON CONFLICT DO NOTHING RETURNING kod',
                    [$kod, $c->uid, $ad, Db::ts($this->s->clock->now())]
                );
                if ($ok !== null) {
                    return ['kod' => $kod, 'ad' => $ad];
                }
                // Kod başkasında ya da paralel istek kodu az önce yazdı: yeniden bak.
            }
            throw new ApiException(503, 'server_error', 'Kod üretilemedi; tekrar deneyin.');
        });
    }

    /** Kod ve istekte görünen ad; profilde ad yoksa 400 name_required (istemci "adını yaz" der). */
    private static function myName(Ctx $c): string
    {
        $ad = SohbetService::cut(trim($c->name()), 80);
        if ($ad === '') {
            throw new ApiException(400, 'name_required', 'Önce profilinize adınızı yazın.');
        }
        return $ad;
    }

    public function deleteCode(Ctx $c): void
    {
        $this->db()->exec('DELETE FROM arkadas_kodlari WHERE uid = ?', [$c->uid]);
    }

    public function lookup(Ctx $c, string $kod): array
    {
        self::requireUser($c);
        // Kod tarama denemesine karşı.
        $this->s->throttle('arkadas_kod_ara:' . $c->uid, 60, 600);
        $r = self::validCode($kod) ? $this->db()->one('SELECT kod, uid, ad FROM arkadas_kodlari WHERE kod = ?', [$kod]) : null;
        if ($r === null) {
            throw new ApiException(404, 'not_found', 'Bu kodla bir kişi bulunamadı.');
        }
        return ['kod' => (string)$r['kod'], 'uid' => (string)$r['uid'], 'ad' => (string)$r['ad']];
    }

    // ------------------------------------------------------------------ arkadaşlık

    public static function dto(array $f): array
    {
        return [
            'id' => (string)$f['id'],
            'a' => (string)$f['uye_a'],
            'b' => (string)$f['uye_b'],
            'adlar' => [(string)$f['uye_a'] => (string)$f['ad_a'], (string)$f['uye_b'] => (string)$f['ad_b']],
            'isteyen' => (string)$f['isteyen'],
            'durum' => (string)$f['durum'],
            'olusturuldu' => Db::iso($f['olusturuldu']),
            'guncellendi' => Db::iso($f['guncellendi']),
        ];
    }

    /** @return list<array<string,mixed>> */
    public function list(Ctx $c): array
    {
        $rows = $this->db()->all('SELECT * FROM arkadasliklar WHERE uye_a = ? OR uye_b = ? ORDER BY guncellendi DESC, id', [$c->uid, $c->uid]);
        return array_map(static fn(array $f): array => self::dto($f), $rows);
    }

    /**
     * Kodla istek. Sonuç: gonderildi | kabul_edildi (o da bana istek atmıştı) | zaten_arkadas | zaten_gonderildi.
     * @return array{sonuc:string,arkadaslik:array<string,mixed>}
     */
    public function request(Ctx $c, string $kod): array
    {
        self::requireUser($c);
        if (!self::validCode($kod)) {
            throw new ApiException(404, 'not_found', 'Bu kodla bir kişi bulunamadı.');
        }
        $this->s->throttle('arkadas_istek:' . $c->uid, 30, 3600);
        return $this->db()->tx(function (Db $d) use ($c, $kod) {
            $k = $d->one('SELECT kod, uid, ad FROM arkadas_kodlari WHERE kod = ?', [$kod]);
            if ($k === null) {
                throw new ApiException(404, 'not_found', 'Bu kodla bir kişi bulunamadı.');
            }
            $karsi = (string)$k['uid'];
            if ($karsi === $c->uid) {
                throw new ApiException(400, 'self_request', 'Kendinizi arkadaş olarak ekleyemezsiniz.');
            }
            [$a, $b] = SohbetService::pair($c->uid, $karsi);
            $id = "fr_{$a}_{$b}";
            $now = Db::ts($this->s->clock->now());
            $ad = self::myName($c);
            $ins = $d->exec(
                "INSERT INTO arkadasliklar (id, uye_a, uye_b, ad_a, ad_b, isteyen, kod, durum, olusturuldu, guncellendi)
                 VALUES (?, ?, ?, ?, ?, ?, ?, 'bekliyor', ?, ?) ON CONFLICT DO NOTHING",
                [$id, $a, $b, $a === $c->uid ? $ad : (string)$k['ad'], $b === $c->uid ? $ad : (string)$k['ad'], $c->uid, $kod, $now, $now]
            );
            $f = $d->one('SELECT * FROM arkadasliklar WHERE id = ? FOR UPDATE', [$id]);
            if ($ins === 1) {
                $sonuc = 'gonderildi';
            } elseif ($f['durum'] === 'kabul') {
                $sonuc = 'zaten_arkadas';
            } elseif ($f['isteyen'] === $c->uid) {
                $sonuc = 'zaten_gonderildi';
            } else {
                // O da bana istek göndermiş: doğrudan kabul.
                $d->exec("UPDATE arkadasliklar SET durum = 'kabul', guncellendi = ? WHERE id = ?", [$now, $id]);
                $f = $d->one('SELECT * FROM arkadasliklar WHERE id = ?', [$id]);
                $sonuc = 'kabul_edildi';
            }
            if ($sonuc === 'gonderildi' || $sonuc === 'kabul_edildi') {
                $this->publish($d, $f);
            }
            return ['sonuc' => $sonuc, 'arkadaslik' => self::dto($f)];
        });
    }

    public function accept(Ctx $c, string $id): array
    {
        self::requireUser($c);
        return $this->db()->tx(function (Db $d) use ($c, $id) {
            $f = $this->mine($d, $c, $id, true);
            if ($f['isteyen'] === $c->uid) {
                throw Policy::forbidden('Kendi isteğinizi kabul edemezsiniz.');
            }
            if ($f['durum'] !== 'kabul') {
                $d->exec("UPDATE arkadasliklar SET durum = 'kabul', guncellendi = ? WHERE id = ?", [Db::ts($this->s->clock->now()), $id]);
                $f = $d->one('SELECT * FROM arkadasliklar WHERE id = ?', [$id]);
                $this->publish($d, $f);
            }
            return self::dto($f);
        });
    }

    public function delete(Ctx $c, string $id): void
    {
        $this->db()->tx(function (Db $d) use ($c, $id) {
            $f = $this->mine($d, $c, $id, true);
            $d->exec('DELETE FROM arkadasliklar WHERE id = ?', [$id]);
            $this->publish($d, $f);
        });
    }

    /** Hesap silinirken: kod ve bütün arkadaşlıklar. */
    public function deleteAll(Ctx $c): int
    {
        return $this->db()->tx(function (Db $d) use ($c) {
            $d->exec('DELETE FROM arkadas_kodlari WHERE uid = ?', [$c->uid]);
            $rows = $d->all('SELECT * FROM arkadasliklar WHERE uye_a = ? OR uye_b = ? FOR UPDATE', [$c->uid, $c->uid]);
            foreach ($rows as $f) {
                $d->exec('DELETE FROM arkadasliklar WHERE id = ?', [$f['id']]);
                $this->publish($d, $f);
            }
            return count($rows);
        });
    }

    private function mine(Db $d, Ctx $c, string $id, bool $lock): array
    {
        $f = preg_match('/^fr_[A-Za-z0-9_.-]{1,125}$/D', $id) === 1
            ? $d->one('SELECT * FROM arkadasliklar WHERE id = ?' . ($lock ? ' FOR UPDATE' : ''), [$id])
            : null;
        if ($f === null || ($f['uye_a'] !== $c->uid && $f['uye_b'] !== $c->uid)) {
            throw new ApiException(404, 'not_found', 'Arkadaşlık bulunamadı.');
        }
        return $f;
    }

    private function publish(Db $d, array $f): void
    {
        RtEvents::publish($d, 'user:' . $f['uye_a'], 'arkadaslik', (string)$f['id']);
        RtEvents::publish($d, 'user:' . $f['uye_b'], 'arkadaslik', (string)$f['id']);
        RtEvents::publish($d, 'sohbet:ar_' . substr((string)$f['id'], 3), 'arkadaslik', (string)$f['id']);
    }
}
