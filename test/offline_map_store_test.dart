import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:umrerehberim/features/offline_harita/data/offline_map_store.dart';
import 'package:umrerehberim/features/offline_harita/models/offline_map_pack.dart';

List<int> _zip(Map<String, List<int>> files) {
  final a = Archive();
  files.forEach((name, bytes) => a.addFile(ArchiveFile.bytes(name, bytes)));
  return ZipEncoder().encode(a);
}

OfflineMapPack _pack(List<int> zipBytes, {String? sha, int version = 1, String url = 'https://example.test/mekke.zip'}) =>
    OfflineMapPack(
      id: 'mekke',
      names: const {'tr': 'Mekke'},
      version: version,
      bytes: zipBytes.length,
      url: url,
      sha256: sha ?? sha256.convert(zipBytes).toString(),
      bounds: const MapBounds(21.35, 39.75, 21.50, 39.92),
      minZoom: 12,
      maxZoom: 17,
      attribution: '© OpenStreetMap contributors',
    );

(int, int) _tileAt(double lat, double lon, int z) {
  final n = 1 << z;
  final x = ((lon + 180) / 360 * n).floor();
  final r = lat * math.pi / 180;
  final y = ((1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2 * n).floor();
  return (x, y);
}

OfflineMapStore _store(Directory root, List<int> zipBytes) => OfflineMapStore(
      rootDir: root,
      clientFactory: () => MockClient.streaming((req, _) async {
        return http.StreamedResponse(Stream.value(zipBytes), 200, contentLength: zipBytes.length);
      }),
    );

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('offline_map_test'));
  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  group('manifest', () {
    test('ayrıştırır, geçersiz girdiyi atlar', () {
      final body = jsonEncode({
        'schema': 1,
        'packs': [
          {
            'id': 'mekke',
            'name': {'tr': 'Mekke', 'en': 'Makkah', 'ar': 'مكة'},
            'version': 3,
            'bytes': 52428800,
            'url': 'https://x.test/mekke-v3.zip',
            'sha256': 'a' * 64,
            'bounds': [21.35, 39.75, 21.50, 39.92],
            'minZoom': 12,
            'maxZoom': 17,
            'attribution': '© OpenStreetMap contributors',
          },
          {'id': '../kotu', 'version': 1},
          {
            'id': 'medine',
            'name': 'Medine',
            'version': 1,
            'bytes': 10,
            'url': 'https://x.test/m.zip',
            'sha256': 'b' * 64,
            'bounds': [24.4, 39.5, 24.55, 39.7],
            'minZoom': 12,
            'maxZoom': 17,
          },
        ],
      });
      final packs = OfflineMapPack.parseManifest(body);
      expect(packs.map((p) => p.id), ['mekke', 'medine']);
      expect(packs[0].version, 3);
      expect(packs[0].localizedName('ar'), 'مكة');
      expect(packs[0].localizedName('de'), 'Makkah');
      expect(packs[1].localizedName('tr'), 'Medine');
      expect(packs[1].attribution, contains('OpenStreetMap'));
    });

    test('bozuk manifest FormatException verir', () {
      expect(() => OfflineMapPack.parseManifest('not json'), throwsFormatException);
      expect(() => OfflineMapPack.parseManifest('{"schema":2,"packs":[]}'), throwsFormatException);
    });

    test('fetchManifest ağ yanıtını ayrıştırır', () async {
      final store = OfflineMapStore(
        rootDir: tmp,
        clientFactory: () => MockClient((_) async => http.Response('{"schema":1,"packs":[]}', 200)),
      );
      expect(await store.fetchManifest(), isEmpty);
      final bad = OfflineMapStore(rootDir: tmp, clientFactory: () => MockClient((_) async => http.Response('x', 500)));
      expect(bad.fetchManifest(), throwsA(isA<OfflineMapException>()));
    });
  });

  group('kurulum', () {
    test('sahte zip ile kurulur, karo eşlenir, silinir', () async {
      const z = 14;
      final (x, y) = _tileAt(21.4225, 39.8262, z);
      final bytes = _zip({
        '$z/$x/$y.png': [1, 2, 3],
        'pack.json': utf8.encode('{}'),
        '$z/$x/notes.txt': [9],
      });
      final store = _store(tmp, bytes);
      await store.init();
      final pack = _pack(bytes);

      expect(store.tileFile(z, x, y), isNull);
      final progress = <double>[];
      await store.download(pack, onProgress: progress.add);
      expect(progress, isNotEmpty);
      expect(store.installedPack('mekke')?.version, 1);
      expect(store.updateAvailable(pack), isFalse);
      expect(store.updateAvailable(_pack(bytes, version: 2)), isTrue);
      expect(store.totalDiskBytes, 3);

      // Karo eşleme
      expect(store.tileFile(z, x, y)?.readAsBytesSync(), [1, 2, 3]);
      expect(store.tileFile(z, x + 1, y), isNull); // dosya yok
      expect(store.tileFile(11, x ~/ 2, y ~/ 2), isNull); // zoom aralığı dışı
      expect(store.tileFile(18, x * 16, y * 16), isNull);
      final (fx, fy) = _tileAt(24.47, 39.61, z); // Medine, Mekke sınırları dışı
      expect(store.tileFile(z, fx, fy), isNull);

      // .txt alınmadı, geçici dosya kalmadı
      expect(File('${tmp.path}/mekke/v1/$z/$x/notes.txt').existsSync(), isFalse);
      expect(Directory('${tmp.path}/mekke/v1.tmp').existsSync(), isFalse);

      // Yeniden başlatma: installed.json'dan okunur
      final again = _store(tmp, bytes);
      await again.init();
      expect(again.installedPack('mekke')?.version, 1);
      expect(again.tileFile(z, x, y), isNotNull);

      await store.delete('mekke');
      expect(store.installedPack('mekke'), isNull);
      expect(store.tileFile(z, x, y), isNull);
      expect(Directory('${tmp.path}/mekke').existsSync(), isFalse);
    });

    test('güncelleme eski sürüm klasörünü siler', () async {
      final v1 = _zip({'14/1/1.png': [1]});
      final v2 = _zip({'14/1/1.png': [2, 2]});
      final s1 = _store(tmp, v1);
      await s1.download(_pack(v1));
      final s2 = _store(tmp, v2);
      await s2.init();
      await s2.download(_pack(v2, version: 2));
      expect(Directory('${tmp.path}/mekke/v1').existsSync(), isFalse);
      expect(Directory('${tmp.path}/mekke/v2').existsSync(), isTrue);
      expect(s2.installedPack('mekke')?.version, 2);
    });

    test('sha256 uyuşmazlığı reddedilir ve hiçbir şey kurulmaz', () async {
      final bytes = _zip({'14/1/1.png': [1]});
      final store = _store(tmp, bytes);
      await expectLater(
        store.download(_pack(bytes, sha: '0' * 64)),
        throwsA(isA<OfflineMapException>().having((e) => e.error, 'error', OfflineMapError.checksum)),
      );
      expect(store.installedPack('mekke'), isNull);
      expect(Directory('${tmp.path}/mekke').existsSync(), isFalse);
      expect(tmp.listSync().where((e) => e.path.endsWith('.part')), isEmpty);
    });

    test('zip-slip içeren paket reddedilir', () async {
      for (final evil in ['../evil.png', '14/../../evil.png', '/abs/evil.png', 'C:/evil.png']) {
        final bytes = _zip({'14/1/1.png': [1], evil: [6]});
        final store = _store(tmp, bytes);
        await expectLater(
          store.download(_pack(bytes)),
          throwsA(isA<OfflineMapException>().having((e) => e.error, 'error', OfflineMapError.unsafeArchive)),
          reason: evil,
        );
        expect(store.installedPack('mekke'), isNull, reason: evil);
        expect(File('${tmp.parent.path}/evil.png').existsSync(), isFalse);
        expect(Directory('${tmp.path}/mekke/v1').existsSync(), isFalse, reason: evil);
      }
    });

    test('isSafeZipPath', () {
      expect(isSafeZipPath('14/1/1.png'), isTrue);
      expect(isSafeZipPath('../a.png'), isFalse);
      expect(isSafeZipPath('a/../../b.png'), isFalse);
      expect(isSafeZipPath('/a.png'), isFalse);
      expect(isSafeZipPath('..\\a.png'), isFalse);
      expect(isSafeZipPath('C:\\a.png'), isFalse);
    });

    test('OSM karo sunucusu adresi reddedilir', () async {
      final bytes = _zip({'14/1/1.png': [1]});
      final store = _store(tmp, bytes);
      await expectLater(
        store.download(_pack(bytes, url: 'https://tile.openstreetmap.org/mekke.zip')),
        throwsA(isA<OfflineMapException>().having((e) => e.error, 'error', OfflineMapError.badUrl)),
      );
    });
  });
}
