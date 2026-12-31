#!/bin/bash
# Rıhven e-posta: kutular bu sunucuda (Dovecot), gelen doğrudan buraya (Postfix :25),
# giden Brevo SMTP relay üzerinden (bilgiler girilene dek kuyrukta bekler), DKIM OpenDKIM ile.
# İki alan adı da posta alanı: rihven.com ve xn--rhven-n4a.com (rıhven.com).
set -euo pipefail
# Önkoşul: dnf config-manager --set-enabled crb; dnf install postfix postfix-pcre dovecot opendkim opendkim-tools unbound
ALANLAR="rihven.com xn--rhven-n4a.com"
HOST=mail.rihven.com
YEDEK=/root/posta-oncesi-$(date +%Y%m%d%H%M)
mkdir -p $YEDEK && cp -a /etc/postfix /etc/dovecot /etc/opendkim* $YEDEK/ 2>/dev/null || true
echo "[1] eski ayarlar yedeklendi: $YEDEK"

# --- Sertifika ---
if [ ! -d /etc/letsencrypt/live/$HOST ]; then
  certbot certonly -n --webroot -w /var/www/certbot -d $HOST --cert-name $HOST >/dev/null
fi
cat > /etc/letsencrypt/renewal-hooks/deploy/posta.sh <<'H'
#!/bin/sh
systemctl reload postfix dovecot 2>/dev/null || true
H
chmod +x /etc/letsencrypt/renewal-hooks/deploy/posta.sh
echo "[2] sertifika: $(ls /etc/letsencrypt/live/$HOST/fullchain.pem)"
CERT=/etc/letsencrypt/live/$HOST/fullchain.pem
KEY=/etc/letsencrypt/live/$HOST/privkey.pem

# --- vmail ---
id vmail >/dev/null 2>&1 || { groupadd -g 5000 vmail; useradd -u 5000 -g vmail -d /var/vmail -s /sbin/nologin -M vmail; }
mkdir -p /var/vmail && chown vmail:vmail /var/vmail && chmod 770 /var/vmail
semanage fcontext -a -t mail_spool_t "/var/vmail(/.*)?" 2>/dev/null || true
restorecon -R /var/vmail
touch /etc/dovecot/kullanicilar /etc/postfix/kutular && postmap /etc/postfix/kutular && chown root:dovecot /etc/dovecot/kullanicilar && chmod 640 /etc/dovecot/kullanicilar

# --- Dovecot ---
cat > /etc/dovecot/local.conf <<C
# Rıhven (04_posta.sh) — yalnız IMAPS 993 dışarı açık; düz metin giriş yok.
protocols = imap lmtp
listen = *
ssl = required
ssl_cert = <$CERT
ssl_key = <$KEY
ssl_min_protocol = TLSv1.2
disable_plaintext_auth = yes
auth_mechanisms = plain login
mail_location = maildir:/var/vmail/%d/%n/Maildir
mail_uid = vmail
mail_gid = vmail
first_valid_uid = 5000
last_valid_uid = 5000
passdb {
  driver = passwd-file
  args = scheme=SHA512-CRYPT username_format=%u /etc/dovecot/kullanicilar
}
userdb {
  driver = static
  args = uid=vmail gid=vmail home=/var/vmail/%d/%n
}
service imap-login {
  inet_listener imap {
    port = 0
  }
  inet_listener imaps {
    port = 993
    ssl = yes
  }
}
service lmtp {
  unix_listener /var/spool/postfix/private/dovecot-lmtp {
    mode = 0600
    user = postfix
    group = postfix
  }
}
service auth {
  unix_listener /var/spool/postfix/private/auth {
    mode = 0660
    user = postfix
    group = postfix
  }
}
protocol lmtp {
  postmaster_address = postmaster@rihven.com
}
namespace inbox {
  inbox = yes
  mailbox Drafts {
    special_use = \Drafts
    auto = subscribe
  }
  mailbox Sent {
    special_use = \Sent
    auto = subscribe
  }
  mailbox Junk {
    special_use = \Junk
    auto = subscribe
  }
  mailbox Trash {
    special_use = \Trash
    auto = subscribe
  }
}
C
echo "[3] dovecot ayarlandı"

# --- OpenDKIM (kendi imzamız; seçici 'rihven') ---
# Mode v: Brevo iletiyi yeniden kodlayıp kendi brevo1/brevo2 imzasını attığı için
# bizim imzamız dışarıda "fail" görünüyordu. Giden imzayı Brevo atar; OpenDKIM yalnız doğrular.
# Brevo bağlantısı kaldırılır da doğrudan gönderime dönülürse Mode sv yapın.
mkdir -p /etc/opendkim/keys
: > /etc/opendkim/KeyTable; : > /etc/opendkim/SigningTable
for A in $ALANLAR; do
  mkdir -p /etc/opendkim/keys/$A
  [ -f /etc/opendkim/keys/$A/rihven.private ] || opendkim-genkey -b 2048 -d $A -s rihven -D /etc/opendkim/keys/$A
  echo "rihven._domainkey.$A $A:rihven:/etc/opendkim/keys/$A/rihven.private" >> /etc/opendkim/KeyTable
  echo "*@$A rihven._domainkey.$A" >> /etc/opendkim/SigningTable
done
printf '127.0.0.1\n::1\nlocalhost\n' > /etc/opendkim/TrustedHosts
chown -R opendkim:opendkim /etc/opendkim && chmod 700 /etc/opendkim/keys
sed -i -e 's/^Mode\s.*/Mode\tv/' -e 's/^#\?\s*Socket\s.*/Socket\tinet:8891@localhost/' \
       -e 's|^#\?\s*KeyTable\s.*|KeyTable\trefile:/etc/opendkim/KeyTable|' \
       -e 's|^#\?\s*SigningTable\s.*|SigningTable\trefile:/etc/opendkim/SigningTable|' \
       -e 's|^#\?\s*ExternalIgnoreList\s.*|ExternalIgnoreList\trefile:/etc/opendkim/TrustedHosts|' \
       -e 's|^#\?\s*InternalHosts\s.*|InternalHosts\trefile:/etc/opendkim/TrustedHosts|' \
       -e 's|^KeyFile\s|#KeyFile\t|' /etc/opendkim.conf
grep -q '^KeyTable' /etc/opendkim.conf || echo -e "KeyTable\trefile:/etc/opendkim/KeyTable" >> /etc/opendkim.conf
grep -q '^SigningTable' /etc/opendkim.conf || echo -e "SigningTable\trefile:/etc/opendkim/SigningTable" >> /etc/opendkim.conf
grep -q '^InternalHosts' /etc/opendkim.conf || echo -e "InternalHosts\trefile:/etc/opendkim/TrustedHosts" >> /etc/opendkim.conf
grep -q '^ExternalIgnoreList' /etc/opendkim.conf || echo -e "ExternalIgnoreList\trefile:/etc/opendkim/TrustedHosts" >> /etc/opendkim.conf
echo "[4] opendkim ayarlandı"

# --- Postfix ---
postconf -e "myhostname = $HOST" "mydomain = rihven.com" 'myorigin = $mydomain' \
  "inet_interfaces = all" "inet_protocols = ipv4" "mydestination = localhost" \
  "mynetworks = 127.0.0.0/8" \
  "virtual_mailbox_domains = $ALANLAR" "virtual_transport = lmtp:unix:private/dovecot-lmtp" \
  "virtual_alias_maps = hash:/etc/postfix/virtual" "virtual_mailbox_maps = hash:/etc/postfix/kutular" "smtpd_reject_unlisted_recipient = yes" \
  "smtpd_tls_cert_file = $CERT" "smtpd_tls_key_file = $KEY" "smtpd_tls_security_level = may" \
  "smtpd_tls_auth_only = yes" "smtpd_tls_protocols = !SSLv2, !SSLv3, !TLSv1, !TLSv1.1" "smtpd_tls_mandatory_protocols = !SSLv2, !SSLv3, !TLSv1, !TLSv1.1" "smtp_tls_mandatory_protocols = !SSLv2, !SSLv3, !TLSv1, !TLSv1.1" \
  "smtpd_tls_loglevel = 1" "smtp_tls_loglevel = 1" \
  "smtpd_sasl_type = dovecot" "smtpd_sasl_path = private/auth" "smtpd_sasl_auth_enable = no" \
  "smtpd_helo_required = yes" "disable_vrfy_command = yes" "message_size_limit = 26214400" \
  "smtpd_sender_login_maps = pcre:/etc/postfix/gonderici_izin" \
  "smtpd_recipient_restrictions = permit_mynetworks, permit_sasl_authenticated, reject_unauth_destination, reject_non_fqdn_recipient, reject_rbl_client bl.spamcop.net, reject_rbl_client psbl.surriel.com" \
  "smtpd_sender_restrictions = permit_mynetworks, permit_sasl_authenticated, reject_non_fqdn_sender, reject_unknown_sender_domain" \
  "smtpd_milters = inet:localhost:8891" 'non_smtpd_milters = $smtpd_milters' "milter_default_action = accept" \
  "relayhost = [smtp-relay.brevo.com]:587" "smtp_sasl_auth_enable = yes" \
  "smtp_sasl_password_maps = hash:/etc/postfix/sasl_passwd" "smtp_sasl_security_options = noanonymous" \
  "smtp_sasl_tls_security_options = noanonymous" "smtp_tls_security_level = encrypt" \
  "smtp_tls_CAfile = /etc/pki/tls/certs/ca-bundle.crt"
# Brevo bilgisi yokken giden kuyrukta bekler (kaybolmaz); posta_brevo.sh bunu kaldırır.
[ -s /etc/postfix/sasl_passwd ] || { touch /etc/postfix/sasl_passwd; postconf -e "defer_transports = smtp"; }
chmod 600 /etc/postfix/sasl_passwd && postmap /etc/postfix/sasl_passwd

cat > /etc/postfix/virtual <<'V'
# Takma adlar (hepsi info@rihven.com kutusuna). Yeni kutu: posta_kullanici.sh
destek@rihven.com      info@rihven.com
kvkk@rihven.com        info@rihven.com
dmarc@rihven.com       info@rihven.com
bildirim@rihven.com    info@rihven.com
postmaster@rihven.com  info@rihven.com
abuse@rihven.com       info@rihven.com
info@xn--rhven-n4a.com        info@rihven.com
destek@xn--rhven-n4a.com      info@rihven.com
kvkk@xn--rhven-n4a.com        info@rihven.com
postmaster@xn--rhven-n4a.com  info@rihven.com
abuse@xn--rhven-n4a.com       info@rihven.com
root@localhost         info@rihven.com
V
postmap /etc/postfix/virtual
cat > /etc/postfix/gonderici_izin <<'P'
# Giriş yapan hesap hangi adreslerle gönderebilir. info@ kutusu takma adlarıyla da gönderir.
/^bildirim@rihven\.com$/  info@rihven.com,bildirim@rihven.com
/^(info|destek|kvkk|bildirim|dmarc|postmaster|abuse)@(rihven\.com|xn--rhven-n4a\.com)$/  info@rihven.com
/^(.+)@(rihven\.com|xn--rhven-n4a\.com)$/  ${1}@${2}
P
postconf -e "alias_maps = hash:/etc/aliases" && grep -q '^root:' /etc/aliases || echo "root: info@rihven.com" >> /etc/aliases; newaliases

# submission (587, STARTTLS) ve smtps (465): yalnız giriş yapmış kullanıcı, gönderen adresi hesabına bağlı.
postconf -M submission/inet="submission inet n - n - - smtpd"
postconf -P "submission/inet/syslog_name=postfix/submission" "submission/inet/smtpd_tls_security_level=encrypt" \
  "submission/inet/smtpd_sasl_auth_enable=yes" "submission/inet/smtpd_client_restrictions=permit_sasl_authenticated,reject" \
  "submission/inet/smtpd_recipient_restrictions=permit_sasl_authenticated,reject" \
  "submission/inet/smtpd_sender_restrictions=reject_sender_login_mismatch,permit_sasl_authenticated,reject"
postconf -M smtps/inet="smtps inet n - n - - smtpd"
postconf -P "smtps/inet/syslog_name=postfix/smtps" "smtps/inet/smtpd_tls_wrappermode=yes" \
  "smtps/inet/smtpd_sasl_auth_enable=yes" "smtps/inet/smtpd_client_restrictions=permit_sasl_authenticated,reject" \
  "smtps/inet/smtpd_recipient_restrictions=permit_sasl_authenticated,reject" \
  "smtps/inet/smtpd_sender_restrictions=reject_sender_login_mismatch,permit_sasl_authenticated,reject"
postfix check
echo "[5] postfix ayarlandı"

# --- Güvenlik duvarı + fail2ban ---
firewall-cmd -q --permanent --add-service=smtp --add-service=smtps --add-service=smtp-submission --add-service=imaps
firewall-cmd -q --reload
cat > /etc/fail2ban/jail.d/posta.conf <<'J'
[postfix]
enabled = true
mode = aggressive
backend = systemd
[dovecot]
enabled = true
backend = systemd
J
systemctl restart fail2ban
echo "[6] güvenlik duvarı: $(firewall-cmd --list-services)"

# --- Yedek: posta kutuları + ayarlar her gece, 14 gün ---
mkdir -p /var/backups/posta && chmod 700 /var/backups/posta
cat > /etc/cron.d/posta-yedek <<'Y'
15 3 * * * root tar -czf /var/backups/posta/posta-$(date +\%F).tgz /var/vmail /etc/postfix /etc/dovecot /etc/opendkim /etc/opendkim.conf /etc/letsencrypt 2>/dev/null; find /var/backups/posta -name 'posta-*.tgz' -mtime +14 -delete
Y

systemctl enable -q --now opendkim dovecot postfix
systemctl restart opendkim dovecot postfix
echo "[7] servisler: $(systemctl is-active opendkim dovecot postfix | tr '\n' ' ')"
for A in $ALANLAR; do echo "DKIM $A:"; tr -d '\n\t"() ' < /etc/opendkim/keys/$A/rihven.txt | sed 's/.*IN\s*TXT//; s/;-----.*//' | sed 's/^rihven._domainkeyINTXT//'; echo; done
