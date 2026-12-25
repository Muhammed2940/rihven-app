<?php
declare(strict_types=1);

namespace UmreApi\Migration;

use UmreApi\FirestoreClient;
use UmreApi\RealtimeClient;

/**
 * Firestore ve RTDB dökümü (servis hesabıyla, kurallar atlanır). Koleksiyonlar [Plan::COLLECTIONS],
 * alt koleksiyonlar `ust/{yıldız}/alt` biçiminde (üst koleksiyonun her belgesi için listelenir),
 * RTDB yolları [Plan::RTDB] (tek dosyada, ağaç olduğu gibi).
 */
final class Exporter
{
    /** @var array<string,int> */
    public array $counts = [];

    public function __construct(private FirestoreClient $fs, private ?RealtimeClient $rt = null)
    {
    }

    /** @param list<string> $collections @param list<string> $rtdb */
    public function run(string $dir, array $collections = Plan::COLLECTIONS, array $rtdb = Plan::RTDB, ?callable $log = null): void
    {
        if (!is_dir($dir) && !mkdir($dir, 0700, true) && !is_dir($dir)) {
            throw new \RuntimeException("Klasör açılamadı: $dir");
        }
        $parents = [];
        foreach ($collections as $col) {
            $fh = fopen(Ndjson::file($dir, $col), 'wb');
            if ($fh === false) {
                throw new \RuntimeException("Yazılamadı: $col");
            }
            $n = 0;
            try {
                if (str_contains($col, '/*/')) {
                    [$top, $sub] = explode('/*/', $col, 2);
                    $ids = $parents[$top] ?? array_keys($this->fs->listAll($top));
                    foreach ($ids as $pid) {
                        foreach ($this->fs->listAll($top . '/' . $pid . '/' . $sub) as $id => $data) {
                            Ndjson::write($fh, (string)$id, (string)$pid, $data);
                            $n++;
                        }
                    }
                } else {
                    $docs = $this->fs->listAll($col);
                    $parents[$col] = array_map('strval', array_keys($docs));
                    foreach ($docs as $id => $data) {
                        Ndjson::write($fh, (string)$id, null, $data);
                        $n++;
                    }
                }
            } finally {
                fclose($fh);
            }
            $this->counts[$col] = $n;
            if ($log !== null) {
                $log("$col: $n");
            }
        }
        if ($this->rt !== null && $rtdb !== []) {
            $fh = fopen(Ndjson::file($dir, 'rtdb'), 'wb');
            if ($fh === false) {
                throw new \RuntimeException('Yazılamadı: rtdb');
            }
            try {
                foreach ($rtdb as $path) {
                    $v = $this->rt->get($path);
                    Ndjson::write($fh, $path, null, is_array($v) ? $v : []);
                    $this->counts['rtdb:' . $path] = is_array($v) ? count($v) : 0;
                    if ($log !== null) {
                        $log("rtdb $path: " . $this->counts['rtdb:' . $path]);
                    }
                }
            } finally {
                fclose($fh);
            }
        }
        file_put_contents(rtrim($dir, '/\\') . '/ozet.json', json_encode(['counts' => $this->counts, 'at' => gmdate('c')], JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
    }
}
