<?php
declare(strict_types=1);

namespace UmreApi\Http;

use UmreApi\Request;
use UmreApi\Response;
use UmreApi\Services;

/**
 * Yol tablosu. Uçlar iki yerden gelir:
 *   - Api::registerLegacyRoutes() (mevcut Firebase dönemi uçları),
 *   - src/Modules/<Modul>/routes.php dosyaları (glob ile, ada göre sıralı yüklenir). Her dosya
 *     `return static function (Router $r, Services $s): void { ... };` döndürür. Böylece paralel
 *     iş paketleri ortak bir dosyaya dokunmadan uç ekler.
 *
 * Yol kalıbı: '/v1/users/{id}'. Parametre [^/]+ eşleşir ve rawurldecode edilir; doğrulama
 * işleyicinin işidir. Aynı (yöntem, kalıp) iki kez eklenirse istisna (çakışma erken görünsün).
 *
 * Seçenekler ($opts):
 *   body:     'json' (POST/PUT/PATCH'te application/json zorunlu, varsayılan) | 'form' | 'any'
 *   insecure: true ise HTTP (HTTPS olmadan) da kabul edilir (yalnız GET /v1/health)
 *   cors:     ['origins' => config anahtarı, 'methods' => ..., 'headers' => ..., 'expose' => ...]
 */
final class Router
{
    /** @var list<array{method:string,pattern:string,regex:string,names:list<string>,handler:callable,opts:array<string,mixed>}> */
    private array $routes = [];

    /** @var array<string,true> */
    private array $seen = [];

    /** @param callable(Request,array<string,string>):Response $handler @param array<string,mixed> $opts */
    public function add(string $method, string $pattern, callable $handler, array $opts = []): void
    {
        $method = strtoupper($method);
        $pattern = '/' . trim($pattern, '/');
        $key = $method . ' ' . preg_replace('/\{[^}]+\}/', '{}', $pattern);
        if (isset($this->seen[$key])) {
            throw new \LogicException("Yol iki kez tanımlandı: $method $pattern");
        }
        $this->seen[$key] = true;
        $names = [];
        $regex = preg_replace_callback('/\{([A-Za-z_][A-Za-z0-9_]*)\}|[^{]+/', static function (array $m) use (&$names): string {
            if (isset($m[1]) && $m[1] !== '') {
                $names[] = $m[1];
                return '([^/]+)';
            }
            return preg_quote($m[0], '#');
        }, $pattern);
        $this->routes[] = [
            'method' => $method,
            'pattern' => $pattern,
            'regex' => '#^' . $regex . '$#D',
            'names' => $names,
            'handler' => $handler,
            'opts' => $opts,
        ];
    }

    /** @param array<string,mixed> $opts */
    public function get(string $p, callable $h, array $opts = []): void
    {
        $this->add('GET', $p, $h, $opts);
    }

    /** @param array<string,mixed> $opts */
    public function post(string $p, callable $h, array $opts = []): void
    {
        $this->add('POST', $p, $h, $opts);
    }

    /** @param array<string,mixed> $opts */
    public function put(string $p, callable $h, array $opts = []): void
    {
        $this->add('PUT', $p, $h, $opts);
    }

    /** @param array<string,mixed> $opts */
    public function patch(string $p, callable $h, array $opts = []): void
    {
        $this->add('PATCH', $p, $h, $opts);
    }

    /** @param array<string,mixed> $opts */
    public function delete(string $p, callable $h, array $opts = []): void
    {
        $this->add('DELETE', $p, $h, $opts);
    }

    /**
     * @return array{route:?array{method:string,pattern:string,handler:callable,opts:array<string,mixed>},params:array<string,string>,methods:list<string>,cors:?array<string,string>}
     *   route null + methods boş: 404; route null + methods dolu: 405
     */
    public function match(string $method, string $path): array
    {
        $method = strtoupper($method);
        $path = '/' . trim($path, '/');
        $found = null;
        $params = [];
        $methods = [];
        $cors = null;
        foreach ($this->routes as $r) {
            if (preg_match($r['regex'], $path, $m) !== 1) {
                continue;
            }
            $methods[] = $r['method'];
            if ($cors === null && isset($r['opts']['cors'])) {
                $cors = $r['opts']['cors'];
            }
            if ($found === null && $r['method'] === $method) {
                $found = $r;
                foreach ($r['names'] as $i => $n) {
                    $params[$n] = rawurldecode($m[$i + 1]);
                }
            }
        }
        return ['route' => $found, 'params' => $params, 'methods' => array_values(array_unique($methods)), 'cors' => $cors];
    }

    /** @return list<string> "YÖNTEM /kalıp" listesi (tanı ve testler için) */
    public function list(): array
    {
        return array_map(static fn(array $r): string => $r['method'] . ' ' . $r['pattern'], $this->routes);
    }

    /**
     * Önce TÜM src/Modules/{Ad}/boot.php (servis kaydı, rt kanalı: `return static function (Services $s): void`),
     * sonra tüm routes.php dosyaları ada göre sıralı yüklenir. Böylece bir modülün uçları başka
     * modülün kaydettiği servisi kullanabilir.
     */
    public function loadModules(string $modulesDir, Services $s): void
    {
        $boots = glob(rtrim($modulesDir, '/\\') . '/*/boot.php') ?: [];
        sort($boots, SORT_STRING);
        foreach ($boots as $f) {
            $b = require $f;
            if (!is_callable($b)) {
                throw new \LogicException('boot.php bir fonksiyon döndürmeli: ' . $f);
            }
            $b($s);
        }
        $files = glob(rtrim($modulesDir, '/\\') . '/*/routes.php') ?: [];
        sort($files, SORT_STRING);
        foreach ($files as $f) {
            $reg = require $f;
            if (!is_callable($reg)) {
                throw new \LogicException('routes.php bir fonksiyon döndürmeli: ' . $f);
            }
            $reg($this, $s);
        }
    }
}
