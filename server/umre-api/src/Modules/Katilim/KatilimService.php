<?php
declare(strict_types=1);

namespace UmreApi\Modules\Katilim;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Users\In;
use UmreApi\Modules\Users\UserFields;
use UmreApi\Secrets;
use UmreApi\Services;

/**
 * Bireysel kullanıcının acenteye katılımı (firestore.rules agency_codes, agency_link_requests, linkApproveOk).
 * Kod tek kullanımlık ve süreli (en çok 7 gün); talep açılırken AYNI işlemde silinir.
 */
final class KatilimService
{
    public const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    public const MAX_TTL = 7 * 86400;
    public const REQ_FIELDS = ['user_id', 'agency_id', 'agency_name', 'code', 'code_note', 'user_name', 'email', 'phone',
        'provider', 'gender', 'birth_date', 'lang', 'account_created', 'created_at'];

    public function __construct(private Services $s)
    {
    }

    private function now(): int
    {
        return $this->s->clock->now();
    }

    /** @param array<string,mixed> $k @return array<string,mixed> */
    private static function codeDto(array $k): array
    {
        return ['code' => $k['code'], 'agency_id' => $k['agency_id'], 'agency_name' => $k['agency_name'], 'note' => $k['note'],
            'created_at' => Db::iso($k['created_at']), 'expires_at' => Db::iso($k['expires_at'])];
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    private static function reqDto(array $r): array
    {
        $o = In::dto($r, self::REQ_FIELDS, ['account_created', 'created_at']);
        $o['uid'] = $r['user_id'];
        return $o;
    }

    private function agencyName(Db $d, string $id): string
    {
        $n = $d->value('SELECT name FROM agencies WHERE id = ?', [$id]);
        if ($n === null) {
            throw In::notFound('Acente');
        }
        return mb_substr((string)$n, 0, 80);
    }

    // ------------------------------------------------------------------ kodlar (acente admini / genel)

    /** POST /v1/agencies/{id}/codes {note?, ttl_seconds?} @param array<string,mixed> $b @return array<string,mixed> */
    public function createCode(Ctx $c, string $agency, array $b): array
    {
        Policy::require(Policy::sameAgency($c, $agency));
        Json::only($b, ['note', 'ttl_seconds']);
        $note = In::optStr($b, 'note', 60) ?? '';
        $ttl = In::optInt($b, 'ttl_seconds', 300, self::MAX_TTL) ?? 86400;
        $this->s->throttle('kod:olustur:' . $c->uid, 60, 3600);
        return $this->s->db()->tx(function (Db $d) use ($c, $agency, $note, $ttl) {
            $name = $this->agencyName($d, $agency);
            $now = $this->now();
            $d->exec('DELETE FROM agency_codes WHERE agency_id = ? AND expires_at <= ?', [$agency, Db::ts($now)]);
            for ($i = 0; $i < 10; $i++) {
                $code = Secrets::pick(self::ALPHABET, 6);
                $k = $d->one(
                    'INSERT INTO agency_codes (code, agency_id, agency_name, note, created_by, created_at, expires_at)
                     VALUES (?, ?, ?, ?, ?, ?, ?) ON CONFLICT (code) DO NOTHING RETURNING *',
                    [$code, $agency, $name, $note, $c->uid, Db::ts($now), Db::ts($now + $ttl)]
                );
                if ($k !== null) {
                    RtEvents::publish($d, 'agency:' . $agency, 'agency_codes_changed', $code);
                    return self::codeDto($k);
                }
            }
            throw new ApiException(503, 'upstream_error', 'Kod üretilemedi, tekrar deneyin.');
        });
    }

    /** @return list<array<string,mixed>> */
    public function listCodes(Ctx $c, string $agency): array
    {
        Policy::require(Policy::sameAgency($c, $agency));
        return array_map([self::class, 'codeDto'], $this->s->db()->all(
            'SELECT * FROM agency_codes WHERE agency_id = ? AND expires_at > ? ORDER BY created_at DESC, code',
            [$agency, Db::ts($this->now())]
        ));
    }

    public function deleteCode(Ctx $c, string $agency, string $code): void
    {
        Policy::require(Policy::sameAgency($c, $agency));
        $this->s->db()->tx(function (Db $d) use ($agency, $code) {
            if ($d->exec('DELETE FROM agency_codes WHERE code = ? AND agency_id = ?', [$code, $agency]) === 0) {
                throw In::notFound('Kod');
            }
            RtEvents::publish($d, 'agency:' . $agency, 'agency_codes_changed', $code);
        });
    }

    /** GET /v1/agency-codes/{code}: kodu bilen oturumlu kullanıcı acente adını görür. @return array<string,mixed> */
    public function previewCode(Ctx $c, string $code): array
    {
        $this->s->throttle('kod:bak:' . $c->uid, 30, 600);
        $k = preg_match('/^[A-HJ-NP-Z2-9]{6}$/D', $code) === 1
            ? $this->s->db()->one('SELECT * FROM agency_codes WHERE code = ? AND expires_at > ?', [$code, Db::ts($this->now())])
            : null;
        if ($k === null) {
            throw new ApiException(404, 'code_invalid', 'Kod geçersiz, kullanılmış ya da süresi dolmuş.');
        }
        return ['code' => $k['code'], 'agency_id' => $k['agency_id'], 'agency_name' => $k['agency_name'], 'note' => $k['note'],
            'expires_at' => Db::iso($k['expires_at'])];
    }

    // ------------------------------------------------------------------ talepler

    /** POST /v1/link-requests {code, lang?} (bireysel, acentesiz) @param array<string,mixed> $b @return array<string,mixed> */
    public function request(Ctx $c, array $b): array
    {
        Json::only($b, ['code', 'lang']);
        if ($c->kind !== 'bireysel' || $c->agency !== null || $c->role !== 'misafir') {
            throw new ApiException(403, 'forbidden', 'Acenteye katılım yalnız acentesiz bireysel hesaplar içindir.');
        }
        $code = $b['code'] ?? null;
        if (!is_string($code) || preg_match('/^[A-HJ-NP-Z2-9]{6}$/D', strtoupper(trim($code))) !== 1) {
            throw In::bad('Kod 6 karakter olmalı.');
        }
        $code = strtoupper(trim($code));
        $lang = In::optStr($b, 'lang', 5);
        $this->s->throttle('kod:talep:' . $c->uid, 20, 3600);
        $u = $c->user;
        return $this->s->db()->tx(function (Db $d) use ($c, $code, $lang, $u) {
            $k = $d->one('SELECT * FROM agency_codes WHERE code = ? FOR UPDATE', [$code]);
            if ($k === null || (Db::epoch($k['expires_at']) ?? 0) <= $this->now()) {
                throw new ApiException(404, 'code_invalid', 'Kod geçersiz, kullanılmış ya da süresi dolmuş.');
            }
            if ($d->value('SELECT 1 FROM agency_link_requests WHERE user_id = ?', [$c->uid]) !== null) {
                throw new ApiException(409, 'request_exists', 'Bekleyen bir katılım talebiniz var.');
            }
            $d->exec('DELETE FROM agency_codes WHERE code = ?', [$code]);
            $cut = static fn($v, int $n): ?string => is_string($v) && trim($v) !== '' ? mb_substr(trim($v), 0, $n) : null;
            $r = $d->one(
                'INSERT INTO agency_link_requests (user_id, agency_id, agency_name, code, code_note, user_name, email, phone, provider, gender, birth_date, lang, account_created, created_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) RETURNING *',
                [$c->uid, $k['agency_id'], $k['agency_name'], $code, $k['note'], mb_substr((string)$u['user_name'], 0, 60),
                 $cut($u['email'] ?? null, 120), $cut($u['user_tel'] ?? null, 30), $cut($u['auth_provider'] ?? null, 20),
                 $cut($u['cinsiyet'] ?? null, 20), UserFields::formatBirth($u['dogum_tarihi'] ?? null), $lang,
                 $u['created_at'] ?? null, Db::ts($this->now())]
            );
            RtEvents::publish($d, 'agency:' . $k['agency_id'], 'link_requests_changed', $c->uid);
            RtEvents::publish($d, 'agency:' . $k['agency_id'], 'agency_codes_changed', $code);
            RtEvents::publish($d, 'user:' . $c->uid, 'link_request_changed', $c->uid);
            return self::reqDto($r);
        });
    }

    /** GET /v1/link-requests/{uid}: kendisi ya da talebin acentesi. @return array<string,mixed> */
    public function getRequest(Ctx $c, string $uid): array
    {
        $r = $this->s->db()->one('SELECT * FROM agency_link_requests WHERE user_id = ?', [$uid]);
        if ($r === null || !($c->uid === $uid || Policy::sameAgency($c, $r['agency_id']))) {
            throw In::notFound('Talep');
        }
        return self::reqDto($r);
    }

    /** @return list<array<string,mixed>> */
    public function listRequests(Ctx $c, string $agency): array
    {
        Policy::require(Policy::sameAgency($c, $agency));
        return array_map([self::class, 'reqDto'], $this->s->db()->all(
            'SELECT * FROM agency_link_requests WHERE agency_id = ? ORDER BY created_at, user_id',
            [$agency]
        ));
    }

    /** POST /v1/link-requests/{uid}/approve: users.agency_id yazılır ve talep silinir (tek işlem). */
    public function approve(Ctx $c, string $uid): void
    {
        $ag = $this->s->db()->tx(function (Db $d) use ($c, $uid) {
            $r = $d->one('SELECT * FROM agency_link_requests WHERE user_id = ? FOR UPDATE', [$uid]);
            if ($r === null || !Policy::sameAgency($c, $r['agency_id'])) {
                throw In::notFound('Talep');
            }
            $u = $d->one('SELECT * FROM users WHERE id = ? FOR UPDATE', [$uid]);
            $d->exec('DELETE FROM agency_link_requests WHERE user_id = ?', [$uid]);
            RtEvents::publish($d, 'agency:' . $r['agency_id'], 'link_requests_changed', $uid);
            RtEvents::publish($d, 'user:' . $uid, 'link_request_changed', $uid);
            if ($u === null || $u['deleted_at'] !== null || $u['account_kind'] !== 'bireysel' || $u['agency_id'] !== null) {
                // Talep geçersizleşti (kullanıcı silindi ya da başka acenteye bağlandı): talep kalkar, bağ kurulmaz.
                return null;
            }
            $d->exec('UPDATE users SET agency_id = ?, updated_at = ? WHERE id = ?', [$r['agency_id'], Db::ts($this->now()), $uid]);
            $this->s->authState()->bump($uid);
            RtEvents::publish($d, 'user:' . $uid, 'agency_linked', $uid);
            RtEvents::publish($d, 'agency:' . $r['agency_id'], 'user_created', $uid);
            return $r['agency_id'];
        });
        if ($ag === null) {
            throw new ApiException(409, 'request_stale', 'Kullanıcı artık bu acenteye bağlanamaz; talep kapatıldı.');
        }
        $this->s->audit()->record($c->actor(), 'agency_link_approve', 'user', $uid, ['agency_id' => $ag]);
    }

    /** DELETE /v1/link-requests/{uid}: kendisi geri çeker ya da acente reddeder. */
    public function deleteRequest(Ctx $c, string $uid): void
    {
        $this->s->db()->tx(function (Db $d) use ($c, $uid) {
            $r = $d->one('SELECT * FROM agency_link_requests WHERE user_id = ? FOR UPDATE', [$uid]);
            if ($r === null || !($c->uid === $uid || Policy::sameAgency($c, $r['agency_id']))) {
                throw In::notFound('Talep');
            }
            $d->exec('DELETE FROM agency_link_requests WHERE user_id = ?', [$uid]);
            RtEvents::publish($d, 'agency:' . $r['agency_id'], 'link_requests_changed', $uid);
            RtEvents::publish($d, 'user:' . $uid, 'link_request_changed', $uid);
        });
    }
}
