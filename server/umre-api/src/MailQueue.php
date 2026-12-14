<?php
declare(strict_types=1);

namespace UmreApi;

/**
 * email_outbox kuyruğu: durum 'bekliyor' -> 'gonderiliyor' -> 'gonderildi' | 'hata'.
 * Çifte gönderim: her belge önce updateTime ön koşuluyla 'gonderiliyor' yapılır; ön koşul tutmazsa
 * (başka bir çalışma aldı) atlanır. Sözleşme: umrerehberim-web/docs/YONETIM_SOZLESME.md.
 */
final class MailQueue
{
    public const BATCH = 20;

    public function __construct(private FirestoreClient $db, private Mailer $mailer, private Clock $clock)
    {
    }

    /** @return array{sent:int,failed:int,skipped:int} */
    public function run(): array
    {
        $out = ['sent' => 0, 'failed' => 0, 'skipped' => 0];
        $rows = $this->db->queryEquals('email_outbox', 'durum', 'bekliyor', self::BATCH);
        foreach ($rows as $path => $row) {
            if (!$this->db->patchIfUnchanged($path, ['durum' => 'gonderiliyor'], $row['updateTime'])) {
                $out['skipped']++;
                continue;
            }
            $d = $row['fields'];
            $subject = (string)($d['konu'] ?? '');
            try {
                $this->mailer->send((string)($d['kime'] ?? ''), (string)($d['kime_ad'] ?? ''), $subject, (string)($d['govde'] ?? ''));
            } catch (\Throwable $e) {
                $this->db->patch($path, ['durum' => 'hata', 'hata' => mb_substr($e->getMessage(), 0, 500)]);
                $out['failed']++;
                continue;
            }
            $this->db->patch($path, ['durum' => 'gonderildi', 'hata' => '', 'gonderildi_at' => new Ts($this->clock->now())]);
            $out['sent']++;
            $this->logToLead((string)($d['lead_id'] ?? ''), $subject);
        }
        return $out;
    }

    private function logToLead(string $leadId, string $subject): void
    {
        if ($leadId === '' || preg_match('/^[A-Za-z0-9_-]{1,128}$/D', $leadId) !== 1) {
            return;
        }
        try {
            $now = new Ts($this->clock->now());
            $subject = trim(preg_replace('/[\x00-\x1F\x7F]+/', ' ', $subject) ?? '');
            if ($this->db->get('leads/' . $leadId) === null) {
                return; // patch yoksa belge oluştururdu
            }
            $this->db->add('leads/' . $leadId . '/olaylar', [
                'tip' => 'sistem',
                'metin' => 'E-posta gönderildi: ' . $subject,
                'yazan_uid' => '',
                'yazan_ad' => 'Sistem',
                'zaman' => $now,
            ]);
            $this->db->patch('leads/' . $leadId, ['son_islem' => mb_substr('E-posta gönderildi: ' . $subject, 0, 200), 'updated_at' => $now]);
        } catch (\Throwable $e) {
            error_log('E-posta olayı başvuruya yazılamadı: ' . $e->getMessage());
        }
    }
}
