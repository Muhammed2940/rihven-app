<?php
declare(strict_types=1);

namespace UmreApi\Modules\Users;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\PgAccounts;
use UmreApi\Auth\Policy;
use UmreApi\Auth\RefreshTokens;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Me\MeService;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Request;
use UmreApi\Secrets;
use UmreApi\Services;

/**
 * Kullanıcı yönetimi (P1): liste/okuma (alan süzgeçli), hesap açma, gizli bilgi yenileme,
 * düzenleme, silme, acenteden ayırma, kişi bazlı rehber ataması. Sözleşme: API_SOZLESME.md §7.
 */
final class UserService
{
    /** PATCH /v1/users/{id} ile değiştirilebilen alanlar (yetki alan alan aşağıda). */
    public const PATCH_FIELDS = [
        'user_name', 'user_tel', 'user_tc', 'user_type', 'cinsiyet', 'dogum_tarihi', 'agency_id', 'rehber_uid',
        'mekke_seferi_id', 'medine_seferi_id', 'mekke_otel_id', 'medine_otel_id', 'mekke_oda_id', 'medine_oda_id',
        'email', 'account_kind', 'disabled', 'location_consent', 'last_active_at',
    ];
    /** Misafirin gördüğü personel kaydı (user_tc, login_id, e-posta YOK). */
    public const LIMITED_FIELDS = ['id', 'user_type', 'user_name', 'user_tel', 'agency_id'];

    private UserAccess $acc;

    public function __construct(private Services $s)
    {
        $this->acc = new UserAccess($s);
    }

    public function access(): UserAccess
    {
        return $this->acc;
    }

    // ------------------------------------------------------------------ DTO

    /** @param array<string,mixed> $u @return array<string,mixed> */
    public static function fullDto(array $u): array
    {
        $o = MeService::userDto($u);
        $o['disabled'] = ($u['disabled'] ?? false) === true;
        $o['updated_at'] = Db::iso($u['updated_at'] ?? null);
        return $o;
    }

    /** @param array<string,mixed> $u @return array<string,mixed> */
    public function dto(Ctx $c, array $u, ?string $view = null): array
    {
        $view ??= $this->acc->view($c, $u);
        if ($view === 'full') {
            return self::fullDto($u);
        }
        $o = [];
        foreach (self::LIMITED_FIELDS as $k) {
            $o[$k] = $u[$k] ?? null;
        }
        $o['limited'] = true;
        return $o;
    }

    /** @return array<string,mixed>|null */
    private function row(Db $d, string $id, bool $lock = false): ?array
    {
        return $d->one('SELECT * FROM users WHERE id = ? AND deleted_at IS NULL' . ($lock ? ' FOR UPDATE' : ''), [$id]);
    }

    /** @param list<?string> $agencies */
    private function publish(Db $d, string $uid, array $agencies, string $tur): void
    {
        RtEvents::publish($d, 'user:' . $uid, $tur, $uid);
        foreach (array_unique(array_filter($agencies, static fn($a) => is_string($a) && $a !== '')) as $a) {
            RtEvents::publish($d, 'agency:' . $a, $tur, $uid);
        }
    }

    // ------------------------------------------------------------------ okuma

    /** GET /v1/users @param array<string,mixed> $q @return list<array<string,mixed>> */
    public function list(Ctx $c, array $q): array
    {
        Policy::require($this->acc->canList($c));
        $where = ['u.deleted_at IS NULL'];
        $p = [];
        $agency = In::qId($q, 'agency_id');
        if ($c->isAgencyAdmin() || $c->is('rehber')) {
            Policy::require($agency === null || $agency === $c->agency);
            $agency = $c->agency;
        }
        if ($agency !== null) {
            $where[] = 'u.agency_id = ?';
            $p[] = $agency;
        }
        if ($c->is('rehber')) {
            $trips = $this->s->policy()->managedTrips($c);
            $where[] = '(u.mekke_seferi_id = ANY(?::text[]) OR u.medine_seferi_id = ANY(?::text[]) OR u.rehber_uid = ?)';
            $arr = MeService::textArray($trips);
            array_push($p, $arr, $arr, $c->uid);
        }
        $types = $q['type'] ?? null;
        if (is_string($types) && $types !== '') {
            $list = array_values(array_filter(explode(',', $types)));
            foreach ($list as $t) {
                if (!in_array($t, ['super_admin', 'yonetici', 'acente_admin', 'rehber', 'misafir', 'esnaf', 'destek', 'muhasebe'], true)) {
                    throw In::bad('type geçersiz.');
                }
            }
            $where[] = 'u.user_type = ANY(?::text[])';
            $p[] = MeService::textArray($list);
        }
        if (($t = In::qId($q, 'trip_id')) !== null) {
            $where[] = '(u.mekke_seferi_id = ? OR u.medine_seferi_id = ?)';
            array_push($p, $t, $t);
        }
        if (($r = In::qId($q, 'rehber_uid')) !== null) {
            $where[] = 'u.rehber_uid = ?';
            $p[] = $r;
        }
        $tc = $q['tc'] ?? null;
        if (is_string($tc) && $tc !== '') {
            $where[] = 'u.user_tc = ?';
            $p[] = $tc;
        }
        $s = $q['q'] ?? null;
        if (is_string($s) && trim($s) !== '') {
            if (mb_strlen($s) > 60) {
                throw In::bad('q en çok 60 karakter.');
            }
            $where[] = "(u.user_name ILIKE ? ESCAPE '\\' OR u.login_id = ?)";
            $p[] = '%' . addcslashes(trim($s), '%_\\') . '%';
            $p[] = trim($s);
        }
        $limit = 2000;
        if (isset($q['limit'])) {
            if (!is_string($q['limit']) || preg_match('/^[0-9]{1,4}$/D', $q['limit']) !== 1 || (int)$q['limit'] < 1) {
                throw In::bad('limit 1-5000 olmalı.');
            }
            $limit = min(5000, (int)$q['limit']);
        }
        $rows = $this->s->db()->all(
            'SELECT u.* FROM users u WHERE ' . implode(' AND ', $where) . ' ORDER BY u.user_name, u.id LIMIT ' . $limit,
            $p
        );
        $out = [];
        foreach ($rows as $u) {
            $v = $this->acc->view($c, $u);
            if ($v !== null) {
                $out[] = $this->dto($c, $u, $v);
            }
        }
        return $out;
    }

    /** GET /v1/users/{id} @return array<string,mixed> */
    public function get(Ctx $c, string $id): array
    {
        $u = $this->row($this->s->db(), $id);
        $v = $u === null ? null : $this->acc->view($c, $u);
        if ($v === null) {
            throw In::notFound('Kullanıcı');
        }
        return $this->dto($c, $u, $v);
    }

    // ------------------------------------------------------------------ hesap açma / gizli bilgi

    private function adminCtx(Request $req): Ctx
    {
        return $this->s->auth()->authenticate($req, (int)($this->s->cfg['admin_max_auth_age'] ?? 43200));
    }

    /** POST /v1/admin/accounts @return array<string,mixed> */
    public function createAccount(Request $req): array
    {
        $c = $this->adminCtx($req);
        $b = Json::body($req);
        Json::only($b, ['user_type', 'agency_id', 'user_name', 'user_tel', 'user_tc', 'cinsiyet', 'dogum_tarihi', 'rehber_uid']);
        $type = $b['user_type'] ?? null;
        if (!is_string($type) || !in_array($type, UserFields::CREATABLE, true)) {
            throw In::bad('Geçerli bir kullanıcı türü gerekli.');
        }
        $agency = In::optId($b, 'agency_id');
        if (in_array($type, ['super_admin', 'destek', 'muhasebe'], true)) {
            $agency = null; // platform personeli acentesiz
        }
        if ($agency === null && in_array($type, UserFields::NEEDS_AGENCY, true)) {
            throw In::bad('Bu kullanıcı türü için acente gerekli.');
        }
        Policy::require($this->acc->canManage($c, $type, $agency));
        $this->s->throttle('act:create:' . $c->uid, (int)($this->s->cfg['create_limit'] ?? 200), (int)($this->s->cfg['create_window'] ?? 86400));
        $db = $this->s->db();
        if ($agency !== null && $db->value('SELECT 1 FROM agencies WHERE id = ?', [$agency]) === null) {
            throw new ApiException(400, 'agency_not_found', 'Acente bulunamadı.');
        }
        $name = array_key_exists('user_name', $b) && $b['user_name'] !== null && $b['user_name'] !== ''
            ? UserFields::name($b['user_name']) : 'Yeni kullanıcı';
        $tel = In::optStr($b, 'user_tel', 30);
        $tc = UserFields::tc($b['user_tc'] ?? null);
        $gender = In::optStr($b, 'cinsiyet', 20);
        $birth = UserFields::parseBirth($b['dogum_tarihi'] ?? null);
        $rehber = $type === 'misafir' ? In::optId($b, 'rehber_uid') : null;
        $kind = PgAccounts::kindFor($type);
        $secret = $kind === 'pin' ? Secrets::pin() : Secrets::password(10);

        // Denetim kaydı hedef kimliğiyle başlar (target_id sonradan değişemez): uid önceden üretilir.
        $uid = RefreshTokens::newId();
        $audit = $this->s->audit();
        $aid = $audit->start($c->actor(), 'user_create', 'user', $uid, $name, ['via' => 'pg', 'user_type' => $type, 'agency_id' => $agency ?? '']);
        try {
            $out = $db->tx(function (Db $d) use ($c, $uid, $type, $agency, $name, $tel, $tc, $gender, $birth, $rehber, $kind, $secret) {
                if ($rehber !== null) {
                    $this->checkRehber($d, $rehber, $agency, $uid);
                }
                $d->exec(
                    'INSERT INTO users (id, user_type, agency_id, user_name, user_tel, user_tc, cinsiyet, dogum_tarihi, rehber_uid, auth_provider, created_at, updated_at)
                     VALUES (?, ?, ?, ?, ?, ?, ?, ?::date, ?, ?, ?, ?)',
                    [$uid, $type, $agency, $name, $tel, $tc, $gender, $birth, $rehber, $kind === 'pin' ? 'pin' : 'password',
                     Db::ts($this->s->clock->now()), Db::ts($this->s->clock->now())]
                );
                $loginId = $this->s->accounts()->ensureLoginId($uid);
                $this->s->accounts()->storeSecret($uid, $kind, $secret, $c->uid);
                (new IlkSifreler($this->s))->put($d, $uid, $agency, $type, $loginId, $secret);
                if ($rehber !== null) {
                    $this->syncGuide($d, $uid, null, $rehber);
                }
                $this->publish($d, $uid, [$agency], 'user_created');
                return ['login_id' => $loginId, 'user' => $this->row($d, $uid)];
            });
        } catch (\Throwable $e) {
            $audit->finish($aid, ['status' => 'failed']);
            throw $this->mapDbError($e);
        }
        $audit->finish($aid, ['status' => 'ok', 'details' => ['via' => 'pg', 'user_type' => $type, 'agency_id' => $agency ?? '', 'login_id' => $out['login_id']]]);
        return ['uid' => $uid, 'login_id' => $out['login_id'], 'secret' => $secret, 'user' => self::fullDto((array)$out['user'])];
    }

    /** POST /v1/admin/reset-secret @return array<string,mixed> */
    public function resetSecret(Request $req): array
    {
        $c = $this->adminCtx($req);
        $b = Json::body($req);
        Json::only($b, ['uid']);
        $uid = $b['uid'] ?? null;
        if (!In::isId($uid)) {
            throw In::bad('Geçerli bir kullanıcı uid gerekli.');
        }
        if ($uid === $c->uid) {
            throw new ApiException(403, 'forbidden', 'Kendi PIN/şifreniz için "Şifremi değiştir"i kullanın.');
        }
        $this->s->throttle('act:reset:' . $c->uid, (int)($this->s->cfg['reset_limit'] ?? 60), (int)($this->s->cfg['reset_window'] ?? 3600));
        $db = $this->s->db();
        $u = $this->row($db, $uid);
        // Bulunamayan ile yetkisiz aynı yanıt (hesap varlığı sızmaz).
        if ($u === null || !$this->acc->rootGuard($c, $uid)
            || !$this->acc->canManage($c, (string)$u['user_type'], $u['agency_id'], (string)$u['account_kind'])) {
            throw Policy::forbidden();
        }
        if (!in_array($u['user_type'], UserFields::CREATABLE, true) || $u['account_kind'] === 'bireysel') {
            throw In::bad('Bu hesap türü için gizli bilgi üretilemez.');
        }
        $kind = PgAccounts::kindFor((string)$u['user_type']);
        $secret = $kind === 'pin' ? Secrets::pin() : Secrets::password(10);
        $audit = $this->s->audit();
        $aid = $audit->start($c->actor(), 'secret_reset', 'user', $uid, (string)$u['user_name'], ['kind' => $kind]);
        try {
            $loginId = $db->tx(function (Db $d) use ($c, $u, $uid, $kind, $secret) {
                $loginId = $this->s->accounts()->ensureLoginId($uid);
                $this->s->accounts()->storeSecret($uid, $kind, $secret, $c->uid); // eski kilitler de düşer
                (new IlkSifreler($this->s))->put($d, $uid, $u['agency_id'], (string)$u['user_type'], $loginId, $secret);
                $d->exec('UPDATE users SET auth_migrated = true WHERE id = ?', [$uid]);
                $this->s->refreshTokens()->revokeAll($uid, 'secret_reset');
                $this->s->authState()->bump($uid);
                return $loginId;
            });
        } catch (\Throwable $e) {
            $audit->finish($aid, ['status' => 'failed']);
            throw $e;
        }
        $audit->finish($aid, ['status' => 'ok', 'details' => ['login_id' => $loginId, 'kind' => $kind]]);
        return ['uid' => $uid, 'login_id' => $loginId, 'secret' => $secret];
    }

    // ------------------------------------------------------------------ düzenleme

    /** PATCH /v1/users/{id} @param array<string,mixed> $b @return array<string,mixed> */
    public function patch(Ctx $c, string $id, array $b): array
    {
        Json::only($b, self::PATCH_FIELDS);
        if ($b === []) {
            throw In::bad('Değiştirilecek alan yok.');
        }
        $set = $this->parsePatch($b);
        $res = $this->s->db()->tx(function (Db $d) use ($c, $id, $set) {
            $before = $this->row($d, $id, true);
            if ($before === null || $this->acc->view($c, $before) === null) {
                throw In::notFound('Kullanıcı');
            }
            $after = array_merge($before, $set);
            $keys = array_keys($set);
            $selfOk = $id === $c->uid
                && array_diff($keys, array_merge(UserAccess::SELF_FIELDS, $before['account_kind'] === 'bireysel' ? UserAccess::SELF_BIREYSEL : [])) === [];
            if (!$selfOk) {
                Policy::require($this->acc->canAdminUpdate($c, $before, $after));
                if (array_key_exists('location_consent', $set) && $id !== $c->uid) {
                    throw new ApiException(403, 'forbidden', 'Konum rızasını yalnız kişi kendisi verir.');
                }
                if ((array_key_exists('disabled', $set) || array_key_exists('email', $set)) && !$c->isSuper()) {
                    throw Policy::forbidden();
                }
                if (array_key_exists('disabled', $set) && $id === $c->uid) {
                    throw new ApiException(403, 'forbidden', 'Kendi hesabınızı devre dışı bırakamazsınız.');
                }
            }
            $agencyChanged = $before['agency_id'] !== $after['agency_id'];
            if ($agencyChanged) {
                foreach (array_merge(UserFields::ASSIGN, ['rehber_uid']) as $k) {
                    if (!array_key_exists($k, $set)) {
                        $after[$k] = $set[$k] = null;
                    }
                }
            }
            if ($after['user_type'] !== 'misafir' && $after['rehber_uid'] !== null) {
                $after['rehber_uid'] = $set['rehber_uid'] = null;
            }
            $this->checkRefs($d, $after);
            $cols = [];
            $p = [];
            foreach ($set as $k => $v) {
                $cols[] = $k === 'dogum_tarihi' ? "$k = ?::date" : "$k = ?";
                $p[] = $v;
            }
            $cols[] = 'updated_at = ?';
            $p[] = Db::ts($this->s->clock->now());
            $p[] = $id;
            $d->exec('UPDATE users SET ' . implode(', ', $cols) . ' WHERE id = ?', $p);

            if ($agencyChanged && $before['agency_id'] !== null) {
                $d->exec('DELETE FROM trip_managers WHERE user_id = ? AND agency_id = ?', [$id, $before['agency_id']]);
            }
            if ($before['user_type'] === 'rehber' && $after['user_type'] !== 'rehber') {
                $this->dropGuide($d, $id);
            }
            if ($after['user_type'] === 'misafir' && $before['user_type'] !== 'misafir') {
                $d->exec('DELETE FROM trip_managers WHERE user_id = ?', [$id]);
            }
            if ($before['rehber_uid'] !== $after['rehber_uid']) {
                $this->syncGuide($d, $id, $before['rehber_uid'], $after['rehber_uid']);
            }
            if ($agencyChanged || $before['user_type'] !== $after['user_type'] || ($after['disabled'] === true && $before['disabled'] !== true)) {
                $this->s->authState()->bump($id);
            }
            if ($after['disabled'] === true && $before['disabled'] !== true) {
                $this->s->refreshTokens()->revokeAll($id, 'disabled');
            }
            $this->publish($d, $id, [$before['agency_id'], $after['agency_id']], 'user_updated');
            return ['before' => $before, 'user' => $this->row($d, $id)];
        });
        $before = $res['before'];
        $u = (array)$res['user'];
        if ($before['user_type'] !== $u['user_type']) {
            $this->s->audit()->record($c->actor(), 'role_change', 'user', $id, ['from' => $before['user_type'], 'to' => $u['user_type'], 'agency_id' => $u['agency_id'] ?? '']);
        } elseif ($id !== $c->uid || array_diff(array_keys($set), UserAccess::SELF_FIELDS) !== []) {
            $this->s->audit()->record($c->actor(), 'user_update', 'user', $id, ['fields' => array_keys($set), 'agency_id' => $u['agency_id'] ?? '']);
        }
        return $this->dto($c, $u);
    }

    /** @param array<string,mixed> $b @return array<string,mixed> sütun => değer */
    private function parsePatch(array $b): array
    {
        $set = [];
        foreach ($b as $k => $v) {
            switch ($k) {
                case 'user_name':
                    $set[$k] = UserFields::name($v);
                    break;
                case 'user_tel':
                    $set[$k] = In::optStr($b, $k, 30);
                    break;
                case 'cinsiyet':
                    $set[$k] = In::optStr($b, $k, 20);
                    break;
                case 'email':
                    $set[$k] = In::optStr($b, $k, 254);
                    break;
                case 'user_tc':
                    $set[$k] = UserFields::tc($v);
                    break;
                case 'dogum_tarihi':
                    $set[$k] = UserFields::parseBirth($v);
                    break;
                case 'user_type':
                    if (!is_string($v) || !in_array($v, UserFields::CREATABLE, true)) {
                        throw In::bad('Geçerli bir kullanıcı türü gerekli.');
                    }
                    $set[$k] = $v;
                    break;
                case 'account_kind':
                    if (!in_array($v, ['standart', 'bireysel'], true)) {
                        throw In::bad('account_kind standart ya da bireysel olmalı.');
                    }
                    $set[$k] = $v;
                    break;
                case 'disabled':
                case 'location_consent':
                    $set[$k] = In::bool($b, $k);
                    break;
                case 'last_active_at':
                    if ($v !== true) {
                        throw In::bad('last_active_at yalnız true olabilir (sunucu zamanı yazılır).');
                    }
                    $set[$k] = Db::ts($this->s->clock->now());
                    break;
                default: // kimlik alanları: agency_id, rehber_uid, atamalar
                    $set[$k] = In::optId($b, $k);
            }
        }
        return $set;
    }

    /** Bağlı kayıtlar sonraki acenteyle tutarlı mı. @param array<string,mixed> $u */
    private function checkRefs(Db $d, array $u): void
    {
        $ag = $u['agency_id'];
        if ($ag !== null && $d->value('SELECT 1 FROM agencies WHERE id = ?', [$ag]) === null) {
            throw new ApiException(400, 'agency_not_found', 'Acente bulunamadı.');
        }
        if (in_array($u['user_type'], UserFields::NEEDS_AGENCY, true) && $ag === null && $u['account_kind'] !== 'bireysel') {
            throw In::bad('Bu kullanıcı türü için acente gerekli.');
        }
        foreach (UserFields::CITIES as $city) {
            $t = $u[$city . '_seferi_id'];
            $h = $u[$city . '_otel_id'];
            $r = $u[$city . '_oda_id'];
            if ($t !== null && $d->value('SELECT 1 FROM trips WHERE id = ? AND agency_id IS NOT DISTINCT FROM ?', [$t, $ag]) === null) {
                throw In::bad("{$city}_seferi_id bu acentenin seferi değil.");
            }
            if ($h !== null && $d->value('SELECT 1 FROM hotels WHERE id = ? AND agency_id IS NOT DISTINCT FROM ?', [$h, $ag]) === null) {
                throw In::bad("{$city}_otel_id bu acentenin oteli değil.");
            }
            if ($r !== null) {
                $hotel = $d->value('SELECT hotel_id FROM rooms WHERE id = ? AND agency_id IS NOT DISTINCT FROM ?', [$r, $ag]);
                if ($hotel === null || ($h !== null && $hotel !== $h)) {
                    throw In::bad("{$city}_oda_id bu otelin odası değil.");
                }
            }
        }
        if ($u['rehber_uid'] !== null) {
            $this->checkRehber($d, (string)$u['rehber_uid'], $ag, (string)$u['id']);
        }
    }

    private function checkRehber(Db $d, string $rehber, ?string $agency, string $haci): void
    {
        if ($rehber === $haci || $agency === null
            || $d->value("SELECT 1 FROM users WHERE id = ? AND user_type = 'rehber' AND agency_id = ? AND deleted_at IS NULL", [$rehber, $agency]) === null) {
            throw In::bad('rehber_uid aynı acentenin rehberi olmalı.');
        }
    }

    /** guide_assignments aynası (kişi bazlı atama, users.rehber_uid ile aynı işlemde). */
    private function syncGuide(Db $d, string $haci, mixed $old, mixed $new): void
    {
        if (is_string($old) && $old !== '') {
            $d->exec('DELETE FROM guide_assignments WHERE rehber_id = ? AND haci_id = ?', [$old, $haci]);
            RtEvents::publish($d, 'user:' . $old, 'guide_assignments_changed', $haci);
        }
        if (is_string($new) && $new !== '') {
            $d->exec('INSERT INTO guide_assignments (rehber_id, haci_id, created_at) VALUES (?, ?, ?) ON CONFLICT DO NOTHING',
                [$new, $haci, Db::ts($this->s->clock->now())]);
            RtEvents::publish($d, 'user:' . $new, 'guide_assignments_changed', $haci);
        }
    }

    /** Rehber rolü bitti: tüm kişi bazlı atamaları kalkar. */
    private function dropGuide(Db $d, string $rehber): void
    {
        $d->exec('DELETE FROM guide_assignments WHERE rehber_id = ?', [$rehber]);
        $d->exec('UPDATE users SET rehber_uid = NULL WHERE rehber_uid = ?', [$rehber]);
    }

    private function mapDbError(\Throwable $e): \Throwable
    {
        if ($e instanceof \PDOException && Db::isUniqueViolation($e) && str_contains($e->getMessage(), 'users_tc_uniq')) {
            return new ApiException(409, 'tc_exists', 'Bu TC kimlik numarasıyla kayıtlı bir kullanıcı var.');
        }
        if ($e instanceof \PDOException && Db::sqlState($e) === '23514') {
            return In::bad('Kayıt kurallara uymuyor (tür/acente).');
        }
        return $e;
    }

    // ------------------------------------------------------------------ silme / ayırma

    /** DELETE /v1/users/{id} (yumuşak silme; oturumlar kapanır, giriş ID'si yeniden kullanılmaz). */
    public function delete(Ctx $c, string $id): void
    {
        $u = $this->s->db()->tx(function (Db $d) use ($c, $id) {
            $u = $this->row($d, $id, true);
            if ($u === null || $this->acc->view($c, $u) === null) {
                throw In::notFound('Kullanıcı');
            }
            Policy::require($this->acc->canDelete($c, $u));
            $d->exec('DELETE FROM trip_managers WHERE user_id = ?', [$id]);
            $d->exec('DELETE FROM guide_assignments WHERE rehber_id = ? OR haci_id = ?', [$id, $id]);
            $d->exec('UPDATE users SET rehber_uid = NULL WHERE rehber_uid = ?', [$id]);
            $d->exec('DELETE FROM auth_secrets WHERE user_id = ?', [$id]);
            $d->exec('DELETE FROM auth_identities WHERE user_id = ?', [$id]);
            $d->exec('DELETE FROM ilk_sifreler WHERE user_id = ?', [$id]);
            $d->exec('DELETE FROM agency_link_requests WHERE user_id = ?', [$id]);
            // Kişisel kalıntılar (P7): bildirim cihazları, Aile Takibi bağlantıları, paket hakkı, son konum.
            $d->exec('DELETE FROM push_devices WHERE user_id = ?', [$id]);
            $d->exec('DELETE FROM tracking_links WHERE owner_uid = ?', [$id]);
            $d->exec('DELETE FROM entitlements WHERE user_id = ?', [$id]);
            $d->exec('DELETE FROM user_locations WHERE user_id = ?', [$id]);
            $this->purgePersonal($d, $id, $u);
            $now = Db::ts($this->s->clock->now());
            $d->exec('UPDATE users SET deleted_at = ?, disabled = true, rehber_uid = NULL, mekke_seferi_id = NULL, medine_seferi_id = NULL,
                        mekke_otel_id = NULL, medine_otel_id = NULL, mekke_oda_id = NULL, medine_oda_id = NULL, updated_at = ? WHERE id = ?',
                [$now, $now, $id]);
            $this->s->refreshTokens()->revokeAll($id, 'deleted');
            $this->s->authState()->bump($id);
            $this->publish($d, $id, [$u['agency_id']], 'user_deleted');
            return $u;
        });
        $this->s->audit()->record($c->actor(), 'user_delete', 'user', $id, ['user_type' => $u['user_type'], 'agency_id' => $u['agency_id'] ?? '']);
    }

    /**
     * Yumuşak silmede satır kaldığı için CASCADE çalışmaz: kişisel kayıtlar burada silinir (Worker
     * account_delete.js karşılığı). Bireysel hesapta profil alanları da anonimleştirilir.
     * @param array<string,mixed> $u
     */
    private function purgePersonal(Db $d, string $id, array $u): void
    {
        foreach (['konaklama' => ['user_id'], 'chat_pubs' => ['user_id'], 'sos_pubs' => ['user_id'], 'location_history' => ['user_id'],
            'arkadas_kodlari' => ['uid'], 'arkadasliklar' => ['uye_a', 'uye_b'], 'friend_invites' => ['owner_uid'],
            'friend_requests' => ['owner_uid', 'requester_uid'], 'friend_links' => ['owner_uid', 'friend_uid'],
            'friend_keys' => ['recipient_uid', 'sender_uid'], 'friend_fixes' => ['user_id'],
            'friend_msgs' => ['recipient_uid', 'from_uid']] as $tablo => $sutunlar) {
            $d->exec("DELETE FROM $tablo WHERE " . implode(' OR ', array_map(static fn(string $k) => "$k = ?", $sutunlar)),
                array_fill(0, count($sutunlar), $id));
        }
        // Aşağısı Worker account_delete.js ile aynı: silinir ya da (saklanması gereken kayıtta) ad kaldırılır.
        $anon = 'Silinmiş kullanıcı';
        $d->exec('DELETE FROM sos_alerts WHERE uid = ?', [$id]);
        foreach (['relayed_by', 'acked_by', 'resolved_by'] as $k) {
            $d->exec("UPDATE sos_alerts SET {$k}_name = ? WHERE $k = ?", [$anon, $id]);
        }
        $this->purgeHatim($d, $id, $anon);
        $d->exec('DELETE FROM telsiz_talk_requests WHERE user_id = ?', [$id]);
        $d->exec('DELETE FROM cami_bilgi_onerileri WHERE uid = ?', [$id]);
        $d->exec('DELETE FROM notifications WHERE target_user_id = ?', [$id]);
        $d->exec('UPDATE agency_messages SET from_name = ? WHERE from_uid = ?', [$anon, $id]);
        // Sohbetler: kişinin mesajları silinir, karşı tarafta adı ve son mesaj önizlemesi kalmaz.
        $d->exec('DELETE FROM mesajlar WHERE gonderen = ?', [$id]);
        $d->exec('UPDATE sohbet_uyeleri SET ad = ? WHERE user_id = ?', [$anon, $id]);
        $d->exec("UPDATE sohbetler SET son_mesaj_metin = '' WHERE son_mesaj_gonderen = ?", [$id]);
        // Esnaf kayıtları yasal olarak kalır; ad ve serbest metin kaldırılır.
        $d->exec('UPDATE shop_tokens SET guest_name = ? WHERE guest_uid = ?', [$anon, $id]);
        $d->exec('UPDATE shop_transactions SET guest_name = ? WHERE guest_uid = ?', [$anon, $id]);
        $d->exec('UPDATE point_adjustments SET guest_name = ? WHERE guest_uid = ?', [$anon, $id]);
        $d->exec('UPDATE shop_reviews SET comment = NULL WHERE guest_uid = ?', [$id]);
        if (($u['account_kind'] ?? '') === 'bireysel') {
            $d->exec("UPDATE users SET user_name = 'Silinmiş kullanıcı', user_tel = NULL, user_tc = NULL, email = NULL,
                        cinsiyet = NULL, dogum_tarihi = NULL WHERE id = ?", [$id]);
        }
    }

    /**
     * Toplu Hatim (Firebase davranışı): sahibi olduğu gruplar parçalarıyla silinir; diğerlerinden
     * üyeliği düşer, alınmış parçaları boşa çıkar, bitirdiklerinde ve akış satırında adı kalmaz.
     */
    private function purgeHatim(Db $d, string $id, string $anon): void
    {
        $bildir = static function (string $gid) use ($d): void {
            RtEvents::publish($d, 'hatim:' . $gid, 'hatim_updated', $gid);
        };
        foreach ($d->all('DELETE FROM hatim_groups WHERE owner_uid = ? RETURNING id', [$id]) as $g) {
            $bildir((string)$g['id']);
        }
        $gruplar = $d->all('SELECT group_id AS id FROM hatim_members WHERE user_id = ?
            UNION SELECT group_id FROM hatim_parts WHERE uid = ?', [$id, $id]);
        $d->exec('UPDATE hatim_groups SET member_count = GREATEST(member_count - 1, 0)
                  WHERE id IN (SELECT group_id FROM hatim_members WHERE user_id = ? AND left_at IS NULL)', [$id]);
        $d->exec('DELETE FROM hatim_members WHERE user_id = ?', [$id]);
        $d->exec("DELETE FROM hatim_parts WHERE uid = ? AND status = 'taken'", [$id]);
        $d->exec('UPDATE hatim_parts SET uid = NULL, name = ? WHERE uid = ?', [$anon, $id]);
        $d->exec("UPDATE hatim_groups SET last_event = jsonb_set(last_event, '{name}', to_jsonb(?::text)) WHERE last_event->>'uid' = ?", [$anon, $id]);
        foreach ($gruplar as $g) {
            $bildir((string)$g['id']);
        }
    }

    /** POST /v1/users/{id}/unlink ve /v1/me/leave-agency: bireysel kullanıcı acenteden ayrılır. @return array<string,mixed> */
    public function unlink(Ctx $c, string $id): array
    {
        $u = $this->s->db()->tx(function (Db $d) use ($c, $id) {
            $u = $this->row($d, $id, true);
            if ($u === null || $this->acc->view($c, $u) === null) {
                throw In::notFound('Kullanıcı');
            }
            if (($u['account_kind'] ?? '') !== 'bireysel' || $u['agency_id'] === null) {
                throw new ApiException(409, 'not_linked', 'Kullanıcı bir acenteye bağlı bireysel hesap değil.');
            }
            Policy::require($this->acc->canUnlink($c, $u));
            $d->exec('UPDATE users SET agency_id = NULL, rehber_uid = NULL, mekke_seferi_id = NULL, medine_seferi_id = NULL,
                        mekke_otel_id = NULL, medine_otel_id = NULL, mekke_oda_id = NULL, medine_oda_id = NULL, updated_at = ? WHERE id = ?',
                [Db::ts($this->s->clock->now()), $id]);
            $d->exec('DELETE FROM guide_assignments WHERE haci_id = ?', [$id]);
            $d->exec('DELETE FROM trip_managers WHERE user_id = ?', [$id]);
            $this->s->authState()->bump($id);
            $this->publish($d, $id, [$u['agency_id']], 'agency_unlinked');
            return $u;
        });
        $this->s->audit()->record($c->actor(), 'agency_unlink', 'user', $id, ['agency_id' => $u['agency_id']]);
        return self::fullDto((array)$this->row($this->s->db(), $id));
    }

    // ------------------------------------------------------------------ kişi bazlı rehber ataması

    /** GET /v1/guide-assignments/{rehberUid} @return array<string,mixed> */
    public function guides(Ctx $c, string $rehber): array
    {
        $db = $this->s->db();
        $r = $this->row($db, $rehber);
        if ($r === null || $r['user_type'] !== 'rehber'
            || !($c->uid === $rehber || $c->isGlobal() || ($c->isAgencyAdmin() && Policy::myAgency($c, $r['agency_id'])))) {
            throw In::notFound('Rehber');
        }
        $ids = array_map('strval', array_column($db->all(
            'SELECT g.haci_id FROM guide_assignments g JOIN users u ON u.id = g.haci_id
             WHERE g.rehber_id = ? AND u.deleted_at IS NULL ORDER BY g.haci_id',
            [$rehber]
        ), 'haci_id'));
        return ['rehber_uid' => $rehber, 'haci_ids' => $ids];
    }

    /** PUT (on=true) / DELETE (on=false) /v1/guide-assignments/{rehberUid}/{haciUid} @return array<string,mixed> */
    public function setGuide(Ctx $c, string $rehber, string $haci, bool $on): array
    {
        $this->s->db()->tx(function (Db $d) use ($c, $rehber, $haci, $on) {
            $h = $this->row($d, $haci, true);
            if ($h === null || $this->acc->view($c, $h) === null) {
                throw In::notFound('Kullanıcı');
            }
            Policy::require($h['user_type'] === 'misafir' && Policy::sameAgency($c, $h['agency_id']));
            if ($on) {
                $this->checkRehber($d, $rehber, $h['agency_id'], $haci);
                if ($h['rehber_uid'] === $rehber) {
                    return;
                }
                $new = $rehber;
            } else {
                if ($h['rehber_uid'] !== $rehber) {
                    return;
                }
                $new = null;
            }
            $d->exec('UPDATE users SET rehber_uid = ?, updated_at = ? WHERE id = ?', [$new, Db::ts($this->s->clock->now()), $haci]);
            $this->syncGuide($d, $haci, $h['rehber_uid'], $new);
            $this->publish($d, $haci, [$h['agency_id']], 'user_updated');
        });
        return $this->guides($c, $rehber);
    }
}
