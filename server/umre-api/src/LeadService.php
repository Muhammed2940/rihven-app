<?php
declare(strict_types=1);

namespace UmreApi;

/**
 * Web sitesi başvuruları (POST /v1/web/lead, /v1/web/deletion-request).
 * Sözleşme: umrerehberim-web/docs/YONETIM_SOZLESME.md ("leads", "email_outbox").
 * Doğrulama + belge (dosya) saklama + Firestore yazımı. IP bu sınıfa hiç gelmez (saklanmaz).
 */
final class LeadService
{
    public const MIN_FILL_MS = 3000;
    public const MAX_FILE = 10 * 1024 * 1024;

    /** tür => [zorunlu alanlar, isteğe bağlı alanlar] (site src/lib/form.ts ile aynı adlar) */
    public const FORMS = [
        'acente' => [['adSoyad', 'kurum', 'telefon', 'eposta'], ['yillikHaci', 'not']],
        'esnaf' => [['isletmeAdi', 'isletmeTuru', 'sehir', 'yetkili', 'eposta', 'telefon'], []],
        'rehber' => [['adSoyad', 'telefon', 'eposta', 'bolge'], ['diller', 'deneyim']],
        'destek' => [['adSoyad', 'eposta', 'mesaj'], ['konu', 'telefon']],
        'silme' => [['eposta'], ['adSoyad', 'aciklama']],
        'full_umre' => [['adSoyad', 'telefon', 'eposta'], ['kisi', 'ay', 'not']],
    ];

    /** Alan başına en çok karakter; listede olmayan alan 4000. */
    private const MAX_LEN = [
        'eposta' => 254, 'telefon' => 40, 'adSoyad' => 120, 'yetkili' => 120,
        'kurum' => 160, 'isletmeAdi' => 160, 'sehir' => 80,
    ];
    private const OTHER_MAX = 4000;

    /** İmza => [uzantı, mime] */
    private const SIGNATURES = [
        ['%PDF-', 'pdf', 'application/pdf'],
        ["\xFF\xD8\xFF", 'jpg', 'image/jpeg'],
        ["\x89PNG\r\n\x1A\n", 'png', 'image/png'],
    ];

    /** @param array<int,string> $notify bildirim e-posta adresleri (boş: bildirim yok) */
    public function __construct(
        private FirestoreClient $db,
        private Clock $clock,
        private ?string $uploadsDir,
        private array $notify = []
    ) {
    }

    /** Bal tuzağı dolu ya da form çok hızlı doldurulmuşsa true (yanıt "başarılı" ama kayıt yok). */
    public static function isBot(array $post): bool
    {
        $hp = $post['hp'] ?? '';
        if (is_array($hp) || trim((string)$hp) !== '') {
            return true;
        }
        $sure = $post['sure'] ?? '';
        return !is_string($sure) || !ctype_digit($sure) || strlen($sure) > 12 || (int)$sure < self::MIN_FILL_MS;
    }

    /**
     * @param array<string,mixed> $post
     * @param array<string,mixed> $files
     * @return string oluşturulan başvuru id'si
     */
    public function submit(?string $forceTur, array $post, array $files): string
    {
        $tur = $forceTur ?? (is_string($post['tur'] ?? null) ? $post['tur'] : '');
        if (!isset(self::FORMS[$tur])) {
            throw $this->bad('Form türü geçersiz.');
        }
        $kvkk = $post['kvkk'] ?? '';
        if (!is_string($kvkk) || !in_array(strtolower($kvkk), ['on', 'true', '1'], true)) {
            throw $this->bad('Aydınlatma metnini onaylamanız gerekiyor.');
        }
        [$required, $optional] = self::FORMS[$tur];
        $v = [];
        foreach (array_merge($required, $optional) as $name) {
            $raw = $post[$name] ?? '';
            if (!is_string($raw)) {
                $raw = '';
            }
            $val = self::clean($raw, in_array($name, ['not', 'mesaj', 'aciklama', 'deneyim'], true));
            if (mb_strlen($val) > (self::MAX_LEN[$name] ?? self::OTHER_MAX)) {
                throw $this->bad('Bir alan çok uzun.');
            }
            if ($val === '' && in_array($name, $required, true)) {
                throw $this->bad('Lütfen zorunlu alanları doldurun.');
            }
            if ($val !== '') {
                $v[$name] = $val;
            }
        }
        if (isset($v['eposta']) && filter_var($v['eposta'], FILTER_VALIDATE_EMAIL) === false) {
            throw $this->bad('E-posta adresi geçersiz.');
        }
        $dil = is_string($post['dil'] ?? null) && in_array($post['dil'], ['tr', 'en', 'ar'], true) ? $post['dil'] : 'tr';

        $belge = null;
        $stored = null;
        if ($tur === 'rehber' && isset($files['belge']) && is_array($files['belge'])) {
            $belge = $this->storeFile($files['belge']);
            $stored = $belge === null ? null : $this->uploadsDir . DIRECTORY_SEPARATOR . $belge['anahtar'];
        }

        $now = new Ts($this->clock->now());
        $doc = [
            'tur' => $tur,
            'durum' => 'yeni',
            'ad' => $v['adSoyad'] ?? $v['yetkili'] ?? '',
            'eposta' => $v['eposta'] ?? '',
            'telefon' => $v['telefon'] ?? '',
            'firma' => $v['kurum'] ?? $v['isletmeAdi'] ?? '',
            'sehir' => $v['sehir'] ?? '',
            'mesaj' => $v['not'] ?? $v['mesaj'] ?? $v['aciklama'] ?? $v['deneyim'] ?? '',
            'alanlar' => $v,
            'dil' => $dil,
            'okundu' => false,
            'atanan_uid' => '',
            'atanan_ad' => '',
            'son_islem' => 'Başvuru web sitesinden alındı',
            'created_at' => $now,
            'updated_at' => $now,
        ];
        if ($belge !== null) {
            $doc['belge'] = $belge;
        }
        try {
            $id = $this->db->add('leads', $doc);
        } catch (\Throwable $e) {
            if ($stored !== null) {
                @unlink($stored);
            }
            throw $e;
        }
        // Yan kayıtlar en iyi çaba: başvuru zaten alındı, kullanıcıya hata göstermeyelim.
        try {
            $this->db->add('leads/' . $id . '/olaylar', [
                'tip' => 'sistem',
                'metin' => 'Başvuru web sitesinden alındı',
                'yazan_uid' => '',
                'yazan_ad' => 'Sistem',
                'zaman' => $now,
            ]);
        } catch (\Throwable $e) {
            error_log('Başvuru olayı yazılamadı: ' . $e->getMessage());
        }
        foreach ($this->notify as $to) {
            try {
                $this->db->add('email_outbox', [
                    'kime' => $to,
                    'kime_ad' => 'Yönetim',
                    'konu' => self::oneLine('Yeni başvuru (' . $tur . '): ' . ($doc['ad'] !== '' ? $doc['ad'] : $doc['eposta']), 200),
                    'govde' => $this->notifyBody($tur, $v, $belge !== null, $id),
                    // lead_id boş: bildirim, başvurunun zaman çizelgesine "e-posta gönderildi" düşürmesin.
                    'lead_id' => '',
                    'durum' => 'bekliyor',
                    'hata' => '',
                    'olusturan_uid' => 'sistem',
                    'olusturan_ad' => 'Sistem',
                    'created_at' => $now,
                ]);
            } catch (\Throwable $e) {
                error_log('Bildirim kuyruğa eklenemedi: ' . $e->getMessage());
            }
        }
        return $id;
    }

    /**
     * Dosyayı doğrular (içerik imzası, boyut) ve rastgele adla saklar.
     * @param array<string,mixed> $f $_FILES girdisi
     * @return array{ad:string,boyut:int,tur:string,anahtar:string}|null dosya yoksa null
     */
    private function storeFile(array $f): ?array
    {
        $err = (int)($f['error'] ?? UPLOAD_ERR_NO_FILE);
        if ($err === UPLOAD_ERR_NO_FILE) {
            return null;
        }
        if ($err === UPLOAD_ERR_INI_SIZE || $err === UPLOAD_ERR_FORM_SIZE) {
            throw new ApiException(413, 'file_too_large', 'Dosya 10 MB sınırını aşıyor.');
        }
        $tmp = $f['tmp_name'] ?? null;
        if ($err !== UPLOAD_ERR_OK || !is_string($tmp) || !is_file($tmp)) {
            throw $this->bad('Dosya yüklenemedi, lütfen tekrar deneyin.');
        }
        $size = (int)filesize($tmp);
        if ($size <= 0) {
            throw $this->bad('Dosya boş.');
        }
        if ($size > self::MAX_FILE) {
            throw new ApiException(413, 'file_too_large', 'Dosya 10 MB sınırını aşıyor.');
        }
        $head = (string)file_get_contents($tmp, false, null, 0, 16);
        $kind = null;
        foreach (self::SIGNATURES as $sig) {
            if (strncmp($head, $sig[0], strlen($sig[0])) === 0) {
                $kind = $sig;
                break;
            }
        }
        if ($kind === null) {
            throw new ApiException(400, 'invalid_file', 'Yalnız PDF, JPG ya da PNG dosyası yüklenebilir.');
        }
        if ($this->uploadsDir === null || $this->uploadsDir === '') {
            throw new \RuntimeException('uploads_dir yapılandırılmamış.');
        }
        if (!is_dir($this->uploadsDir) && !@mkdir($this->uploadsDir, 0700, true) && !is_dir($this->uploadsDir)) {
            throw new \RuntimeException('uploads klasörü oluşturulamadı.');
        }
        $key = bin2hex(random_bytes(16)) . '.' . $kind[1];
        $dest = $this->uploadsDir . DIRECTORY_SEPARATOR . $key;
        if (!@rename($tmp, $dest) && !(@copy($tmp, $dest) && @unlink($tmp))) {
            throw new \RuntimeException('Dosya kaydedilemedi.');
        }
        @chmod($dest, 0600);
        return ['ad' => self::safeName((string)($f['name'] ?? ''), $kind[1]), 'boyut' => $size, 'tur' => $kind[2], 'anahtar' => $key];
    }

    /** Özgün ad: yol bileşeni atılır, yalnız harf/rakam/. _ - boşluk kalır, ≤100 karakter. */
    public static function safeName(string $name, string $ext): string
    {
        $name = str_replace('\\', '/', $name);
        $name = basename($name);
        $name = preg_replace('/[^\p{L}\p{N}._ -]+/u', '_', $name);
        $name = trim((string)$name, " ._-\t");
        if ($name === '') {
            return 'belge.' . $ext;
        }
        return mb_substr($name, 0, 100);
    }

    /** NUL ve denetim karakterleri atılır; çok satırlı alanlarda \n korunur. */
    private static function clean(string $s, bool $multiline): string
    {
        if (!mb_check_encoding($s, 'UTF-8')) {
            return '';
        }
        $s = str_replace("\r\n", "\n", $s);
        $s = preg_replace($multiline ? '/[\x00-\x08\x0B-\x1F\x7F]+/' : '/[\x00-\x1F\x7F]+|\x{0085}|\x{2028}|\x{2029}/u', ' ', $s) ?? '';
        return trim($s);
    }

    /** Başlığa girecek metin: tek satır, CR/LF yok, kısaltılmış. */
    private static function oneLine(string $s, int $max): string
    {
        $s = trim(preg_replace('/[\x00-\x1F\x7F]+|\x{0085}|\x{2028}|\x{2029}/u', ' ', $s) ?? '');
        return mb_substr($s, 0, $max);
    }

    /** @param array<string,string> $v */
    private function notifyBody(string $tur, array $v, bool $hasFile, string $id): string
    {
        $lines = ['Web sitesinden yeni bir başvuru alındı.', '', 'Tür: ' . $tur];
        foreach ($v as $k => $val) {
            $lines[] = $k . ': ' . mb_substr($val, 0, 500);
        }
        if ($hasFile) {
            $lines[] = 'Belge: var (yönetim panelinden indirin)';
        }
        $lines[] = '';
        $lines[] = 'Başvuru no: ' . $id;
        return mb_substr(implode("\n", $lines), 0, 20000);
    }

    private function bad(string $msg): ApiException
    {
        return new ApiException(400, 'invalid_request', $msg);
    }
}
