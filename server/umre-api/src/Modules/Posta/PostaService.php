<?php
declare(strict_types=1);

namespace UmreApi\Modules\Posta;

use UmreApi\ApiException;
use UmreApi\GoogleCerts;
use UmreApi\IdTokenVerifier;
use UmreApi\Request;
use UmreApi\Secrets;
use UmreApi\Services;
use UmreApi\SmtpMailer;

/**
 * Yönetim paneli gelen kutusu: sunucudaki Dovecot kutularını IMAP ile okur, Postfix (127.0.0.1:25 →
 * Brevo) ile gönderir. Kutuya Dovecot "ana kullanıcı" ile girilir (kutu@alan*rihven-panel; yalnız
 * 127.0.0.1'den). Ayarlar: config.php 'posta' (imap, master_user, master_pass, smtp_host, smtp_port,
 * kutular, adlar, firebase_uids).
 *
 * Yetki: (1) PostgreSQL oturumu (kendi JWT'miz) ile süper admin ya da destek; (2) köprü: panel bugün
 * Firebase ile giriş yaptığı için Firebase ID token'ı da kabul edilir, ama YALNIZ kök uid ya da
 * 'firebase_uids' listesindekiler. Kesme sonrası (1) yeterli olur.
 */
final class PostaService
{
    public const SAYFA = 30;
    public const MAKS_ALICI = 20;
    public const MAKS_METIN = 200_000;
    public const MAKS_EK = 10 * 1024 * 1024;
    /** Panelde gösterilen klasörler (Dovecot özel klasörleri). */
    public const KLASORLER = ['INBOX', 'Sent', 'Drafts', 'Junk', 'Trash'];

    /** @var array<string,mixed> */
    private array $c;

    public function __construct(private Services $s)
    {
        $c = $s->cfg['posta'] ?? null;
        $this->c = is_array($c) ? $c : [];
    }

    // ------------------------------------------------------------------ yetki

    /** Çağıranı doğrular; kimlik etiketi (uid) döner. */
    public function caller(Request $q): string
    {
        if ($this->c === [] || !is_string($this->c['master_pass'] ?? null) || $this->c['master_pass'] === '') {
            throw new ApiException(503, 'posta_kapali', 'Posta kutusu sunucuda yapılandırılmamış.');
        }
        if (preg_match('/^Bearer\s+(\S+)$/i', $q->header('authorization'), $m) !== 1) {
            throw new ApiException(401, 'unauthorized', 'Bu işlem için giriş yapmalısınız.');
        }
        $tok = $m[1];
        // (1) Kendi oturumumuz.
        if ($this->s->pgMode()) {
            $pgOk = false;
            try {
                $this->s->tokens()->verify($tok);
                $pgOk = true;
            } catch (\Throwable) {
                // Firebase jetonu olabilir; aşağıda denenir.
            }
            if ($pgOk) {
                $ctx = $this->s->auth()->authenticate($q);
                if (!$ctx->isSuper() && $ctx->role !== 'destek') {
                    throw new ApiException(403, 'forbidden', 'Posta kutusunu yalnız süper admin ve destek ekibi görebilir.');
                }
                return $ctx->uid;
            }
        }
        // (2) Köprü: Firebase ID token'ı, yalnız izinli uid'ler.
        $proje = (string)($this->s->cfg['project_id'] ?? '');
        if ($proje === '' || $this->s->http === null || $this->s->cache === null) {
            throw new ApiException(401, 'invalid_token', 'Oturum geçersiz ya da süresi dolmuş. Lütfen yeniden giriş yapın.');
        }
        $v = new IdTokenVerifier($proje, new GoogleCerts($this->s->http, $this->s->cache, $this->s->clock, (string)($this->s->cfg['certs_url'] ?? GoogleCerts::URL)), $this->s->clock);
        $claims = $v->verify($tok);
        $uid = (string)($claims['sub'] ?? '');
        $izinli = array_values(array_filter(array_map('strval', (array)($this->c['firebase_uids'] ?? []))));
        $kok = $this->s->rootUid();
        if ($kok !== null) {
            $izinli[] = $kok;
        }
        foreach ($izinli as $u) {
            if ($u !== '' && Secrets::equals($u, $uid)) {
                return $uid;
            }
        }
        throw new ApiException(403, 'forbidden', 'Bu hesabın posta kutusunu görme yetkisi yok.');
    }

    // ------------------------------------------------------------------ uçlar

    /** @return list<array<string,mixed>> */
    public function kutular(): array
    {
        $out = [];
        foreach ($this->izinliKutular() as $kutu) {
            $im = $this->ac($kutu, 'INBOX', true);
            try {
                $kl = [];
                foreach (self::KLASORLER as $k) {
                    $st = @imap_status($im, $this->ref() . $k, SA_MESSAGES | SA_UNSEEN);
                    $kl[] = ['ad' => $k, 'toplam' => $st ? (int)$st->messages : 0, 'okunmamis' => $st ? (int)$st->unseen : 0];
                }
            } finally {
                $this->kapat($im);
            }
            $out[] = ['adres' => $kutu, 'ad' => $this->ad($kutu), 'klasorler' => $kl, 'gonderenler' => $this->gonderenler($kutu)];
        }
        return $out;
    }

    /** @return array{iletiler:list<array<string,mixed>>,toplam:int,sayfa:int,sayfa_boyu:int} */
    public function liste(string $kutu, string $klasor, int $sayfa, string $ara): array
    {
        $im = $this->ac($kutu, $klasor, true);
        try {
            if ($ara !== '') {
                $q = str_replace(['"', '\\', "\r", "\n"], ' ', mb_substr($ara, 0, 100));
                $a = @imap_search($im, 'TEXT "' . $q . '"', SE_UID, 'UTF-8');
                $uids = is_array($a) ? $a : [];
            } else {
                $a = @imap_search($im, 'ALL', SE_UID);
                $uids = is_array($a) ? $a : [];
            }
            rsort($uids, SORT_NUMERIC);
            $toplam = count($uids);
            $sayfa = max(1, $sayfa);
            $parca = array_slice($uids, ($sayfa - 1) * self::SAYFA, self::SAYFA);
            $iletiler = [];
            if ($parca !== []) {
                $ov = @imap_fetch_overview($im, implode(',', $parca), FT_UID) ?: [];
                foreach ($ov as $o) {
                    $iletiler[] = [
                        'uid' => (int)$o->uid,
                        'kimden' => self::dec((string)($o->from ?? '')),
                        'kime' => self::dec((string)($o->to ?? '')),
                        'konu' => self::dec((string)($o->subject ?? '')),
                        'tarih' => self::tarih((string)($o->date ?? '')),
                        'boyut' => (int)($o->size ?? 0),
                        'okundu' => (bool)($o->seen ?? false),
                        'yildiz' => (bool)($o->flagged ?? false),
                        'yanitlandi' => (bool)($o->answered ?? false),
                    ];
                }
                usort($iletiler, static fn($x, $y) => $y['uid'] <=> $x['uid']);
            }
            return ['iletiler' => $iletiler, 'toplam' => $toplam, 'sayfa' => $sayfa, 'sayfa_boyu' => self::SAYFA];
        } finally {
            $this->kapat($im);
        }
    }

    /** @return array<string,mixed> */
    public function oku(string $kutu, string $klasor, int $uid): array
    {
        $im = $this->ac($kutu, $klasor, false);
        try {
            $no = $this->noBul($im, $uid);
            $h = @imap_headerinfo($im, $no);
            $st = @imap_fetchstructure($im, $uid, FT_UID);
            if ($h === false || $st === false) {
                throw new ApiException(404, 'not_found', 'İleti bulunamadı.');
            }
            $parcalar = ['text' => '', 'html' => '', 'ekler' => []];
            $this->gez($im, $uid, $st, '', $parcalar);
            if ($klasor !== 'Drafts') {
                @imap_setflag_full($im, (string)$uid, '\\Seen', ST_UID);
            }
            $ham = (string)@imap_fetchheader($im, $uid, FT_UID);
            return [
                'uid' => $uid,
                'kimden' => self::adresler($h->from ?? []),
                'kime' => self::adresler($h->to ?? []),
                'cc' => self::adresler($h->cc ?? []),
                'yanit_adresi' => self::adresler($h->reply_to ?? []),
                'konu' => self::dec((string)($h->subject ?? '')),
                'tarih' => self::tarih((string)($h->date ?? '')),
                'message_id' => trim((string)($h->message_id ?? '')),
                'metin' => $parcalar['text'],
                'html' => $parcalar['html'],
                'ekler' => array_map(static fn($e) => ['parca' => $e['parca'], 'ad' => $e['ad'], 'tur' => $e['tur'], 'boyut' => $e['boyut']], $parcalar['ekler']),
                'dogrulama' => self::dogrulama($ham),
            ];
        } finally {
            $this->kapat($im);
        }
    }

    /** @return array{ad:string,tur:string,veri:string} */
    public function ek(string $kutu, string $klasor, int $uid, string $parca): array
    {
        if (preg_match('/^[0-9]+(\.[0-9]+){0,6}$/D', $parca) !== 1) {
            throw new ApiException(400, 'invalid_request', 'Geçersiz ek.');
        }
        $im = $this->ac($kutu, $klasor, true);
        try {
            $st = @imap_fetchstructure($im, $uid, FT_UID);
            if ($st === false) {
                throw new ApiException(404, 'not_found', 'İleti bulunamadı.');
            }
            $p = ['text' => '', 'html' => '', 'ekler' => []];
            $this->gez($im, $uid, $st, '', $p, false);
            foreach ($p['ekler'] as $e) {
                if ($e['parca'] === $parca) {
                    $raw = (string)@imap_fetchbody($im, $uid, $parca, FT_UID | FT_PEEK);
                    return ['ad' => $e['ad'], 'tur' => $e['tur'], 'veri' => self::coz($raw, $e['enc'])];
                }
            }
            throw new ApiException(404, 'not_found', 'Ek bulunamadı.');
        } finally {
            $this->kapat($im);
        }
    }

    /** @param array<string,mixed> $b */
    public function isaretle(string $kutu, string $klasor, array $b): void
    {
        $uids = self::uidler($b['uidler'] ?? null);
        $im = $this->ac($kutu, $klasor, false);
        try {
            $seq = implode(',', $uids);
            foreach (['okundu' => '\\Seen', 'yildiz' => '\\Flagged'] as $k => $flag) {
                if (array_key_exists($k, $b)) {
                    $b[$k] === true ? @imap_setflag_full($im, $seq, $flag, ST_UID) : @imap_clearflag_full($im, $seq, $flag, ST_UID);
                }
            }
        } finally {
            $this->kapat($im);
        }
    }

    /** Taşır; hedef 'sil' ise Çöp'e, Çöp'teyse kalıcı siler. @param array<string,mixed> $b */
    public function tasi(string $kutu, string $klasor, array $b): void
    {
        $uids = self::uidler($b['uidler'] ?? null);
        $hedef = (string)($b['hedef'] ?? '');
        $kalici = $hedef === 'sil' && $klasor === 'Trash';
        if ($hedef === 'sil') {
            $hedef = 'Trash';
        }
        if (!$kalici && (!in_array($hedef, self::KLASORLER, true) || $hedef === $klasor)) {
            throw new ApiException(400, 'invalid_request', 'Geçersiz hedef klasör.');
        }
        $im = $this->ac($kutu, $klasor, false);
        try {
            $seq = implode(',', $uids);
            if ($kalici) {
                @imap_delete($im, $seq, FT_UID);
            } elseif (!@imap_mail_move($im, $seq, $hedef, CP_UID)) {
                throw new ApiException(500, 'posta_hata', 'İleti taşınamadı: ' . (string)imap_last_error());
            }
            @imap_expunge($im);
        } finally {
            $this->kapat($im);
        }
    }

    /**
     * Gönderir ve Gönderilenler'e kopya koyar. Yanıtsa özgün iletiye In-Reply-To ve "yanıtlandı" işareti.
     * @param array<string,mixed> $b {kime: string[], cc?: string[], konu, metin, yanit?: {klasor, uid}}
     * @return array{message_id:string,alici:int}
     */
    public function gonder(string $kutu, array $b, string $kim, array $ekler = []): array
    {
        $kutu = $this->kutuDogrula($kutu);
        $gonderen = strtolower(trim((string)($b['gonderen'] ?? $kutu)));
        $izinli = array_column($this->gonderenler($kutu), 'ad', 'adres');
        if (!isset($izinli[$gonderen])) {
            throw new ApiException(400, 'invalid_request', 'Bu adresten gönderilemez: ' . mb_substr($gonderen, 0, 80));
        }
        $kime = self::adresListesi($b['kime'] ?? null, 'Alıcı');
        $cc = isset($b['cc']) ? self::adresListesi($b['cc'], 'Bilgi (CC)', true) : [];
        if (count($kime) + count($cc) > self::MAKS_ALICI) {
            throw new ApiException(400, 'invalid_request', 'En fazla ' . self::MAKS_ALICI . ' alıcıya gönderilebilir.');
        }
        $konu = trim(str_replace(["\r", "\n", "\0"], ' ', (string)($b['konu'] ?? '')));
        $metin = str_replace("\0", '', (string)($b['metin'] ?? ''));
        if ($konu === '' || mb_strlen($konu) > 300) {
            throw new ApiException(400, 'invalid_request', 'Konu boş olamaz (en fazla 300 karakter).');
        }
        if (trim($metin) === '' || strlen($metin) > self::MAKS_METIN) {
            throw new ApiException(400, 'invalid_request', 'İleti metni boş olamaz.');
        }
        $basliklar = [];
        $yanit = is_array($b['yanit'] ?? null) ? $b['yanit'] : null;
        $ozgun = null;
        if ($yanit !== null) {
            $yk = $this->klasorDogrula((string)($yanit['klasor'] ?? ''));
            $yu = (int)($yanit['uid'] ?? 0);
            $im = $this->ac($kutu, $yk, true);
            try {
                $no = $this->noBul($im, $yu);
                $h = @imap_headerinfo($im, $no);
                $mid = trim((string)($h->message_id ?? ''));
                if ($mid !== '' && preg_match('/^<[^<>\s]{3,250}>$/D', $mid) === 1) {
                    $ref = trim(preg_replace('/\s+/', ' ', (string)($h->references ?? '')) ?? '');
                    $basliklar[] = 'In-Reply-To: ' . $mid;
                    $basliklar[] = 'References: ' . trim(($ref !== '' && strlen($ref) < 2000 ? $ref . ' ' : '') . $mid);
                }
                $ozgun = [$yk, $yu];
            } finally {
                $this->kapat($im);
            }
        }
        $alan = substr((string)strrchr($gonderen, '@'), 1);
        $mid = '<' . bin2hex(random_bytes(12)) . '@' . $alan . '>';
        $imza = $this->imzaVerisi($gonderen, $izinli[$gonderen], $b);
        $msg = self::ileti($gonderen, $izinli[$gonderen], $kime, $cc, $konu, $metin, $mid, $basliklar, $this->s->clock->now(), $imza, self::ekleriDogrula($ekler));
        $smtp = ['host' => (string)($this->c['smtp_host'] ?? '127.0.0.1'), 'port' => (int)($this->c['smtp_port'] ?? 25), 'secure' => 'none'];
        try {
            (new SmtpMailer($smtp))->sendRaw($gonderen, array_merge($kime, $cc), $msg);
        } catch (\RuntimeException $e) {
            throw new ApiException(502, 'posta_gonderilemedi', 'E-posta gönderilemedi: ' . $e->getMessage());
        }
        // Gönderilenler'e kopya ve yanıt işareti (başarısız olursa gönderim yine de tamamdır).
        try {
            $im = $this->ac($kutu, 'Sent', false);
            try {
                @imap_append($im, $this->ref() . 'Sent', $msg, '\\Seen');
                if ($ozgun !== null) {
                    @imap_reopen($im, $this->ref() . $ozgun[0]);
                    @imap_setflag_full($im, (string)$ozgun[1], '\\Answered', ST_UID);
                }
            } finally {
                $this->kapat($im);
            }
        } catch (\Throwable) {
        }
        error_log('posta: ' . $kim . ' ' . $gonderen . ' -> ' . (count($kime) + count($cc)) . ' alici');
        return ['message_id' => $mid, 'alici' => count($kime) + count($cc)];
    }

    // ------------------------------------------------------------------ ileti oluşturma (saf)

    /**
     * @param list<string> $kime @param list<string> $cc @param list<string> $ek
     */
    public static function ileti(string $from, string $fromAd, array $kime, array $cc, string $konu, string $metin, string $mid, array $ek, int $zaman, array $imza = [], array $ekler = []): string
    {
        $h = [
            'Date: ' . date('r', $zaman),
            'From: ' . SmtpMailer::mailbox($fromAd, $from),
            'To: ' . implode(', ', array_map(static fn($a) => SmtpMailer::mailbox('', $a), $kime)),
        ];
        if ($cc !== []) {
            $h[] = 'Cc: ' . implode(', ', array_map(static fn($a) => SmtpMailer::mailbox('', $a), $cc));
        }
        $h[] = 'Subject: ' . SmtpMailer::encodeWord($konu);
        $h[] = 'Message-ID: ' . $mid;
        foreach ($ek as $x) {
            $h[] = $x;
        }
        $h[] = 'MIME-Version: 1.0';
        $metin = str_replace(["\r\n", "\r"], "\n", $metin);
        $duz = $imza !== [] ? rtrim($metin) . "\n\n-- \n" . self::imzaMetin($imza) : $metin;
        $qp = static fn(string $t) => quoted_printable_encode(str_replace("\n", "\r\n", $t));
        if ($imza === [] && $ekler === []) {
            $h[] = 'Content-Type: text/plain; charset=UTF-8';
            $h[] = 'Content-Transfer-Encoding: quoted-printable';
            return implode("\r\n", $h) . "\r\n\r\n" . $qp($duz);
        }
        $sinirA = 'alt-' . bin2hex(random_bytes(8));
        $alt = "--$sinirA\r\nContent-Type: text/plain; charset=UTF-8\r\nContent-Transfer-Encoding: quoted-printable\r\n\r\n" . $qp($duz) . "\r\n"
            . "--$sinirA\r\nContent-Type: text/html; charset=UTF-8\r\nContent-Transfer-Encoding: quoted-printable\r\n\r\n" . $qp(self::html($metin, $imza)) . "\r\n"
            . "--$sinirA--\r\n";
        if ($ekler === []) {
            $h[] = 'Content-Type: multipart/alternative; boundary="' . $sinirA . '"';
            return implode("\r\n", $h) . "\r\n\r\n" . $alt;
        }
        $sinirM = 'mix-' . bin2hex(random_bytes(8));
        $h[] = 'Content-Type: multipart/mixed; boundary="' . $sinirM . '"';
        $govde = "--$sinirM\r\nContent-Type: multipart/alternative; boundary=\"$sinirA\"\r\n\r\n" . $alt;
        foreach ($ekler as $e) {
            $ascii = preg_replace('/[^A-Za-z0-9._-]+/', '_', strtr($e['ad'], ['ç' => 'c', 'Ç' => 'C', 'ğ' => 'g', 'Ğ' => 'G', 'ı' => 'i', 'İ' => 'I', 'ö' => 'o', 'Ö' => 'O', 'ş' => 's', 'Ş' => 'S', 'ü' => 'u', 'Ü' => 'U', ' ' => '_'])) ?? 'ek';
            $govde .= "--$sinirM\r\nContent-Type: " . $e['tur'] . '; name="' . $ascii . "\"\r\n"
                . 'Content-Disposition: attachment; filename="' . $ascii . "\"; filename*=UTF-8''" . rawurlencode($e['ad']) . "\r\n"
                . "Content-Transfer-Encoding: base64\r\n\r\n" . chunk_split(base64_encode($e['veri']), 76, "\r\n");
        }
        $govde .= "--$sinirM--\r\n";
        return implode("\r\n", $h) . "\r\n\r\n" . $govde;
    }

    /** Önizleme: yazılan metnin alıcıda görüneceği HTML hâli. @param array<string,mixed> $b */
    public function onizleme(string $kutu, array $b): string
    {
        $kutu = $this->kutuDogrula($kutu);
        $gonderen = strtolower(trim((string)($b['gonderen'] ?? $kutu)));
        $izinli = array_column($this->gonderenler($kutu), 'ad', 'adres');
        if (!isset($izinli[$gonderen])) {
            $gonderen = $kutu;
        }
        $metin = str_replace(["\r\n", "\r", "\0"], ["\n", "\n", ''], mb_substr((string)($b['metin'] ?? ''), 0, 50000));
        return self::html($metin, $this->imzaVerisi($gonderen, $izinli[$gonderen] ?? $this->ad($kutu), $b));
    }

    /** @param array<string,mixed> $b @return array<string,string> */
    private function imzaVerisi(string $gonderen, string $gonderenAd, array $b): array
    {
        $temiz = static fn(mixed $v, int $n) => trim(mb_substr(str_replace(["\r", "\n", "\0"], ' ', is_string($v) ? $v : ''), 0, $n));
        $c = (array)($this->c['imza'] ?? []);
        $yerel = strtok($gonderen, '@');
        $varsUnvan = ['destek' => 'Müşteri Destek Ekibi', 'info' => 'Müşteri İlişkileri', 'kvkk' => 'Kişisel Verilerin Korunması Birimi', 'bildirim' => 'Bildirim Servisi'][$yerel] ?? 'Rıhven';
        return [
            'ad' => $temiz($b['imza_ad'] ?? '', 80) !== '' ? $temiz($b['imza_ad'], 80) : $gonderenAd,
            'unvan' => $temiz($b['imza_unvan'] ?? '', 80) !== '' ? $temiz($b['imza_unvan'], 80) : $varsUnvan,
            'eposta' => $gonderen,
            'telefon' => (string)($c['telefon'] ?? ''),
            'web' => (string)($c['web'] ?? 'https://www.rihven.com'),
            'adres' => (string)($c['adres'] ?? ''),
            'instagram' => (string)($c['instagram'] ?? ''),
            'logo' => (string)($c['logo'] ?? 'https://www.rihven.com/img/eposta/rihven-logo.png'),
            'kvkk' => (string)($c['kvkk_url'] ?? 'https://www.rihven.com/yasal/kvkk/'),
            'sirket' => (string)($c['sirket'] ?? ''),
        ];
    }

    /** @param array<string,string> $i */
    public static function imzaMetin(array $i): string
    {
        $l = [$i['ad'], $i['unvan'], 'Rıhven · Umre Rehberi'];
        if ($i['telefon'] !== '') {
            $l[] = 'Tel: ' . $i['telefon'];
        }
        $l[] = 'E-posta: ' . $i['eposta'];
        $l[] = 'Web: ' . $i['web'];
        if ($i['instagram'] !== '') {
            $l[] = 'Instagram: @' . ltrim(basename(rtrim($i['instagram'], '/')), '@');
        }
        if ($i['adres'] !== '') {
            $l[] = $i['adres'];
        }
        $l[] = '';
        $l[] = self::GIZLILIK;
        return implode("\n", $l);
    }

    public const GIZLILIK = 'Bu e-posta ve ekleri yalnızca alıcısına özeldir ve gizli bilgi içerebilir. Size yanlışlıkla ulaştıysa lütfen gönderene bildirip siliniz. Kişisel verileriniz 6698 sayılı KVKK kapsamında işlenir.';

    /**
     * Kurumsal HTML e-posta: tablo düzeni + satır içi stiller (Gmail/Outlook uyumlu), 600 px.
     * Metin kaçışlanır; boş satır paragraf, "> " ile başlayan satırlar alıntı, adresler bağlantı olur.
     * @param array<string,string> $i
     */
    public static function html(string $metin, array $i): string
    {
        $e = static fn(string $t) => htmlspecialchars($t, ENT_QUOTES | ENT_HTML5, 'UTF-8');
        $bag = static function (string $t) use ($e): string {
            $t = $e($t);
            return preg_replace('~(https?://[^\s<]+[^\s<.,;:!?)\]])~u', '<a href="$1" style="color:#235347;text-decoration:underline;">$1</a>', $t) ?? $t;
        };
        $govde = '';
        $bloklar = preg_split("/\n{2,}/", trim($metin)) ?: [];
        foreach ($bloklar as $blok) {
            $satirlar = explode("\n", $blok);
            $alinti = $satirlar !== [] && count(array_filter($satirlar, static fn($x) => str_starts_with(ltrim($x), '>'))) === count($satirlar);
            if ($alinti) {
                $ic = implode('<br>', array_map(static fn($x) => $bag(preg_replace('/^\s*>\s?/', '', $x) ?? $x), $satirlar));
                $govde .= '<blockquote style="margin:0 0 16px;padding:8px 14px;border-left:3px solid #d6dfdb;color:#5b6b66;">' . $ic . '</blockquote>';
            } else {
                $govde .= '<p style="margin:0 0 16px;">' . implode('<br>', array_map($bag, $satirlar)) . '</p>';
            }
        }
        if ($i === []) {
            return '<!DOCTYPE html><html><body>' . $govde . '</body></html>';
        }
        $web = $e($i['web']);
        $webYazi = $e(preg_replace('~^https?://~', '', rtrim($i['web'], '/')) ?? $i['web']);
        $sat = static fn(string $etiket, string $deger) => '<tr><td style="padding:1px 10px 1px 0;color:#8a6d22;font-size:12px;font-weight:bold;white-space:nowrap;">' . $etiket . '</td><td style="padding:1px 0;font-size:13px;color:#33413d;">' . $deger . '</td></tr>';
        $iletisim = '';
        if ($i['telefon'] !== '') {
            $tel = preg_replace('/[^0-9+]/', '', $i['telefon']) ?? '';
            $tel = str_starts_with($tel, '0') ? '+90' . substr($tel, 1) : $tel;
            $iletisim .= $sat('Tel', '<a href="tel:' . $e($tel) . '" style="color:#33413d;text-decoration:none;">' . $e($i['telefon']) . '</a>');
        }
        $iletisim .= $sat('E-posta', '<a href="mailto:' . $e($i['eposta']) . '" style="color:#33413d;text-decoration:none;">' . $e($i['eposta']) . '</a>');
        $iletisim .= $sat('Web', '<a href="' . $web . '" style="color:#235347;text-decoration:none;font-weight:bold;">' . $webYazi . '</a>');
        if ($i['instagram'] !== '') {
            $kul = ltrim(basename(rtrim($i['instagram'], '/')), '@');
            $iletisim .= $sat('Instagram', '<a href="' . $e($i['instagram']) . '" style="color:#235347;text-decoration:none;">@' . $e($kul) . '</a>');
        }
        $adres = $i['adres'] !== '' ? '<div style="margin-top:6px;font-size:12px;color:#7a8a85;">' . $e($i['adres']) . '</div>' : '';
        $imza = '<table role="presentation" cellpadding="0" cellspacing="0" border="0" style="margin-top:8px;border-top:2px solid #b8963e;padding-top:14px;width:100%;">'
            . '<tr><td style="padding-top:14px;width:76px;vertical-align:top;">'
            . '<a href="' . $web . '"><img src="' . $e($i['logo']) . '" width="64" height="64" alt="Rıhven" style="display:block;border:0;border-radius:12px;"></a></td>'
            . '<td style="padding-top:14px;vertical-align:top;font-family:Arial,Helvetica,sans-serif;">'
            . '<div style="font-size:16px;font-weight:bold;color:#0b2b26;">' . $e($i['ad']) . '</div>'
            . '<div style="font-size:13px;color:#5b6b66;margin:2px 0 8px;">' . $e($i['unvan']) . ' · <span style="color:#235347;font-weight:bold;">Rıhven</span></div>'
            . '<table role="presentation" cellpadding="0" cellspacing="0" border="0">' . $iletisim . '</table>' . $adres
            . '</td></tr></table>';
        $gizlilik = '<p style="margin:18px 0 0;font-size:11px;line-height:1.5;color:#9aa6a2;">' . $e(self::GIZLILIK)
            . ' <a href="' . $e($i['kvkk']) . '" style="color:#9aa6a2;">Aydınlatma metni</a></p>';
        return '<!DOCTYPE html><html lang="tr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head>'
            . '<body style="margin:0;padding:0;background:#f4f6f5;">'
            . '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background:#f4f6f5;"><tr><td align="center" style="padding:24px 12px;">'
            . '<table role="presentation" width="600" cellpadding="0" cellspacing="0" border="0" style="width:100%;max-width:600px;background:#ffffff;border-radius:10px;overflow:hidden;">'
            . '<tr><td style="background:#0b2b26;padding:14px 32px;font-family:Arial,Helvetica,sans-serif;">'
            . '<span style="font-size:20px;font-weight:bold;color:#ffffff;letter-spacing:.5px;">Rıhven</span>'
            . '<span style="font-size:12px;color:#e3bf68;padding-left:10px;">Umre Rehberi</span></td></tr>'
            . '<tr><td style="padding:28px 32px 24px;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.6;color:#1f2b28;">'
            . $govde . $imza . $gizlilik
            . '</td></tr></table></td></tr></table></body></html>';
    }

    /** Yüklenen ekler: en çok 10 dosya, toplam 10 MB, çalıştırılabilir türler yasak. @return list<array{ad:string,tur:string,veri:string}> */
    public static function ekleriDogrula(array $ekler): array
    {
        if (count($ekler) > 10) {
            throw new ApiException(400, 'invalid_request', 'En fazla 10 dosya eklenebilir.');
        }
        $toplam = 0;
        $out = [];
        foreach ($ekler as $e) {
            $ad = trim(str_replace(["\r", "\n", "\0", '/', '\\'], ' ', (string)($e['ad'] ?? '')));
            $ad = $ad !== '' ? mb_substr($ad, 0, 150) : 'ek';
            if (preg_match('/\.(exe|bat|cmd|com|scr|pif|msi|vbs|vbe|js|jse|wsf|wsh|ps1|jar|lnk|hta|cpl|reg)$/i', $ad) === 1) {
                throw new ApiException(400, 'invalid_request', 'Bu dosya türü güvenlik nedeniyle gönderilemez: ' . $ad);
            }
            $veri = (string)($e['veri'] ?? '');
            $toplam += strlen($veri);
            if ($toplam > self::MAKS_EK) {
                throw new ApiException(413, 'payload_too_large', 'Eklerin toplamı en fazla 10 MB olabilir.');
            }
            $tur = strtolower((string)($e['tur'] ?? ''));
            if (preg_match('~^[a-z0-9.+-]+/[a-z0-9.+-]+$~', $tur) !== 1) {
                $tur = 'application/octet-stream';
            }
            $out[] = ['ad' => $ad, 'tur' => $tur, 'veri' => $veri];
        }
        return $out;
    }

    // ------------------------------------------------------------------ yardımcılar

    /** @return list<string> */
    private function izinliKutular(): array
    {
        $k = array_values(array_filter(array_map(static fn($x) => strtolower(trim((string)$x)), (array)($this->c['kutular'] ?? []))));
        return $k;
    }

    private function kutuDogrula(string $kutu): string
    {
        $kutu = strtolower(trim($kutu));
        if (!in_array($kutu, $this->izinliKutular(), true)) {
            throw new ApiException(404, 'not_found', 'Posta kutusu bulunamadı.');
        }
        return $kutu;
    }

    private function klasorDogrula(string $k): string
    {
        if (!in_array($k, self::KLASORLER, true)) {
            throw new ApiException(400, 'invalid_request', 'Geçersiz klasör.');
        }
        return $k;
    }

    /**
     * Bu kutu adına seçilebilecek gönderen adresleri (config posta.gonderenler: [kutu => [adres => ad]]).
     * Hepsi bizim alan adımızda olmalı ve yanıtları bu kutuya düşmeli (Postfix takma adları).
     * @return list<array{adres:string,ad:string}>
     */
    private function gonderenler(string $kutu): array
    {
        $tum = (array)($this->c['gonderenler'] ?? []);
        $l = is_array($tum[$kutu] ?? null) ? $tum[$kutu] : [];
        $out = [['adres' => $kutu, 'ad' => $this->ad($kutu)]];
        foreach ($l as $adres => $ad) {
            $adres = strtolower(trim((string)$adres));
            if ($adres !== $kutu && preg_match('/^[a-z0-9._-]+@(rihven\.com|xn--rhven-n4a\.com)$/D', $adres) === 1) {
                $out[] = ['adres' => $adres, 'ad' => trim((string)$ad) !== '' ? (string)$ad : 'Rıhven'];
            }
        }
        return $out;
    }

    private function ad(string $kutu): string
    {
        $adlar = (array)($this->c['adlar'] ?? []);
        if (isset($adlar[$kutu]) && is_string($adlar[$kutu])) {
            return $adlar[$kutu];
        }
        return str_starts_with($kutu, 'info@') ? 'Rıhven Destek' : 'Rıhven';
    }

    private function ref(): string
    {
        return (string)($this->c['imap'] ?? '{127.0.0.1:993/imap/ssl/novalidate-cert}');
    }

    /** @return \IMAP\Connection */
    private function ac(string $kutu, string $klasor, bool $salt)
    {
        $kutu = $this->kutuDogrula($kutu);
        $klasor = $this->klasorDogrula($klasor);
        if (!function_exists('imap_open')) {
            throw new ApiException(503, 'posta_kapali', 'Sunucuda IMAP eklentisi yok.');
        }
        $im = @imap_open($this->ref() . $klasor, $kutu . '*' . (string)$this->c['master_user'], (string)$this->c['master_pass'], $salt ? OP_READONLY : 0, 1);
        if ($im === false) {
            imap_errors();
            throw new ApiException(502, 'posta_hata', 'Posta kutusuna bağlanılamadı.');
        }
        return $im;
    }

    private function kapat($im): void
    {
        @imap_close($im);
        imap_errors();
        imap_alerts();
    }

    private function noBul($im, int $uid): int
    {
        $no = $uid > 0 ? @imap_msgno($im, $uid) : 0;
        if (!$no) {
            throw new ApiException(404, 'not_found', 'İleti bulunamadı.');
        }
        return $no;
    }

    /** MIME ağacını gezer: ilk text/plain ve text/html gövdeleri, ekler. */
    private function gez($im, int $uid, object $p, string $no, array &$out, bool $govde = true): void
    {
        $tip = [0 => 'text', 1 => 'multipart', 2 => 'message', 3 => 'application', 4 => 'audio', 5 => 'image', 6 => 'video', 7 => 'model', 8 => 'other'][(int)($p->type ?? 0)] ?? 'other';
        $alt = strtolower((string)($p->subtype ?? ''));
        $param = [];
        foreach (array_merge((array)($p->parameters ?? []), (array)($p->dparameters ?? [])) as $x) {
            $param[strtolower((string)$x->attribute)] = self::dec((string)$x->value);
        }
        if ($tip === 'multipart' && !empty($p->parts)) {
            foreach ($p->parts as $i => $c) {
                $this->gez($im, $uid, $c, $no === '' ? (string)($i + 1) : $no . '.' . ($i + 1), $out, $govde);
            }
            return;
        }
        $parca = $no === '' ? '1' : $no;
        $ad = $param['filename'] ?? $param['name'] ?? '';
        $ekMi = (strtolower((string)($p->disposition ?? '')) === 'attachment') || ($ad !== '' && $tip !== 'text') || ($tip !== 'text' && $tip !== 'message');
        if ($ekMi) {
            $out['ekler'][] = [
                'parca' => $parca,
                'ad' => $ad !== '' ? mb_substr($ad, 0, 200) : ('ek-' . $parca),
                'tur' => $tip . '/' . ($alt !== '' ? $alt : 'octet-stream'),
                'boyut' => (int)($p->bytes ?? 0),
                'enc' => (int)($p->encoding ?? 0),
            ];
            return;
        }
        if (!$govde || $tip !== 'text' || !in_array($alt, ['plain', 'html'], true)) {
            return;
        }
        $hedef = $alt === 'plain' ? 'text' : 'html';
        if ($out[$hedef] !== '') {
            return;
        }
        $raw = (string)@imap_fetchbody($im, $uid, $parca, FT_UID | FT_PEEK);
        $s = self::coz($raw, (int)($p->encoding ?? 0));
        $cs = strtoupper($param['charset'] ?? 'UTF-8');
        if ($cs !== 'UTF-8' && $cs !== 'US-ASCII') {
            $d = @mb_convert_encoding($s, 'UTF-8', $cs);
            $s = is_string($d) ? $d : $s;
        }
        $out[$hedef] = mb_substr(mb_scrub($s, 'UTF-8'), 0, 500_000);
    }

    private static function coz(string $raw, int $enc): string
    {
        return match ($enc) {
            3 => (string)base64_decode($raw),
            4 => quoted_printable_decode($raw),
            default => $raw,
        };
    }

    public static function dec(string $s): string
    {
        if ($s === '') {
            return '';
        }
        $out = '';
        foreach (imap_mime_header_decode($s) ?: [] as $p) {
            $cs = strtoupper((string)$p->charset);
            $t = (string)$p->text;
            if ($cs !== 'DEFAULT' && $cs !== 'UTF-8' && $cs !== 'US-ASCII') {
                $d = @mb_convert_encoding($t, 'UTF-8', $cs);
                $t = is_string($d) ? $d : $t;
            }
            $out .= $t;
        }
        return mb_scrub($out, 'UTF-8');
    }

    private static function tarih(string $d): ?string
    {
        $t = $d !== '' ? strtotime($d) : false;
        return $t !== false ? gmdate('c', $t) : null;
    }

    /** @return list<array{ad:string,adres:string}> */
    private static function adresler(array $l): array
    {
        $o = [];
        foreach ($l as $a) {
            $adres = strtolower(((string)($a->mailbox ?? '')) . (isset($a->host) ? '@' . $a->host : ''));
            $o[] = ['ad' => self::dec((string)($a->personal ?? '')), 'adres' => $adres];
        }
        return $o;
    }

    /** Sunucumuzun Authentication-Results başlığından SPF/DKIM/DMARC özeti (panelde sahte posta uyarısı için). */
    private static function dogrulama(string $ham): array
    {
        $o = [];
        if (preg_match_all('/^Authentication-Results:\s*mail\.rihven\.com;(.*?)(?=^\S)/ms', $ham . "\nX:", $m)) {
            $t = implode(' ', $m[1]);
            foreach (['spf', 'dkim', 'dmarc'] as $k) {
                if (preg_match('/\b' . $k . '=([a-z]+)/i', $t, $x)) {
                    $o[$k] = strtolower($x[1]);
                }
            }
        }
        return $o;
    }

    /** @return list<int> */
    private static function uidler(mixed $v): array
    {
        if (!is_array($v) || $v === [] || count($v) > 500) {
            throw new ApiException(400, 'invalid_request', 'İleti seçin.');
        }
        $o = [];
        foreach ($v as $x) {
            if (!is_int($x) || $x < 1) {
                throw new ApiException(400, 'invalid_request', 'Geçersiz ileti.');
            }
            $o[] = $x;
        }
        return array_values(array_unique($o));
    }

    /** @return list<string> */
    private static function adresListesi(mixed $v, string $ad, bool $bosOlur = false): array
    {
        if (is_string($v)) {
            $v = preg_split('/[,;\s]+/', $v) ?: [];
        }
        if (!is_array($v)) {
            throw new ApiException(400, 'invalid_request', $ad . ' geçersiz.');
        }
        $o = [];
        foreach ($v as $a) {
            $a = strtolower(trim((string)$a));
            if ($a === '') {
                continue;
            }
            if (strlen($a) > 254 || filter_var($a, FILTER_VALIDATE_EMAIL) === false) {
                throw new ApiException(400, 'invalid_request', $ad . ' adresi geçersiz: ' . mb_substr($a, 0, 80));
            }
            $o[$a] = $a;
        }
        if ($o === [] && !$bosOlur) {
            throw new ApiException(400, 'invalid_request', 'En az bir alıcı yazın.');
        }
        return array_values($o);
    }
}
