<?php
declare(strict_types=1);

namespace UmreApi\Auth;

use UmreApi\Db;

/**
 * Kullanıcı başına erişim jetonu kuşağı (auth_user_state.token_gen). JWT'deki 'gen' bundan küçükse
 * jeton reddedilir (token_revoked). Satır yoksa kuşak 1'dir.
 * Artırılan yerler: şifre/PIN değişimi, "tüm oturumlardan çık", hesap kapatma, personel rol
 * değişimi (P1 /admin/staff).
 */
final class AuthState
{
    public function __construct(private Db $db)
    {
    }

    public function gen(string $uid): int
    {
        $g = $this->db->value('SELECT token_gen FROM auth_user_state WHERE user_id = ?', [$uid]);
        return $g === null ? 1 : (int)$g;
    }

    /** Kuşağı bir artırır; tüm açık erişim jetonları geçersizleşir. @return int yeni kuşak */
    public function bump(string $uid): int
    {
        return (int)$this->db->value(
            'INSERT INTO auth_user_state (user_id, token_gen) VALUES (?, 2)
             ON CONFLICT (user_id) DO UPDATE SET token_gen = auth_user_state.token_gen + 1 RETURNING token_gen',
            [$uid]
        );
    }
}
