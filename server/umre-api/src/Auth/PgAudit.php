<?php
declare(strict_types=1);

namespace UmreApi\Auth;

use UmreApi\AuditSink;
use UmreApi\Clock;
use UmreApi\Db;
use UmreApi\UpstreamException;

/**
 * audit_logs (PostgreSQL). Tablo tetikleyicisi yalnız ekleme ve 'started' kaydın sonucunu
 * (status, details, finished_at) işlemeye izin verir: hedef kimliği sonradan DEĞİŞMEZ; bilinmiyorsa
 * details içine yazılır.
 */
final class PgAudit implements AuditSink
{
    private const STATUSES = ['started', 'ok', 'failed'];

    public function __construct(private Db $db, private Clock $clock, private ?string $ipHash = null)
    {
    }

    public function withIp(?string $ipHash): self
    {
        return new self($this->db, $this->clock, $ipHash);
    }

    public function start(array $actor, string $action, string $targetType, string $targetId, string $targetName, array $details = []): string
    {
        try {
            return (string)$this->db->value(
                'INSERT INTO audit_logs (actor_uid, actor_name, actor_role, action, target_type, target_id, target_name, status, details, ip_hash, created_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, \'started\', ?::jsonb, ?, ?) RETURNING id',
                [$actor['uid'] ?: null, $actor['name'], $actor['role'], $action, $targetType, $targetId === '' ? null : $targetId,
                 $targetName === '' ? null : $targetName, self::json($details), $this->ipHash, Db::ts($this->clock->now())]
            );
        } catch (\Throwable $e) {
            error_log('audit_logs yazılamadı, işlem durduruldu (' . $action . '): ' . $e->getMessage());
            throw new UpstreamException('Denetim kaydı yazılamadı.');
        }
    }

    /** Tek adımlık (sonucu belli) kayıt; yazılamazsa yalnız log. @param array<string,mixed> $details */
    public function record(array $actor, string $action, string $targetType, string $targetId, array $details = [], string $status = 'ok'): void
    {
        try {
            $this->db->exec(
                'INSERT INTO audit_logs (actor_uid, actor_name, actor_role, action, target_type, target_id, status, details, ip_hash, created_at, finished_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?::jsonb, ?, ?, ?)',
                [$actor['uid'] ?: null, $actor['name'], $actor['role'], $action, $targetType, $targetId === '' ? null : $targetId,
                 $status, self::json($details), $this->ipHash, Db::ts($this->clock->now()), Db::ts($this->clock->now())]
            );
        } catch (\Throwable $e) {
            error_log('audit_logs yazılamadı (' . $action . '): ' . $e->getMessage());
        }
    }

    public function finish(string $id, array $fields): void
    {
        $status = $fields['status'] ?? 'ok';
        if (!in_array($status, self::STATUSES, true)) {
            $status = 'failed';
        }
        $details = isset($fields['details']) && is_array($fields['details']) ? self::json($fields['details']) : null;
        try {
            $this->db->exec(
                'UPDATE audit_logs SET status = ?, details = COALESCE(?::jsonb, details), finished_at = ? WHERE id = ?',
                [$status, $details, Db::ts($this->clock->now()), (int)$id]
            );
        } catch (\Throwable $e) {
            error_log('audit_logs sonucu yazılamadı (' . $id . '): ' . $e->getMessage());
        }
    }

    /** @param array<string,mixed> $v */
    private static function json(array $v): string
    {
        return json_encode($v === [] ? new \stdClass() : $v, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES) ?: '{}';
    }
}
