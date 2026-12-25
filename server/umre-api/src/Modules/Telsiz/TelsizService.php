<?php
declare(strict_types=1);

namespace UmreApi\Modules\Telsiz;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Jwt;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Users\In;
use UmreApi\Services;

/**
 * P5 telsiz: yayın durumu (telsiz_broadcasts, eski Firestore telsiz/{agency}_{trip|all}), söz istekleri
 * (telsiz_talk_requests) ve LiveKit oda jetonu (eski server/telsiz-token-worker /token).
 * Yetki kaynağı firestore.rules `match /telsiz/{id}` ve worker src/yetki.js:
 *  - okuma: genel yönetici, kendi acentesi;
 *  - yönetme: sameAgency (acente admini / genel yönetici) ya da rehberTripDoc (rehber, atandığı sefer; 'all' değil);
 *  - söz isteği: misafir kendi adına, yayın canlıyken ve aynı acentedeyse; konuşan misafir sözünü bırakır;
 *  - jeton: genel yönetici her oda (yayıncı); acente admini kendi acentesi (yayıncı); rehber atandığı seferin
 *    odası (yayıncı); misafir kendi acentesinin CANLI yayını (dinleyici; söz verildiyse mikrofon).
 * LiveKit anahtarı yalnız config'den (livekit_api_key/livekit_api_secret); boşsa 503.
 */
final class TelsizService
{
    public function __construct(private Services $s)
    {
    }

    private function now(): int
    {
        return $this->s->clock->now();
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function dto(array $r): array
    {
        return [
            'id' => $r['id'],
            'agency_id' => $r['agency_id'],
            'trip_id' => $r['trip_id'] ?? 'all',
            'live' => $r['live'] === true,
            'room' => $r['room'] ?? 'telsiz_' . $r['id'],
            'guide_id' => $r['guide_id'],
            'guide_name' => $r['guide_name'],
            'speaker_uid' => $r['speaker_uid'],
            'speaker_name' => $r['speaker_name'],
            'started_at' => Db::iso($r['started_at']),
            'updated_at' => Db::iso($r['updated_at']),
        ];
    }

    private function canManage(Ctx $c, string $agency, ?string $trip): bool
    {
        return Policy::sameAgency($c, $agency)
            || ($c->role === 'rehber' && $c->agency === $agency && $trip !== null && $this->s->policy()->tripOf($c, $trip));
    }

    private static function canRead(Ctx $c, string $agency): bool
    {
        return $c->isGlobal() || $c->agency === $agency;
    }

    /** @return array<string,mixed>|null */
    private function find(Db $d, string $id, bool $lock = false): ?array
    {
        return $d->one('SELECT * FROM telsiz_broadcasts WHERE id = ?' . ($lock ? ' FOR UPDATE' : ''), [$id]);
    }

    /** @return array<string,mixed> okunabilen yayın */
    private function readable(Db $d, Ctx $c, string $id, bool $lock = false): array
    {
        $b = $this->find($d, $id, $lock);
        if ($b === null || !self::canRead($c, $b['agency_id'])) {
            throw In::notFound('Yayın');
        }
        return $b;
    }

    private function signal(Db $d, string $agency, string $tur, string $id): void
    {
        RtEvents::publish($d, 'agency:' . $agency, $tur, $id);
    }

    // ---------------------------------------------------------------- yayınlar

    /** GET /v1/telsiz?agency_id= @param array<string,mixed> $q @return list<array<string,mixed>> */
    public function list(Ctx $c, array $q): array
    {
        $ag = In::qId($q, 'agency_id') ?? $c->agency;
        if ($ag === null) {
            throw In::bad('agency_id gerekli.');
        }
        Policy::require(self::canRead($c, $ag));
        return array_map(self::dto(...), $this->s->db()->all('SELECT * FROM telsiz_broadcasts WHERE agency_id = ? ORDER BY id', [$ag]));
    }

    /** @return array<string,mixed> */
    public function get(Ctx $c, string $id): array
    {
        return self::dto($this->readable($this->s->db(), $c, $id));
    }

    /**
     * PUT /v1/telsiz/{id} {agency_id, trip_id ('all' ya da sefer), live, guide_name?, speaker_uid?, speaker_name?}.
     * Yoksa oluşturur; varsa verilen alanları günceller (aynı canlı istek = nabız). live false: söz ve istekler temizlenir.
     * Söz verilen kişinin isteği silinir (eski grantTalk).
     * @param array<string,mixed> $b
     * @return array<string,mixed>
     */
    public function put(Ctx $c, string $id, array $b): array
    {
        $extra = array_diff(array_keys($b), ['agency_id', 'trip_id', 'live', 'guide_name', 'speaker_uid', 'speaker_name']);
        if ($extra !== []) {
            throw In::bad('İzin verilmeyen alan: ' . implode(', ', $extra) . '.');
        }
        $agency = In::id($b, 'agency_id');
        $tripIn = In::id($b, 'trip_id');
        $trip = $tripIn === 'all' ? null : $tripIn;
        if ($id !== $agency . '_' . $tripIn) {
            throw In::bad('Yayın kimliği agency_id + "_" + trip_id olmalı.');
        }
        $live = array_key_exists('live', $b) ? In::bool($b, 'live') : null;
        $guideName = In::optStr($b, 'guide_name', 80);
        $speakerSet = array_key_exists('speaker_uid', $b);
        $speaker = $speakerSet ? In::optId($b, 'speaker_uid') : null;
        $speakerName = In::optStr($b, 'speaker_name', 80);
        if (!$this->canManage($c, $agency, $trip)) {
            throw Policy::forbidden();
        }
        $now = $this->now();
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $id, $agency, $trip, $live, $guideName, $speakerSet, $speaker, $speakerName, $now): array {
            if ($trip !== null && $d->value('SELECT 1 FROM trips WHERE id = ? AND agency_id = ?', [$trip, $agency]) === null) {
                throw In::bad('Sefer bu acentede değil.');
            }
            if ($speaker !== null && $d->value('SELECT 1 FROM users WHERE id = ? AND agency_id = ? AND deleted_at IS NULL', [$speaker, $agency]) === null) {
                throw In::bad('Söz verilen kişi bu acentede değil.');
            }
            $cur = $this->find($d, $id, true);
            if ($cur === null) {
                $d->exec(
                    'INSERT INTO telsiz_broadcasts (id, agency_id, trip_id, live, room, guide_id, guide_name, speaker_uid, speaker_name, started_at, updated_at)
                     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT DO NOTHING',
                    [$id, $agency, $trip, $live === true ? 'true' : 'false', 'telsiz_' . $id, $c->uid, $guideName ?? mb_substr($c->name(), 0, 80),
                        $live === true ? $speaker : null, $live === true ? ($speaker !== null ? $speakerName : null) : null,
                        $live === true ? Db::ts($now) : null, Db::ts($now)]
                );
                $cur = $this->find($d, $id, true);
                if ($cur === null) {
                    throw new ApiException(409, 'conflict', 'Yayın kaydı oluşturulamadı, tekrar deneyin.');
                }
            } else {
                $set = ['updated_at' => Db::ts($now)];
                if ($live !== null) {
                    $set['live'] = $live ? 'true' : 'false';
                    if ($live && $cur['live'] !== true) {
                        $set += ['started_at' => Db::ts($now), 'guide_id' => $c->uid, 'guide_name' => $guideName ?? mb_substr($c->name(), 0, 80)];
                    }
                    if (!$live) {
                        $set += ['speaker_uid' => null, 'speaker_name' => null];
                    }
                }
                if ($guideName !== null) {
                    $set['guide_name'] = $guideName;
                }
                if ($speakerSet && $live !== false) {
                    $set['speaker_uid'] = $speaker;
                    $set['speaker_name'] = $speaker !== null ? $speakerName : null;
                }
                $sql = implode(', ', array_map(static fn(string $k): string => "$k = ?", array_keys($set)));
                $d->exec("UPDATE telsiz_broadcasts SET $sql WHERE id = ?", [...array_values($set), $id]);
            }
            $row = (array)$this->find($d, $id);
            if ($row['live'] !== true) {
                $d->exec('DELETE FROM telsiz_talk_requests WHERE broadcast_id = ?', [$id]);
            } elseif ($row['speaker_uid'] !== null) {
                $d->exec('DELETE FROM telsiz_talk_requests WHERE broadcast_id = ? AND user_id = ?', [$id, $row['speaker_uid']]);
            }
            $this->signal($d, $agency, 'telsiz.changed', $id);
            return $row;
        }));
    }

    public function delete(Ctx $c, string $id): void
    {
        $this->s->db()->tx(function (Db $d) use ($c, $id): void {
            $b = $this->readable($d, $c, $id, true);
            Policy::require($this->canManage($c, $b['agency_id'], $b['trip_id']));
            $d->exec('DELETE FROM telsiz_broadcasts WHERE id = ?', [$id]);
            $this->signal($d, $b['agency_id'], 'telsiz.changed', $id);
        });
    }

    /** POST /v1/telsiz/{id}/release: konuşan kişi sözünü bırakır. @return array<string,mixed> */
    public function release(Ctx $c, string $id): array
    {
        $now = $this->now();
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $id, $now): array {
            $b = $this->readable($d, $c, $id, true);
            Policy::require($c->agency === $b['agency_id'] && $b['speaker_uid'] === $c->uid, 'Şu an söz sizde değil.');
            $row = (array)$d->one('UPDATE telsiz_broadcasts SET speaker_uid = NULL, speaker_name = NULL, updated_at = ? WHERE id = ? RETURNING *', [Db::ts($now), $id]);
            $this->signal($d, $b['agency_id'], 'telsiz.changed', $id);
            return $row;
        }));
    }

    // ---------------------------------------------------------------- söz istekleri

    /** @param array<string,mixed> $r @return array<string,mixed> */
    private static function reqDto(array $r): array
    {
        return ['uid' => $r['user_id'], 'name' => $r['name'], 'requested_at' => Db::iso($r['requested_at'])];
    }

    /** POST /v1/telsiz/{id}/talk-requests {name} @param array<string,mixed> $b @return array<string,mixed> */
    public function requestTalk(Ctx $c, string $id, array $b): array
    {
        $name = In::str($b, 'name', 80);
        $now = $this->now();
        return $this->s->db()->tx(function (Db $d) use ($c, $id, $name, $now): array {
            $bc = $this->readable($d, $c, $id);
            Policy::require($c->agency === $bc['agency_id'], 'Bu yayına söz isteyemezsiniz.');
            if ($bc['live'] !== true) {
                throw new ApiException(409, 'not_live', 'Yayın şu an kapalı.');
            }
            $r = (array)$d->one(
                'INSERT INTO telsiz_talk_requests (broadcast_id, user_id, name, requested_at) VALUES (?, ?, ?, ?)
                 ON CONFLICT (broadcast_id, user_id) DO UPDATE SET name = EXCLUDED.name RETURNING *',
                [$id, $c->uid, $name, Db::ts($now)]
            );
            $this->signal($d, $bc['agency_id'], 'telsiz.talk_requests', $id);
            return self::reqDto($r);
        });
    }

    /** GET /v1/telsiz/{id}/talk-requests: yönetici hepsini, diğerleri yalnız kendi isteğini görür. @return list<array<string,mixed>> */
    public function talkRequests(Ctx $c, string $id): array
    {
        $d = $this->s->db();
        $bc = $this->readable($d, $c, $id);
        $all = $this->canManage($c, $bc['agency_id'], $bc['trip_id']);
        $rows = $d->all('SELECT * FROM telsiz_talk_requests WHERE broadcast_id = ?' . ($all ? '' : ' AND user_id = ?') . ' ORDER BY requested_at, user_id',
            $all ? [$id] : [$id, $c->uid]);
        return array_map(self::reqDto(...), $rows);
    }

    /** DELETE /v1/telsiz/{id}/talk-requests[/{uid}]: kendisi ya da yönetici; uid yoksa hepsi (yönetici). */
    public function deleteRequest(Ctx $c, string $id, ?string $uid): int
    {
        return $this->s->db()->tx(function (Db $d) use ($c, $id, $uid): int {
            $bc = $this->readable($d, $c, $id);
            $manage = $this->canManage($c, $bc['agency_id'], $bc['trip_id']);
            Policy::require($manage || ($uid !== null && $uid === $c->uid));
            $n = $uid === null
                ? $d->exec('DELETE FROM telsiz_talk_requests WHERE broadcast_id = ?', [$id])
                : $d->exec('DELETE FROM telsiz_talk_requests WHERE broadcast_id = ? AND user_id = ?', [$id, $uid]);
            if ($n > 0) {
                $this->signal($d, $bc['agency_id'], 'telsiz.talk_requests', $id);
            }
            return $n;
        });
    }

    // ---------------------------------------------------------------- LiveKit jetonu

    public static function cleanName(mixed $name, string $fallback): string
    {
        $s = trim((string)preg_replace('/[\x00-\x1f\x7f]/u', '', is_string($name) ? $name : ''));
        return mb_substr($s !== '' ? $s : $fallback, 0, 60);
    }

    /**
     * Oda kararı (worker authorize + checkBroadcast, rehber eklendi).
     * @return array{publish:bool,guest:bool}
     */
    public function authorize(Ctx $c, mixed $room): array
    {
        if (!is_string($room) || preg_match('/^telsiz_[A-Za-z0-9_-]{3,200}$/D', $room) !== 1) {
            throw new ApiException(400, 'bad_room', 'Oda adı geçersiz.');
        }
        $bid = substr($room, strlen('telsiz_'));
        if ($c->isGlobal()) {
            return ['publish' => true, 'guest' => false];
        }
        $ag = $c->agency;
        if ($ag === null) {
            throw new ApiException(403, 'no_agency', 'Telsiz için bir acenteye bağlı olmalısınız.');
        }
        if (!str_starts_with($bid, $ag . '_') || strlen($bid) === strlen($ag) + 1) {
            throw new ApiException(403, 'other_agency', 'Bu oda sizin acentenizin değil.');
        }
        $trip = substr($bid, strlen($ag) + 1);
        $doc = $this->find($this->s->db(), $bid);
        if ($doc !== null && $doc['agency_id'] !== $ag) {
            throw new ApiException(403, 'other_agency', 'Bu oda sizin acentenizin değil.');
        }
        if ($c->isAgencyAdmin()) {
            if ($doc === null && $trip !== 'all' && $this->s->db()->value('SELECT 1 FROM trips WHERE id = ? AND agency_id = ?', [$trip, $ag]) === null) {
                throw new ApiException(403, 'other_agency', 'Bu oda sizin acentenizin değil.');
            }
            return ['publish' => true, 'guest' => false];
        }
        if ($c->role === 'rehber') {
            if ($trip === 'all' || !$this->s->policy()->tripOf($c, $trip)) {
                throw new ApiException(403, 'role', 'Bu odada yayın yetkiniz yok.');
            }
            return ['publish' => true, 'guest' => false];
        }
        if ($c->role === 'misafir') {
            if ($doc === null || $doc['live'] !== true) {
                throw new ApiException(403, 'not_live', 'Yayın şu an kapalı.');
            }
            return ['publish' => $doc['speaker_uid'] === $c->uid, 'guest' => true];
        }
        throw new ApiException(403, 'role', 'Bu odada yayın yetkiniz yok.');
    }

    /** POST /v1/telsiz/token {room, name?} → {token, url}. @param array<string,mixed> $b @return array<string,mixed> */
    public function token(Ctx $c, array $b): array
    {
        $key = (string)($this->s->cfg['livekit_api_key'] ?? '');
        $secret = (string)($this->s->cfg['livekit_api_secret'] ?? '');
        $url = (string)($this->s->cfg['livekit_url'] ?? '');
        if ($key === '' || $secret === '' || $url === '') {
            throw new ApiException(503, 'not_configured', 'Telsiz henüz yapılandırılmamış.');
        }
        $v = $this->authorize($c, $b['room'] ?? null);
        $this->s->throttle('telsiz:token:' . $c->uid, 60, 600);
        $now = $this->now();
        $ttl = max(60, min(86400, (int)($this->s->cfg['livekit_ttl'] ?? 21600)));
        $claims = [
            'name' => self::cleanName($b['name'] ?? null, $v['publish'] && !$v['guest'] ? 'Rehber' : 'Misafir'),
            'video' => [
                'roomJoin' => true,
                'room' => $b['room'],
                'canPublish' => $v['publish'],
                'canPublishSources' => ['microphone'],
                'canSubscribe' => true,
                'canPublishData' => false,
            ],
            'iss' => $key,
            'sub' => $c->uid,
            'nbf' => $now - 10,
            'exp' => $now + $ttl,
        ];
        $h = Jwt::b64e((string)json_encode(['alg' => 'HS256', 'typ' => 'JWT']));
        $p = Jwt::b64e((string)json_encode($claims, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES));
        $sig = Jwt::b64e(hash_hmac('sha256', "$h.$p", $secret, true));
        return ['token' => "$h.$p.$sig", 'url' => $url, 'can_publish' => $v['publish'], 'expires_at' => ($now + $ttl) * 1000];
    }
}
