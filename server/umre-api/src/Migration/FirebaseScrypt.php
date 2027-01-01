<?php
declare(strict_types=1);

namespace UmreApi\Migration;

/**
 * Firebase Auth'un değiştirilmiş scrypt özetini doğrular (taşınan eski şifreler, auth_secrets
 * `algo='firebase_scrypt'`). Parametreler projeye özeldir ve gizlidir: private/firebase_scrypt.json
 * (bin/pg_import.php koyar). PHP'de düşük düzey scrypt olmadığı için RFC 7914 burada yazılıdır;
 * yalnız ilk girişte çalışır (sonra özet yeni algoritmayla değiştirilir), 14/8 için ~1-2 sn sürebilir.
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
        $got = openssl_encrypt($signer, 'aes-256-ctr', $key, OPENSSL_RAW_DATA, str_repeat("\0", 16));
        return is_string($got) && hash_equals($want, $got);
    }

    /** RFC 7914 scrypt (p=1). */
    public static function scrypt(string $password, string $salt, int $n, int $r, int $len): string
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
