# Güvenlik turu: yapılacaklar (rehber rolünden SONRA)

Kaynak: web oturumu ("Rıhven logo ve SEO ayarları", C:\dev\umrerehberim-web), 12 Aralık 2026. Sahip sırası: önce rehber, sonra bu liste.
Ayrıntılı bulgular web deposunda: docs/inceleme-2026-12-11/veritabani-hazine.md, backend-usta.md.

1. Acente admini, acentesine katılmış bireysel (Google/Apple) kullanıcının users belgesini düzenleyebiliyor; PHP `/v1/admin/reset-secret` ile hesabı ele geçirebiliyor. Acente yalnız kendi açtığı hesaplarda kimlik/kişisel alan düzenlesin ve reset-secret yapsın; katılmış bireyselde yalnız sefer/otel/oda atama alanları.
2. RTDB `roles/{uid}` acenteden ayrılınca temizlenmiyor; eski acente konum görmeye devam ediyor. Ayrılma/çıkarma akışında temizlensin; RTDB tarafında agency_id tutarlılığı başka yoldan da sağlansın. (Rehber için `guide_assignments` de temizlenmeli.)
3. Genel kural (trips, hotels, rooms, events, notifications, currencies, trip_managers) altında hasOnly alan listesi ve tip/boyut doğrulaması yok. Web paneli uygulamadaki alanları birebir yazacak; şemayı kurala sabitle.
   - `agencies` için hasOnly yazılırsa `logo_base64` alanını ekle (öneksiz PNG base64, en çok 256 px, ~≤300 KB; yazan yalnız süper admin).
4. Esnaf `amount_net`'i serbest seçebiliyor; `points_available` istemciden şişirilebiliyor. Kapatılsın.
5. Yeni izin: esnaf kendi `settlements/{shopId}_*` belgelerini okuyabilsin (yazma yok).
6. AUTH_API modunda PHP `/v1/auth/login` için panel kökeni (panel_origins) CORS izni (Api.php:74-79, 127-137).

Kısıt: web paneli canlıda şu sorguları yapıyor, açık kalmalı: agencies/{id} get; users where agency_id==X, user_type==misafir (count dahil); trips ve hotels where agency_id==X (count dahil).
