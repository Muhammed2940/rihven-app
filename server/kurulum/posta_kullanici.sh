#!/bin/bash
# Posta kutusu ekler ya da şifresini değiştirir (rihven.com veya xn--rhven-n4a.com).
# Kullanım:  bash /root/posta_kullanici.sh info@rihven.com        (şifre gizli sorulur)
#            bash /root/posta_kullanici.sh --rastgele adres@alan  (bilinmeyen şifreyle aç; kimse giremez)
#            bash /root/posta_kullanici.sh --liste
#            bash /root/posta_kullanici.sh --sil adres@alan   (girişi kapatır; postalar silinmez)
set -euo pipefail
DOSYA=/etc/dovecot/kullanicilar
if [ "${1:-}" = "--liste" ]; then cut -d: -f1 $DOSYA; exit 0; fi
if [ "${1:-}" = "--sil" ]; then A=$(echo "${2:-}" | tr A-Z a-z); grep -q "^$A:" $DOSYA || { echo "Yok: $A"; exit 2; }; sed -i "/^$A:/d" $DOSYA; cut -d: -f1 $DOSYA | sed 's/$/ OK/' > /etc/postfix/kutular && postmap /etc/postfix/kutular; echo "Silindi (kutudaki postalar /var/vmail altinda duruyor): $A"; exit 0; fi
RASTGELE=0; [ "${1:-}" = "--rastgele" ] && { RASTGELE=1; shift; }
ADRES=$(echo "${1:-}" | tr 'A-Z' 'a-z')
[[ "$ADRES" =~ ^[a-z0-9._-]+@(rihven\.com|xn--rhven-n4a\.com)$ ]] || { echo "Adres örn. info@rihven.com olmalı."; exit 2; }
if [ $RASTGELE = 1 ]; then
  SIFRE=$(openssl rand -base64 33)
else
  read -r -s -p "Yeni şifre (en az 12 karakter, görünmez): " SIFRE; echo
  [ ${#SIFRE} -ge 12 ] || { echo "En az 12 karakter."; exit 2; }
  read -r -s -p "Tekrar: " S2; echo
  [ "$SIFRE" = "$S2" ] || { echo "Şifreler aynı değil."; exit 2; }
fi
OZET=$(doveadm pw -s SHA512-CRYPT -p "$SIFRE"); unset SIFRE S2
TMP=$(mktemp); grep -v "^$ADRES:" $DOSYA > $TMP || true
echo "$ADRES:$OZET" >> $TMP
cat $TMP > $DOSYA && rm -f $TMP
chown root:dovecot $DOSYA && chmod 640 $DOSYA
doveadm auth cache flush 2>/dev/null || true
# Postfix geçerli kutuları bilsin (olmayan adres bağlantıda reddedilir).
cut -d: -f1 $DOSYA | sed 's/$/ OK/' > /etc/postfix/kutular && postmap /etc/postfix/kutular
echo "Tamam: $ADRES"
