<?php
declare(strict_types=1);

namespace UmreApi\Modules\Hatim;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Auth\RefreshTokens;
use UmreApi\Db;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Services;

/**
 * Toplu Hatim (firestore.rules "TOPLU HATİM" bölümünün karşılığı). Firestore'da sayaç bütünlüğü
 * batch + getAfter ile korunuyordu; burada her işlem tek SQL işlemidir ve grup satırı
 * FOR UPDATE ile kilitlenir (aynı grupta işlemler sırayla). Ek güvenceler şemada:
 *   - hatim_parts PK (grup, tur, n): bir parça iki kişiye verilemez,
 *   - taken -> done yalnız `WHERE status = 'taken'` ile: bitmiş parça iki kez sayılmaz,
 *   - CHECK done_count <= total, holds <= 20.
 * Zaman kaynağı Services::clock (testte ilerletilebilir); istemci zamanı hiç kabul edilmez.
 *
 * Gerçek zaman: hatim:<id> (grup ve parçalar), user:<uid> (kişinin grup listesi değişti).
 */
final class HatimService
{
    public const CAP_CUZ = 3;
    public const CAP_SAYFA = 20;
    public const MAX_MEMBERS = 200;
    public const CREATE_GAP = 60;
    public const REJOIN_GAP = 30;
    public const MIN_READ = 60;
    public const LIST_LIMIT = 100;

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

    // ------------------------------------------------------------------ yetki

    /** firestore.rules hgCanRead: herkese açık, aynı acente, üye, genel admin, destek. */
    public function canRead(Ctx $c, array $g, bool $member): bool
    {
        return $g['is_public'] === true
            || ($c->agency !== null && $g['agency_id'] === $c->agency)
            || $member
            || $c->isGlobal()
            || $c->is('destek');
    }

    public function isMember(Db $d, string $gid, string $uid, bool $lock = false): ?array
    {
        return $d->one(
            'SELECT holds FROM hatim_members WHERE group_id = ? AND user_id = ? AND left_at IS NULL' . ($lock ? ' FOR UPDATE' : ''),
            [$gid, $uid]
        );
    }

    /** Kanal yetkisi (hatim:<id>). */
    public function canWatch(Ctx $c, string $gid): bool
    {
        $g = $this->db()->one('SELECT id, is_public, agency_id FROM hatim_groups WHERE id = ?', [$gid]);
        return $g !== null && $this->canRead($c, $g, $this->isMember($this->db(), $gid, $c->uid) !== null);
    }

    /** Okunabilir grup (yoksa ya da okunamıyorsa 404: varlık sızdırılmaz). */
    private function readable(Ctx $c, string $gid): array
    {
        self::checkId($gid);
        $g = $this->db()->one('SELECT * FROM hatim_groups WHERE id = ?', [$gid]);
        if ($g === null || !$this->canRead($c, $g, $this->isMember($this->db(), $gid, $c->uid) !== null)) {
            throw new ApiException(404, 'not_found', 'Grup bulunamadı.');
        }
        return $g;
    }

    /** İşlem içinde kilitli grup (okunamıyorsa 404). */
    private function locked(Db $d, Ctx $c, string $gid): array
    {
        $g = $d->one('SELECT * FROM hatim_groups WHERE id = ? FOR UPDATE', [$gid]);
        if ($g === null || !$this->canRead($c, $g, $this->isMember($d, $gid, $c->uid) !== null)) {
            throw new ApiException(404, 'not_found', 'Grup bulunamadı.');
        }
        return $g;
    }

    public static function checkId(string $id): void
    {
        if (preg_match('/^[A-Za-z0-9_.-]{1,128}$/D', $id) !== 1) {
            throw new ApiException(404, 'not_found', 'Grup bulunamadı.');
        }
    }

    // ------------------------------------------------------------------ okuma

    /** @return list<array<string,mixed>> */
    public function list(Ctx $c, string $scope, int $limit): array
    {
        $limit = max(1, min(self::LIST_LIMIT, $limit));
        $rows = match ($scope) {
            'mine' => $this->db()->all(
                'SELECT g.* FROM hatim_groups g JOIN hatim_members m ON m.group_id = g.id
                 WHERE m.user_id = ? AND m.left_at IS NULL ORDER BY g.updated_at DESC, g.id LIMIT 200',
                [$c->uid]
            ),
            'public' => $this->db()->all(
                'SELECT * FROM hatim_groups WHERE is_public ORDER BY updated_at DESC, id LIMIT ?',
                [$limit]
            ),
            'agency' => $c->agency === null ? [] : $this->db()->all(
                'SELECT * FROM hatim_groups WHERE agency_id = ? ORDER BY updated_at DESC, id LIMIT ?',
                [$c->agency, $limit]
            ),
            // Kontrol Merkezi moderasyonu: tüm gruplar (yalnız süper admin).
            'all' => $c->isSuper()
                ? $this->db()->all('SELECT * FROM hatim_groups ORDER BY updated_at DESC, id LIMIT ?', [$limit])
                : throw new ApiException(403, 'forbidden', 'Yetkiniz yok.'),
            default => throw new ApiException(400, 'invalid_request', 'scope public, agency, mine ya da all olmalı.'),
        };
        return $this->dtos($rows);
    }

    public function get(Ctx $c, string $gid): array
    {
        return $this->dtos([$this->readable($c, $gid)])[0];
    }

    /** @return list<array<string,mixed>> */
    public function parts(Ctx $c, string $gid, ?int $round): array
    {
        $g = $this->readable($c, $gid);
        $round ??= (int)$g['round'];
        $rows = $this->db()->all('SELECT * FROM hatim_parts WHERE group_id = ? AND round = ? ORDER BY n', [$gid, $round]);
        return array_map(static fn(array $p): array => self::partDto($p), $rows);
    }

    /** @param list<array<string,mixed>> $rows @return list<array<string,mixed>> */
    private function dtos(array $rows): array
    {
        if ($rows === []) {
            return [];
        }
        $ids = array_map(static fn(array $g): string => (string)$g['id'], $rows);
        $mem = $this->db()->all(
            'SELECT group_id, user_id, holds, left_at FROM hatim_members WHERE group_id = ANY(?::text[]) ORDER BY joined_at, user_id',
            [self::textArray($ids)]
        );
        $members = $holds = [];
        foreach ($mem as $m) {
            if ($m['left_at'] === null) {
                $members[$m['group_id']][] = (string)$m['user_id'];
            }
            if ((int)$m['holds'] > 0) {
                $holds[$m['group_id']][(string)$m['user_id']] = (int)$m['holds'];
            }
        }
        $out = [];
        foreach ($rows as $g) {
            $out[] = self::groupDto($g, $members[$g['id']] ?? [], $holds[$g['id']] ?? []);
        }
        return $out;
    }

    /** @param list<string> $members @param array<string,int> $holds */
    public static function groupDto(array $g, array $members, array $holds): array
    {
        $ev = $g['last_event'] === null ? null : json_decode((string)$g['last_event'], true);
        return [
            'id' => (string)$g['id'],
            'name' => (string)$g['name'],
            'niyet' => (string)$g['niyet'],
            'unit' => (string)$g['unit'],
            'total' => (int)$g['total'],
            'is_public' => $g['is_public'] === true,
            'agency_id' => (string)($g['agency_id'] ?? ''),
            'owner_uid' => (string)($g['owner_uid'] ?? ''),
            'owner_name' => (string)($g['owner_name'] ?? ''),
            'members' => $members,
            'member_count' => (int)$g['member_count'],
            'round' => (int)$g['round'],
            'done_count' => (int)$g['done_count'],
            'status' => (string)$g['status'],
            'holds' => $holds === [] ? new \stdClass() : $holds,
            'deadline' => Db::iso($g['deadline']),
            'last_event' => is_array($ev) ? $ev : null,
            'created_at' => Db::iso($g['created_at']),
            'updated_at' => Db::iso($g['updated_at']),
            'completed_at' => Db::iso($g['completed_at']),
        ];
    }

    public static function partDto(array $p): array
    {
        return [
            'id' => $p['round'] . '_' . $p['n'],
            'n' => (int)$p['n'],
            'round' => (int)$p['round'],
            'uid' => (string)($p['uid'] ?? ''),
            'name' => (string)($p['name'] ?? ''),
            'status' => (string)$p['status'],
            'taken_at' => Db::iso($p['taken_at']),
            'done_at' => Db::iso($p['done_at']),
        ];
    }

    // ------------------------------------------------------------------ grup işlemleri

    /** @param array<string,mixed> $b */
    public function create(Ctx $c, array $b): array
    {
        Policy::require($c->role !== 'esnaf');
        $name = self::name($b['name'] ?? null);
        $niyet = self::niyet($b['niyet'] ?? '');
        $unit = $b['unit'] ?? null;
        if (!in_array($unit, ['cuz', 'sayfa'], true)) {
            throw new ApiException(400, 'invalid_request', 'unit cuz ya da sayfa olmalı.');
        }
        $public = $b['is_public'] ?? false;
        if (!is_bool($public)) {
            throw new ApiException(400, 'invalid_request', 'is_public true/false olmalı.');
        }
        $deadline = self::deadline($b['deadline'] ?? null);
        // Hız sınırı (hatim_rate karşılığı): kullanıcı başına 60 sn'de bir grup; grup silinse de geçerli.
        $this->s->throttle('hatim_create:' . $c->uid, 1, self::CREATE_GAP);
        $id = RefreshTokens::newId();
        $now = Db::ts($this->now());
        $this->db()->tx(function (Db $d) use ($c, $id, $name, $niyet, $unit, $public, $deadline, $now) {
            $d->exec(
                'INSERT INTO hatim_groups (id, name, niyet, unit, total, is_public, agency_id, owner_uid, owner_name,
                     deadline, member_count, last_event, created_at, updated_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?::jsonb, ?, ?)',
                [$id, $name, $niyet, $unit, $unit === 'cuz' ? 30 : 604, $public, $c->agency, $c->uid, $c->name(),
                    $deadline, $this->event($c, 'create', 0, 1), $now, $now]
            );
            $d->exec('INSERT INTO hatim_members (group_id, user_id, joined_at) VALUES (?, ?, ?)', [$id, $c->uid, $now]);
            RtEvents::publish($d, 'hatim:' . $id, 'hatim_updated', $id);
            RtEvents::publish($d, 'user:' . $c->uid, 'hatim_list', $id);
        });
        return $this->get($c, $id);
    }

    /** @param array<string,mixed> $b */
    public function edit(Ctx $c, string $gid, array $b): array
    {
        $this->db()->tx(function (Db $d) use ($c, $gid, $b) {
            $g = $this->locked($d, $c, $gid);
            Policy::require($g['owner_uid'] === $c->uid, 'Grubu yalnız sahibi düzenleyebilir.');
            $set = [];
            $p = [];
            if (array_key_exists('name', $b)) {
                $set[] = 'name = ?';
                $p[] = self::name($b['name']);
            }
            if (array_key_exists('niyet', $b)) {
                $set[] = 'niyet = ?';
                $p[] = self::niyet($b['niyet']);
            }
            if (array_key_exists('is_public', $b)) {
                if (!is_bool($b['is_public'])) {
                    throw new ApiException(400, 'invalid_request', 'is_public true/false olmalı.');
                }
                $set[] = 'is_public = ?';
                $p[] = $b['is_public'];
            }
            if (array_key_exists('deadline', $b)) {
                $set[] = 'deadline = ?';
                $p[] = self::deadline($b['deadline']);
            }
            if ($set === []) {
                return;
            }
            $set[] = 'updated_at = ?';
            $p[] = Db::ts($this->now());
            $p[] = $gid;
            $d->exec('UPDATE hatim_groups SET ' . implode(', ', $set) . ' WHERE id = ?', $p);
            RtEvents::publish($d, 'hatim:' . $gid, 'hatim_updated', $gid);
        });
        return $this->get($c, $gid);
    }

    public function delete(Ctx $c, string $gid): void
    {
        self::checkId($gid);
        $this->db()->tx(function (Db $d) use ($c, $gid) {
            $g = $this->locked($d, $c, $gid);
            Policy::require(
                $g['owner_uid'] === $c->uid
                || $c->isGlobal()
                || ($c->isAgencyAdmin() && $c->agency !== null && $g['agency_id'] === $c->agency)
            );
            $uids = array_column($d->all('SELECT user_id FROM hatim_members WHERE group_id = ? AND left_at IS NULL', [$gid]), 'user_id');
            $d->exec('DELETE FROM hatim_groups WHERE id = ?', [$gid]);
            // Silinen grubun kanalı artık yetkilendirilemez: üyelere kişisel kanaldan haber verilir.
            RtEvents::publish($d, 'hatim:' . $gid, 'hatim_deleted', $gid);
            foreach ($uids as $u) {
                RtEvents::publish($d, 'user:' . $u, 'hatim_list', $gid);
            }
        });
    }

    public function join(Ctx $c, string $gid): array
    {
        self::checkId($gid);
        $this->db()->tx(function (Db $d) use ($c, $gid) {
            $g = $this->locked($d, $c, $gid);
            if ($this->isMember($d, $gid, $c->uid) !== null) {
                return; // zaten üye: tekrar deneme güvenli
            }
            Policy::require($g['is_public'] === true || ($c->agency !== null && $g['agency_id'] === $c->agency));
            if ((int)$g['member_count'] >= self::MAX_MEMBERS) {
                throw new ApiException(409, 'group_full', 'Grup dolu.');
            }
            $le = $g['last_event'] === null ? [] : (array)json_decode((string)$g['last_event'], true);
            if (($le['type'] ?? '') === 'leave' && ($le['uid'] ?? '') === $c->uid
                && $this->now() <= (Db::epoch($le['at'] ?? null) ?? 0) + self::REJOIN_GAP) {
                throw new ApiException(409, 'rejoin_too_soon', 'Ayrıldıktan hemen sonra yeniden katılamazsınız; biraz bekleyin.');
            }
            $now = Db::ts($this->now());
            $d->exec(
                'INSERT INTO hatim_members (group_id, user_id, joined_at) VALUES (?, ?, ?)
                 ON CONFLICT (group_id, user_id) DO UPDATE SET left_at = NULL, joined_at = EXCLUDED.joined_at',
                [$gid, $c->uid, $now]
            );
            $this->touch($d, $g, $c, 'join', 0, ['member_count = member_count + 1']);
            RtEvents::publish($d, 'user:' . $c->uid, 'hatim_list', $gid);
        });
        return $this->get($c, $gid);
    }

    public function leave(Ctx $c, string $gid): void
    {
        self::checkId($gid);
        $this->db()->tx(function (Db $d) use ($c, $gid) {
            $g = $this->locked($d, $c, $gid);
            if ($this->isMember($d, $gid, $c->uid, true) === null) {
                return;
            }
            if ($g['owner_uid'] === $c->uid) {
                throw new ApiException(403, 'owner_cannot_leave', 'Grup sahibi gruptan ayrılamaz; grubu silebilir.');
            }
            // holds korunur (geri dönerse kotası aynı kalır; firestore.rules hgLeaveOk).
            $d->exec('UPDATE hatim_members SET left_at = ? WHERE group_id = ? AND user_id = ?', [Db::ts($this->now()), $gid, $c->uid]);
            $this->touch($d, $g, $c, 'leave', 0, ['member_count = member_count - 1']);
            RtEvents::publish($d, 'user:' . $c->uid, 'hatim_list', $gid);
        });
    }

    public function kick(Ctx $c, string $gid, string $uid): array
    {
        self::checkId($gid);
        $this->db()->tx(function (Db $d) use ($c, $gid, $uid) {
            $g = $this->locked($d, $c, $gid);
            Policy::require($g['owner_uid'] === $c->uid || $c->isGlobal());
            if ($uid === $g['owner_uid']) {
                throw Policy::forbidden('Grup sahibi çıkarılamaz.');
            }
            if ($this->isMember($d, $gid, $uid, true) === null) {
                throw new ApiException(404, 'not_found', 'Üye bulunamadı.');
            }
            // Bu turdaki alınmış (bitmemiş) parçaları boşa çıkar, üyeliği ve kotayı sil.
            $d->exec("DELETE FROM hatim_parts WHERE group_id = ? AND round = ? AND uid = ? AND status = 'taken'", [$gid, (int)$g['round'], $uid]);
            $d->exec('DELETE FROM hatim_members WHERE group_id = ? AND user_id = ?', [$gid, $uid]);
            $this->touch($d, $g, $c, 'kick', 0, ['member_count = member_count - 1']);
            RtEvents::publish($d, 'user:' . $uid, 'hatim_list', $gid);
        });
        return $this->get($c, $gid);
    }

    public function newRound(Ctx $c, string $gid): array
    {
        self::checkId($gid);
        $this->db()->tx(function (Db $d) use ($c, $gid) {
            $g = $this->locked($d, $c, $gid);
            Policy::require($g['owner_uid'] === $c->uid || $c->isGlobal());
            if ($g['status'] !== 'completed') {
                throw new ApiException(409, 'not_completed', 'Yeni tur yalnız tamamlanmış grupta başlatılabilir.');
            }
            $d->exec('UPDATE hatim_members SET holds = 0 WHERE group_id = ?', [$gid]);
            $g['round'] = (int)$g['round'] + 1;
            $this->touch($d, $g, $c, 'new_round', 0, ['round = round + 1', 'done_count = 0', "status = 'active'", 'completed_at = NULL']);
        });
        return $this->get($c, $gid);
    }

    // ------------------------------------------------------------------ parçalar

    public function take(Ctx $c, string $gid, int $n): array
    {
        self::checkId($gid);
        return $this->db()->tx(function (Db $d) use ($c, $gid, $n) {
            $g = $this->locked($d, $c, $gid);
            $this->requireActive($g);
            $m = $this->isMember($d, $gid, $c->uid, true);
            if ($m === null) {
                throw new ApiException(403, 'not_member', 'Önce gruba katılın.');
            }
            self::checkN($g, $n);
            $cap = $g['unit'] === 'cuz' ? self::CAP_CUZ : self::CAP_SAYFA;
            if ((int)$m['holds'] >= $cap) {
                throw new ApiException(409, 'quota_exceeded', 'Aynı anda alabileceğiniz parça sınırına ulaştınız.');
            }
            $now = Db::ts($this->now());
            $row = $d->one(
                "INSERT INTO hatim_parts (group_id, round, n, uid, name, status, taken_at)
                 VALUES (?, ?, ?, ?, ?, 'taken', ?) ON CONFLICT DO NOTHING RETURNING *",
                [$gid, (int)$g['round'], $n, $c->uid, $c->name(), $now]
            );
            if ($row === null) {
                throw new ApiException(409, 'part_taken', 'Bu parçayı başkası aldı.');
            }
            $d->exec('UPDATE hatim_members SET holds = holds + 1 WHERE group_id = ? AND user_id = ?', [$gid, $c->uid]);
            $this->touch($d, $g, $c, 'take', $n);
            RtEvents::publish($d, 'hatim:' . $gid, 'hatim_part', $gid);
            return self::partDto($row);
        });
    }

    public function release(Ctx $c, string $gid, int $n): void
    {
        self::checkId($gid);
        $this->db()->tx(function (Db $d) use ($c, $gid, $n) {
            $g = $this->locked($d, $c, $gid);
            $this->requireActive($g);
            self::checkN($g, $n);
            $p = $d->one('SELECT * FROM hatim_parts WHERE group_id = ? AND round = ? AND n = ? FOR UPDATE', [$gid, (int)$g['round'], $n]);
            if ($p === null) {
                return; // zaten boş
            }
            if ($p['status'] === 'done') {
                throw new ApiException(409, 'already_done', 'Bu parça zaten okundu.');
            }
            Policy::require($p['uid'] === $c->uid || $g['owner_uid'] === $c->uid || $c->isGlobal());
            $d->exec('DELETE FROM hatim_parts WHERE group_id = ? AND round = ? AND n = ?', [$gid, (int)$g['round'], $n]);
            if ($p['uid'] !== null) {
                $d->exec('UPDATE hatim_members SET holds = GREATEST(holds - 1, 0) WHERE group_id = ? AND user_id = ?', [$gid, $p['uid']]);
            }
            $this->touch($d, $g, $c, 'release', $n);
            RtEvents::publish($d, 'hatim:' . $gid, 'hatim_part', $gid);
        });
    }

    public function done(Ctx $c, string $gid, int $n): array
    {
        self::checkId($gid);
        return $this->db()->tx(function (Db $d) use ($c, $gid, $n) {
            $g = $this->locked($d, $c, $gid);
            $this->requireActive($g);
            if ($this->isMember($d, $gid, $c->uid, true) === null) {
                throw new ApiException(403, 'not_member', 'Önce gruba katılın.');
            }
            self::checkN($g, $n);
            $round = (int)$g['round'];
            $p = $d->one('SELECT * FROM hatim_parts WHERE group_id = ? AND round = ? AND n = ? FOR UPDATE', [$gid, $round, $n]);
            if ($p === null || $p['uid'] !== $c->uid) {
                throw new ApiException(403, 'not_yours', 'Bu parça sizde değil.');
            }
            if ($p['status'] === 'done') {
                throw new ApiException(409, 'already_done', 'Bu parça zaten okundu.');
            }
            $now = $this->now();
            if ($now - (int)Db::epoch($p['taken_at']) < self::MIN_READ) {
                throw new ApiException(409, 'too_soon', 'Parçayı aldıktan en az bir dakika sonra bitirebilirsiniz.');
            }
            $ok = $d->exec(
                "UPDATE hatim_parts SET status = 'done', done_at = ? WHERE group_id = ? AND round = ? AND n = ? AND status = 'taken' AND uid = ?",
                [Db::ts($now), $gid, $round, $n, $c->uid]
            );
            if ($ok !== 1) {
                throw new ApiException(409, 'already_done', 'Bu parça zaten okundu.');
            }
            $d->exec('UPDATE hatim_members SET holds = GREATEST(holds - 1, 0) WHERE group_id = ? AND user_id = ?', [$gid, $c->uid]);
            $completed = (int)$g['done_count'] + 1 >= (int)$g['total'];
            $this->touch(
                $d,
                $g,
                $c,
                $completed ? 'completed' : 'done',
                $n,
                $completed ? ['done_count = done_count + 1', "status = 'completed'", 'completed_at = ?'] : ['done_count = done_count + 1'],
                $completed ? [Db::ts($now)] : []
            );
            RtEvents::publish($d, 'hatim:' . $gid, 'hatim_part', $gid);
            return self::partDto($d->one('SELECT * FROM hatim_parts WHERE group_id = ? AND round = ? AND n = ?', [$gid, $round, $n]));
        });
    }

    // ------------------------------------------------------------------ şikâyet

    /** @param array<string,mixed> $b */
    public function report(Ctx $c, array $b): string
    {
        if (($b['type'] ?? null) !== 'hatim_group') {
            throw new ApiException(400, 'invalid_request', 'type hatim_group olmalı.');
        }
        $target = $b['target_id'] ?? null;
        if (!is_string($target) || $target === '' || strlen($target) > 128) {
            throw new ApiException(400, 'invalid_request', 'target_id geçersiz.');
        }
        $reason = $b['reason'] ?? null;
        if (!in_array($reason, ['uygunsuz', 'taciz', 'yaniltici', 'diger'], true)) {
            throw new ApiException(400, 'invalid_request', 'Şikâyet sebebi geçersiz.');
        }
        $tname = self::optStr($b['target_name'] ?? null, 120, 'target_name');
        $towner = self::optStr($b['target_owner_uid'] ?? null, 128, 'target_owner_uid');
        if ($towner !== null && preg_match('/^[A-Za-z0-9_.-]{1,128}$/D', $towner) !== 1) {
            $towner = null;
        }
        $note = self::optStr($b['note'] ?? null, 300, 'note');
        $this->s->throttle('report:' . $c->uid, 20, 3600);
        $id = RefreshTokens::newId();
        $this->db()->exec(
            'INSERT INTO reports (id, type, target_id, target_name, target_owner_uid, reason, note, reporter_uid, created_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [$id, 'hatim_group', $target, $tname, $towner, $reason, $note === null ? null : trim($note), $c->uid, Db::ts($this->now())]
        );
        return $id;
    }

    // ------------------------------------------------------------------ yardımcılar

    private function requireActive(array $g): void
    {
        if ($g['status'] !== 'active') {
            throw new ApiException(409, 'not_active', 'Bu tur tamamlandı.');
        }
    }

    private static function checkN(array $g, int $n): void
    {
        if ($n < 1 || $n > (int)$g['total']) {
            throw new ApiException(400, 'invalid_request', 'Parça numarası geçersiz.');
        }
    }

    private function event(Ctx $c, string $type, int $unit, int $round): array
    {
        return ['type' => $type, 'uid' => $c->uid, 'name' => $c->name(), 'unit' => $unit, 'round' => $round, 'at' => gmdate('Y-m-d\TH:i:s\Z', $this->now())];
    }

    /**
     * Grup satırını olayla günceller: last_event, updated_at (+ ek SET ifadeleri ve parametreleri),
     * hatim:<id> yayını.
     * @param list<string> $extra @param list<mixed> $extraParams
     */
    private function touch(Db $d, array $g, Ctx $c, string $type, int $unit, array $extra = [], array $extraParams = []): void
    {
        $set = array_merge(['last_event = ?::jsonb', 'updated_at = ?'], $extra);
        $p = array_merge([$this->event($c, $type, $unit, (int)$g['round']), Db::ts($this->now())], $extraParams, [$g['id']]);
        $d->exec('UPDATE hatim_groups SET ' . implode(', ', $set) . ' WHERE id = ?', $p);
        RtEvents::publish($d, 'hatim:' . $g['id'], 'hatim_updated', (string)$g['id']);
    }

    private static function name(mixed $v): string
    {
        $v = is_string($v) ? trim($v) : null;
        $len = $v === null ? 0 : mb_strlen($v);
        if ($v === null || $len < 3 || $len > 60) {
            throw new ApiException(400, 'invalid_request', 'Grup adı 3-60 karakter olmalı.');
        }
        return $v;
    }

    private static function niyet(mixed $v): string
    {
        if (!is_string($v) || mb_strlen(trim($v)) > 300) {
            throw new ApiException(400, 'invalid_request', 'Niyet en çok 300 karakter olabilir.');
        }
        return trim($v);
    }

    private static function deadline(mixed $v): ?string
    {
        if ($v === null) {
            return null;
        }
        $t = is_string($v) && strlen($v) <= 40 ? strtotime($v) : false;
        if ($t === false) {
            throw new ApiException(400, 'invalid_request', 'deadline ISO-8601 zaman olmalı.');
        }
        return Db::ts($t);
    }

    private static function optStr(mixed $v, int $max, string $field): ?string
    {
        if ($v === null || $v === '') {
            return null;
        }
        if (!is_string($v) || mb_strlen($v) > $max) {
            throw new ApiException(400, 'invalid_request', "$field en çok $max karakter olabilir.");
        }
        return $v;
    }

    /** Doğrulanmış kimlik listesi -> PG dizi sabiti (kimlikler [A-Za-z0-9_.-]). @param list<string> $ids */
    public static function textArray(array $ids): string
    {
        return '{' . implode(',', array_map(static fn(string $x): string => '"' . $x . '"', $ids)) . '}';
    }
}
