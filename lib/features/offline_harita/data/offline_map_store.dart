import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:path_provider/path_provider.dart';

import '../../../core/utils/offline_map_config.dart';
import '../models/offline_map_pack.dart';

/// Hata türleri; ekran bunları çevrilmiş metne dönüştürür.
enum OfflineMapError { network, checksum, unsafeArchive, badUrl, emptyArchive, disk, manifest }

class OfflineMapException implements Exception {
  final OfflineMapError error;
  final String? detail;
  const OfflineMapException(this.error, [this.detail]);
  @override
  String toString() => 'OfflineMapException($error${detail == null ? '' : ': $detail'})';
}

/// İndirmeyi iptal etmek için.
class OfflineMapCancelToken {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

/// Devam eden bir indirme.
class OfflineMapDownload {
  final OfflineMapPack pack;
  final OfflineMapCancelToken token = OfflineMapCancelToken();
  double progress = 0; // 0..1 (indirme), kurulum aşamasında 1
  bool installing = false;
  OfflineMapDownload(this.pack);
}

/// Önceden indirilen harita paketlerinin deposu.
///
/// Disk düzeni: `<kök>/offline_maps/<id>/v<sürüm>/{z}/{x}/{y}.png` ve `<id>/installed.json`.
/// Karolar yalnızca kendi sunucumuzun paketlerinden gelir; OSM karo sunucusundan indirme yapılmaz.
class OfflineMapStore extends ChangeNotifier {
  OfflineMapStore({Directory? rootDir, http.Client Function()? clientFactory, String? manifestUrl})
      : _rootOverride = rootDir,
        _clientFactory = clientFactory ?? http.Client.new,
        _manifestUrl = manifestUrl ?? kOfflineMapManifestUrl;

  static final OfflineMapStore instance = OfflineMapStore();

  /// Zip'in açılmış toplam boyutu için üst sınır (zip bombasına karşı).
  static const maxExtractedBytes = 2 * 1024 * 1024 * 1024;
  static const maxEntries = 400000;

  final Directory? _rootOverride;
  final http.Client Function() _clientFactory;
  final String _manifestUrl;

  Directory? _root;
  Future<void>? _initFuture;
  final Map<String, InstalledMapPack> _installed = {};
  final Map<String, OfflineMapDownload> _active = {};

  /// Kurulu paketler (bellekte).
  List<InstalledMapPack> get installedPacks => List.unmodifiable(_installed.values);
  Map<String, OfflineMapDownload> get activeDownloads => Map.unmodifiable(_active);
  bool get isReady => _root != null;

  /// Tembel ve tekrarlanabilir başlatma.
  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    final base = _rootOverride ?? Directory(_join((await getApplicationDocumentsDirectory()).path, 'offline_maps'));
    await base.create(recursive: true);
    _root = base;
    await _scan();
    notifyListeners();
  }

  Future<void> _scan() async {
    _installed.clear();
    await for (final e in _root!.list(followLinks: false)) {
      if (e is! Directory) continue;
      final info = File(_join(e.path, 'installed.json'));
      try {
        final parsed = InstalledMapPack.tryParse(jsonDecode(await info.readAsString()));
        if (parsed == null || parsed.id != _basename(e.path)) continue;
        if (!Directory(_join(e.path, 'v${parsed.version}')).existsSync()) continue;
        _installed[parsed.id] = parsed;
      } catch (_) {
        // Bozuk kayıt: paket kurulu sayılmaz.
      }
    }
  }

  // --- Manifest ---------------------------------------------------------

  Future<List<OfflineMapPack>> fetchManifest() async {
    final client = _clientFactory();
    try {
      final res = await client.get(Uri.parse(_manifestUrl)).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw const OfflineMapException(OfflineMapError.manifest);
      return OfflineMapPack.parseManifest(utf8.decode(res.bodyBytes));
    } on OfflineMapException {
      rethrow;
    } on FormatException {
      throw const OfflineMapException(OfflineMapError.manifest);
    } catch (e) {
      throw OfflineMapException(OfflineMapError.network, '$e');
    } finally {
      client.close();
    }
  }

  // --- Sorgular -----------------------------------------------------------

  InstalledMapPack? installedPack(String id) => _installed[id];

  bool updateAvailable(OfflineMapPack pack) {
    final cur = _installed[pack.id];
    return cur != null && pack.version > cur.version;
  }

  /// Kurulu paketlerin disk boyutu toplamı (bayt).
  int get totalDiskBytes => _installed.values.fold(0, (a, b) => a + b.diskBytes);

  /// Diskten gerçekten ölçülen kullanım.
  Future<int> measureDiskUsage() async {
    if (_root == null) await init();
    return compute(_dirSize, _root!.path);
  }

  /// Senkron karo araması. Paket kuruluysa, zoom aralığındaysa ve karo sınırlarla
  /// kesişiyorsa dosyayı döner; yoksa null.
  File? tileFile(int z, int x, int y) {
    final root = _root;
    if (root == null || _installed.isEmpty) return null;
    for (final pk in _installed.values) {
      if (z < pk.minZoom || z > pk.maxZoom) continue;
      if (!pk.bounds.intersectsTile(z, x, y)) continue;
      final f = File(_join(root.path, pk.id, 'v${pk.version}', '$z/$x/$y.png'));
      if (f.existsSync()) return f;
    }
    return null;
  }

  // --- İndirme / kurulum --------------------------------------------------

  /// Paketi indirir, doğrular, açar ve kurar. Aynı id için eşzamanlı ikinci çağrı reddedilir.
  /// İptalde [OfflineMapCancelToken.isCancelled] true kalır ve `null` dönmez; sessizce biter.
  Future<void> download(OfflineMapPack pack, {void Function(double progress)? onProgress}) async {
    await init();
    if (_active.containsKey(pack.id)) return;
    final uri = Uri.tryParse(pack.url);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http')) || uri.host.isEmpty) {
      throw const OfflineMapException(OfflineMapError.badUrl);
    }
    // OSM Tile Usage Policy: toplu indirme yasak; paketler kendi sunucumuzdan gelir.
    final host = uri.host.toLowerCase();
    if (host == 'openstreetmap.org' || host.endsWith('.openstreetmap.org')) {
      throw const OfflineMapException(OfflineMapError.badUrl, 'osm host');
    }

    final dl = OfflineMapDownload(pack);
    _active[pack.id] = dl;
    notifyListeners();

    final part = File(_join(_root!.path, '.${pack.id}.zip.part'));
    final client = _clientFactory();
    try {
      await _fetchToFile(client, uri, part, dl, (v) {
        dl.progress = v;
        onProgress?.call(v);
        notifyListeners();
      });
      if (dl.token.isCancelled) return;

      dl.installing = true;
      dl.progress = 1;
      notifyListeners();

      final digest = (await crypto.sha256.bind(part.openRead()).first).toString();
      if (digest != pack.sha256.toLowerCase()) {
        throw const OfflineMapException(OfflineMapError.checksum);
      }
      if (dl.token.isCancelled) return;
      await _install(pack, part);
    } finally {
      client.close();
      if (part.existsSync()) {
        try {
          part.deleteSync();
        } catch (_) {}
      }
      _active.remove(pack.id);
      notifyListeners();
    }
  }

  void cancel(String id) => _active[id]?.token.cancel();

  Future<void> _fetchToFile(
    http.Client client,
    Uri uri,
    File dest,
    OfflineMapDownload dl,
    void Function(double) onProgress,
  ) async {
    IOSink? sink;
    try {
      final res = await client.send(http.Request('GET', uri)).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        throw OfflineMapException(OfflineMapError.network, 'HTTP ${res.statusCode}');
      }
      final total = res.contentLength ?? dl.pack.bytes;
      sink = dest.openWrite();
      var received = 0;
      var lastPct = -1;
      await for (final chunk in res.stream.timeout(const Duration(seconds: 30))) {
        if (dl.token.isCancelled) break;
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          final pct = (received * 100 ~/ total).clamp(0, 100);
          if (pct != lastPct) {
            lastPct = pct;
            onProgress(pct / 100);
          }
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
    } on OfflineMapException {
      rethrow;
    } on FileSystemException catch (e) {
      throw OfflineMapException(OfflineMapError.disk, '$e');
    } catch (e) {
      throw OfflineMapException(OfflineMapError.network, '$e');
    } finally {
      try {
        await sink?.close();
      } catch (_) {}
    }
  }

  Future<void> _install(OfflineMapPack pack, File zip) async {
    final packDir = Directory(_join(_root!.path, pack.id));
    await packDir.create(recursive: true);
    final tmp = Directory(_join(packDir.path, 'v${pack.version}.tmp'));
    final finalDir = Directory(_join(packDir.path, 'v${pack.version}'));
    if (tmp.existsSync()) await tmp.delete(recursive: true);

    final int written;
    try {
      written = await Isolate.run(() => extractZipSafely(zip.path, tmp.path));
    } on OfflineMapException {
      if (tmp.existsSync()) await tmp.delete(recursive: true);
      rethrow;
    } on FileSystemException catch (e) {
      if (tmp.existsSync()) await tmp.delete(recursive: true);
      throw OfflineMapException(OfflineMapError.disk, '$e');
    } catch (e) {
      if (tmp.existsSync()) await tmp.delete(recursive: true);
      // Isolate içinden fırlayan hata türü korunmayabilir.
      throw OfflineMapException(OfflineMapError.unsafeArchive, '$e');
    }

    // Atomik geçiş: .tmp -> v<sürüm>
    if (finalDir.existsSync()) await finalDir.delete(recursive: true);
    await tmp.rename(finalDir.path);

    final info = InstalledMapPack(
      id: pack.id,
      version: pack.version,
      bytes: pack.bytes,
      diskBytes: written,
      installedAt: DateTime.now(),
      bounds: pack.bounds,
      minZoom: pack.minZoom,
      maxZoom: pack.maxZoom,
      attribution: pack.attribution,
    );
    final infoTmp = File(_join(packDir.path, 'installed.json.tmp'));
    await infoTmp.writeAsString(jsonEncode(info.toJson()), flush: true);
    await infoTmp.rename(_join(packDir.path, 'installed.json'));
    _installed[pack.id] = info;

    // Eski sürüm klasörlerini temizle.
    await for (final e in packDir.list(followLinks: false)) {
      if (e is Directory && _basename(e.path) != 'v${pack.version}') {
        try {
          await e.delete(recursive: true);
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  /// Kurulu paketi tamamen siler.
  Future<void> delete(String id) async {
    await init();
    if (!RegExp(r'^[a-z0-9][a-z0-9_-]{0,39}$').hasMatch(id)) return;
    _installed.remove(id);
    final dir = Directory(_join(_root!.path, id));
    if (dir.existsSync()) await dir.delete(recursive: true);
    notifyListeners();
  }
}

String _join(String a, [String? b, String? c, String? d, String? e]) =>
    [a, b, c, d, e].whereType<String>().join(Platform.pathSeparator);

String _basename(String path) => path.split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty).last;

int _dirSize(String path) {
  var total = 0;
  final d = Directory(path);
  if (!d.existsSync()) return 0;
  for (final e in d.listSync(recursive: true, followLinks: false)) {
    if (e is File) total += e.lengthSync();
  }
  return total;
}

final _tileEntryRe = RegExp(r'^(\d{1,2})/(\d{1,8})/(\d{1,8})\.png$');

/// Zip yolu güvenli mi? Mutlak yol, sürücü harfi veya `..` parçası reddedilir.
@visibleForTesting
bool isSafeZipPath(String name) {
  final n = name.replaceAll('\\', '/');
  if (n.isEmpty || n.startsWith('/') || n.contains(':') || n.contains('\u0000')) return false;
  return !n.split('/').contains('..');
}

/// Zip'i [destPath] altına açar (yalnız `{z}/{x}/{y}.png`). Güvenli olmayan bir yol görürse
/// hiçbir şey yazmadan [OfflineMapException] fırlatır. Yazılan toplam bayt sayısını döner.
/// Isolate içinde çalışması için üst düzey fonksiyondur.
@visibleForTesting
int extractZipSafely(String zipPath, String destPath) {
  final archive = ZipDecoder().decodeBytes(File(zipPath).readAsBytesSync());
  if (archive.length > OfflineMapStore.maxEntries) {
    throw const OfflineMapException(OfflineMapError.unsafeArchive, 'too many entries');
  }
  // Önce tüm yolları doğrula, sonra yaz.
  var declared = 0;
  for (final f in archive) {
    if (!isSafeZipPath(f.name)) {
      throw OfflineMapException(OfflineMapError.unsafeArchive, f.name);
    }
    if (f.isFile) declared += f.size;
  }
  if (declared > OfflineMapStore.maxExtractedBytes) {
    throw const OfflineMapException(OfflineMapError.unsafeArchive, 'too large');
  }

  final dest = Directory(destPath)..createSync(recursive: true);
  final destAbs = dest.absolute.path;
  var written = 0;
  var count = 0;
  for (final f in archive) {
    if (!f.isFile) continue;
    final name = f.name.replaceAll('\\', '/');
    if (!_tileEntryRe.hasMatch(name)) continue; // yalnız .png karolar
    final out = _join(destAbs, name);
    if (!out.startsWith("$destAbs${Platform.pathSeparator}")) {
      throw OfflineMapException(OfflineMapError.unsafeArchive, f.name);
    }
    final bytes = f.content as List<int>;
    File(out)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    written += bytes.length;
    count++;
  }
  if (count == 0) throw const OfflineMapException(OfflineMapError.emptyArchive);
  return written;
}
