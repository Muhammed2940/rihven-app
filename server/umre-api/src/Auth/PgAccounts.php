<?php
declare(strict_types=1);

namespace UmreApi\Auth;

use UmreApi\Clock;
use UmreApi\Db;
use UmreApi\FileCache;
use UmreApi\Migration\FirebaseScrypt;
use UmreApi\Secrets;
use UmreApi\UpstreamException;

/**
 * Accounts'un PostgreSQL karşılığı: gizli bilgi özeti (auth_secrets), login_id ayırma.
 *
 * Özet: ön özet base64(HMAC-SHA256(pepper, gizli)) ile
 *   - argon2id_hmac (PASSWORD_ARGON2ID varsa, varsayılan): memory_cost 64 MB, time_cost 3
 *   - bcrypt_hmac (Firestore'dan olduğu gibi taşınan özetler ya da argon2 yoksa)
 * Girişte eski algoritma/parametre görülünce kademeli yeniden özetlenir (needsRehash).
 */
final class PgAccounts
{
    /** @var array<string,string> */
    private static array $dummy = [];

    /** @var callable():string */
    private $idGen;

    /** @param array<string,mixed> $cfg Config::withDefaults() çıktısı */
    public function __construct(
        private Db $db,
        private Clock $clock,
        private string $pepper,
        private array $cfg,
        private ?FileCache $cache = null,
        ?callable $idGen = null
    ) {
        $this->idGen = $idGen ?? [Secrets::class, 'loginId'];
    }

    public function algo(): string
    {
        return defined('PASSWORD_ARGON2ID') && ($this->cfg['hash_algo'] ?? 'argon2id') === 'argon2id' ? 'argon2id_hmac' : 'bcrypt_hmac';
    }

    /** @return array<string,int> */
    private function argonOpts(): array
    {
        return [
            'memory_cost' => max(1024, (int)($this->cfg['argon_memory_kib'] ?? 65536)),
            'time_cost' => max(1, (int)($this->cfg['argon_time'] ?? 3)),
            'threads' => 1,
        ];
    }

    private function pre(string $secret): string
    {
        return base64_encode(hash_hmac('sha256', $secret, $this->pepper, true));
    }

    public function hash(string $secret): string
    {
        return $this->algo() === 'argon2id_hmac'
            ? password_hash($this->pre($secret), PASSWORD_ARGON2ID, $this->argonOpts())
            : Secrets::hash($secret, (int)($this->cfg['bcrypt_cost'] ?? 11), $this->pepper);
    }

    /** @param array{algo:string,hash:string,legacy_salt?:?string} $row auth_secrets satırı */
    public function verify(string $secret, array $row): bool
    {
        if ($row['algo'] === 'firebase_scrypt') {
            return $this->verifyFirebase($secret, $row);
        }
        if (!in_array($row['algo'], ['bcrypt_hmac', 'argon2id_hmac'], true)) {
            return false;
        }
        return password_verify($this->pre($secret), (string)$row['hash']);
    }

    /**
     * Firebase'den taşınan özet: düz gizli bilgiyle (pepper/ön özet UYGULANMAZ) projeye özel scrypt.
     * Parametre dosyası yoksa giriş yok. Başarılı girişte needsRehash özeti yeni algoritmaya çevirir.
     * @param array<string,mixed> $row
     */
    private function verifyFirebase(string $secret, array $row): bool
    {
        $file = (string)($this->cfg['private_dir'] ?? '') . '/firebase_scrypt.json';
        $params = is_file($file) ? json_decode((string)file_get_contents($file), true) : null;
        if (!is_array($params) || !class_exists(FirebaseScrypt::class)) {
            error_log('firebase_scrypt doğrulanamadı: parametre dosyası ya da sınıf yok.');
            return false;
        }
        return FirebaseScrypt::verify($secret, (string)$row['hash'], (string)($row['legacy_salt'] ?? ''), $params);
    }

    /** @param array{algo:string,hash:string} $row */
    public function needsRehash(array $row): bool
    {
        $want = $this->algo();
        if ($row['algo'] !== $want) {
            return true;
        }
        return $want === 'argon2id_hmac'
            ? password_needs_rehash((string)$row['hash'], PASSWORD_ARGON2ID, $this->argonOpts())
            : password_needs_rehash((string)$row['hash'], PASSWORD_BCRYPT, ['cost' => (int)($this->cfg['bcrypt_cost'] ?? 11)]);
    }

    /** Kayıtsız ID / kilitli hesapta da gerçek doğrulama kadar süre harcansın. */
    public function burn(string $secret): void
    {
        $k = $this->algo() . ':' . json_encode($this->argonOpts()) . ':' . ($this->cfg['bcrypt_cost'] ?? 11);
        if (!isset(self::$dummy[$k])) {
            $ck = 'dummy_' . substr(hash('sha256', $k), 0, 16);
            $h = $this->cache?->get($ck)['hash'] ?? null;
            if (!is_string($h) || $h === '') {
                $h = $this->hash(bin2hex(random_bytes(16)));
                try {
                    $this->cache?->put($ck, ['hash' => $h]);
                } catch (\Throwable $e) {
                    error_log('Sahte özet önbelleğe yazılamadı.');
                }
            }
            self::$dummy[$k] = $h;
        }
        password_verify($this->pre($secret), self::$dummy[$k]);
    }

    /** Özet yazılır; updated_at değiştiği için o hesabın eski giriş kilitleri de düşer. */
    public function storeSecret(string $uid, string $kind, string $secret, ?string $by, bool $mustChange = false): void
    {
        $this->db->exec(
            'INSERT INTO auth_secrets (user_id, kind, algo, hash, must_change, updated_by, updated_at)
             VALUES (?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT (user_id) DO UPDATE SET kind = EXCLUDED.kind, algo = EXCLUDED.algo, hash = EXCLUDED.hash,
               legacy_salt = NULL, must_change = EXCLUDED.must_change, updated_by = EXCLUDED.updated_by, updated_at = EXCLUDED.updated_at',
            [$uid, $kind, $this->algo(), $this->hash($secret), $mustChange, $by, Db::ts($this->clock->now())]
        );
    }

    /** Yalnız özeti yükseltir (kind, updated_by, must_change aynı kalır). */
    public function rehash(string $uid, string $secret): void
    {
        $this->db->exec('UPDATE auth_secrets SET algo = ?, hash = ?, legacy_salt = NULL WHERE user_id = ?', [$this->algo(), $this->hash($secret), $uid]);
    }

    /** Kullanıcının login_id'si yoksa tekil bir tane ayırır ve döner (varsa olanı). */
    public function ensureLoginId(string $uid): string
    {
        $cur = $this->db->value('SELECT login_id FROM users WHERE id = ?', [$uid]);
        if (is_string($cur) && $cur !== '') {
            return $cur;
        }
        for ($i = 0; $i < 20; $i++) {
            $id = ($this->idGen)();
            if (!Secrets::isLoginId($id)) {
                throw new \RuntimeException('Üretilen login_id biçimi hatalı.');
            }
            try {
                $n = $this->db->tx(fn(Db $db) => $db->exec('UPDATE users SET login_id = ? WHERE id = ? AND login_id IS NULL', [$id, $uid]));
            } catch (\PDOException $e) {
                if (Db::isUniqueViolation($e)) {
                    continue;
                }
                throw $e;
            }
            if ($n === 1) {
                return $id;
            }
            $cur = $this->db->value('SELECT login_id FROM users WHERE id = ?', [$uid]);
            if (is_string($cur) && $cur !== '') {
                return $cur;
            }
            throw new \RuntimeException('Kullanıcı bulunamadı: ' . $uid);
        }
        throw new UpstreamException('Tekil login_id üretilemedi.');
    }

    /** misafir -> pin, diğerleri -> password. */
    public static function kindFor(string $userType): string
    {
        return $userType === 'misafir' ? 'pin' : 'password';
    }

    /** TC kimlik no algoritma denetimi (11 hane, ilk hane 0 değil, iki denetim hanesi). */
    public static function isTc(string $s): bool
    {
        if (preg_match('/^[1-9][0-9]{10}$/D', $s) !== 1) {
            return false;
        }
        $d = array_map('intval', str_split($s));
        $odd = $d[0] + $d[2] + $d[4] + $d[6] + $d[8];
        $even = $d[1] + $d[3] + $d[5] + $d[7];
        $c10 = (($odd * 7 - $even) % 10 + 10) % 10;
        $c11 = array_sum(array_slice($d, 0, 10)) % 10;
        return $d[9] === $c10 && $d[10] === $c11;
    }
}
