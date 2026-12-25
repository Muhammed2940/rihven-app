<?php
declare(strict_types=1);

namespace UmreApi\Push;

/** Push sağlayıcısına gönderim (FCM HTTP v1; testte sahte). */
interface PushTransport
{
    /**
     * Her öğe FCM v1 `message` gövdesidir (token, topic ya da condition içerir).
     * Sonuç aynı sırada: ok (gitti), invalid (jeton geçersiz: cihaz kapatılmalı),
     * retry (geçici hata: sonra yeniden denenebilir), error (açıklama).
     * @param list<array<string,mixed>> $messages
     * @return list<array{ok:bool,invalid:bool,retry:bool,error:?string}>
     */
    public function send(array $messages): array;
}
