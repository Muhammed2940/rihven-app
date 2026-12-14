<?php
declare(strict_types=1);

namespace UmreApi;

final class Response
{
    /**
     * @param array<string,mixed> $body
     * @param array<string,string> $headers
     */
    public function __construct(
        public readonly int $status,
        public readonly array $body,
        public readonly array $headers = [],
        /** Doluysa JSON yerine bu ham gövde (ör. dosya indirme) gönderilir; Content-Type başlıkla verilir. */
        public readonly ?string $raw = null
    ) {
    }

    public function send(): void
    {
        http_response_code($this->status);
        if ($this->status === 204) {
            foreach ($this->headers as $k => $v) {
                header($k . ': ' . $v);
            }
            return;
        }
        header('Content-Type: application/json; charset=utf-8');
        header('Cache-Control: no-store');
        header('X-Content-Type-Options: nosniff');
        foreach ($this->headers as $k => $v) {
            header($k . ': ' . $v);
        }
        if ($this->raw !== null) {
            echo $this->raw;
            return;
        }
        echo json_encode($this->body, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    }
}
