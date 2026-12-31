#!/bin/bash
# Brevo SMTP relay bilgilerini Postfix'e girer ve bekleyen giden postaları gönderir.
# Değerler: Brevo > SMTP & API > SMTP sekmesi: "Login" (ör. 8xxxx@smtp-brevo.com) ve "SMTP key".
# Girdiler ekranda görünmez (anahtar), günlüğe yazılmaz.
set -euo pipefail
read -r -p "Brevo SMTP Login: " KUL
read -r -s -p "Brevo SMTP key (görünmez): " ANH; echo
[ ${#KUL} -ge 5 ] && [ ${#ANH} -ge 20 ] || { echo "Değerler kısa görünüyor, iptal."; exit 1; }
case "$KUL$ANH" in *" "*|*":"*) echo "Boşluk ya da ':' olmamalı."; exit 1;; esac
umask 077
echo "[smtp-relay.brevo.com]:587 $KUL:$ANH" > /etc/postfix/sasl_passwd
unset ANH
postmap /etc/postfix/sasl_passwd && chmod 600 /etc/postfix/sasl_passwd /etc/postfix/sasl_passwd.db
postconf -X defer_transports 2>/dev/null || true
systemctl reload postfix && postqueue -f
echo "Brevo bilgileri kaydedildi; giden postalar artık Brevo üzerinden çıkıyor."
