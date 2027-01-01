<?php
declare(strict_types=1);

namespace UmreApi\Migration;

/**
 * Firebase Auth'un değiştirilmiş scrypt özetini doğrular (taşınan eski şifreler, auth_secrets
 * `algo='firebase_scrypt'`). Parametreler projeye özeldir ve gizlidir: private/firebase_scrypt.json
 * (bin/pg_import.php koyar). PHP'de scrypt(N,r,p) yerleşiği olmadığı için python3 hashlib.scrypt (C)
 * çağrılır, yedek olarak RFC 7914 saf PHP. Yalnız ilk girişte çalışır (sonra özet yeni algoritmayla
 * değiştirilir).
 */
final class FirebaseScrypt
{
    /** @param array<string,mixed> $params signerKey, saltSeparator, rounds, memoryCost */
    public static function verify(string $password, string $hashB64, string $saltB64, array $params): bool
    {
        $signer = base64_decode((string)($params['signerKey'] ?? ''), true);
        $sep = base64_decode((string)($params['saltSeparator'] ?? ''), true);
        $salt = base64_decode($saltB64, true);
        $want = base64_decode($hashB64, true);
        $rounds = (int)($params['rounds'] ?? 0);
        $mem = (int)($params['memoryCost'] ?? 0);
        if ($signer === false || $signer === '' || $sep === false || $salt === false || $want === false
            || $rounds < 1 || $rounds > 16 || $mem < 1 || $mem > 16) {
            return false;
        }
        $key = self::scrypt($password, $salt . $sep, 1 << $mem, $rounds, 32);
        if ($key === '') {
            return false;
        }
        $got = openssl_encrypt($signer, 'aes-256-ctr', $key, OPENSSL_RAW_DATA, str_repeat("\0", 16));
        return is_string($got) && hash_equals($want, $got);
    }

    /** RFC 7914 scrypt (p=1): yerel C (python3 + OpenSSL); python3 yoksa/çalışmazsa PHP. */
    public static function scrypt(string $password, string $salt, int $n, int $r, int $len): string
    {
        return self::scryptNative($password, $salt, $n, $r, $len) ?? self::scryptPhp($password, $salt, $n, $r, $len);
    }

    private const PY = <<<'PY'
import base64,hashlib,sys
p,s,n,r,l=sys.stdin.read().split("\n")[:5]
n,r,l=int(n),int(r),int(l)
k=hashlib.scrypt(base64.b64decode(p),salt=base64.b64decode(s),n=n,r=r,p=1,maxmem=128*r*n+(1<<25),dklen=l)
sys.stdout.write(base64.b64encode(k).decode())
PY;

    private const TIMEOUT = 5.0;

    /**
     * Parola ve tuz yalnız stdin'den gider (ps çıktısında görünmez); kabuk kullanılmaz.
     * @return string|null null: python3 başlatılamadı ya da hata verdi (PHP yoluna düşülür).
     *                     Zaman aşımında boş metin döner: yavaş PHP yolu ayrıca çalıştırılmaz.
     */
    public static function scryptNative(string $password, string $salt, int $n, int $r, int $len, ?string $python = null): ?string
    {
        if (!function_exists('proc_open')) {
            return null;
        }
        $python ??= PHP_OS_FAMILY === 'Windows' ? 'python' : (is_executable('/usr/bin/python3') ? '/usr/bin/python3' : 'python3');
        $null = PHP_OS_FAMILY === 'Windows' ? 'NUL' : '/dev/null';
        $proc = @proc_open([$python, '-I', '-S', '-c', self::PY], [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['file', $null, 'w']], $pipes);
        if (!is_resource($proc)) {
            return null;
        }
        @fwrite($pipes[0], implode("\n", [base64_encode($password), base64_encode($salt), $n, $r, $len, '']));
        @fclose($pipes[0]);
        $until = microtime(true) + self::TIMEOUT;
        while (($st = proc_get_status($proc))['running']) {
            if (microtime(true) > $until) {
                proc_terminate($proc, 9);
                fclose($pipes[1]);
                proc_close($proc);
                error_log('scrypt: python3 zaman aşımı.');
                return '';
            }
            usleep(2000);
        }
        $out = (string)stream_get_contents($pipes[1]);
        fclose($pipes[1]);
        proc_close($proc);
        $key = base64_decode($out, true);
        return $st['exitcode'] === 0 && is_string($key) && strlen($key) === $len ? $key : null;
    }

    /** Yedek yol (saf PHP; 14/8 için saniyeler sürer). */
    public static function scryptPhp(string $password, string $salt, int $n, int $r, int $len): string
    {
        $b = hash_pbkdf2('sha256', $password, $salt, 1, 128 * $r, true);
        $x = array_values(unpack('V*', $b));
        $v = [];
        for ($i = 0; $i < $n; $i++) {
            $v[$i] = pack('V*', ...$x); // dizi yerine metin: bellek ~16 MB'da kalır
            $x = self::blockMix($x, $r);
        }
        $last = (2 * $r - 1) * 16;
        for ($i = 0; $i < $n; $i++) {
            $j = $x[$last] & ($n - 1);
            $k = 0;
            foreach (unpack('V*', $v[$j]) as $w) {
                $x[$k++] ^= $w;
            }
            $x = self::blockMix($x, $r);
        }
        return hash_pbkdf2('sha256', $password, pack('V*', ...$x), 1, $len, true);
    }

    /** @param list<int> $b 2r adet 16 sözcüklük blok @return list<int> */
    private static function blockMix(array $b, int $r): array
    {
        $x = array_slice($b, (2 * $r - 1) * 16, 16);
        $even = [];
        $odd = [];
        for ($i = 0; $i < 2 * $r; $i++) {
            for ($k = 0; $k < 16; $k++) {
                $x[$k] ^= $b[$i * 16 + $k];
            }
            $x = self::salsa($x);
            if (($i & 1) === 0) {
                array_push($even, ...$x);
            } else {
                array_push($odd, ...$x);
            }
        }
        return [...$even, ...$odd];
    }

    /** salsa20/8. @param list<int> $in @return list<int> */
    private static function salsa(array $in): array
    {
        [$x0, $x1, $x2, $x3, $x4, $x5, $x6, $x7, $x8, $x9, $x10, $x11, $x12, $x13, $x14, $x15] = $in;
        $m = 0xffffffff;
        for ($i = 0; $i < 4; $i++) {
            // sütunlar
            $t = ($x0 + $x12) & $m; $x4 ^= (($t << 7) | ($t >> 25)) & $m;
            $t = ($x4 + $x0) & $m; $x8 ^= (($t << 9) | ($t >> 23)) & $m;
            $t = ($x8 + $x4) & $m; $x12 ^= (($t << 13) | ($t >> 19)) & $m;
            $t = ($x12 + $x8) & $m; $x0 ^= (($t << 18) | ($t >> 14)) & $m;
            $t = ($x5 + $x1) & $m; $x9 ^= (($t << 7) | ($t >> 25)) & $m;
            $t = ($x9 + $x5) & $m; $x13 ^= (($t << 9) | ($t >> 23)) & $m;
            $t = ($x13 + $x9) & $m; $x1 ^= (($t << 13) | ($t >> 19)) & $m;
            $t = ($x1 + $x13) & $m; $x5 ^= (($t << 18) | ($t >> 14)) & $m;
            $t = ($x10 + $x6) & $m; $x14 ^= (($t << 7) | ($t >> 25)) & $m;
            $t = ($x14 + $x10) & $m; $x2 ^= (($t << 9) | ($t >> 23)) & $m;
            $t = ($x2 + $x14) & $m; $x6 ^= (($t << 13) | ($t >> 19)) & $m;
            $t = ($x6 + $x2) & $m; $x10 ^= (($t << 18) | ($t >> 14)) & $m;
            $t = ($x15 + $x11) & $m; $x3 ^= (($t << 7) | ($t >> 25)) & $m;
            $t = ($x3 + $x15) & $m; $x7 ^= (($t << 9) | ($t >> 23)) & $m;
            $t = ($x7 + $x3) & $m; $x11 ^= (($t << 13) | ($t >> 19)) & $m;
            $t = ($x11 + $x7) & $m; $x15 ^= (($t << 18) | ($t >> 14)) & $m;
            // satırlar
            $t = ($x0 + $x3) & $m; $x1 ^= (($t << 7) | ($t >> 25)) & $m;
            $t = ($x1 + $x0) & $m; $x2 ^= (($t << 9) | ($t >> 23)) & $m;
            $t = ($x2 + $x1) & $m; $x3 ^= (($t << 13) | ($t >> 19)) & $m;
            $t = ($x3 + $x2) & $m; $x0 ^= (($t << 18) | ($t >> 14)) & $m;
            $t = ($x5 + $x4) & $m; $x6 ^= (($t << 7) | ($t >> 25)) & $m;
            $t = ($x6 + $x5) & $m; $x7 ^= (($t << 9) | ($t >> 23)) & $m;
            $t = ($x7 + $x6) & $m; $x4 ^= (($t << 13) | ($t >> 19)) & $m;
            $t = ($x4 + $x7) & $m; $x5 ^= (($t << 18) | ($t >> 14)) & $m;
            $t = ($x10 + $x9) & $m; $x11 ^= (($t << 7) | ($t >> 25)) & $m;
            $t = ($x11 + $x10) & $m; $x8 ^= (($t << 9) | ($t >> 23)) & $m;
            $t = ($x8 + $x11) & $m; $x9 ^= (($t << 13) | ($t >> 19)) & $m;
            $t = ($x9 + $x8) & $m; $x10 ^= (($t << 18) | ($t >> 14)) & $m;
            $t = ($x15 + $x14) & $m; $x12 ^= (($t << 7) | ($t >> 25)) & $m;
            $t = ($x12 + $x15) & $m; $x13 ^= (($t << 9) | ($t >> 23)) & $m;
            $t = ($x13 + $x12) & $m; $x14 ^= (($t << 13) | ($t >> 19)) & $m;
            $t = ($x14 + $x13) & $m; $x15 ^= (($t << 18) | ($t >> 14)) & $m;
        }
        return [
            ($x0 + $in[0]) & $m, ($x1 + $in[1]) & $m, ($x2 + $in[2]) & $m, ($x3 + $in[3]) & $m,
            ($x4 + $in[4]) & $m, ($x5 + $in[5]) & $m, ($x6 + $in[6]) & $m, ($x7 + $in[7]) & $m,
            ($x8 + $in[8]) & $m, ($x9 + $in[9]) & $m, ($x10 + $in[10]) & $m, ($x11 + $in[11]) & $m,
            ($x12 + $in[12]) & $m, ($x13 + $in[13]) & $m, ($x14 + $in[14]) & $m, ($x15 + $in[15]) & $m,
        ];
    }
}
