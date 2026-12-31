<?php
declare(strict_types=1);

namespace UmreApi;

/**
 * Bağımlılıksız SMTP istemcisi: stream_socket_client, STARTTLS ('tls') ya da örtük SSL ('ssl'),
 * AUTH LOGIN, UTF-8 konu (RFC 2047), gövde quoted-printable, satır başı nokta kaçışı,
 * başlıklarda CR/LF/NUL temizliği (başlık enjeksiyonu).
 */
final class SmtpMailer implements Mailer
{
    /** @var resource|null */
    private $fp = null;

    /** @param array<string,mixed> $smtp host, port, secure (tls|ssl), user, pass, from, from_name */
    public function __construct(private array $smtp)
    {
    }

    public function send(string $to, string $toName, string $subject, string $body): void
    {
        $from = (string)($this->smtp['from'] ?? '');
        $msg = self::buildMessage($from, (string)($this->smtp['from_name'] ?? ''), $to, $toName, $subject, $body);
        $this->sendRaw($from, [$to], $msg);
    }

    /**
     * Hazır bir iletiyi (başlıklar + gövde, CRLF) verilen alıcılara gönderir.
     * secure: 'ssl' (465), 'tls' (STARTTLS) ya da 'none' (yalnız sunucu içi, ör. 127.0.0.1:25).
     * @param list<string> $rcpts
     */
    public function sendRaw(string $from, array $rcpts, string $msg): void
    {
        if ($rcpts === []) {
            throw new \RuntimeException('SMTP: alıcı yok.');
        }
        $host = (string)($this->smtp['host'] ?? '');
        if ($host === '' || preg_match('/^[A-Za-z0-9.-]+$/D', $host) !== 1) {
            throw new \RuntimeException('SMTP sunucusu yapılandırılmamış.');
        }
        $secure = (string)($this->smtp['secure'] ?? 'tls');
        $port = (int)($this->smtp['port'] ?? ($secure === 'ssl' ? 465 : 587));
        $this->connect(($secure === 'ssl' ? 'ssl://' : 'tcp://') . $host . ':' . $port, $host);
        try {
            $this->expect([220]);
            $ehlo = $this->ehloName($from);
            $this->cmd('EHLO ' . $ehlo, [250]);
            if ($secure === 'tls') {
                $this->cmd('STARTTLS', [220]);
                if (!@stream_socket_enable_crypto($this->fp, true, STREAM_CRYPTO_METHOD_TLS_CLIENT)) {
                    throw new \RuntimeException('SMTP: TLS başlatılamadı.');
                }
                $this->cmd('EHLO ' . $ehlo, [250]);
            }
            $user = (string)($this->smtp['user'] ?? '');
            if ($user !== '') {
                $this->cmd('AUTH LOGIN', [334]);
                $this->cmd(base64_encode($user), [334], true);
                $this->cmd(base64_encode((string)($this->smtp['pass'] ?? '')), [235], true);
            }
            $this->cmd('MAIL FROM:<' . self::addr($from) . '>', [250]);
            foreach ($rcpts as $to) {
                $this->cmd('RCPT TO:<' . self::addr($to) . '>', [250, 251]);
            }
            $this->cmd('DATA', [354]);
            $this->write(self::dotStuff($msg) . "\r\n.\r\n");
            $this->expect([250]);
            $this->cmd('QUIT', [221, 250], false, true);
        } finally {
            if (is_resource($this->fp)) {
                fclose($this->fp);
            }
            $this->fp = null;
        }
    }

    // ------------------------------------------------------------ ileti oluşturma (saf; test edilir)

    /** Adres: e-posta biçimi şart; CR/LF/boşluk/<> içeremez. Aksi hâlde istisna. */
    public static function addr(string $a): string
    {
        $a = trim($a);
        if (preg_match('/[\x00-\x20<>,;"\\\\]/', $a) === 1 || filter_var($a, FILTER_VALIDATE_EMAIL) === false) {
            throw new \RuntimeException('Geçersiz e-posta adresi.');
        }
        return $a;
    }

    /** Başlık değeri: CR/LF/NUL ve diğer denetim karakterleri atılır. */
    public static function headerValue(string $s): string
    {
        return trim(preg_replace('/[\x00-\x1F\x7F]+|\x{0085}|\x{2028}|\x{2029}/u', ' ', $s) ?? '');
    }

    /** RFC 2047 "encoded-word" (B kodlaması), UTF-8 karakter sınırlarında bölünür. ASCII ise olduğu gibi. */
    public static function encodeWord(string $s): string
    {
        $s = self::headerValue($s);
        if ($s === '' || preg_match('/^[\x20-\x7E]*$/D', $s) === 1) {
            return $s;
        }
        $parts = [];
        $cur = '';
        foreach (preg_split('//u', $s, -1, PREG_SPLIT_NO_EMPTY) ?: [] as $ch) {
            if (strlen($cur) + strlen($ch) > 42) {
                $parts[] = $cur;
                $cur = '';
            }
            $cur .= $ch;
        }
        if ($cur !== '') {
            $parts[] = $cur;
        }
        return implode("\r\n ", array_map(static fn(string $p) => '=?UTF-8?B?' . base64_encode($p) . '?=', $parts));
    }

    /** Görünen ad + adres: "Ad" <adres>; ad ASCII olmayansa kodlanır, ASCII ise tırnak içine alınır. */
    public static function mailbox(string $name, string $addr): string
    {
        $name = self::headerValue($name);
        if ($name === '') {
            return '<' . self::addr($addr) . '>';
        }
        $enc = self::encodeWord($name);
        if ($enc === $name) {
            $enc = '"' . str_replace(['\\', '"'], ['\\\\', '\\"'], $name) . '"';
        }
        return $enc . ' <' . self::addr($addr) . '>';
    }

    public static function buildMessage(string $from, string $fromName, string $to, string $toName, string $subject, string $body, ?int $time = null): string
    {
        $domain = substr(strrchr(self::addr($from), '@') ?: '@localhost', 1);
        $body = str_replace(["\r\n", "\r"], "\n", $body);
        $body = str_replace("\n", "\r\n", str_replace("\0", '', $body));
        $headers = [
            'Date: ' . date('r', $time ?? time()),
            'From: ' . self::mailbox($fromName, $from),
            'To: ' . self::mailbox($toName, $to),
            'Subject: ' . self::encodeWord($subject),
            'Message-ID: <' . bin2hex(random_bytes(12)) . '@' . $domain . '>',
            'MIME-Version: 1.0',
            'Content-Type: text/plain; charset=UTF-8',
            'Content-Transfer-Encoding: quoted-printable',
            'Auto-Submitted: auto-generated',
        ];
        return implode("\r\n", $headers) . "\r\n\r\n" . quoted_printable_encode($body);
    }

    /** SMTP şeffaflığı: satır başındaki "." çiftlenir. */
    public static function dotStuff(string $msg): string
    {
        return preg_replace('/^\./m', '..', $msg) ?? $msg;
    }

    // ------------------------------------------------------------ ağ

    private function connect(string $url, string $host): void
    {
        $ctx = stream_context_create(['ssl' => ['verify_peer' => true, 'verify_peer_name' => true, 'peer_name' => $host, 'SNI_enabled' => true]]);
        $fp = @stream_socket_client($url, $errno, $errstr, 15, STREAM_CLIENT_CONNECT, $ctx);
        if ($fp === false) {
            throw new \RuntimeException('SMTP sunucusuna bağlanılamadı (' . $errno . ').');
        }
        stream_set_timeout($fp, 20);
        $this->fp = $fp;
    }

    private function ehloName(string $from): string
    {
        $h = gethostname();
        return is_string($h) && preg_match('/^[A-Za-z0-9.-]+$/D', $h) === 1 ? $h : (substr(strrchr($from, '@') ?: '@localhost', 1) ?: 'localhost');
    }

    private function write(string $s): void
    {
        $len = strlen($s);
        for ($off = 0; $off < $len;) {
            $n = @fwrite($this->fp, substr($s, $off));
            if ($n === false || $n === 0) {
                throw new \RuntimeException('SMTP: bağlantı yazılamadı.');
            }
            $off += $n;
        }
    }

    /** @param array<int,int> $codes */
    private function cmd(string $line, array $codes, bool $secret = false, bool $lenient = false): void
    {
        $this->write($line . "\r\n");
        try {
            $this->expect($codes);
        } catch (\RuntimeException $e) {
            if (!$lenient) {
                throw $secret ? new \RuntimeException('SMTP kimlik doğrulaması reddedildi.') : $e;
            }
        }
    }

    /** @param array<int,int> $codes */
    private function expect(array $codes): void
    {
        $last = '';
        while (true) {
            $line = @fgets($this->fp, 1024);
            if ($line === false) {
                throw new \RuntimeException('SMTP: yanıt alınamadı.');
            }
            $last = rtrim($line);
            if (strlen($last) < 4 || $last[3] !== '-') {
                break;
            }
        }
        $code = (int)substr($last, 0, 3);
        if (!in_array($code, $codes, true)) {
            throw new \RuntimeException('SMTP hatası: ' . mb_substr($last, 0, 200));
        }
    }
}
