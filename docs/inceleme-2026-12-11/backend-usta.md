# Backend incelemesi

Yalnız kod okudum. Test çalıştırmadım, sunucuya istek atmadım, dosya değiştirmedim. Canlı Plesk ve Cloudflare ayarlarını doğrulayamadım. Uygulamadaki yorumlar `AUTH_API`'nin henüz boş olduğunu ("ara mod") düşündürüyor. Öyleyse PHP giriş ve yönetim bulguları, bu mod açılmadan önce kapatılmalı.

Kısaltmalar: `api/` = `server/umre-api/src/`, `worker/` = `server/telsiz-token-worker/src/`.

## Kritik

1. **`api/Api.php:612-636`, `api/Permissions.php:28`: acente, bireysel kullanıcının hesabını ele geçirebilir.**
   - **Sorun:** `reset-secret` `account_kind` alanına ve giriş sağlayıcısına bakmıyor. Acenteye katılmış Google/Apple kullanıcısı için acente admini yeni bir ID ve PIN alabiliyor.
   - **Neden:** Bu PIN ile açılan oturum "sosyal" sayılmaz. Kişinin konumu ve verileri açılır.
   - **Düzeltme:** `account_kind == 'bireysel'` ya da Google/Apple bağlı hesapta 403 dön. Uygulamadaki `canReset`'e de aynı kuralı ekle.

2. **`api/Api.php:735-791`: toplu taşıma bireysel kullanıcıları da taşıyor.**
   - **Sorun:** Bireyseller de `misafir` olduğu için Google/Apple hesaplarına şifre yazılıyor, oturumları kapatılıyor ve PIN'leri süper admine dönüyor.
   - **Neden:** Tek tıkla tüm bireysel kullanıcılar etkilenir.
   - **Düzeltme:** `account_kind` alanını da oku, bireyselleri atla ve test ekle. Düzeltilmeden gerçek taşıma çalıştırma.

3. **`lib/features/paketler/services/magaza_odeme_service.dart:94`: Android satın alma, doğrulanmadan tüketiliyor.**
   - **Sorun:** `buyConsumable` varsayılan `autoConsume: true` ile çağrılıyor. Eklenti kodunda doğruladım: satın alma, sunucu onayından önce tüketiliyor.
   - **Neden:** Ağ ya da sunucu hatasında para alınır, hak verilmez ve mağaza satın almayı yeniden vermez.
   - **Düzeltme:** Android'de `autoConsume: false` kullan ve `consumePurchase`'ı yalnız 200 yanıtından sonra çağır.

## Yüksek

4. **`magaza_odeme_service.dart:180`: geçici hatalarda da satın alma kapatılıyor.**
   - **Sorun:** Her 403, 404 ve çoğu 409'da `completePurchase` çağrılıyor. Yanlış Worker adresi (404), başka hesapla oturum (403) ve `full_exists` de buna giriyor.
   - **Düzeltme:** Yalnız kesin ret kodlarında kapat (`revoked`, `cancelled`, `used_by_other`). `satinAl` içinde `WorkerConfig.isConfigured` kontrolü de yap.

5. **`worker/odeme_kural.js:23`: Full paketi olan, süresi bitse de bir daha mağazadan alamıyor.**
   - **Sorun:** `paket == 'full'` ise süreye ve duruma bakılmadan reddediliyor. Onay bekleyen talep de dahil.
   - **Neden:** Ret, ödeme alındıktan sonra geliyor.
   - **Düzeltme:** Yalnız aktif ve süresi dolmamış Full'ü reddet. Aynı kontrolü uygulamada satın almadan önce de yap.

6. **`api/Api.php:255-280`: PHP, Google/Apple oturumunu personel sayıyor.**
   - **Sorun:** Kurallar ve Worker sosyal oturumu hep misafir sayar. `caller()` ise rolü belgeden alıyor. `root_uid` tanımlıysa sağlayıcıya hiç bakmıyor.
   - **Neden:** Hesap bağlama koruması API tarafında yok.
   - **Düzeltme:** `google.com` ve `apple.com` oturumlarını tüm yönetim uçlarında reddet.

7. **`api/Api.php:449-450`: tek IP herkesin girişini kilitleyebilir.**
   - **Sorun:** Global sayaç IP sınırından önce artıyor. Dakikada 600 istek atan tek kaynak herkese 429 döndürtür.
   - **Düzeltme:** Önce IP sınırını uygula, global sayaca yalnız geçenleri yaz.

8. **`api/Tracking.php:68,196`: Spark okuma kotası tüketilebilir.**
   - **Sorun:** Rastgele token'lar önbelleklenmiyor, her istek en az bir okuma. IP başına dakikada 30 istek günde yaklaşık 43.000 okuma eder; ücretsiz sınır 50.000.
   - **Neden:** Kota biterse tüm uygulama durur.
   - **Düzeltme:** Günlük IP sınırı ve global sınır koy, 404 yanıtlarını da önbellekle.

9. **`api/Api.php:760-837` ve `auth_api_service.dart:192`: taşımada PIN'ler kaybolabilir.**
   - **Sorun:** İstemci 20 saniyede vazgeçiyor, 20 hesaplık parti daha uzun sürebilir. Sunucu devam edip hesapları "taşındı" işaretliyor. Sondaki `patch` (825) hata verirse de yanıt kaybolur.
   - **Düzeltme:** `limit`'i 5 yap, bu uç için zaman aşımını uzat, `done` yazımını try içine al.

10. **`database.rules.json:72`: süresi dolan konum bağlantısı hâlâ okunuyor.**
    - **Sorun:** `tracking_public` okuma kuralı `expires_at` ve paket durumuna bakmıyor. Temizlik yalnız sahibinin telefonuna bağlı.
    - **Düzeltme:** `.read` kuralına `data.child('expires_at').val() > now` ekle.

11. **`lib/common/services/telsiz_token_provider.dart:42`: LiveKit gizli anahtarı APK'ya girebiliyor.**
    - **Sorun:** README, test APK'larındaki anahtarın telefonlara dağıtıldığını söylüyor.
    - **Düzeltme:** Anahtarı iptal edip yenile. `LocalDevTokenProvider`'ı `kReleaseMode`'da kapat.

12. **`auth_api_service.dart:199` ve `api/Secrets.php:101`: Kullanıcı ID biçimi uyuşmuyor.**
    - **Sorun:** Uygulama `SP294054` biçimini kabul ediyor, PHP yalnız 7 rakamı.
    - **Neden:** PHP moduna geçişte bu personel eski ID'siyle giremez.
    - **Düzeltme:** Geçişten önce karar ver: PHP bu biçimi kabul etsin ya da yeni ID'ler dağıtılsın.

## Orta

13. **`firestore.rules:38` (`role()`), `worker/index.js:83`:** `disabled` yalnız PHP'de denetleniyor. Devre dışı kullanıcının açık oturumu Firestore ve telsizde çalışmaya devam eder. Kurallarda ve Worker'da denetle, Auth hesabını da kapat.

14. **`api/Api.php:238-247`:** Oturum iptali ID token'da kontrol edilmiyor. Çalınan cihaz yaklaşık 1 saat yönetim uçlarını kullanabilir. `validSince` ile `auth_time`'ı karşılaştır.

15. **Eksik uç nokta (hesap silme/kapatma):** Uygulama `users` belgesini silince Auth hesabı, `login_ids` ve `auth_secrets` kalıyor. `POST /v1/admin/delete-account` ekle.

16. **`api/Api.php:571-592`:** Hesap açmada tekrar koruması yok. Zaman aşımında yetim hesap kalır. Hata temizliği de `login_ids` ve `auth_secrets`'ı silmiyor. İstek kimliği ekle ve temizliği tamamla.

17. **`api/Api.php:462-477`:** ID'yi bilen biri saatte 50 denemeyle misafirin girişini kapatabiliyor. Başarılı geçmişi olan IP'yi muaf tutmayı ya da süreyi kısaltmayı değerlendir.

18. **`api/Request.php:133`, `api/LeadService.php:50`:** `post_max_size` aşılınca `$_POST` boş geliyor ve istek bot sayılıyor. Kullanıcı "başarılı" görür, başvuru kaybolur. `CONTENT_LENGTH > 0` ve POST boşsa 413 dön.

19. **`api/SmtpMailer.php:29-36`:** `secure` değeri `tls` ya da `ssl` dışında bir şeyse (ör. `starttls`) parola şifresiz gider. Başka değeri reddet.

20. **`api/MailQueue.php:25-38`:** Süreç ölürse ya da son yazım hata verirse kayıt sonsuza dek `gonderiliyor` kalır, tüm parti de durur. Eskiyenleri geri al, her kaydı ayrı try içinde işle, sınırlı yeniden deneme ekle.

21. **`firestore.rules` `email_outbox` create:** Destek ve yönetici, şirket alan adından istediği adrese sınırsız e-posta gönderebiliyor. `mail_gonder`'e günlük ve kullanıcı başına sınır koy. `lead_id` varsa alıcının başvuru e-postası olmasını iste.

22. **`api/LeadService.php:65-165`:** Yalnız IP sınırı var. Dağıtık botlar diski (10 MB'lık dosyalar), kotayı ve posta kutusunu doldurabilir. Global günlük sınır ve disk kotası ekle.

23. **`api/LeadService.php:174` ve `bin/cleanup.php`:** Başvuru silinince yüklenen belge sunucuda, `olaylar` alt koleksiyonu Firestore'da kalıyor (KVKK). Saklama süresi ve sahipsiz dosya temizliği ekle.

24. **`worker/odeme.js:161`:** `orderId` boş gelebilir (ör. promosyon kodu). Kayıt `android_undefined` olur ve sonraki kullanıcılar reddedilir. Belge kimliğini `purchaseToken` özetinden üret.

25. **`worker/odeme.js` genel:** İade ve iptal bildirimi işlenmiyor, hak devam ediyor. Sandbox satın almaları da canlıda hak veriyor (`odeme.js:76`). Mağaza bildirimlerini ya da periyodik kontrolü ekle, sandbox'ı inceleme hesaplarıyla sınırla.

26. **`worker/index.js:92-110`:** Telsiz token'ı 6 saat geçerli. Söz geri alınsa da değiştirilmiş bir istemci eski token'la konuşabilir. Süreyi kısalt ve sözü LiveKit sunucu API'siyle geri al.

27. **`database.rules.json:73`:** Oturumu olan herkes sınırsız `tracking_public` düğümü açabiliyor. Yazmayı geçerli `roles` ya da sosyal oturumla sınırla.

28. **`firestore.rules` `login_ids` (ARA MOD):** İstemcinin ID kaydı yazmasına izin veren geçici kurallar duruyor. PHP açılınca kaldırmayı geçiş listesine yaz.

## Düşük

29. **`api/Api.php:58-64`:** 502 ve 500 yanıtlarına CORS başlığı eklenmiyor. Panel ve site gerçek hatayı göremez. `withCors` uygula.

30. **`auth_api_service.dart:34-36`:** Sunucunun Türkçe `message` alanı çevirinin önüne geçiyor. İngilizce ve Arapça kullanıcı Türkçe hata görür. Önce `error` koduna göre çevir.

31. **`.gitignore`:** `server/umre-api/private/uploads/` listede yok. Yerelde denenen kişisel belgeler depoya girebilir.

32. **Git durumu:** `LeadService`, `MailQueue`, `Mailer`, `SmtpMailer` ve `bin/mail_gonder.php` takip edilmiyor, yani yedeksiz. Commit'le.

33. **`worker/index.js`:** Oran sınırı ve gövde boyutu sınırı yok. Cloudflare rate limiting ekle.

## Testlerin kapsamadığı kritik yollar

34. **`tests/run.php`:** Bireysel hesapta `reset-secret` ve `migrate`, ayrıca Google/Apple token'ıyla yönetim uçları test edilmiyor (1, 2, 6).

35. **`tests/run.php`:** `Request::fromGlobals` ile gerçek multipart, boyut aşımı ve `index.php` açılışı test edilmiyor (18).

36. **`tests/run.php`:** SMTP ağ diyaloğu, gönderim ortasında çökme ve kuyruk yazım hatası test edilmiyor (19, 20).

37. **`server/telsiz-token-worker/test/`:** `/token` uç noktasının kendisi (JWT doğrulama, üretilen yetkiler, 502 yolları) test edilmiyor. Yalnız yetki fonksiyonları var.

38. **Uygulama satın alma akışı:** `MagazaOdemeService`'te hangi yanıtta satın almanın kapatıldığı test edilmeli (3, 4).

## İlk yapılacaklar

1. **Bireysel hesap koruması:** `reset-secret` ve `migrate`'i kapat (1, 2), sosyal oturumu yönetim uçlarında reddet (6), testlerini yaz.
2. **Satın alma kaybı:** `autoConsume: false`, dar `completePurchase` koşulu ve Full kontrolü (3, 4, 5). Mağaza satışı açılmadan bitmeli.
3. **LiveKit anahtarını yenile** ve release derlemede cihazda token üretimini kapat (11).
4. **Hizmet kesintisi riskleri:** Giriş sınırlarının sırasını düzelt ve `/v1/track` için günlük sınır koy (7, 8).
5. **Süresi dolan konum paylaşımını** RTDB kuralıyla kapat (10).
