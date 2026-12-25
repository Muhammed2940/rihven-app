<?php
declare(strict_types=1);

namespace UmreApi\Modules\FriendE2E;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Secrets;
use UmreApi\Services;

/**
 * Arkadaş Takibi uçtan uca şifreli posta kutusu (database.rules.json friend_* kurallarının
 * birebir karşılığı). Sunucu içerik görmez; paketler (p) opaktır. Görevi yetki, tek kullanımlık
 * davet ve kuyruktur.
 *
 *   friend_invites/{owner}/{invite}  sahibi yazar/siler; used_by yalnız isteği yapan, bir kez
 *   friend_codes/{code}              oturumlu herkes okur (kodu bilen); sahibi yazar/siler
 *   friend_requests/{owner}/{req}    isteyen yazar (geçerli, süresi dolmamış, kullanılmamış davet +
 *                                    sır eşleşmesi, aynı işlemde used_by); sahibi/isteyen siler
 *   friend_links/{owner}/{friend}    owner yazar; friend yalnız siler
 *   friend_keys/{recipient}/{sender} sender yazar (bağı varsa; ilk yazım ya da karşılıklılık kanıtı)
 *   friend_fixes/{uid}               kendisi yazar; bağlı arkadaşı (uid -> ben) okur
 *   friend_msgs/{recipient}/{id}     sender yazar (bağ ve karşılıklılık ya da istek ya da 'u');
 *                                    alıcı ya da gönderen siler
 * Gerçek zaman: friend:<uid> (gelen kutusu: istek/anahtar/mesaj), friend_fix:<uid> (konum paketi).
 */
final class FriendService
{
    public function __construct(private Services $s)
    {
    }

    private function db(): Db
    {
        return $this->s->db();
    }

    private function now(): int
    {
        return $this->s->clock->now();
    }

    // ------------------------------------------------------------------ doğrulama

    public static function uid(mixed $v, string $f = 'uid'): string
    {
        if (!is_string($v) || preg_match('/^[A-Za-z0-9_.-]{1,128}$/D', $v) !== 1) {
            throw new ApiException(400, 'invalid_request', "$f geçersiz.");
        }
        return $v;
    }

    private static function str(mixed $v, int $min, int $max, string $f): string
    {
        if (!is_string($v) || mb_strlen($v) < $min || mb_strlen($v) > $max) {
            throw new ApiException(400, 'invalid_request', "$f $min-$max karakter olmalı.");
        }
        return $v;
    }

    private static function inviteId(mixed $v): string
    {
        if (!is_string($v) || preg_match('/^[A-Za-z0-9_-]{8,32}$/D', $v) !== 1) {
            throw new ApiException(400, 'invalid_request', 'invite_id geçersiz.');
        }
        return $v;
    }

    public static function validCode(string $c): bool
    {
        return preg_match('/^[A-HJ-NP-Z2-9]{8}$/D', $c) === 1;
    }

    // ------------------------------------------------------------------ yardımcı sorgular

    private function link(Db $d, string $owner, string $friend): bool
    {
        return $d->value('SELECT 1 FROM friend_links WHERE owner_uid = ? AND friend_uid = ?', [$owner, $friend]) !== null;
    }

    private function request(Db $d, string $owner, string $requester): bool
    {
        return $d->value('SELECT 1 FROM friend_requests WHERE owner_uid = ? AND requester_uid = ?', [$owner, $requester]) !== null;
    }

    private function upsertLink(Db $d, string $owner, string $friend): void
    {
        $d->exec('INSERT INTO friend_links (owner_uid, friend_uid, created_at) VALUES (?, ?, ?) ON CONFLICT DO NOTHING', [$owner, $friend, Db::ts($this->now())]);
    }

    /**
     * friend_keys/{to}/{me} yazımı. Kural: bağ me -> to (çağıran yazar) VE (ilk yazım ya da to -> me bağı
     * ya da friend_requests/{me}/{to} ya da aynı işlemde yazılan friend_requests/{to}/{me} ya da
     * friend_keys/{me}/{to}).
     */
    private function putKeyTx(Db $d, string $me, string $to, string $p, bool $requestInSameTx = false): void
    {
        $exists = $d->value('SELECT 1 FROM friend_keys WHERE recipient_uid = ? AND sender_uid = ? FOR UPDATE', [$to, $me]) !== null;
        if ($exists && !$requestInSameTx && !$this->link($d, $to, $me) && !$this->request($d, $me, $to)
            && $d->value('SELECT 1 FROM friend_keys WHERE recipient_uid = ? AND sender_uid = ?', [$me, $to]) === null) {
            throw Policy::forbidden();
        }
        $d->exec(
            'INSERT INTO friend_keys (recipient_uid, sender_uid, p, updated_at) VALUES (?, ?, ?, ?)
             ON CONFLICT (recipient_uid, sender_uid) DO UPDATE SET p = EXCLUDED.p, updated_at = EXCLUDED.updated_at',
            [$to, $me, $p, Db::ts($this->now())]
        );
        RtEvents::publish($d, 'friend:' . $to, 'friend_key', null);
    }

    private function userExists(Db $d, string $uid): void
    {
        if ($d->value('SELECT 1 FROM users WHERE id = ? AND deleted_at IS NULL', [$uid]) === null) {
            throw new ApiException(404, 'not_found', 'Kişi bulunamadı.');
        }
    }

    // ------------------------------------------------------------------ davet ve kod

    /** @param array<string,mixed> $b {invite_id, secret, expires_at (ms), code?, name?, pub?} */
    public function publishInvite(Ctx $c, array $b): void
    {
        $inv = self::inviteId($b['invite_id'] ?? null);
        $secret = self::str($b['secret'] ?? null, 16, 64, 'secret');
        $exp = $b['expires_at'] ?? null;
        $now = $this->now();
        if (!is_int($exp) || $exp <= $now * 1000 || $exp > ($now + 86400) * 1000) {
            throw new ApiException(400, 'invalid_request', 'expires_at (ms) şimdiden sonra ve en çok 24 saat sonra olmalı.');
        }
        $code = $b['code'] ?? null;
        $name = $pub = null;
        if ($code !== null) {
            if (!is_string($code) || !self::validCode($code)) {
                throw new ApiException(400, 'invalid_request', 'code geçersiz.');
            }
            $name = self::str($b['name'] ?? '-', 0, 60, 'name');
            $pub = self::str($b['pub'] ?? null, 1, 64, 'pub');
        }
        $this->s->throttle('friend_invite:' . $c->uid, 30, 3600);
        $expTs = gmdate('Y-m-d\TH:i:s', intdiv($exp, 1000)) . sprintf('.%03dZ', $exp % 1000);
        $this->db()->tx(function (Db $d) use ($c, $inv, $secret, $expTs, $now, $code, $name, $pub) {
            // Yalnız oluşturma ve silme (RTDB: !data.exists() || !newData.exists()).
            if ($d->exec(
                'INSERT INTO friend_invites (owner_uid, invite_id, secret, created_at, expires_at) VALUES (?, ?, ?, ?, ?) ON CONFLICT DO NOTHING',
                [$c->uid, $inv, $secret, Db::ts($now), $expTs]
            ) !== 1) {
                throw new ApiException(409, 'conflict', 'Bu davet zaten var.');
            }
            if ($code !== null) {
                if ($d->exec(
                    'INSERT INTO friend_codes (code, owner_uid, invite_id, name, pub, secret, expires_at) VALUES (?, ?, ?, ?, ?, ?, ?) ON CONFLICT DO NOTHING',
                    [$code, $c->uid, $inv, $name === '' ? '-' : $name, $pub, $secret, $expTs]
                ) !== 1) {
                    throw new ApiException(409, 'code_taken', 'Bu kod kullanımda; başka kod deneyin.');
                }
            }
        });
    }

    public function deleteInvite(Ctx $c, string $inv): void
    {
        // friend_codes satırları FK ON DELETE CASCADE ile gider.
        $this->db()->exec('DELETE FROM friend_invites WHERE owner_uid = ? AND invite_id = ?', [$c->uid, self::inviteId($inv)]);
    }

    public function lookupCode(Ctx $c, string $code): array
    {
        $this->s->throttle('friend_code:' . $c->uid, 60, 600);
        $r = self::validCode($code)
            ? $this->db()->one('SELECT * FROM friend_codes WHERE code = ? AND expires_at > ?', [$code, Db::ts($this->now())])
            : null;
        if ($r === null) {
            throw new ApiException(404, 'not_found', 'Kod bulunamadı ya da süresi doldu.');
        }
        return [
            'code' => (string)$r['code'],
            'owner' => (string)$r['owner_uid'],
            'invite' => (string)$r['invite_id'],
            'name' => (string)$r['name'],
            'pub' => (string)$r['pub'],
            'secret' => (string)$r['secret'],
            'expires_at' => (int)round(((float)(new \DateTimeImmutable((string)$r['expires_at']))->format('U.u')) * 1000),
        ];
    }

    // ------------------------------------------------------------------ istekler

    /** @param array<string,mixed> $b {owner_uid, invite_id, secret, name, pub, key_packet} */
    public function sendRequest(Ctx $c, array $b): void
    {
        $owner = self::uid($b['owner_uid'] ?? null, 'owner_uid');
        if ($owner === $c->uid) {
            throw new ApiException(400, 'invalid_request', 'Kendinize istek gönderemezsiniz.');
        }
        $inv = self::inviteId($b['invite_id'] ?? null);
        $secret = self::str($b['secret'] ?? null, 16, 64, 'secret');
        $name = self::str($b['name'] ?? null, 1, 60, 'name');
        $pub = self::str($b['pub'] ?? null, 40, 64, 'pub');
        $key = self::str($b['key_packet'] ?? null, 1, 700, 'key_packet');
        $this->s->throttle('friend_request:' . $c->uid, 30, 3600);
        $this->db()->tx(function (Db $d) use ($c, $owner, $inv, $secret, $name, $pub, $key) {
            $i = $d->one('SELECT * FROM friend_invites WHERE owner_uid = ? AND invite_id = ? FOR UPDATE', [$owner, $inv]);
            // Davet yok / sır yanlış / süresi dolmuş / kullanılmış: aynı yanıt (davet varlığı sızmasın).
            if ($i === null || !Secrets::equals((string)$i['secret'], $secret)
                || (Db::epoch($i['expires_at']) ?? 0) <= $this->now() || $i['used_by'] !== null) {
                throw Policy::forbidden('Davet geçersiz ya da süresi dolmuş.');
            }
            $now = Db::ts($this->now());
            if ($d->exec(
                'INSERT INTO friend_requests (owner_uid, requester_uid, invite_id, name, pub, secret, created_at) VALUES (?, ?, ?, ?, ?, ?, ?) ON CONFLICT DO NOTHING',
                [$owner, $c->uid, $inv, $name, $pub, $secret, $now]
            ) !== 1) {
                throw new ApiException(409, 'conflict', 'Bu kişiye zaten istek gönderdiniz.');
            }
            $d->exec('UPDATE friend_invites SET used_by = ? WHERE owner_uid = ? AND invite_id = ?', [$c->uid, $owner, $inv]);
            $this->upsertLink($d, $c->uid, $owner);
            $this->putKeyTx($d, $c->uid, $owner, $key, true);
            RtEvents::publish($d, 'friend:' . $owner, 'friend_request', null);
        });
    }

    /** Onay: bağım + anahtar zarfım + isteğin silinmesi (tek işlem). */
    public function acceptRequest(Ctx $c, string $requester, string $key): void
    {
        $requester = self::uid($requester);
        $key = self::str($key, 1, 700, 'key_packet');
        $this->db()->tx(function (Db $d) use ($c, $requester, $key) {
            $this->userExists($d, $requester);
            $this->upsertLink($d, $c->uid, $requester);
            // İstek hâlâ varken anahtar yazılır (karşılıklılık kanıtı), sonra istek silinir.
            $this->putKeyTx($d, $c->uid, $requester, $key);
            $d->exec('DELETE FROM friend_requests WHERE owner_uid = ? AND requester_uid = ?', [$c->uid, $requester]);
        });
    }

    /** Ret (sahibi) ya da geri çekme (isteyen: owner verilir). */
    public function deleteRequest(Ctx $c, string $other, bool $asRequester): void
    {
        $other = self::uid($other);
        $asRequester
            ? $this->db()->exec('DELETE FROM friend_requests WHERE owner_uid = ? AND requester_uid = ?', [$other, $c->uid])
            : $this->db()->exec('DELETE FROM friend_requests WHERE owner_uid = ? AND requester_uid = ?', [$c->uid, $other]);
    }

    // ------------------------------------------------------------------ anahtar, mesaj, konum, bağ

    public function putKey(Ctx $c, string $to, string $p): void
    {
        $to = self::uid($to);
        if ($to === $c->uid) {
            throw new ApiException(400, 'invalid_request', 'Kendinize anahtar yazamazsınız.');
        }
        $p = self::str($p, 1, 700, 'p');
        $this->s->throttle('friend_key:' . $c->uid, 120, 3600);
        $this->db()->tx(function (Db $d) use ($c, $to, $p) {
            $this->userExists($d, $to);
            // Bağ da yazılır (çevrimdışı kurulan arkadaşlıkta sunucuda henüz yoktur; idempotent).
            $this->upsertLink($d, $c->uid, $to);
            $this->putKeyTx($d, $c->uid, $to, $p);
        });
    }

    public function sendMessage(Ctx $c, string $to, string $p, bool $unfriend): string
    {
        $to = self::uid($to, 'to');
        $p = self::str($p, 1, 1400, 'p');
        $this->s->throttle('friend_msg:' . $c->uid, 120, 60);
        $id = rtrim(strtr(base64_encode(random_bytes(15)), '+/', '-_'), '=');
        $this->db()->tx(function (Db $d) use ($c, $to, $p, $unfriend, $id) {
            Policy::require(
                $this->link($d, $c->uid, $to)
                && ($this->link($d, $to, $c->uid) || $this->request($d, $to, $c->uid) || $unfriend)
            );
            $d->exec(
                'INSERT INTO friend_msgs (recipient_uid, msg_id, from_uid, p, u, t) VALUES (?, ?, ?, ?, ?, ?)',
                [$to, $id, $c->uid, $p, $unfriend ? true : null, Db::ts($this->now())]
            );
            RtEvents::publish($d, 'friend:' . $to, 'friend_msg', null);
        });
        return $id;
    }

    public function deleteMessage(Ctx $c, string $id): void
    {
        if (preg_match('/^[A-Za-z0-9_-]{8,40}$/D', $id) !== 1) {
            throw new ApiException(404, 'not_found', 'Mesaj bulunamadı.');
        }
        // Alıcı kendi kutusundan; gönderen kendi gönderdiğini silebilir.
        $this->db()->exec('DELETE FROM friend_msgs WHERE msg_id = ? AND (recipient_uid = ? OR from_uid = ?)', [$id, $c->uid, $c->uid]);
    }

    public function publishFix(Ctx $c, string $p): void
    {
        $p = self::str($p, 1, 400, 'p');
        $this->s->throttle('friend_fix:' . $c->uid, 60, 60);
        $this->db()->tx(function (Db $d) use ($c, $p) {
            $d->exec(
                'INSERT INTO friend_fixes (user_id, p, t) VALUES (?, ?, ?) ON CONFLICT (user_id) DO UPDATE SET p = EXCLUDED.p, t = EXCLUDED.t',
                [$c->uid, $p, Db::ts($this->now())]
            );
            RtEvents::publish($d, 'friend_fix:' . $c->uid, 'friend_fix', null);
        });
    }

    public function clearFix(Ctx $c): void
    {
        $this->db()->tx(function (Db $d) use ($c) {
            if ($d->exec('DELETE FROM friend_fixes WHERE user_id = ?', [$c->uid]) > 0) {
                RtEvents::publish($d, 'friend_fix:' . $c->uid, 'friend_fix', null);
            }
        });
    }

    public function canWatchFix(Ctx $c, string $uid): bool
    {
        return $uid === $c->uid || $this->link($this->db(), $uid, $c->uid);
    }

    public function getFix(Ctx $c, string $uid): array
    {
        $uid = self::uid($uid);
        Policy::require($this->canWatchFix($c, $uid));
        $r = $this->db()->one('SELECT p, t FROM friend_fixes WHERE user_id = ?', [$uid]);
        if ($r === null) {
            throw new ApiException(404, 'not_found', 'Konum yok.');
        }
        return ['p' => (string)$r['p'], 't' => Db::iso($r['t'])];
    }

    /** Arkadaşlıktan çıkma: iki yöndeki bağlar ve anahtarlar (her biri ayrı; yoksa sorun değil). */
    public function removeFriend(Ctx $c, string $friend): void
    {
        $friend = self::uid($friend);
        $this->db()->tx(function (Db $d) use ($c, $friend) {
            $n = $d->exec('DELETE FROM friend_links WHERE (owner_uid = ? AND friend_uid = ?) OR (owner_uid = ? AND friend_uid = ?)', [$c->uid, $friend, $friend, $c->uid]);
            $n += $d->exec('DELETE FROM friend_keys WHERE (recipient_uid = ? AND sender_uid = ?) OR (recipient_uid = ? AND sender_uid = ?)', [$friend, $c->uid, $c->uid, $friend]);
            if ($n > 0) {
                RtEvents::publish($d, 'friend:' . $friend, 'friend_link', null);
            }
        });
    }

    // ------------------------------------------------------------------ gelen kutusu

    public function inbox(Ctx $c): array
    {
        $db = $this->db();
        return [
            'requests' => array_map(static fn(array $r): array => [
                'requester_uid' => (string)$r['requester_uid'],
                'name' => (string)$r['name'],
                'pub' => (string)$r['pub'],
                'invite_id' => (string)$r['invite_id'],
                'secret' => (string)($r['secret'] ?? ''),
                'created_at' => Db::iso($r['created_at']),
            ], $db->all('SELECT * FROM friend_requests WHERE owner_uid = ? ORDER BY created_at, requester_uid LIMIT 100', [$c->uid])),
            'keys' => array_map(static fn(array $r): array => [
                'from_uid' => (string)$r['sender_uid'],
                'p' => (string)$r['p'],
                'updated_at' => Db::iso($r['updated_at']),
            ], $db->all('SELECT * FROM friend_keys WHERE recipient_uid = ? ORDER BY updated_at, sender_uid LIMIT 200', [$c->uid])),
            'msgs' => array_map(static fn(array $r): array => [
                'id' => (string)$r['msg_id'],
                'from_uid' => (string)$r['from_uid'],
                'p' => (string)$r['p'],
                'u' => $r['u'] === true,
                't' => Db::iso($r['t']),
            ], $db->all('SELECT * FROM friend_msgs WHERE recipient_uid = ? ORDER BY t, msg_id LIMIT 200', [$c->uid])),
        ];
    }
}
