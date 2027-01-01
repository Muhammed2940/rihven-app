<?php
declare(strict_types=1);

namespace UmreApi\Modules\Agencies;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Users\In;
use UmreApi\Services;

/**
 * Acenteler (firestore.rules `agencies`): okuma global + destek + muhasebe + kendi acentesi; yazma süper admin.
 * Acente giriş sayfası (`acente_girisleri`): herkese açık okunur, genel adminler yazar.
 */
final class AgencyService
{
    public const FIELDS = ['id', 'name', 'description', 'phone', 'email', 'address', 'is_active', 'giris_slug', 'created_at', 'updated_at'];

    public function __construct(private Services $s)
    {
    }

    /** @param array<string,mixed> $a @return array<string,mixed> */
    public static function dto(array $a): array
    {
        $o = In::dto($a, self::FIELDS);
        $o['is_active'] = ($a['is_active'] ?? false) === true;
        return $o;
    }

    private static function canRead(Ctx $c, string $id): bool
    {
        return $c->isGlobal() || $c->is('destek', 'muhasebe') || $c->agency === $id;
    }

    /** @return list<array<string,mixed>> */
    public function list(Ctx $c): array
    {
        $db = $this->s->db();
        if ($c->isGlobal() || $c->is('destek', 'muhasebe')) {
            $rows = $db->all('SELECT * FROM agencies ORDER BY name, id');
        } elseif ($c->agency !== null) {
            $rows = $db->all('SELECT * FROM agencies WHERE id = ?', [$c->agency]);
        } else {
            $rows = [];
        }
        return array_map([self::class, 'dto'], $rows);
    }

    /** @return array<string,mixed> */
    public function get(Ctx $c, string $id): array
    {
        $a = $this->s->db()->one('SELECT * FROM agencies WHERE id = ?', [$id]);
        if ($a === null || !self::canRead($c, $id)) {
            throw In::notFound('Acente');
        }
        return self::dto($a);
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    private function fields(array $b, bool $create): array
    {
        Json::only($b, ['name', 'description', 'phone', 'email', 'address', 'is_active']);
        $f = [];
        if ($create || array_key_exists('name', $b)) {
            $f['name'] = In::str($b, 'name', 160);
        }
        foreach (['description' => 2000, 'phone' => 30, 'email' => 254, 'address' => 500] as $k => $max) {
            if (array_key_exists($k, $b)) {
                $f[$k] = In::optStr($b, $k, $max);
            }
        }
        if (array_key_exists('is_active', $b)) {
            $f['is_active'] = In::bool($b, 'is_active');
        }
        return $f;
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function create(Ctx $c, array $b): array
    {
        Policy::require($c->isSuper());
        $f = $this->fields($b, true);
        $now = Db::ts($this->s->clock->now());
        $f += ['created_at' => $now, 'updated_at' => $now];
        $a = $this->s->db()->tx(function (Db $d) use ($f) {
            $a = $d->one('INSERT INTO agencies (' . implode(', ', array_keys($f)) . ') VALUES (' . implode(', ', array_fill(0, count($f), '?')) . ') RETURNING *', array_values($f));
            RtEvents::publish($d, 'agency:' . $a['id'], 'agency_updated', (string)$a['id']);
            return $a;
        });
        $this->s->audit()->record($c->actor(), 'agency_create', 'agency', (string)$a['id'], ['name' => $a['name']]);
        return self::dto($a);
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function patch(Ctx $c, string $id, array $b): array
    {
        Policy::require($c->isSuper());
        $f = $this->fields($b, false);
        if ($f === []) {
            throw In::bad('Değiştirilecek alan yok.');
        }
        $f['updated_at'] = Db::ts($this->s->clock->now());
        $a = $this->s->db()->tx(function (Db $d) use ($id, $f) {
            $cols = array_map(static fn($k) => "$k = ?", array_keys($f));
            $a = $d->one('UPDATE agencies SET ' . implode(', ', $cols) . ' WHERE id = ? RETURNING *', [...array_values($f), $id]);
            if ($a === null) {
                throw In::notFound('Acente');
            }
            RtEvents::publish($d, 'agency:' . $id, 'agency_updated', $id);
            return $a;
        });
        $this->s->audit()->record($c->actor(), 'agency_update', 'agency', $id, ['fields' => array_keys($f)]);
        return self::dto($a);
    }

    public function delete(Ctx $c, string $id): void
    {
        Policy::require($c->isSuper());
        $this->s->db()->tx(function (Db $d) use ($id) {
            if ($d->value('SELECT 1 FROM agencies WHERE id = ? FOR UPDATE', [$id]) === null) {
                throw In::notFound('Acente');
            }
            if ($d->value('SELECT 1 FROM users WHERE agency_id = ? LIMIT 1', [$id]) !== null) {
                throw new ApiException(409, 'agency_not_empty', 'Acentede kayıtlı kullanıcılar var; önce onları silin ya da taşıyın.');
            }
            $d->exec('DELETE FROM agencies WHERE id = ?', [$id]);
            RtEvents::publish($d, 'agency:' . $id, 'agency_deleted', $id);
        });
        $this->s->audit()->record($c->actor(), 'agency_delete', 'agency', $id);
    }

    // ------------------------------------------------------------------ acente giriş sayfası

    /** @param array<string,mixed> $g @return array<string,mixed> */
    private static function girisDto(array $g): array
    {
        return ['slug' => $g['slug'], 'agency_id' => $g['agency_id'], 'ad' => $g['ad'], 'aktif' => $g['aktif'] === true,
            'logo_file_id' => $g['logo_file_id'] ?? null, 'updated_at' => Db::iso($g['updated_at'])];
    }

    /** GET /v1/agencies/{id}/giris: acentenin giriş sayfası (pasif olsa da); görebilen get() ile aynı. @return array<string,mixed>|null */
    public function getGiris(Ctx $c, string $id): ?array
    {
        $this->get($c, $id);
        $g = $this->s->db()->one('SELECT * FROM acente_girisleri WHERE agency_id = ?', [$id]);
        return $g === null ? null : self::girisDto($g);
    }

    /** PUT /v1/agencies/{id}/giris {slug, ad, aktif} @param array<string,mixed> $b @return array<string,mixed> */
    public function putGiris(Ctx $c, string $id, array $b): array
    {
        Policy::require($c->isGlobal());
        Json::only($b, ['slug', 'ad', 'aktif']);
        $slug = $b['slug'] ?? null;
        if (!is_string($slug) || preg_match('/^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$/D', $slug) !== 1) {
            throw In::bad('slug 3-40 karakter, küçük harf/rakam/tire olmalı.');
        }
        $ad = In::str($b, 'ad', 120, 2);
        $aktif = array_key_exists('aktif', $b) ? In::bool($b, 'aktif') : true;
        try {
            $g = $this->s->db()->tx(function (Db $d) use ($c, $id, $slug, $ad, $aktif) {
                if ($d->value('SELECT 1 FROM agencies WHERE id = ? FOR UPDATE', [$id]) === null) {
                    throw In::notFound('Acente');
                }
                $now = Db::ts($this->s->clock->now());
                $d->exec('DELETE FROM acente_girisleri WHERE agency_id = ? AND slug <> ?', [$id, $slug]);
                $g = $d->one(
                    'INSERT INTO acente_girisleri (slug, agency_id, ad, aktif, updated_by, updated_at) VALUES (?, ?, ?, ?, ?, ?)
                     ON CONFLICT (slug) DO UPDATE SET ad = EXCLUDED.ad, aktif = EXCLUDED.aktif, updated_by = EXCLUDED.updated_by, updated_at = EXCLUDED.updated_at
                     WHERE acente_girisleri.agency_id = EXCLUDED.agency_id RETURNING *',
                    [$slug, $id, $ad, $aktif, $c->uid, $now]
                );
                if ($g === null) {
                    throw new ApiException(409, 'slug_taken', 'Bu adres başka bir acentede kullanılıyor.');
                }
                $d->exec('UPDATE agencies SET giris_slug = ?, updated_at = ? WHERE id = ?', [$slug, $now, $id]);
                return $g;
            });
        } catch (\PDOException $e) {
            if (Db::isUniqueViolation($e)) {
                throw new ApiException(409, 'slug_taken', 'Bu adres başka bir acentede kullanılıyor.');
            }
            throw $e;
        }
        return self::girisDto($g);
    }

    public function deleteGiris(Ctx $c, string $id): void
    {
        Policy::require($c->isGlobal());
        $this->s->db()->tx(function (Db $d) use ($id) {
            $d->exec('DELETE FROM acente_girisleri WHERE agency_id = ?', [$id]);
            $d->exec('UPDATE agencies SET giris_slug = NULL WHERE id = ?', [$id]);
        });
    }

    /** GET /v1/public/acente/{slug} (girişsiz): yalnız ad ve logo. @return array<string,mixed> */
    public function publicGiris(string $slug): array
    {
        $g = preg_match('/^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$/D', $slug) === 1
            ? $this->s->db()->one('SELECT * FROM acente_girisleri WHERE slug = ? AND aktif', [$slug]) : null;
        if ($g === null) {
            throw In::notFound('Acente');
        }
        return ['slug' => $g['slug'], 'agency_id' => $g['agency_id'], 'ad' => $g['ad'], 'logo_file_id' => $g['logo_file_id'] ?? null];
    }
}
