<?php
declare(strict_types=1);

namespace UmreApi\Migration;

use UmreApi\Auth\PgAccounts;
use UmreApi\Modules\Users\IlkSifreler;
use UmreApi\Secrets;
use UmreApi\Services;

/**
 * Taşıma sonrası giriş yolu olmayan hesaplara (PIN/şifre özeti de sosyal kimlik de yok: eski TC=şifre,
 * Firebase kimlik modu) yeni PIN/şifre üretir (docs/POSTGRES_GECIS.md §6.2). Kullanıcı ID yoksa
 * ayrılır, özet `must_change` ile yazılır (ilk girişte değiştirilir), düz metin yalnız şifreli
 * `ilk_sifreler`e gider: acente admini uygulamada Yönetici Paneli › İlk Şifreler'den görür ve dağıtır (30 gün).
 * Bireysel (Google/Apple) hesaplar dokunulmaz: ilk girişte `sub` ile eşleşir.
 */
final class SecretIssuer
{
    public function __construct(private Services $s)
    {
    }

    /** @return list<array{uid:string,login_id:string,user_type:string,agency_id:?string}> */
    public function pending(): array
    {
        return $this->s->db()->all(
            "SELECT u.id AS uid, COALESCE(u.login_id, '') AS login_id, u.user_type, u.agency_id FROM users u
              WHERE u.deleted_at IS NULL AND NOT u.disabled AND u.account_kind = 'standart'
                AND NOT EXISTS (SELECT 1 FROM auth_secrets s WHERE s.user_id = u.id)
                AND NOT EXISTS (SELECT 1 FROM auth_identities i WHERE i.user_id = u.id)
              ORDER BY u.agency_id NULLS FIRST, u.user_type, u.id"
        );
    }

    /** @return list<array{uid:string,login_id:string,user_type:string,agency_id:?string}> üretilenler (düz metin dönmez) */
    public function issue(?string $onlyAgency = null): array
    {
        $acc = $this->s->accounts();
        $ilk = new IlkSifreler($this->s);
        $done = [];
        foreach ($this->pending() as $u) {
            if ($onlyAgency !== null && $u['agency_id'] !== $onlyAgency) {
                continue;
            }
            $lid = $acc->ensureLoginId($u['uid']);
            $kind = PgAccounts::kindFor($u['user_type']);
            $secret = $kind === 'pin' ? Secrets::pin() : Secrets::password(10);
            $this->s->db()->tx(function () use ($acc, $ilk, $u, $kind, $secret, $lid): void {
                $acc->storeSecret($u['uid'], $kind, $secret, null, true);
                $ilk->put($this->s->db(), $u['uid'], $u['agency_id'], $u['user_type'], $lid, $secret);
            });
            $done[] = ['uid' => $u['uid'], 'login_id' => $lid, 'user_type' => $u['user_type'], 'agency_id' => $u['agency_id']];
        }
        return $done;
    }
}
