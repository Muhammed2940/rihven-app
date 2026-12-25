<?php
declare(strict_types=1);

namespace UmreApi;

/** Denetim kaydı yazıcısı: Firestore (Audit) ya da PostgreSQL (Auth\PgAudit). */
interface AuditSink
{
    /**
     * İşlemden ÖNCE yazılır; yazılamazsa istisna yükselir ve işlem YAPILMAZ.
     * @param array{uid:string,name:string,role:string} $actor
     * @param array<string,mixed> $details gizli bilgi (PIN/şifre) ASLA konmaz
     * @return string kayıt id'si
     */
    public function start(array $actor, string $action, string $targetType, string $targetId, string $targetName, array $details = []): string;

    /** Sonuç (en iyi çaba). @param array<string,mixed> $fields status, details */
    public function finish(string $id, array $fields): void;
}
