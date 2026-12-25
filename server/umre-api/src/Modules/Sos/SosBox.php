<?php
declare(strict_types=1);

namespace UmreApi\Modules\Sos;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Users\In;
use UmreApi\Services;

/**
 * Çevrimdışı SOS yardımcıları. Sunucu yalnız opak (istemcide şifrelenmiş) paket saklar.
 *  - agency_secrets (firestore.rules): kendi acentesi ve süper okur; acentedeki ilk açan yazar, değişmez.
 *  - sos_relay (database.rules.json): oturumu olan herkes okur/yazar; yalnız oluşturma (üzerine yazma yok);
 *    silme yazan kişi ya da 24 saatten eski paket. 24 saatten eskiler bakımda silinir.
 *  - sos_pubs: herkes okur, yalnız kendisi yazar (43 karakter base64url).
 */
final class SosBox
{
    private const RELAY_TTL = 86400;

    public function __construct(private Services $s)
    {
    }

    private function now(): int
    {
        return $this->s->clock->now();
    }

    // ---------------------------------------------------------------- agency_secrets

    private static function secretDto(array $r): array
    {
        return ['agency_id' => $r['agency_id'], 'sos_key' => $r['sos_key'], 'created_by' => $r['created_by'], 'created_at' => Db::iso($r['created_at'])];
    }

    /** GET /v1/agency-secrets/{agencyId} @return array<string,mixed> */
    public function getSecret(Ctx $c, string $agency): array
    {
        Policy::require($c->agency === $agency || $c->isSuper());
        $r = $this->s->db()->one('SELECT * FROM agency_secrets WHERE agency_id = ?', [$agency]);
        if ($r === null) {
            throw In::notFound('Anahtar');
        }
        return self::secretDto($r);
    }

    /**
     * POST /v1/agency-secrets/{agencyId} {sos_key}: ilk açan kazanır (INSERT … ON CONFLICT DO NOTHING); her
     * durumda saklı anahtar döner, created yalnız bu istek yazdıysa true.
     * @param array<string,mixed> $b
     * @return array<string,mixed>
     */
    public function putSecret(Ctx $c, string $agency, array $b): array
    {
        Policy::require($c->agency === $agency);
        $k = $b['sos_key'] ?? null;
        if (!is_string($k) || strlen($k) !== 44 || preg_match('#^[A-Za-z0-9+/]{43}=$#D', $k) !== 1 || strlen((string)base64_decode($k, true)) !== 32) {
            throw In::bad('sos_key base64 kodlu 32 bayt (44 karakter) olmalı.');
        }
        $now = $this->now();
        return $this->s->db()->tx(function (Db $d) use ($c, $agency, $k, $now): array {
            $ins = $d->one('INSERT INTO agency_secrets (agency_id, sos_key, created_by, created_at) VALUES (?, ?, ?, ?)
                            ON CONFLICT (agency_id) DO NOTHING RETURNING *', [$agency, $k, $c->uid, Db::ts($now)]);
            $r = $ins ?? $d->one('SELECT * FROM agency_secrets WHERE agency_id = ?', [$agency]);
            return self::secretDto((array)$r) + ['created' => $ins !== null];
        });
    }

    // ---------------------------------------------------------------- sos_relay

    public static function validTag(string $t): bool
    {
        return preg_match('/^[0-9a-f]{16}$/D', $t) === 1;
    }

    public static function validPid(string $p): bool
    {
        return preg_match('/^[0-9a-f]{24}$/D', $p) === 1;
    }

    /**
     * GET /v1/sos-relay/{tag}?since=<ms>: kutudaki paketler (eskiden yeniye, en çok 200).
     * @param array<string,mixed> $q
     * @return array<string,mixed>
     */
    public function relayList(string $tag, array $q): array
    {
        $since = $q['since'] ?? null;
        $p = [$tag, Db::ts($this->now() - self::RELAY_TTL)];
        $w = '';
        if ($since !== null && $since !== '') {
            if (!is_string($since) || preg_match('/^\d{1,15}$/D', $since) !== 1) {
                throw In::bad('since ms cinsinden tamsayı olmalı.');
            }
            $w = ' AND at > ?';
            $p[] = gmdate('Y-m-d H:i:s', intdiv((int)$since, 1000)) . sprintf('.%03d', (int)$since % 1000) . '+00';
        }
        $rows = $this->s->db()->all("SELECT pid, p, at, by_uid FROM sos_relay WHERE tag = ? AND at >= ?$w ORDER BY at, pid LIMIT 200", $p);
        return ['items' => array_map(static fn(array $r): array => [
            'pid' => $r['pid'], 'p' => $r['p'], 'at' => (int)Db::epoch($r['at']) * 1000, 'by' => $r['by_uid'],
        ], $rows), 'server_time' => $this->now() * 1000];
    }

    /**
     * PUT /v1/sos-relay/{tag}/{pid} {p}: yalnız oluşturma. Aynı kişi aynı paketi yinelerse 200 (yineleme güvenli),
     * farklı içerikle ya da başka kişi yazarsa 409.
     * @param array<string,mixed> $b
     * @return array<string,mixed>
     */
    public function relayPut(Ctx $c, string $tag, string $pid, array $b): array
    {
        $pk = $b['p'] ?? null;
        if (!is_string($pk) || strlen($pk) < 60 || strlen($pk) > 400) {
            throw In::bad('p 60-400 karakter olmalı.');
        }
        $this->s->throttle('sosrelay:' . $c->uid, 120, 600);
        $now = $this->now();
        return $this->s->db()->tx(function (Db $d) use ($c, $tag, $pid, $pk, $now): array {
            $ins = $d->one('INSERT INTO sos_relay (tag, pid, p, at, by_uid) VALUES (?, ?, ?, ?, ?) ON CONFLICT DO NOTHING RETURNING at',
                [$tag, $pid, $pk, Db::ts($now), $c->uid]);
            if ($ins === null) {
                $ex = $d->one('SELECT p, by_uid, at FROM sos_relay WHERE tag = ? AND pid = ?', [$tag, $pid]);
                if ($ex === null || $ex['by_uid'] !== $c->uid || $ex['p'] !== $pk) {
                    throw new ApiException(409, 'exists', 'Bu paket zaten var.');
                }
                return ['ok' => true, 'created' => false, 'at' => (int)Db::epoch($ex['at']) * 1000];
            }
            RtEvents::publish($d, 'sos_relay:' . $tag, 'sos_relay.put', $pid);
            return ['ok' => true, 'created' => true, 'at' => $now * 1000];
        });
    }

    /** DELETE /v1/sos-relay/{tag}/{pid}: yazan kişi ya da 24 saatten eski. */
    public function relayDelete(Ctx $c, string $tag, string $pid): void
    {
        $now = $this->now();
        $this->s->db()->tx(function (Db $d) use ($c, $tag, $pid, $now): void {
            $ex = $d->one('SELECT by_uid, at FROM sos_relay WHERE tag = ? AND pid = ? FOR UPDATE', [$tag, $pid]);
            if ($ex === null) {
                throw In::notFound('Paket');
            }
            Policy::require($ex['by_uid'] === $c->uid || (int)Db::epoch($ex['at']) < $now - self::RELAY_TTL);
            $d->exec('DELETE FROM sos_relay WHERE tag = ? AND pid = ?', [$tag, $pid]);
        });
    }

    // ---------------------------------------------------------------- sos_pubs

    /** PUT /v1/me/sos-pub {pub} @param array<string,mixed> $b @return array<string,mixed> */
    public function putPub(Ctx $c, array $b): array
    {
        $pub = $b['pub'] ?? null;
        if (!is_string($pub) || preg_match('/^[A-Za-z0-9_-]{43}$/D', $pub) !== 1) {
            throw In::bad('pub 43 karakter base64url olmalı.');
        }
        $now = Db::ts($this->now());
        $this->s->db()->exec('INSERT INTO sos_pubs (user_id, pub, updated_at) VALUES (?, ?, ?)
                              ON CONFLICT (user_id) DO UPDATE SET pub = EXCLUDED.pub, updated_at = EXCLUDED.updated_at', [$c->uid, $pub, $now]);
        return ['uid' => $c->uid, 'pub' => $pub, 'updated_at' => Db::iso($now)];
    }

    public function deletePub(Ctx $c): void
    {
        $this->s->db()->exec('DELETE FROM sos_pubs WHERE user_id = ?', [$c->uid]);
    }

    /** GET /v1/sos-pubs/{uid} @return array<string,mixed> */
    public function getPub(string $uid): array
    {
        $r = $this->s->db()->one('SELECT user_id, pub, updated_at FROM sos_pubs WHERE user_id = ?', [$uid]);
        if ($r === null) {
            throw In::notFound('Açık anahtar');
        }
        return ['uid' => $r['user_id'], 'pub' => $r['pub'], 'updated_at' => Db::iso($r['updated_at'])];
    }
}
