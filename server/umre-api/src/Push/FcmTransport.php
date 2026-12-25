<?php
declare(strict_types=1);

namespace UmreApi\Push;

use UmreApi\TokenProvider;

/**
 * FCM HTTP v1 (`projects/<id>/messages:send`). Toplu uç olmadığı için istekler `curl_multi`
 * ile [batch]'er paralel gider. Erişim jetonu servis hesabından (`firebase.messaging` kapsamı).
 */
final class FcmTransport implements PushTransport
{
    public const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

    public function __construct(
        private string $projectId,
        private TokenProvider $tokens,
        private int $batch = 50,
        private int $timeout = 15
    ) {
    }

    public function send(array $messages): array
    {
        $out = [];
        $url = 'https://fcm.googleapis.com/v1/projects/' . rawurlencode($this->projectId) . '/messages:send';
        $auth = 'Authorization: Bearer ' . $this->tokens->token();
        foreach (array_chunk($messages, max(1, $this->batch)) as $chunk) {
            $mh = curl_multi_init();
            $handles = [];
            foreach ($chunk as $i => $m) {
                $h = curl_init($url);
                curl_setopt_array($h, [
                    CURLOPT_POST => true,
                    CURLOPT_RETURNTRANSFER => true,
                    CURLOPT_TIMEOUT => $this->timeout,
                    CURLOPT_HTTPHEADER => [$auth, 'Content-Type: application/json; charset=utf-8'],
                    CURLOPT_POSTFIELDS => json_encode(['message' => $m], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES),
                ]);
                curl_multi_add_handle($mh, $h);
                $handles[$i] = $h;
            }
            do {
                $st = curl_multi_exec($mh, $running);
                if ($running > 0) {
                    curl_multi_select($mh, 1.0);
                }
            } while ($running > 0 && $st === CURLM_OK);
            foreach ($handles as $h) {
                $code = (int)curl_getinfo($h, CURLINFO_RESPONSE_CODE);
                $body = (string)curl_multi_getcontent($h);
                $err = curl_error($h);
                $out[] = self::classify($code, $body, $err);
                curl_multi_remove_handle($mh, $h);
                curl_close($h);
            }
            curl_multi_close($mh);
        }
        return $out;
    }

    /** @return array{ok:bool,invalid:bool,retry:bool,error:?string} */
    public static function classify(int $code, string $body, string $curlError = ''): array
    {
        if ($code === 200) {
            return ['ok' => true, 'invalid' => false, 'retry' => false, 'error' => null];
        }
        if ($code === 0) {
            return ['ok' => false, 'invalid' => false, 'retry' => true, 'error' => 'ağ: ' . mb_substr($curlError, 0, 200)];
        }
        $j = json_decode($body, true);
        $status = is_array($j) ? (string)($j['error']['status'] ?? '') : '';
        $msg = is_array($j) ? (string)($j['error']['message'] ?? '') : '';
        $fcm = '';
        foreach ((is_array($j) ? (array)($j['error']['details'] ?? []) : []) as $d) {
            if (is_array($d) && isset($d['errorCode'])) {
                $fcm = (string)$d['errorCode'];
            }
        }
        $error = trim("$code $status $fcm " . mb_substr($msg, 0, 200));
        // Uygulama kaldırıldı / jeton yenilendi: cihaz kapatılır.
        $invalid = $fcm === 'UNREGISTERED' || $code === 404
            || ($fcm === 'INVALID_ARGUMENT' || $status === 'INVALID_ARGUMENT') && stripos($msg, 'registration token') !== false;
        $retry = !$invalid && ($code === 429 || $code >= 500 || $code === 401);
        return ['ok' => false, 'invalid' => $invalid, 'retry' => $retry, 'error' => $error];
    }
}
