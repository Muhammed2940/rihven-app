# Çevrimdışı harita paketleri

Uygulama Mekke ve Medine haritalarını önceden indirir ve tüm haritalarda (`OsmMap.tileLayer()`)
önce cihazdaki karoyu, yoksa ağı kullanır.

## Politika: neden kendi sunucumuz?

- **OSM Tile Usage Policy** `tile.openstreetmap.org` üzerinden toplu indirmeyi (bulk download)
  ve çevrimdışı kullanım için önbellek doldurmayı **yasaklar**. Bu yüzden uygulamada da bu
  klasördeki betikte de OSM karo sunucusundan toplu indirme yoktur. Betik OSM adreslerini reddeder.
- Harita verisi **ODbL** lisanslıdır. Uygulama paket ekranında ve haritada
  "© OpenStreetMap katkıda bulunanlar" atfını gösterir. Manifestte her pakete `attribution` yazılır.
  Türetilmiş karo veritabanını dağıtırken ODbL (atıf + aynı lisansla paylaşım) şartı geçerlidir.

## Paket üretiminin doğru yolu

1. **Veri:** Geofabrik'ten GCC extract'ı indirin
   (<https://download.geofabrik.de/asia/gcc-states.html>, `gcc-states-latest.osm.pbf`).
   Geofabrik toplu veri indirmeye açıktır; karo sunucusundan farklı olarak buna izin verir.
2. **Vektör karo:** `tilemaker` (OpenMapTiles profili) ile yalnız Mekke ve Medine bölgelerini
   kırpıp `.mbtiles` üretin:
   `tilemaker --input gcc-states-latest.osm.pbf --output gcc.mbtiles --bbox 39.4,21.2,40.0,21.7`
   (ikinci bölge için ayrı çalıştırma ya da geniş bbox). Medine için `--bbox 39.45,24.35,39.75,24.60`.
3. **Raster:** Kendi sunucunuzda `tileserver-gl` ile bu `.mbtiles` dosyasını bir stil
   (ör. `osm-bright`) ile yayınlayın. `{z}/{x}/{y}.png` adresi raster karo verir.
4. **Paketleme:** Bu klasördeki betiği çalıştırın (aşağıda). Kaynak adresi kendi
   `tileserver-gl` adresinizdir.

```
node tool/offline_map/pack_from_server.js \
  --source http://localhost:8080/styles/osm-bright/{z}/{x}/{y}.png \
  --id mekke --name-tr Mekke --name-en Makkah --name-ar "مكة" \
  --bounds 21.35,39.75,21.50,39.92 --min-zoom 12 --max-zoom 17 \
  --version 1 --base-url https://www.rihven.com/maps --out ./out --rate 20
```

Betik `./out/mekke-v1.zip` ve `./out/mekke-v1.manifest-entry.json` üretir. `--rate`
saniyedeki istek üst sınırıdır (varsayılan 20); kendi sunucunuz olsa da aşırı yüklemeyin.
Zip içeriği `{z}/{x}/{y}.png` biçimindedir; başka dosya uygulama tarafından yok sayılır.

## Önerilen paketler

| id | Bölge (minLat,minLon,maxLat,maxLon) | Zoom | Tahmini boyut |
|----|-------------------------------------|------|----------------|
| `mekke` | 21.35,39.75,21.50,39.92 | 12-17 | ~40-80 MB |
| `medine` | 24.40,39.50,24.55,39.70 | 12-17 | ~30-60 MB |

Boyut stile bağlıdır; z17 karoları toplamın çoğunu oluşturur (PNG, 256 px). Sade stil ve
`pngquant` ile sıkıştırma boyutu yarıya indirir. Gerçek değer üretimden sonra manifestteki
`bytes` alanına betik tarafından yazılır.

## Manifest

Biçim (`schema: 1`):

```json
{"schema":1,"packs":[{"id":"mekke","name":{"tr":"Mekke","en":"Makkah","ar":"مكة"},"version":1,
"bytes":52428800,"url":"https://www.rihven.com/maps/mekke-v1.zip","sha256":"...",
"bounds":[21.35,39.75,21.50,39.92],"minZoom":12,"maxZoom":17,"attribution":"© OpenStreetMap contributors"}]}
```

- Betiğin yazdığı girdileri `packs` dizisine ekleyin; yeni sürümde `version` değerini artırın
  (uygulama "Güncelleme var" gösterir).
- Zip dosyalarını ve `manifest.json` dosyasını statik olarak `https://www.rihven.com/maps/` altında
  yayınlayın. Adres, derleme sırasında `--dart-define=OFFLINE_MAP_MANIFEST=https://...` ile
  değiştirilebilir (varsayılan `https://www.rihven.com/maps/manifest.json`).
- Uygulama zip'i `sha256` ile doğrular; uyuşmazsa kurmaz. `https` kullanın.
