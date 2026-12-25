<?php
declare(strict_types=1);

namespace UmreApi\Modules\Users;

use UmreApi\Auth\PgAccounts;

/** users alanlarının doğrulanması ve biçimi. */
final class UserFields
{
    /** Hesap yönetimiyle açılabilen türler (esnaf P3'te, dükkanla birlikte açılır). */
    public const CREATABLE = ['super_admin', 'yonetici', 'acente_admin', 'rehber', 'destek', 'muhasebe', 'misafir'];
    /** Acentesiz açılan türler (yönetici acenteli de olabilir). */
    public const AGENCYLESS = ['super_admin', 'yonetici', 'destek', 'muhasebe'];
    /** Acentesiz OLAMAYAN türler. */
    public const NEEDS_AGENCY = ['acente_admin', 'rehber', 'misafir'];
    public const CITIES = ['mekke', 'medine'];
    public const ASSIGN = ['mekke_seferi_id', 'medine_seferi_id', 'mekke_otel_id', 'medine_otel_id', 'mekke_oda_id', 'medine_oda_id'];

    /** 'gg.aa.yyyy' ya da 'yyyy-aa-gg' => 'yyyy-aa-gg' (PG date). null/'' => null. */
    public static function parseBirth(mixed $v): ?string
    {
        if ($v === null || $v === '') {
            return null;
        }
        if (!is_string($v)) {
            throw In::bad('dogum_tarihi metin olmalı (gg.aa.yyyy).');
        }
        $v = trim($v);
        if (preg_match('/^(\d{1,2})[.\/-](\d{1,2})[.\/-](\d{4})$/D', $v, $m) === 1) {
            [$d, $mo, $y] = [(int)$m[1], (int)$m[2], (int)$m[3]];
        } elseif (preg_match('/^(\d{4})-(\d{2})-(\d{2})$/D', $v, $m) === 1) {
            [$y, $mo, $d] = [(int)$m[1], (int)$m[2], (int)$m[3]];
        } else {
            throw In::bad('dogum_tarihi gg.aa.yyyy biçiminde olmalı.');
        }
        if (!checkdate($mo, $d, $y) || $y < 1900 || $y > 2100) {
            throw In::bad('dogum_tarihi geçersiz.');
        }
        return sprintf('%04d-%02d-%02d', $y, $mo, $d);
    }

    /** PG date => uygulamanın gösterdiği 'gg.aa.yyyy'. */
    public static function formatBirth(mixed $v): ?string
    {
        if (!is_string($v) || preg_match('/^(\d{4})-(\d{2})-(\d{2})/', $v, $m) !== 1) {
            return null;
        }
        return $m[3] . '.' . $m[2] . '.' . $m[1];
    }

    public static function tc(mixed $v): ?string
    {
        if ($v === null || $v === '') {
            return null;
        }
        if (!is_string($v) || !PgAccounts::isTc(trim($v))) {
            throw In::bad('Geçerli bir TC kimlik numarası girin.');
        }
        return trim($v);
    }

    /** Ad: kontrol karakterleri atılır, boşluklar sadeleşir, 1-80. */
    public static function name(mixed $v): string
    {
        if (!is_string($v)) {
            throw In::bad('user_name metin olmalı.');
        }
        $v = trim((string)preg_replace('/\s+/u', ' ', (string)preg_replace('/[\x00-\x1F\x7F\x{200B}-\x{200F}\x{2028}-\x{202E}]/u', '', $v)));
        $n = mb_strlen($v);
        if ($n < 1 || $n > 80) {
            throw In::bad('Ad 1-80 karakter olmalı.');
        }
        return $v;
    }
}
