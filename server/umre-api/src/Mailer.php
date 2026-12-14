<?php
declare(strict_types=1);

namespace UmreApi;

/** E-posta gönderici arayüzü (testlerde sahtesi kullanılır). */
interface Mailer
{
    /** @throws \RuntimeException gönderilemezse (mesaj parolasız, kuyruğa 'hata' olarak yazılır) */
    public function send(string $to, string $toName, string $subject, string $body): void;
}
