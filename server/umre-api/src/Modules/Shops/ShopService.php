<?php
declare(strict_types=1);

namespace UmreApi\Modules\Shops;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Request;
use UmreApi\Services;

/**
 * Anlaşmalı dükkanlar (firestore.rules `shops/{id}`):
 *  - okuma: agency_id NULL ('all') herkes (girişsiz vitrin dahil); aksi kendi acentesi, süper, muhasebe, esnaf kendi dükkanı.
 *  - oluşturma/silme/tam güncelleme: yalnız süper admin.
 *  - esnaf kendi dükkanının yalnız vitrin alanlarını değiştirir.
 *  - görüntülenme sayacı: dükkanı görebilen oturumlu kişi, kişi+dükkan başına 10 dakikada bir kez.
 * Komisyon oranı, esnaf giriş kodu ve hesap bağlantısı yalnız süper/muhasebe/kendi esnafına döner
 * (Firestore'da alan süzgeci yoktu).
 */
final class ShopService
{
    /** Süper adminin yazabildiği alanlar. */
    public const FIELDS = [
        'agency_id', 'name', 'category', 'description', 'address', 'city', 'phone', 'whatsapp', 'working_hours',
        'latitude', 'longitude', 'logo_base64', 'merchant_code', 'qr_data', 'discount_percent', 'discount_note',
        'commission_percent', 'is_active', 'sort_order', 'owner_uid',
    ];
    /** Esnafın kendi dükkanında değiştirebildiği vitrin alanları. */
    public const MERCHANT_FIELDS = ['description', 'working_hours', 'phone', 'whatsapp', 'logo_base64'];

    private const PRIVATE_FIELDS = ['commission_percent', 'merchant_code', 'owner_uid'];

    public function __construct(private Services $s)
    {
    }

    private function db(): Db
    {
        return $this->s->db();
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function dto(array $r, bool $private): array
    {
        $o = [
            'id' => $r['id'],
            'agency_id' => P3::allOut($r['agency_id']),
            'name' => $r['name'],
            'category' => $r['category'] ?? '',
            'description' => $r['description'] ?? '',
            'address' => $r['address'] ?? '',
            'city' => $r['city'] ?? '',
            'phone' => $r['phone'] ?? '',
            'whatsapp' => $r['whatsapp'] ?? '',
            'working_hours' => $r['working_hours'] ?? '',
            'latitude' => $r['latitude'] === null ? null : (float)$r['latitude'],
            'longitude' => $r['longitude'] === null ? null : (float)$r['longitude'],
            'logo_base64' => $r['logo_base64'] ?? '',
            'qr_data' => $r['qr_data'] ?? '',
            'discount_percent' => P3::num($r['discount_percent']),
            'discount_note' => $r['discount_note'] ?? '',
            'is_active' => $r['is_active'] === true,
            'sort_order' => (int)$r['sort_order'],
            'view_count' => (int)$r['view_count'],
            'created_at' => Db::iso($r['created_at']),
            'updated_at' => Db::iso($r['updated_at']),
        ];
        if ($private) {
            $o['commission_percent'] = P3::num($r['commission_percent']);
            $o['merchant_code'] = $r['merchant_code'] ?? '';
            $o['owner_uid'] = $r['owner_uid'];
        }
        return $o;
    }

    /** Dükkanı okuyabilir mi (kural `allow read`). @param array<string,mixed> $shop */
    public static function canRead(?Ctx $c, array $shop): bool
    {
        if ($shop['agency_id'] === null) {
            return true;
        }
        if ($c === null) {
            return false;
        }
        return P3::superOrFinance($c) || Policy::myAgency($c, $shop['agency_id']) || ($c->shop !== null && $c->shop === $shop['id']);
    }

    public static function seesPrivate(Ctx $c, array $shop): bool
    {
        return P3::superOrFinance($c) || ($c->shop !== null && $c->shop === $shop['id']);
    }

    /** @return array<string,mixed> */
    public function row(string $id, bool $lock = false): ?array
    {
        return $this->db()->one('SELECT * FROM shops WHERE id = ?' . ($lock ? ' FOR UPDATE' : ''), [$id]);
    }

    /** @return list<array<string,mixed>> */
    public function publicList(): array
    {
        $rows = $this->db()->all('SELECT * FROM shops WHERE agency_id IS NULL AND is_active ORDER BY sort_order, lower(name), id LIMIT 500');
        return array_map(static fn($r) => self::dto($r, false), $rows);
    }

    /** @return list<array<string,mixed>> */
    public function listFor(Ctx $c, Request $q): array
    {
        $ag = $q->query['agency_id'] ?? null;
        $where = [];
        $p = [];
        if (P3::superOrFinance($c)) {
            if ($ag === P3::ALL) {
                $where[] = 'agency_id IS NULL';
            } elseif (is_string($ag) && $ag !== '') {
                $where[] = 'agency_id = ?';
                $p[] = P3::id($ag, 'agency_id');
            }
        } else {
            // Yetki SQL'e gömülü: tümüne açık dükkanlar + kendi acentesi (+ esnafsa kendi dükkanı).
            if ($ag === P3::ALL) {
                $where[] = 'agency_id IS NULL';
            } elseif (is_string($ag) && $ag !== '') {
                Policy::require(Policy::myAgency($c, $ag));
                $where[] = 'agency_id = ?';
                $p[] = $ag;
            } else {
                $or = ['agency_id IS NULL'];
                if ($c->agency !== null) {
                    $or[] = 'agency_id = ?';
                    $p[] = $c->agency;
                }
                if ($c->shop !== null) {
                    $or[] = 'id = ?';
                    $p[] = $c->shop;
                }
                $where[] = '(' . implode(' OR ', $or) . ')';
            }
        }
        if (($q->query['active'] ?? '') === '1') {
            $where[] = 'is_active';
        }
        $sql = 'SELECT * FROM shops' . ($where === [] ? '' : ' WHERE ' . implode(' AND ', $where)) . ' ORDER BY sort_order, lower(name), id LIMIT 1000';
        return array_map(fn($r) => self::dto($r, self::seesPrivate($c, $r)), $this->db()->all($sql, $p));
    }

    /** @return array<string,mixed> */
    public function get(Ctx $c, string $id): array
    {
        $r = $this->row($id);
        if ($r === null || !self::canRead($c, $r)) {
            throw P3::notFound('Dükkan bulunamadı.');
        }
        return self::dto($r, self::seesPrivate($c, $r));
    }

    /** Doğrulanmış sütun => değer. @param array<string,mixed> $b @return array<string,mixed> */
    private function clean(array $b, bool $create): array
    {
        $o = [];
        foreach ($b as $k => $v) {
            switch ($k) {
                case 'agency_id':
                    $o[$k] = P3::allIn($v, $k);
                    if ($o[$k] !== null && $this->db()->value('SELECT 1 FROM agencies WHERE id = ?', [$o[$k]]) === null) {
                        throw P3::bad('Acente bulunamadı.');
                    }
                    break;
                case 'name':
                    $o[$k] = P3::str($b, $k, 160, null, 1);
                    break;
                case 'category': case 'city': case 'phone': case 'whatsapp':
                    $o[$k] = P3::str($b, $k, 60, '');
                    break;
                case 'working_hours': case 'discount_note': case 'merchant_code':
                    $o[$k] = P3::str($b, $k, 200, '');
                    break;
                case 'description': case 'address':
                    $o[$k] = P3::str($b, $k, 2000, '');
                    break;
                case 'qr_data':
                    $o[$k] = P3::str($b, $k, 500, '');
                    break;
                case 'logo_base64':
                    $o[$k] = P3::str($b, $k, 160000, '');
                    if ($o[$k] !== '' && preg_match('/^[A-Za-z0-9+\/=]+$/D', (string)$o[$k]) !== 1) {
                        throw P3::bad('Logo base64 olmalı.');
                    }
                    break;
                case 'latitude': case 'longitude':
                    if ($v === null) {
                        $o[$k] = null;
                        break;
                    }
                    $lim = $k === 'latitude' ? 90 : 180;
                    if ((!is_int($v) && !is_float($v)) || abs((float)$v) > $lim) {
                        throw P3::bad("Geçersiz alan: $k.");
                    }
                    $o[$k] = (float)$v;
                    break;
                case 'discount_percent': case 'commission_percent':
                    if ((!is_int($v) && !is_float($v)) || $v < 0 || $v > 100) {
                        throw P3::bad("Geçersiz oran: $k.");
                    }
                    $o[$k] = round((float)$v, 2);
                    break;
                case 'is_active':
                    $o[$k] = P3::bool($b, $k);
                    break;
                case 'sort_order':
                    $o[$k] = P3::int($b, $k, -100000, 100000);
                    break;
                case 'owner_uid':
                    $o[$k] = $v === null || $v === '' ? null : P3::id($v, $k);
                    if ($o[$k] !== null && $this->db()->value('SELECT 1 FROM users WHERE id = ?', [$o[$k]]) === null) {
                        throw P3::bad('Esnaf hesabı bulunamadı.');
                    }
                    break;
            }
        }
        if ($create && !isset($o['name'])) {
            throw P3::bad('Eksik alan: name.');
        }
        if (($o['merchant_code'] ?? '') === '') {
            unset($o['merchant_code']);
            if (array_key_exists('merchant_code', $b)) {
                $o['merchant_code'] = null;
            }
        }
        return $o;
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function create(Ctx $c, array $b): array
    {
        Policy::require($c->isSuper());
        \UmreApi\Http\Json::only($b, self::FIELDS);
        $v = $this->clean($b, true);
        $id = P3::newId(10);
        $now = Db::ts($this->s->clock->now());
        $v['id'] = $id;
        $v['created_at'] = $now;
        $v['updated_at'] = $now;
        $cols = array_keys($v);
        try {
            $this->db()->exec('INSERT INTO shops (' . implode(', ', $cols) . ') VALUES (' . implode(', ', array_fill(0, count($cols), '?')) . ')', array_values($v));
        } catch (\PDOException $e) {
            if (Db::isUniqueViolation($e)) {
                throw P3::conflict('conflict', 'Bu esnaf giriş kodu başka bir dükkanda kullanılıyor.');
            }
            throw $e;
        }
        $this->s->audit()->record($c->actor(), 'shop_create', 'shop', $id, [
            'name' => $v['name'], 'agency_id' => P3::allOut($v['agency_id'] ?? null),
            'discount_percent' => $v['discount_percent'] ?? 0, 'commission_percent' => $v['commission_percent'] ?? 0,
        ]);
        return $this->get($c, $id);
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function patch(Ctx $c, string $id, array $b): array
    {
        $cur = $this->row($id);
        if ($cur === null || !self::canRead($c, $cur)) {
            throw P3::notFound('Dükkan bulunamadı.');
        }
        $merchant = !$c->isSuper();
        if ($merchant) {
            Policy::require($c->shop !== null && $c->shop === $id);
            \UmreApi\Http\Json::only($b, self::MERCHANT_FIELDS);
        } else {
            \UmreApi\Http\Json::only($b, self::FIELDS);
        }
        $v = $this->clean($b, false);
        if ($v === []) {
            return $this->get($c, $id);
        }
        $v['updated_at'] = Db::ts($this->s->clock->now());
        $set = implode(', ', array_map(static fn($k) => "$k = ?", array_keys($v)));
        try {
            $this->db()->exec("UPDATE shops SET $set WHERE id = ?", [...array_values($v), $id]);
        } catch (\PDOException $e) {
            if (Db::isUniqueViolation($e)) {
                throw P3::conflict('conflict', 'Bu esnaf giriş kodu başka bir dükkanda kullanılıyor.');
            }
            throw $e;
        }
        $changed = array_values(array_diff(array_keys($v), ['updated_at', 'logo_base64']));
        $details = ['fields' => $changed];
        foreach (['agency_id', 'discount_percent', 'commission_percent', 'is_active'] as $k) {
            if (array_key_exists($k, $v)) {
                $details[$k] = $k === 'agency_id' ? P3::allOut($v[$k]) : $v[$k];
            }
        }
        $action = array_keys($v) === ['is_active', 'updated_at'] ? 'shop_toggle' : 'shop_update';
        $this->s->audit()->record($c->actor(), $merchant ? 'shop_merchant_update' : $action, 'shop', $id, $details);
        return $this->get($c, $id);
    }

    /** Sürükle-bırak sırası: ids dizisindeki sıra = sort_order. @param array<string,mixed> $b */
    public function order(Ctx $c, array $b): int
    {
        Policy::require($c->isSuper());
        \UmreApi\Http\Json::only($b, ['ids']);
        $ids = $b['ids'] ?? null;
        if (!is_array($ids) || !array_is_list($ids) || count($ids) > 1000) {
            throw P3::bad('ids dizi olmalı.');
        }
        $ids = array_map(static fn($x) => P3::id($x, 'ids'), $ids);
        $now = Db::ts($this->s->clock->now());
        return $this->db()->tx(function (Db $d) use ($ids, $now): int {
            $n = 0;
            foreach ($ids as $i => $id) {
                $n += $d->exec('UPDATE shops SET sort_order = ?, updated_at = ? WHERE id = ?', [$i, $now, $id]);
            }
            return $n;
        });
    }

    public function delete(Ctx $c, string $id): void
    {
        Policy::require($c->isSuper());
        $cur = $this->row($id);
        if ($cur === null) {
            throw P3::notFound('Dükkan bulunamadı.');
        }
        try {
            $this->db()->tx(function (Db $d) use ($id): void {
                // Kullanılmamış kodlar dükkana bağlı değil; işlem geçmişi olan dükkan silinemez (RESTRICT).
                $d->exec('DELETE FROM shops WHERE id = ?', [$id]);
            });
        } catch (\PDOException $e) {
            if (Db::sqlState($e) === '23503') {
                throw P3::conflict('conflict', 'İşlem geçmişi olan dükkan silinemez; pasif yapın.');
            }
            throw $e;
        }
        $this->s->audit()->record($c->actor(), 'shop_delete', 'shop', $id, ['name' => $cur['name']]);
    }

    /** Görüntülenme sayacı. Aynı kişi aynı dükkanı 10 dk içinde tekrar açarsa sayılmaz. @return array{counted:bool} */
    public function view(Ctx $c, string $id): array
    {
        $r = $this->row($id);
        if ($r === null || !($r['agency_id'] === null || Policy::myAgency($c, $r['agency_id']))) {
            throw P3::notFound('Dükkan bulunamadı.');
        }
        if ($this->s->limiter->hit('shopview:' . $c->uid . ':' . $id, 1, 600) > 0) {
            return ['counted' => false];
        }
        $this->db()->exec('UPDATE shops SET view_count = view_count + 1 WHERE id = ?', [$id]);
        return ['counted' => true];
    }

    public static function forbiddenIfNotMerchant(Ctx $c): void
    {
        if ($c->role !== 'esnaf' || $c->shop === null) {
            throw new ApiException(403, 'forbidden', 'Bu işlem yalnız esnaf hesabıyla yapılır.');
        }
    }
}
