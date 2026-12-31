# Rıhven: yayın öncesi ana görev listesi (31 Aralık 2026, akşam güncel)

## Kaynak ve etiketler

Bulgular üç kaynaktan geldi; toplam 67 kayıt:
- K-n: kullanıcı tarafı taraması (29 bulgu)
- Y-n: yönetim ve altyapı taraması (31 bulgu)
- S-n: SOS ajanının açık notları (7)

Durum etiketleri:
- **TAMAMLANDI:** kod ve otomatik testler bitti.
- **TEST BEKLİYOR:** kod bitti; cihazda, Mac'te ya da gerçek serviste denenmedi.
- **ONAY BEKLİYOR:** kullanıcının kararı ya da onayı gerekli.
- **BLOKE:** dış bir adım bekleniyor.
- **ÇÖZÜLEMEDİ:** çözülemedi.

## Doğrulama (bu turun sonunda)

- `flutter analyze`: temiz.
- `flutter test`: 332/332.
- Worker `npm test`: 71/71.
- Kural testleri: 2190/2190 (`kural-guvenlik`).

Yerel telsiz testleri, başka testler aynı anda çalışırken bir kez düştü; tek başına çalıştırınca geçiyor.

## P0: Güvenlik, gizli anahtar, veri kaybı

- **Y-1 Kök hesap.** Betiklerdeki TC yedeği kaldırıldı; kök Firestore, RTDB ve Worker'da uid'ye bağlandı (48ebe29, kurallarla birlikte yüklenecek): TAMAMLANDI. Şifre değişikliği kullanıcıda.
- **Y-2 Rehber acente sınırını aşıyordu.** Kural ve `trip_managers` düzeltildi. TAMAMLANDI; kurallar henüz yüklenmedi, deploy sırasına bakın.
- **Kurallarla kapanan açıklar:** TAMAMLANDI (yüklenmedi).
  - Y-7: acente admini katılmış bireysel hesabın kimlik alanlarını değiştirebiliyordu.
  - Y-15: misafir personelin tam kaydını görüyordu; artık yalnız `staff_public` kartını görüyor.
  - Y-25: kişiye özel duyurular bütün acenteye açıktı.
  - Y-14: esnaf tutar formülü artık zorunlu, puana üst sınır var.
  - Y-23: tek taraflı arkadaş mesajı yazılabiliyordu.
  - Y-21: `ilk_sifreler` artık en çok 7 gün saklanıyor.
  - Y-6: acenteden ayrılınca RTDB konum ve rol kaydı kalıyordu.
  - Y-17: RTDB rol yazımı sessizce başarısız oluyordu; artık hata veriyor.
- **Y-16 Açık kayıtla yazım.** Kayıtsız hesapların yazımı kapatıldı: TAMAMLANDI. App Check'in açılması: ONAY BEKLİYOR.
- **Y-24** acente admininin başkası adına RTDB rolü yazabilmesi ve **Y-20** esnaf girişinin 6 haneli PIN'le korunması: BLOKE (sunucu ya da Blaze kararı).
- **Y-3 Spark planında en çok 100 eşzamanlı RTDB bağlantısı.** KARAR (31 Ara): Blaze yok, konum kendi VPS'imizdeki PHP API'ye taşınıyor (`docs/VPS_KURULUM.md` §8): BLOKE (VPS teslimi).
- **Y-8** acente silme yerine pasife alma (kurallar dahil) ve **Y-31** sefer silmenin toplu yazımla yapılması: TAMAMLANDI. Kalıcı silme sonraya bırakıldı.
- **Y-9, Y-18, Y-19 Tam hesap silme** (`/account/delete`, Auth dahil; acentede "Acenteden çıkar", silme talepleri ekranında buton): TEST BEKLİYOR (Worker deploy). Muhasebe kayıtlarının silinmeyip anonimleştirilmesi: KARAR (31 Ara) uygun.
- **Y-13 Okuma kotası.** Kontrol Merkezi sayfalandı, genel adminde acente seçimi zorunlu: TAMAMLANDI. 7 yeni indeksin yüklenmesi gerekiyor.
- **K-1 Test APK'larında LiveKit gizli anahtarı.** Kademeli geçiş planı aşağıda; eski anahtarın iptali: ONAY BEKLİYOR.

## P1: Yayın engelleyiciler

- **Push bildirimleri** (Worker deploy bekleniyor; hepsi TEST BEKLİYOR):
  - SOS push, butonu yalnız acenteli misafirde (`88e7519`)
  - genel bildirim (`633d3b6`)
  - Y-4 acente duyuruları (`/push/duyuru`)
- **Y-5 Rehber telsiz yetkisi.** Yalnız atandığı seferin odası; ekranda "Tüm acente" seçeneği yok: TEST BEKLİYOR.
- **Y-26** rehber bildirim izleyicisinin bir hatayla tamamen susması ve **Y-27** canlı haritada eski verinin yeniyi ezmesi: TAMAMLANDI.
- **iOS:**
  - K-3 ezan hatırlatıcısı (yerel bildirim, 28 saniyelik ezan sesi): TEST BEKLİYOR (Mac).
  - K-4 "Android" geçen metinler ve K-5 iOS'ta çalışmayan girişler: TAMAMLANDI.
  - K-6 / Y-28 yerel ağ yayını: iOS'ta kapatıldı (TAMAMLANDI). Apple'dan multicast yetkisi istenmesi: ONAY BEKLİYOR.
  - K-7 / Y-12 arka plan konumu (AppleSettings): TEST BEKLİYOR (Mac).
  - K-22 Info.plist izin metinleri, K-23 gizlilik manifesti, K-24 arka plan modu gerekçeleri: TAMAMLANDI.
- **Y-10 Konum paylaşımının varsayılanı.** KARAR: varsayılan kapalı; kod düzeltildi: TAMAMLANDI.
- **K-2 Mağaza derlemesinde Worker adresi yok:** BLOKE (Worker deploy).
- **Takvim, dil, yükleme ve hata ekranları:** TAMAMLANDI.
  - K-11 Takvim sekmesi bireysel ve girişsiz kullanıcıda doldu.
  - K-14 ihram, tavaf, Hac hazırlık ve tercüman içeriği üç dilde; uzman kontrolü gereken terimler son raporda.
  - K-20 girişsiz kullanıcıya doğru mesaj, K-21 mezhep ekranında sonsuz yükleme, K-28 açılış hata ekranı.
- **Hac rehberinin ilmihal tabanlı alt sayfaları** hâlâ yalnız Türkçe olabilir: PLANLI.

## P2: Mağaza kalitesi

- **K-8** satın alınamayan kilitli girişler gizlendi; **K-12** "Çok Yakında" mağaza sürümünde gizli; **K-13** demo konum ve demo hızı (`kDemoKonum`) kaldırıldı: TAMAMLANDI.
- **K-25** döviz bölümü (girişsizde de var, yalnız görünürken yenileniyor), **K-26** oturum etkileri, **K-27** sızan denetleyici, **K-29** silme talebi durumu: TAMAMLANDI.
- **K-9 iOS ürün türü:** satış kapalı; satış açılmadan önce düzeltilecek: BLOKE.
- **Y-11 Veri güvenliği beyanı.** Belge güncellendi: TAMAMLANDI. Play Console ve App Store Connect'e girilmesi kullanıcıda.
- **Y-30** ölü `demo_payments` ayarı kaldırıldı: TAMAMLANDI.
- **S-2** hacının seferinde olmayan rehberin SOS detayını görememesi: PLANLI (sefer bazlı konu). **S-3, S-4, S-5** (çift bildirim, çevrimdışı push, tekrar sınırı): PLANLI. **S-7** PHP kipi: BLOKE.

## P3: Dış servisler (ücretsiz, ticari kullanıma uygun)

- **K-10 Tercüman.** Resmi olmayan Google adresi kaldırıldı. Çeviri sırası: hazır cümleler, terim sözlüğü, isteğe bağlı Worker çevirisi (`CEVIRI_URL` ile açılır, varsayılan kapalı), son olarak cihazda ML Kit. Atıf eklendi. TEST BEKLİYOR.
- **K-16 Hava durumu.** Open-Meteo'dan (ticari kullanım yasak) MET Norway'e geçildi; Worker `/veri` ucu ve cron hazır. TEST BEKLİYOR.
- **Döviz.** Yahoo kaldırıldı; ExchangeRate-API birincil, fawazahmed0 yedek, atıf var. TAMAMLANDI.
- **K-17 Harita.** OpenStreetMap kuralları için tam User-Agent ve merkezi karo adresi: TAMAMLANDI. Haremeyn bölgesi karolarının kendi sunucudan verilmesi: BLOKE (alan adı / Plesk).
- **K-19 Dua görselleri.** `hactapot.xyz` KAPALI. 47 görselin 4'ü kurtarılıp uygulamaya gömüldü; Wayback Machine taraması sürüyor. Yedek yok (kullanıcı). Kitapçık (sayfa 15/20/39, yeşil başlık) internette bulunamadı; Diyanet ve 4 başka PDF karşılaştırıldı, eşleşmedi. Son yol: görselleri daha önce indirmiş bir telefondaki uygulama verisi. Aksi halde uygulamanın kendi metinlerinden aynı düzende yeniden üretim: ÇÖZÜLEMEDİ (kısmen).
- **K-18 rihven.com.** Adresler tek yapılandırmada toplandı, kurulum belgesi `docs/ALAN_ADI_KURULUM.md`: TAMAMLANDI. Alan adları Bulutova'da, site VPS'te (`www.rihven.com`). E-posta: KARAR BEKLİYOR.
- **KVKK metni.** KARAR (31 Ara): metin aynen kalıyor; veriler İstanbul'daki kendi sunucumuza (PHP + PostgreSQL) taşınacak. Metnin doğru olması için kişisel verilerin TAMAMI taşınmalı; yalnız konumla yetinilirse metin yanlış kalır. Tam kesme: `docs/KESME_PROVASI.md`. Mağaza yayınından önce bitmeli: BLOKE (VPS).
- **K-15** Türkiye vakitleri için cihaz içi yedek hesap: PLANLI.

## Deploy sırası (yeni kurallar eski APK'larla uyumsuz)

1. Yeni APK/AAB derlenip testçilere dağıtılır.
2. Web paneli (`umrerehberim-web`, commit `590a880`) yayına alınır.
3. `node tool/duyuru_user_token_doldur.js --dry-run`, ardından `--yaz`. Kurallardan ÖNCE çalışmalı.
4. `firestore.rules`, `database.rules.json` ve `firestore.indexes.json` yüklenir.
5. `node tool/staff_public_doldur.js --yaz`.
6. Worker:
   - `wrangler login`
   - `kv namespace create VERI`
   - gizliler: `FIREBASE_SA_JSON`, yeni LiveKit anahtarları
   - `deploy`
   - `UMRE_WORKER_URL` ve `TELSIZ_TOKEN_ENDPOINT` env dosyalarına eklenir.

## LiveKit kademeli geçiş

1. Worker için yeni LiveKit anahtar çifti oluşturulur.
2. Test derlemeleri de `TELSIZ_TOKEN_ENDPOINT` ile yapılır.
3. Android'de, ardından TestFlight'ta doğrulanır.
4. Testçilere yeni APK dağıtıldıktan sonra 7 gün beklenir.
5. Eski anahtar iptal edilir: ONAY BEKLİYOR.

## Kullanıcıdan beklenenler

1. Kök şifresinin değiştirilmesi (uid alındı).
2. Worker deploy erişimi: wrangler, hizmet hesabı JSON'u, yeni LiveKit anahtarı.
3. ~~Blaze/PHP~~ → PHP (karar verildi). VPS bilgileri: sağlayıcı, IP, Plesk var mı.
4. ~~Konum varsayılanı~~ → kapalı (yapıldı).
5. ~~KVKK~~ → metin kalır, veri İstanbul'a taşınır (karar verildi).
6. ~~Anonimleştirme~~ → uygun (karar verildi).
7. Dua görselleri için Natro yedeği ya da özgün dosyalar.
8. ~~Alan adı~~ → `rihven.com` ve `rıhven.com` Bulutova'dan alındı; kalıcı adresler `https://www.rihven.com` ve `https://api.rihven.com`. Kalan: e-posta kararı.
9. ~~Tercüman~~ → öncelik Türk vatandaşları; tercüman arayüz dilinden bağımsız hep Türkçeden açılır (yapıldı). Dini terim kontrol listesi bekliyor.
10. App Check ve multicast yetkisi.
