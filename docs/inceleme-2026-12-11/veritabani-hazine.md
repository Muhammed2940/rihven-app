# Veritabanı ve kural incelemesi (Hazine)

Bu turda yalnızca okuma yaptım. Hiçbir dosyayı değiştirmedim, Firebase'e bağlanmadım, test çalıştırmadım. İncelediklerim: `firestore.rules` (1263 satır, git'e kaydedilmemiş değişiklikler dahil), `database.rules.json`, `firestore.indexes.json`, `tool/rules-test/` ve `lib/` içindeki tüm Firestore sorguları.

## Kritik

1. **`firestore.rules:427-435`, `:478-480` ve `lib/features/shops/screens/shop_code_screen.dart:204`: Misafir puan bakiyesini kendisi yazıyor.**
   - **Sorun:** Kural, QR belgesindeki `shop_tokens.points_available` alanının yalnızca `>= 0` olduğuna bakıyor. Esnafın işlem kuralı da `points_spent <= tok().points_available` diyor.
   - **İstismar:** Değiştirilmiş bir istemci `points_available: 1000000` yazar ve esnafta "puan" ile istediği kadar ödeme yapar. Bakiyeyi esnaf okuyamıyor (misafirin `shop_transactions` ve `point_adjustments` kayıtları kurallarla kapalı), bu yüzden kontrol de edemiyor.
   - **Düzeltme:** Sunucu olmadan kesin çözüm yok. Ara çözüm olarak `users/{uid}.points_balance` alanı tutulsun ve yalnızca işlem ya da düzeltme ile aynı batch'te değişsin (getAfter ile ±puan doğrulaması). Token kuralı `points_available == get(users/me).points_balance` desin. O zamana kadar "puan ile ödeme" kapatılsın.

## Yüksek

2. **`firestore.rules:25-31` ve `database.rules.json:4,7,22`: Kök süper admin e-postadan tanınıyor.**
   - **Neden önemli:** Firebase Auth'ta kayıt herkese açık, çünkü personel hesapları da istemciden açılıyor. Kök hesap bir gün silinirse ya da `umrerehberim.app` alan adı/posta kutusu ele geçirilip şifre sıfırlanırsa, o e-postayı alan kişi Firestore ve RTDB'de tam yetkili olur.
   - **Düzeltme:** Koddaki TODO'yu kapatın: iki kural dosyasında da `request.auth.uid == '<kök uid>'` kullanılsın.

3. **`acente_katilim_service.dart:241-250` (`ayril`) ve `database.rules.json:7,24-25`: Acenteden ayrılınca RTDB'deki `roles/{uid}` kaydı silinmiyor.**
   - **Sorun:** Kullanıcı kendi rol kaydını kurallar gereği silemiyor; ayrılma kodu da silmiyor.
   - **İstismar 1:** Ayrılan kişi, `roles[auth.uid].agencyId == $agencyId` koşulu sayesinde eski acentenin rehber konumlarını (`locations/A/{rehberUid}`) okumaya devam eder.
   - **İstismar 2:** Aynı kişi başka bir acenteye katılırsa `onayla()` (`:178-181`) RTDB yazımında reddedilir, çünkü `data.agencyId` yeni acenteyle eşleşmiyor. Firestore bağlantısı kurulmuş olur ama konum yetkisi bozuk kalır ve ekranda hata çıkar.
   - **Düzeltme:** RTDB'de kullanıcının kendi kaydını silebilmesine izin verin (`$uid == auth.uid && !newData.exists()`), `ayril()` ve hesap silme bu kaydı silsin. Acente admini için de, kayıt başka acentedeyken üzerine yazabileceği bir dal ekleyin (karşılığında Firestore talebi şartı istemci tarafında doğrulanır).

4. **`database.rules.json:70-74`: `tracking_public` okunurken süre kontrolü yok.**
   - **Sorun:** `.read` yalnızca hash biçimine bakıyor. Uygulama çalışmazken paylaşım süresi dolarsa ya da paket biterse (`tracking_public_service.dart:43` silmeyi yalnızca uygulama açıkken yapıyor), son konum bağlantıyı bilen herkese süresiz açık kalır.
   - **Düzeltme:** `.read` koşuluna `data.child('expires_at').val() > now && data.child('hidden_until').val() <= now` eklensin.

5. **`database.rules.json:73`: `tracking_public` yazımı pakete ya da bağlantı belgesine bağlı değil.**
   - **İstismar:** Oturum açmış herkes (açık kayıtla açılan boş bir hesap dahil) ücretli Aile paketini atlayarak herkese açık konum yayını yapabilir.
   - **Düzeltme:** RTDB, Firestore'u okuyamaz. Yazmayı en azından `roles/{uid}` kaydı olanlara ya da sosyal sağlayıcıya sınırlayın, hash başına kayıt sayısını kısıtlayın. Asıl çözüm PHP servisi.

6. **`firestore.rules:492-506` ve `:564-570`: Kuponun `max_uses` sınırı atlanabiliyor.**
   - **Sorun:** `couponOk` sayacın eski değerine bakıyor (`c.used_count < c.max_uses`). Aynı batch'te `coupons.used_count`'un artırılmasını şart koşmuyor.
   - **İstismar:** Esnaf batch'ten kupon güncellemesini çıkarır; kupon sınırsız kullanılır (yalnızca misafir başına tek kullanım kalır). Testte `bump: false` senaryosu yok.
   - **Düzeltme:** `couponOk` içine `getAfter(coupons/$(d.coupon_id)).data.used_count == c.used_count + 1` eklensin.

7. **`firestore.rules:217-229`: Acente admini, acenteye katılmış bireysel kullanıcının kişisel belgesini serbestçe düzenleyebiliyor.**
   - **Sorun:** Genel güncelleme dalı yalnızca `account_kind`, `login_id` ve rol/acente alanlarını kilitliyor.
   - **İstismar:** Admin kişinin `location_consent`, `kvkk_version`, `kvkk_accepted_at`, `email` ve `auth_provider` alanlarını değiştirebilir. Örneğin konum izni kullanıcı adına "verildi" yapılabilir (KVKK).
   - **Düzeltme:** `account_kind == 'bireysel'` olan belgelerde admin yalnızca `mekke_*`/`medine_*` atama alanlarını ve `updated_at`'i değiştirebilsin (`changed().hasOnly([...])`).

8. **`firestore.rules` git'e kaydedilmemiş ama Firebase'e yüklenmiş (148 satır).**
   - **Neden önemli:** Canlıdaki kurallarla depo farklı. Bir sonraki `firebase deploy` eski hâli geri yükleyebilir. Kod kaybı bu projede zaten bir kez yaşandı.
   - **Düzeltme:** Testleri çalıştırıp hemen commit edin.

9. **Spark kotası: Kontrol merkezi ekranları tüm koleksiyonları tarıyor.**
   - **Yerler:** `cc_analytics_data.dart:337` (tüm `users`) ve `:324` (5000 işlem), `loyalty_service.dart:103-106` (tüm misafirler + 5000 işlem + 2000 düzeltme), `coupon_service.dart:53` (3000 kayıt).
   - **Neden önemli:** Bir süper admin bu ekranları birkaç kez açarsa günlük 50 bin okuma kotasının yarısı gider.
   - **Düzeltme:** Sayılar için `count()`/`sum()` sorguları ve sayfalama kullanılsın. Günlük özet belgesi (`stats/{gün}`) bir kez hesaplanıp saklansın.

## Orta

10. **`firestore.rules:476-477`: Esnaf `amount_net` değerini serbest seçiyor.**
    - **Sorun:** Tek şart `0 ≤ net ≤ brüt`.
    - **İstismar:** Net tutar düşük yazılır, komisyon ve hak ediş tabanı küçülür.
    - **Düzeltme:** Küçük bir toleransla `net ≈ brüt × (100 − indirim) / 100 − kupon` kontrolü eklensin.

11. **`firestore.rules:112-114`: `destek` ve `muhasebe` rolleri tüm kullanıcıları listeleyebiliyor.**
    - **Neden önemli:** Bu, tüm acentelerin TC, telefon ve doğum tarihi verisi demek. Görevleri için gerekmiyor (veri minimizasyonu, KVKK).
    - **Düzeltme:** Muhasebe yalnızca tek belge okusun (`get`), ya da kullanıcı adı ve acenteyi içeren ayrı bir özet koleksiyonu kullanılsın.

12. **`firestore.rules:291-292`: Katılım talebindeki `email` ve `user_name` oturuma bağlı değil.**
    - **İstismar:** Acentenin onay ekranında başka birinin e-postası ve adı görünür.
    - **Düzeltme:** `email == request.auth.token.email` ve `user_name == me().user_name` şartları eklensin.

13. **`firestore.rules:405-420` ve `shop_service.dart:25`: Dükkan listesi ağır, sayaç kota yiyor.**
    - **Sorun 1:** `logo_base64` herkese açık listelenen dükkan belgesinin içinde. Her misafir her açılışta tüm logoları indiriyor (bant genişliği).
    - **Sorun 2:** Ayrıca `commission_percent` girişsiz okunabiliyor.
    - **Sorun 3:** `view_count` her görüntülemede bir yazım yapıyor, sınırı yok; günlük 20 bin yazım kotasını tüketir.
    - **Düzeltme:** Logo Storage'a ya da ayrı bir belgeye taşınsın. Komisyon `shops_private/{id}` belgesine alınsın. Sayaç oturum başına bir kez artırılsın.

14. **`firestore.rules:354-363`: Genel acente koleksiyonlarında (trips, hotels, rooms, events, currencies, notifications, trip_managers) alan ve boyut doğrulaması yok.**
    - **Neden önemli:** Admin 1 MB'lık duyuru yazabilir; tüm misafirlerin dinleyicileri bunu indirir. `hotel_id`/`trip_id` başka acenteyi gösterebilir.
    - **Düzeltme:** Koleksiyon başına `hasOnly` ve boyut sınırı konsun. En azından `notifications` için metin uzunluğu sınırlansın.

15. **`firestore.rules:33` (`me()`): Hemen her istek fazladan bir `users` okuması yapıyor.**
    - **Neden önemli:** Kural içindeki `get()` faturalanır. Yoğun ekranlarda okuma maliyetini yaklaşık ikiye katlar.
    - **Düzeltme:** Herkese açık içerikte (`content`, ezan vakitleri) zaten yok, öyle kalsın. Sık dinlenen sorgularda `me()`'ye ihtiyaç duymayan dallar öne alınsın.

16. **`auth_account_service.dart:130-146`: Rol bilgisi iki yerde tutuluyor ve sessizce ayrışabiliyor.**
    - **Sorun:** `setRole` ve `removeRole` hatayı yutuyor. Firestore `user_type` ile RTDB `roles` arasında eşitleme yok.
    - **Sonuç:** Rütbesi düşürülen ya da silinen bir admin RTDB'de yetkili kalabilir.
    - **Düzeltme:** Hata kullanıcıya gösterilsin. Süper admin paneline bir "rol eşitleme" düğmesi eklensin (`users` ile `roles` karşılaştırılıp düzeltilsin).

17. **`firestore_service.dart:152-174`: Sefer silme atomik değil.**
    - **Sorun:** Kullanıcı bağları tek tek kaldırılıyor, ardından yöneticiler, en son sefer siliniyor. Arada hata olursa kullanıcılarda var olmayan sefere işaret eden kayıtlar kalır. Otel ve oda silmede de aynı durum var.
    - **Düzeltme:** `WriteBatch` kullanılsın (500 işlem sınırı).

18. **`firestore.indexes.json:228`: `fieldOverrides` boş.**
    - **Neden önemli:** `shops.logo_base64`, `users.user_location`, `hatim_groups.holds`, `email_outbox.govde` ve `leads/olaylar.metin` gereksiz yere indeksleniyor. Bu yazım maliyeti ve depolama demek; 1500 baytı aşan değerler de kırpılarak indekslenir.
    - **Düzeltme:** Bu alanlar indekslemeden muaf tutulsun.

19. **`firestore.rules:325-341` ve `:189-201`: `login_ids` ve `users` oluşturmada kayıt kapma riski.**
    - **İstismar:** Acente admini, henüz `users` belgesi olmayan herhangi bir uid için (sosyal kullanıcı uid'leri herkese açık hatim gruplarındaki `members` listesinde görünüyor) belge açabilir. O kişi bir daha bireysel belgesini oluşturamaz (hizmet engelleme). Ayrıca rastgele 7 haneli kimlikleri kendine ayırabilir.
    - **Düzeltme:** Personel yalnızca `password` sağlayıcılı ve yeni oluşturulmuş hesaplara belge açsın (istemcide `createdAt` kontrolü). `login_ids` oluşturma sayısı sınırlansın ya da denetim kaydına yazılsın.

20. **Firebase Auth'ta kayıt herkese açık.**
    - **Neden önemli:** API anahtarıyla açılan boş bir hesap `signedIn()` sayılır. Bu hesapla `reports` spam'i, `hatim_rate` yazımı, `agency_codes` kod deneme (yaklaşık 10⁹ olasılık, hız sınırı yok) ve madde 5'teki RTDB yazımı yapılabilir.
    - **Düzeltme:** App Check (Play Integrity) açılsın. Bu kurallara `me()` var mı şartı eklensin.

21. **Testlerin kapsamadığı kurallar.**
    - RTDB `roles` ve `locations` için hiç test yok (yalnızca `tracking_public` test ediliyor).
    - Kupon sayacı artırılmadan yapılan işlem test edilmiyor.
    - Sahte `points_available` test edilmiyor.
    - Adminin bireysel kullanıcının `location_consent` alanını değiştirmesi test edilmiyor.
    - Süresi dolmuş `tracking_public` okuması test edilmiyor.
    - Ayrılan kullanıcının eski rolüyle yaptığı erişim test edilmiyor.
    - **Düzeltme:** Bu senaryolar için `assertFails` testleri yazılsın (RTDB için `@firebase/rules-unit-testing` `database()`).

## Düşük

22. **`firestore.rules:212-213`:** Kullanıcının kendi belgesinde güncelleyebildiği `user_location` ve `last_active_at` alanlarının tipi ve boyutu denetlenmiyor. Tipi yanlış bir `last_active_at`, analizdeki `>=` sorgusundan sessizce düşer. **Düzeltme:** `is timestamp`, `is map` ve boyut kontrolü.

23. **Alan listesi olmayan kayıtlar: `audit_logs` (`:528-532`), `agency_messages` (`:777-781`), `shop_reviews` (`:588-598`), `shop_transactions` create.** `hasOnly` yok. Fazladan ya da sahte alanlar eklenebilir, boyut sınırı yok. Ayrıca acente admini de `audit_logs` yazabildiği için denetim kaydı kirletilebilir. **Düzeltme:** `hasOnly` ve uzunluk sınırları.

24. **`firestore_service.dart:195-210`:** `assignTripManager` önce kontrol edip sonra yazıyor; eş zamanlı çağrıda çift kayıt oluşur. **Düzeltme:** Belge id'si `'${tripId}_$userId'` olsun.

25. **`firestore.rules:369`:** Telsiz yayın durumu sefer bazlı değil. Acentedeki her misafir tüm seferlerin yayınlarını görüyor. **Düzeltme:** Sefer filtresi istemcide var; gerekirse kurala `trip_id in [mekke_seferi_id, medine_seferi_id, 'all']` şartı eklensin.

26. **`firestore.rules:817-823`:** Herkese açık hatim gruplarında üyelerin uid listesi ve adları açık. Bu, madde 19'u kolaylaştırıyor. **Düzeltme:** Herkese açık listede yalnızca `member_count` gösterilsin; `members` ayrı bir alt belgede tutulsun.

27. **`firestore.rules:189-201`:** Personelin açtığı `users` belgelerinde alan listesi yok (`account_kind`, misafirde `shop_id` gibi değerler serbest). **Düzeltme:** `hasOnly` ile izin verilen alanlar belirlensin.

28. **`firestore_service.dart:49-54`:** `user_tc` için tekillik garantisi yok. `getUserByTc` `limit(1)` ile rastgele bir eşleşme döndürür. **Düzeltme:** Oluştururken kontrol edilsin ya da `tc_index/{tc}` belgesi tutulsun.

29. **`moderation_service.dart:139` ve `firestore.rules:1139-1141`:** `collectionGroup('parts').orderBy(documentId)` sorgusu canlıda bir kez denenmeli. Koleksiyon grubu kapsamında indeks gerekebilir.

30. **`firestore.rules:166-174`:** `unlinkOk`, sefer, otel ve oda atamalarının boşaltılmasını şart koşmuyor; bu işi yalnızca uygulama yapıyor. **Düzeltme:** Bu alanların null ya da silinmiş olması şart koşulsun.

31. **Yorum ile kural uyuşmuyor.** `:367` "yalnız yönetici/süper admin yazar" diyor ama `sameAgency` acente adminine de izin veriyor. `:1137`'deki "Ezan vakitleri" yorumu yanlış bloğun üstünde. **Düzeltme:** Yorumlar düzeltilsin.

**Sorgu ve indeks uyumu:** `lib/` içindeki bileşik sorguların hepsinin indeksi var: trips, hotels, rooms, events, currencies, notifications, shop_transactions (4 tür), agency_messages, audit_logs (`whereIn` ile), hatim (3 tür). Eksik indeks bulmadım. `NotificationWatcher` acentesiz kullanıcıda sorgu başlatmıyor, yani yetki hatası yok. Açık kalan tek nokta madde 29.

## İlk yapılacaklar

1. **Kuralları hemen git'e kaydedin** (madde 8): önce `tool/rules-test` çalıştırılsın, sonra commit.
2. **Puan ile ödemeyi kapatın ya da bakiyeyi sunucu tarafında tutun** (madde 1): `points_available` istemciye güvenmesin.
3. **Kök hesabı uid'ye çevirin** (madde 2): iki kural dosyasında da.
4. **RTDB'yi düzeltin** (madde 3 ve 4): ayrılmada ve silmede `roles/{uid}` temizlensin, `tracking_public` okumasına süre ve gizleme kontrolü eklensin.
5. **İki kural açığını kapatıp testlerini yazın** (madde 6, 7 ve 21): kupon sayacının aynı batch'te artması şartı ve adminin bireysel kullanıcı alanlarını değiştirmesinin yasaklanması.
