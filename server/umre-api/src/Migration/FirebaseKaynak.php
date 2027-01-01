<?php
declare(strict_types=1);

namespace UmreApi\Migration;

use UmreApi\FirestoreValue;
use UmreApi\HttpTransport;
use UmreApi\TokenProvider;
use UmreApi\UpstreamException;

/**
 * Firebase projesindeki GERÇEK veri kaynaklarını servis hesabıyla keşfeder ve okur (yalnız okuma):
 * Firestore koleksiyon ağacı (alt koleksiyonlar ve "silinmiş üst belge" altında kalanlar dahil),
 * Realtime DB kök yolları, Auth hesapları (şifre özetleriyle) ve Storage kovaları.
 * Dökümün eksiksizliği sabit bir listeye değil bu keşfe dayanır (bin/fs_export.php, bin/fs_kapsam.php).
 */
final class FirebaseKaynak
{
    public function __construct(
        private string $firestoreBase,
        private string $identityBase,
        private string $rtdbBase,
        private string $project,
        private TokenProvider $tokens,
        private HttpTransport $http
    ) {
    }

    /** @param array<string,mixed>|null $body @return array{0:int,1:mixed} */
    private function call(string $method, string $url, ?array $body = null): array
    {
        $headers = ['Authorization: Bearer ' . $this->tokens->token(), 'Accept: application/json'];
        $payload = null;
        if ($body !== null) {
            $headers[] = 'Content-Type: application/json';
            $payload = json_encode((object)$body, JSON_UNESCAPED_SLASHES);
        }
        $r = $this->http->request($method, $url, $headers, $payload);
        return [$r['status'], json_decode($r['body'], true)];
    }

    private function must(string $method, string $url, ?array $body, string $what): mixed
    {
        [$st, $j] = $this->call($method, $url, $body);
        if ($st !== 200) {
            $msg = is_array($j) ? (string)($j['error']['message'] ?? (is_string($j['error'] ?? null) ? $j['error'] : '')) : '';
            throw new UpstreamException("$what başarısız (HTTP $st): $msg");
        }
        return $j;
    }

    private function docUrl(string $path): string
    {
        $u = rtrim($this->firestoreBase, '/') . '/projects/' . $this->project . '/databases/(default)/documents';
        return $path === '' ? $u : $u . '/' . implode('/', array_map('rawurlencode', explode('/', $path)));
    }

    /** @return list<string> */
    public function collectionIds(string $docPath = ''): array
    {
        $out = [];
        $token = '';
        do {
            $body = ['pageSize' => 300] + ($token !== '' ? ['pageToken' => $token] : []);
            $j = $this->must('POST', $this->docUrl($docPath) . ':listCollectionIds', $body, 'Koleksiyon listeleme');
            foreach ($j['collectionIds'] ?? [] as $c) {
                $out[] = (string)$c;
            }
            $token = (string)($j['nextPageToken'] ?? '');
        } while ($token !== '');
        return $out;
    }

    /**
     * Koleksiyon ağacını gezer. Her koleksiyon için [$onCollection] bir kez çağrılır:
     * desen (`hatim_groups/*`+`/parts`), üst belge kimliği, belgeler (silinmiş üst belgeler `null`).
     * @param callable(string,?string,array<string,?array<string,mixed>>):void $onCollection
     */
    public function walk(callable $onCollection): void
    {
        $queue = [];
        foreach ($this->collectionIds() as $c) {
            $queue[] = [$c, $c, null];
        }
        while ($queue !== []) {
            [$path, $pattern, $parent] = array_shift($queue);
            $docs = [];
            $token = '';
            do {
                $url = $this->docUrl($path) . '?pageSize=300&showMissing=true' . ($token !== '' ? '&pageToken=' . rawurlencode($token) : '');
                $j = $this->must('GET', $url, null, "Listeleme ($pattern)");
                foreach ($j['documents'] ?? [] as $d) {
                    $id = basename((string)$d['name']);
                    // showMissing: var olmayan (yalnız alt koleksiyonu kalan) belgede createTime yoktur.
                    $docs[$id] = isset($d['createTime']) ? FirestoreValue::decodeFields($d['fields'] ?? []) : null;
                }
                $token = (string)($j['nextPageToken'] ?? '');
            } while ($token !== '');
            $onCollection($pattern, $parent, $docs);
            foreach ($docs as $id => $_) {
                foreach ($this->collectionIds($path . '/' . $id) as $sub) {
                    $queue[] = [$path . '/' . $id . '/' . $sub, $pattern . '/*/' . $sub, (string)$id];
                }
            }
        }
    }

    /** RTDB kök anahtarları (shallow). @return list<string> */
    public function rtdbRoots(): array
    {
        $j = $this->must('GET', rtrim($this->rtdbBase, '/') . '/.json?shallow=true', null, 'RTDB kök listeleme');
        return is_array($j) ? array_map('strval', array_keys($j)) : [];
    }

    public function rtdbGet(string $root): mixed
    {
        return $this->must('GET', rtrim($this->rtdbBase, '/') . '/' . rawurlencode($root) . '.json', null, "RTDB okuma ($root)");
    }

    /** Tüm Auth hesapları (`firebase auth:export --format=json` alan adlarıyla). @return list<array<string,mixed>> */
    public function authUsers(): array
    {
        $out = [];
        $token = '';
        do {
            $url = rtrim($this->identityBase, '/') . '/v1/projects/' . $this->project . '/accounts:batchGet?maxResults=1000'
                . ($token !== '' ? '&nextPageToken=' . rawurlencode($token) : '');
            $j = $this->must('GET', $url, null, 'Auth hesap dökümü');
            foreach ($j['users'] ?? [] as $u) {
                $out[] = $u;
            }
            $token = (string)($j['nextPageToken'] ?? '');
        } while ($token !== '');
        return $out;
    }

    /** Auth scrypt parametreleri (gizli imza anahtarı içerir); yetki yoksa null. @return array<string,mixed>|null */
    public function authHashConfig(): ?array
    {
        [$st, $j] = $this->call('GET', rtrim($this->identityBase, '/') . '/admin/v2/projects/' . $this->project . '/config');
        $h = is_array($j) ? ($j['signIn']['hashConfig'] ?? null) : null;
        return $st === 200 && is_array($h) ? $h : null;
    }

    /** @return list<string> Storage kovası adları. */
    public function buckets(): array
    {
        $j = $this->must('GET', 'https://storage.googleapis.com/storage/v1/b?project=' . rawurlencode($this->project), null, 'Storage kova listeleme');
        return array_map(static fn($b) => (string)$b['name'], $j['items'] ?? []);
    }

    /** @return list<array{name:string,size:int}> */
    public function objects(string $bucket): array
    {
        $out = [];
        $token = '';
        do {
            $url = 'https://storage.googleapis.com/storage/v1/b/' . rawurlencode($bucket) . '/o?maxResults=1000'
                . ($token !== '' ? '&pageToken=' . rawurlencode($token) : '');
            $j = $this->must('GET', $url, null, 'Storage nesne listeleme');
            foreach ($j['items'] ?? [] as $o) {
                $out[] = ['name' => (string)$o['name'], 'size' => (int)($o['size'] ?? 0)];
            }
            $token = (string)($j['nextPageToken'] ?? '');
        } while ($token !== '');
        return $out;
    }

    public function downloadObject(string $bucket, string $name): string
    {
        $url = 'https://storage.googleapis.com/storage/v1/b/' . rawurlencode($bucket) . '/o/' . rawurlencode($name) . '?alt=media';
        $r = $this->http->request('GET', $url, ['Authorization: Bearer ' . $this->tokens->token()]);
        if ($r['status'] !== 200) {
            throw new UpstreamException("Storage indirme başarısız (HTTP {$r['status']})");
        }
        return $r['body'];
    }
}
