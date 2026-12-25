<?php
declare(strict_types=1);

namespace UmreApi\Modules\ControlCenter;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Shops\P3;
use UmreApi\Request;
use UmreApi\Services;

/**
 * Kontrol merkezi (süper admin modülleri): risk incelemeleri, merkez↔acente mesajları, içerik şikâyetleri,
 * hesap silme talepleri, denetim kaydı okuma/yazma, analiz özetleri, personel rolleri.
 * Yetkiler firestore.rules'taki karşılıklarıyla aynı (her yöntemin başında).
 */
final class ControlCenterService
{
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

    // ------------------------------------------------------------------ risk incelemeleri (S, D)
    private static function riskOk(Ctx $c): bool
    {
        return $c->isSuper() || $c->role === 'destek';
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    private static function riskDto(array $r): array
    {
        return [
            'alarm_id' => $r['alarm_id'], 'alarm_type' => $r['alarm_type'], 'severity' => $r['severity'] ?? '',
            'source' => $r['source'] ?? '', 'status' => $r['status'], 'note' => $r['note'] ?? '',
            'details' => json_decode((string)$r['details'], true) ?: new \stdClass(),
            'reviewed_by' => $r['reviewed_by'] ?? '', 'reviewed_by_name' => $r['reviewed_by_name'] ?? '',
            'reviewed_at' => Db::iso($r['reviewed_at']),
        ];
    }

    /** @return list<array<string,mixed>> */
    public function riskReviews(Ctx $c): array
    {
        Policy::require(self::riskOk($c));
        return array_map([self::class, 'riskDto'], $this->db()->all('SELECT * FROM risk_reviews ORDER BY reviewed_at DESC LIMIT 2000'));
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function saveRiskReview(Ctx $c, string $alarmId, array $b): array
    {
        Policy::require(self::riskOk($c));
        Json::only($b, ['alarm_type', 'severity', 'source', 'status', 'note', 'details']);
        if (mb_strlen($alarmId) < 1 || mb_strlen($alarmId) > 200 || Json::hasNul($alarmId)) {
            throw P3::bad('Geçersiz alarm kimliği.');
        }
        $type = P3::str($b, 'alarm_type', 60, null, 1);
        $status = P3::str($b, 'status', 40, null, 1);
        $details = $b['details'] ?? [];
        if (!is_array($details) || strlen((string)json_encode($details)) > 4000) {
            throw P3::bad('details nesne olmalı (≤ 4 KB).');
        }
        $note = P3::str($b, 'note', 1000, '');
        $r = $this->db()->one(
            'INSERT INTO risk_reviews (alarm_id, alarm_type, severity, source, status, note, details, reviewed_by, reviewed_by_name, reviewed_at)
             VALUES (?, ?, ?, ?, ?, ?, ?::jsonb, ?, ?, ?)
             ON CONFLICT (alarm_id) DO UPDATE SET alarm_type = EXCLUDED.alarm_type, severity = EXCLUDED.severity, source = EXCLUDED.source,
                 status = EXCLUDED.status, note = EXCLUDED.note, details = EXCLUDED.details, reviewed_by = EXCLUDED.reviewed_by,
                 reviewed_by_name = EXCLUDED.reviewed_by_name, reviewed_at = EXCLUDED.reviewed_at
             RETURNING *',
            [$alarmId, $type, P3::str($b, 'severity', 40, ''), P3::str($b, 'source', 60, ''), $status, $note,
             json_encode($details === [] ? new \stdClass() : $details, JSON_UNESCAPED_UNICODE), $c->uid, $c->name(), $this->now()]
        );
        $this->s->audit()->record($c->actor(), 'risk_review', 'risk_alarm', $alarmId, ['status' => $status, 'note' => $note, 'severity' => $b['severity'] ?? '']);
        return self::riskDto($r);
    }

    // ------------------------------------------------------------------ merkez ↔ acente mesajları (HQ, AA)
    /** @param array<string,mixed> $r @return array<string,mixed> */
    private static function msgDto(array $r): array
    {
        return [
            'id' => $r['id'], 'agency_id' => $r['agency_id'], 'from_side' => $r['from_side'], 'from_uid' => $r['from_uid'] ?? '',
            'from_name' => $r['from_name'] ?? '', 'title' => $r['title'] ?? '', 'body' => $r['body'],
            'broadcast_id' => $r['broadcast_id'] ?? '', 'read_by_hq' => $r['read_by_hq'] === true,
            'read_by_agency' => $r['read_by_agency'] === true, 'created_at' => Db::iso($r['created_at']),
        ];
    }

    private static function agencyAdmin(Ctx $c): bool
    {
        return $c->isAgencyAdmin() && $c->agency !== null;
    }

    /** ?agency_id (HQ; yoksa tüm acentelerin son mesajları). Acente admini her zaman kendi acentesi. @return list<array<string,mixed>> */
    public function messages(Ctx $c, Request $q): array
    {
        $limit = P3::limit($q, 500, 2000);
        if ($c->isHq()) {
            $ag = P3::qStr($q, 'agency_id');
            $rows = $ag === null
                ? $this->db()->all("SELECT * FROM agency_messages ORDER BY created_at DESC, id LIMIT $limit")
                : $this->db()->all("SELECT * FROM agency_messages WHERE agency_id = ? ORDER BY created_at, id LIMIT $limit", [$ag]);
        } else {
            Policy::require(self::agencyAdmin($c));
            $ag = P3::qStr($q, 'agency_id');
            Policy::require($ag === null || $ag === $c->agency);
            $rows = $this->db()->all("SELECT * FROM agency_messages WHERE agency_id = ? ORDER BY created_at, id LIMIT $limit", [$c->agency]);
        }
        return array_map([self::class, 'msgDto'], $rows);
    }

    private function insertMsg(Db $d, Ctx $c, string $agency, string $side, string $title, string $body, ?string $broadcast): array
    {
        $r = $d->one(
            'INSERT INTO agency_messages (id, agency_id, from_uid, from_name, from_side, title, body, broadcast_id, read_by_hq, read_by_agency, created_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) RETURNING *',
            [P3::newId(10), $agency, $c->uid, $c->name(), $side, $title, $body, $broadcast, $side === 'hq', $side === 'agency', $this->now()]
        );
        RtEvents::publish($d, 'agency:' . $agency, 'agency_message_created', $r['id']);
        return $r;
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function sendMessage(Ctx $c, array $b): array
    {
        Json::only($b, ['agency_id', 'title', 'body']);
        $title = (string)P3::str($b, 'title', 200, '');
        $body = (string)P3::str($b, 'body', 8000, null, 1);
        if ($c->isHq()) {
            $ag = P3::id($b['agency_id'] ?? null, 'agency_id');
            if ($this->db()->value('SELECT 1 FROM agencies WHERE id = ?', [$ag]) === null) {
                throw P3::notFound('Acente bulunamadı.');
            }
            $side = 'hq';
        } else {
            Policy::require(self::agencyAdmin($c));
            $ag = (string)$c->agency;
            Policy::require(!isset($b['agency_id']) || $b['agency_id'] === $ag);
            $side = 'agency';
        }
        $r = $this->db()->tx(fn(Db $d) => $this->insertMsg($d, $c, $ag, $side, $title, $body, null));
        if ($side === 'hq') {
            $this->s->audit()->record($c->actor(), 'message_send', 'agency', $ag, ['agency_count' => 1, 'title' => $title]);
        }
        return self::msgDto($r);
    }

    /** Toplu mesaj: her acenteye bir kayıt, ortak broadcast_id; tek işlem. @param array<string,mixed> $b @return array{broadcast_id:string,count:int} */
    public function broadcast(Ctx $c, array $b): array
    {
        Policy::require($c->isHq());
        Json::only($b, ['agency_ids', 'title', 'body']);
        $ids = $b['agency_ids'] ?? null;
        if (!is_array($ids) || !array_is_list($ids) || count($ids) > 2000) {
            throw P3::bad('agency_ids dizi olmalı.');
        }
        $ids = array_values(array_unique(array_map(static fn($x) => P3::id($x, 'agency_ids'), $ids)));
        $title = (string)P3::str($b, 'title', 200, '');
        $body = (string)P3::str($b, 'body', 8000, null, 1);
        if ($ids === []) {
            return ['broadcast_id' => '', 'count' => 0];
        }
        $bid = P3::newId(10);
        $n = $this->db()->tx(function (Db $d) use ($c, $ids, $title, $body, $bid): int {
            $known = array_column($d->all('SELECT id FROM agencies WHERE id = ANY(?::text[])', ['{' . implode(',', $ids) . '}']), 'id');
            foreach ($known as $ag) {
                $this->insertMsg($d, $c, (string)$ag, 'hq', $title, $body, $bid);
            }
            return count($known);
        });
        $this->s->audit()->record($c->actor(), 'message_send', 'broadcast', $bid, ['agency_count' => $n, 'title' => $title, 'broadcast_id' => $bid]);
        return ['broadcast_id' => $bid, 'count' => $n];
    }

    /** Okundu: merkez acenteden gelenleri, acente merkezden gelenleri. @param array<string,mixed> $b */
    public function markRead(Ctx $c, array $b): int
    {
        Json::only($b, ['ids']);
        $ids = $b['ids'] ?? null;
        if (!is_array($ids) || !array_is_list($ids) || count($ids) > 2000) {
            throw P3::bad('ids dizi olmalı.');
        }
        $arr = '{' . implode(',', array_map(static fn($x) => P3::id($x, 'ids'), $ids)) . '}';
        if ($c->isHq()) {
            return $this->db()->exec("UPDATE agency_messages SET read_by_hq = true WHERE id = ANY(?::text[]) AND from_side = 'agency' AND NOT read_by_hq", [$arr]);
        }
        Policy::require(self::agencyAdmin($c));
        return $this->db()->exec("UPDATE agency_messages SET read_by_agency = true WHERE id = ANY(?::text[]) AND agency_id = ? AND from_side = 'hq' AND NOT read_by_agency", [$arr, $c->agency]);
    }

    public function deleteMessage(Ctx $c, string $id): void
    {
        Policy::require($c->isSuper());
        if ($this->db()->exec('DELETE FROM agency_messages WHERE id = ?', [$id]) === 0) {
            throw P3::notFound('Mesaj bulunamadı.');
        }
    }

    // ------------------------------------------------------------------ şikâyetler (yazma: Hatim modülü POST /v1/reports; S okur/siler)
    /** @return list<array<string,mixed>> */
    public function reports(Ctx $c, Request $q): array
    {
        Policy::require($c->isSuper());
        $t = P3::qStr($q, 'target_id');
        $rows = $this->db()->all('SELECT * FROM reports WHERE (?::text IS NULL OR target_id = ?) ORDER BY created_at DESC LIMIT 500', [$t, $t]);
        return array_map(static fn($r) => [
            'id' => $r['id'], 'type' => $r['type'], 'target_id' => $r['target_id'], 'target_name' => $r['target_name'] ?? '',
            'target_owner_uid' => $r['target_owner_uid'] ?? '', 'reason' => $r['reason'], 'note' => $r['note'] ?? '',
            'reporter_uid' => $r['reporter_uid'], 'created_at' => Db::iso($r['created_at']),
        ], $rows);
    }

    /** Tek şikâyet ya da ?target_id ile o hedefin tüm şikâyetleri (kapatma). */
    public function deleteReports(Ctx $c, ?string $id, ?string $target): int
    {
        Policy::require($c->isSuper());
        $n = $id !== null
            ? $this->db()->exec('DELETE FROM reports WHERE id = ?', [$id])
            : $this->db()->exec('DELETE FROM reports WHERE target_id = ?', [(string)$target]);
        $this->s->audit()->record($c->actor(), 'report_dismiss', 'report', $id ?? (string)$target, ['count' => $n]);
        return $n;
    }

    // ------------------------------------------------------------------ hesap silme talepleri
    /** @param array<string,mixed> $r @return array<string,mixed> */
    private static function delDto(array $r): array
    {
        return ['uid' => $r['user_id'], 'user_name' => $r['user_name'], 'user_type' => $r['user_type'], 'agency_id' => $r['agency_id'] ?? '',
            'login_id' => $r['login_id'] ?? '', 'source' => $r['source'], 'created_at' => Db::iso($r['created_at'])];
    }

    /** @return array<string,mixed>|null */
    public function myDeletionRequest(Ctx $c): ?array
    {
        $r = $this->db()->one('SELECT * FROM deletion_requests WHERE user_id = ?', [$c->uid]);
        return $r === null ? null : self::delDto($r);
    }

    /** Talep: acenteye bağlı (sosyal olmayan) hesap kendi adına; ad/rol/acente sunucudan. @return array<string,mixed> */
    public function requestDeletion(Ctx $c): array
    {
        Policy::require(!$c->isSocial(), 'Bireysel hesabınızı uygulamadan doğrudan silebilirsiniz.');
        $this->db()->exec(
            'INSERT INTO deletion_requests (user_id, user_name, user_type, agency_id, login_id, source, created_at)
             VALUES (?, ?, ?, ?, ?, \'app\', ?) ON CONFLICT (user_id) DO NOTHING',
            [$c->uid, mb_substr($c->name(), 0, 60), $c->role, $c->agency, $c->user['login_id'] ?? null, $this->now()]
        );
        return (array)$this->myDeletionRequest($c);
    }

    public function withdrawDeletion(Ctx $c): void
    {
        $this->db()->exec('DELETE FROM deletion_requests WHERE user_id = ?', [$c->uid]);
    }

    /** @return list<array<string,mixed>> */
    public function deletionRequests(Ctx $c): array
    {
        Policy::require($c->isGlobal() || $c->role === 'destek');
        return array_map([self::class, 'delDto'], $this->db()->all('SELECT * FROM deletion_requests ORDER BY created_at DESC LIMIT 1000'));
    }

    public function closeDeletion(Ctx $c, string $uid): void
    {
        Policy::require($c->isGlobal() || $c->role === 'destek');
        if ($this->db()->exec('DELETE FROM deletion_requests WHERE user_id = ?', [$uid]) === 0) {
            throw P3::notFound('Talep bulunamadı.');
        }
        $this->s->audit()->record($c->actor(), 'deletion_request_close', 'user', $uid);
    }

    // ------------------------------------------------------------------ denetim kaydı
    /** ?action ?actor_uid ?target_type ?target_id ?from ?to ?before_id ?limit (S). @return list<array<string,mixed>> */
    public function auditLogs(Ctx $c, Request $q): array
    {
        Policy::require($c->isSuper());
        $w = ['true'];
        $p = [];
        foreach (['action', 'actor_uid', 'target_type', 'target_id'] as $k) {
            $v = P3::qStr($q, $k);
            if ($v !== null) {
                $w[] = "$k = ?";
                $p[] = $v;
            }
        }
        foreach (['from' => '>=', 'to' => '<'] as $k => $op) {
            $t = P3::qTime($q, $k);
            if ($t !== null) {
                $w[] = "created_at $op ?";
                $p[] = $t;
            }
        }
        $before = P3::qStr($q, 'before_id');
        if ($before !== null) {
            if (!ctype_digit($before)) {
                throw P3::bad('Geçersiz before_id.');
            }
            $w[] = 'id < ?';
            $p[] = (int)$before;
        }
        $limit = P3::limit($q, 200, 1000);
        $rows = $this->db()->all('SELECT * FROM audit_logs WHERE ' . implode(' AND ', $w) . " ORDER BY id DESC LIMIT $limit", $p);
        return array_map(static fn($r) => [
            'id' => (string)$r['id'], 'actor_uid' => $r['actor_uid'] ?? '', 'actor_name' => $r['actor_name'] ?? '', 'actor_role' => $r['actor_role'] ?? '',
            'action' => $r['action'], 'target_type' => $r['target_type'] ?? '', 'target_id' => $r['target_id'] ?? '',
            'target_name' => $r['target_name'] ?? '', 'status' => $r['status'],
            'details' => json_decode((string)$r['details'], true) ?: new \stdClass(),
            'created_at' => Db::iso($r['created_at']), 'finished_at' => Db::iso($r['finished_at']),
        ], $rows);
    }

    /** İstemci kaynaklı denetim kaydı (personel yalnız kendi adına; kurallar audit_logs create). @param array<string,mixed> $b */
    public function writeAudit(Ctx $c, array $b): void
    {
        Policy::require($c->isStaff());
        Json::only($b, ['action', 'target_type', 'target_id', 'target_name', 'details']);
        $action = (string)P3::str($b, 'action', 80, null, 1);
        if (preg_match('/^[a-z][a-z0-9_]{0,79}$/D', $action) !== 1) {
            throw P3::bad('Geçersiz action.');
        }
        $details = $b['details'] ?? [];
        if (!is_array($details) || strlen((string)json_encode($details)) > 4000) {
            throw P3::bad('details nesne olmalı (≤ 4 KB).');
        }
        $name = P3::str($b, 'target_name', 200, '');
        if ($name !== '') {
            $details['target_name'] = $name;
        }
        $this->s->throttle('audit_write:' . $c->uid, 300, 600);
        $this->s->audit()->record($c->actor(), $action, (string)P3::str($b, 'target_type', 60, ''), (string)P3::str($b, 'target_id', 200, ''), $details);
    }

    // ------------------------------------------------------------------ analiz (S, G, Mu)
    /** Sayımlar ve günlük esnaf toplamları (istemci hesapları yerine SQL). ?from ?to @return array<string,mixed> */
    public function analytics(Ctx $c, Request $q): array
    {
        Policy::require($c->isGlobal() || $c->role === 'muhasebe');
        $d = $this->db();
        $to = P3::qTime($q, 'to') ?? Db::ts($this->s->clock->now() + 1);
        $from = P3::qTime($q, 'from') ?? Db::ts($this->s->clock->now() - 30 * 86400);
        $users = [];
        foreach ($d->all('SELECT user_type, count(*)::int AS n FROM users WHERE deleted_at IS NULL GROUP BY user_type') as $r) {
            $users[$r['user_type']] = (int)$r['n'];
        }
        $tx = $d->one(
            "SELECT count(*)::int AS n, COALESCE(sum(amount_gross), 0) AS gross, COALESCE(sum(amount_net), 0) AS net,
                    COALESCE(sum(discount_amount), 0) AS discount, COALESCE(sum(coupon_discount), 0) AS coupon,
                    COALESCE(round(sum(amount_net * commission_percent / 100), 2), 0) AS commission,
                    COALESCE(sum(points_earned), 0)::bigint AS earned, COALESCE(sum(points_spent), 0)::bigint AS spent,
                    count(DISTINCT guest_uid)::int AS guests, count(DISTINCT shop_id)::int AS shops
               FROM shop_transactions WHERE status = 'ok' AND created_at >= ? AND created_at < ?",
            [$from, $to]
        );
        $daily = $d->all(
            "SELECT to_char(date_trunc('day', created_at AT TIME ZONE '+03'), 'YYYY-MM-DD') AS day, count(*)::int AS n,
                    sum(amount_net) AS net, round(sum(amount_net * commission_percent / 100), 2) AS commission
               FROM shop_transactions WHERE status = 'ok' AND created_at >= ? AND created_at < ?
              GROUP BY 1 ORDER BY 1",
            [$from, $to]
        );
        $topShops = $d->all(
            "SELECT shop_id, max(shop_name) AS shop_name, count(*)::int AS n, sum(amount_net) AS net
               FROM shop_transactions WHERE status = 'ok' AND created_at >= ? AND created_at < ?
              GROUP BY shop_id ORDER BY sum(amount_net) DESC LIMIT 20",
            [$from, $to]
        );
        return [
            'from' => Db::iso($from), 'to' => Db::iso($to),
            'users_by_type' => $users === [] ? new \stdClass() : $users,
            'agencies' => (int)$d->value('SELECT count(*) FROM agencies'),
            'shops' => (int)$d->value('SELECT count(*) FROM shops'),
            'active_shops' => (int)$d->value('SELECT count(*) FROM shops WHERE is_active'),
            'users_total' => array_sum($users),
            'active_24h' => (int)$d->value('SELECT count(*) FROM users WHERE deleted_at IS NULL AND last_active_at >= ?', [Db::ts($this->s->clock->now() - 86400)]),
            'open_agency_messages' => (int)$d->value("SELECT count(*) FROM agency_messages WHERE from_side = 'agency' AND NOT read_by_hq"),
            'transactions' => [
                'count' => (int)$tx['n'], 'gross' => P3::num($tx['gross']), 'net' => P3::num($tx['net']),
                'discount' => P3::num($tx['discount']), 'coupon' => P3::num($tx['coupon']), 'commission' => P3::num($tx['commission']),
                'points_earned' => (int)$tx['earned'], 'points_spent' => (int)$tx['spent'],
                'unique_guests' => (int)$tx['guests'], 'unique_shops' => (int)$tx['shops'],
            ],
            'daily' => array_map(static fn($r) => ['day' => $r['day'], 'count' => (int)$r['n'], 'net' => P3::num($r['net']), 'commission' => P3::num($r['commission'])], $daily),
            'top_shops' => array_map(static fn($r) => ['shop_id' => $r['shop_id'], 'shop_name' => $r['shop_name'] ?? '', 'count' => (int)$r['n'], 'net' => P3::num($r['net'])], $topShops),
        ];
    }

    // ------------------------------------------------------------------ personel (S)
    public const STAFF_TYPES = ['super_admin', 'destek', 'muhasebe'];
    public const EDITABLE_STAFF = ['destek', 'muhasebe'];

    /** @return list<array<string,mixed>> */
    public function staff(Ctx $c): array
    {
        Policy::require($c->isSuper());
        $rows = $this->db()->all(
            "SELECT id, login_id, user_type, user_name, user_tel, disabled, last_active_at, created_at FROM users
              WHERE deleted_at IS NULL AND user_type = ANY(?::text[])
              ORDER BY array_position(?::text[], user_type), lower(user_name)",
            ['{' . implode(',', self::STAFF_TYPES) . '}', '{' . implode(',', self::STAFF_TYPES) . '}']
        );
        return array_map(static fn($r) => [
            'id' => $r['id'], 'login_id' => $r['login_id'] ?? '', 'user_type' => $r['user_type'], 'user_name' => $r['user_name'],
            'user_tel' => $r['user_tel'] ?? '', 'disabled' => $r['disabled'] === true,
            'last_active_at' => Db::iso($r['last_active_at']), 'created_at' => Db::iso($r['created_at']),
        ], $rows);
    }

    /** destek <-> muhasebe rol değişimi (yakın zamanlı giriş gerekir; geçmiş staff_changes'e). @param array<string,mixed> $b @return array<string,mixed> */
    public function changeStaffRole(Ctx $c, string $uid, array $b): array
    {
        Policy::require($c->isSuper());
        Json::only($b, ['user_type']);
        $to = $b['user_type'] ?? null;
        if (!in_array($to, self::EDITABLE_STAFF, true)) {
            throw P3::bad('Rol destek ya da muhasebe olmalı.');
        }
        Policy::require($uid !== $c->uid, 'Kendi rolünüzü değiştiremezsiniz.');
        $aid = $this->s->audit()->start($c->actor(), 'role_change', 'user', $uid, '', ['to' => $to]);
        try {
            $from = $this->db()->tx(function (Db $d) use ($uid, $to, $c): string {
                $u = $d->one('SELECT user_type FROM users WHERE id = ? AND deleted_at IS NULL FOR UPDATE', [$uid]);
                if ($u === null || !in_array($u['user_type'], self::EDITABLE_STAFF, true)) {
                    throw P3::notFound('Personel bulunamadı.');
                }
                if ($u['user_type'] !== $to) {
                    $d->exec('UPDATE users SET user_type = ?, updated_at = ? WHERE id = ?', [$to, $this->now(), $uid]);
                    $d->exec('INSERT INTO staff_changes (user_id, from_type, to_type, changed_by, created_at) VALUES (?, ?, ?, ?, ?)',
                        [$uid, $u['user_type'], $to, $c->uid, $this->now()]);
                }
                return (string)$u['user_type'];
            });
            $this->s->audit()->finish($aid, ['status' => 'ok', 'details' => ['from' => $from, 'to' => $to]]);
        } catch (\Throwable $e) {
            $this->s->audit()->finish($aid, ['status' => 'failed', 'details' => ['error' => $e instanceof ApiException ? $e->errorCode : 'error']]);
            throw $e;
        }
        return ['id' => $uid, 'from' => $from, 'user_type' => $to];
    }

    /** @return list<array<string,mixed>> */
    public function staffChanges(Ctx $c, string $uid): array
    {
        Policy::require($c->isSuper());
        return array_map(static fn($r) => ['from_type' => $r['from_type'] ?? '', 'to_type' => $r['to_type'], 'changed_by' => $r['changed_by'] ?? '',
            'created_at' => Db::iso($r['created_at'])], $this->db()->all('SELECT * FROM staff_changes WHERE user_id = ? ORDER BY id DESC LIMIT 100', [$uid]));
    }
}
