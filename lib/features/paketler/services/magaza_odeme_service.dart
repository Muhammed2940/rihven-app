import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/session_store.dart';
import '../../../core/config/worker_config.dart';
import '../../auth/data/api_auth_service.dart';
import '../providers/personal_plan_provider.dart';

/// Satın alma akışının durumu (sepet ekranı izler).
enum OdemeDurum { bos, magazada, dogrulaniyor, bekliyor, basarili, hata }

/// App Store / Google Play uygulama içi satın alma (Umre ve Aile paketleri).
///
/// Akış: [satinAl] mağaza penceresini açar → satın alma akışa düşer → sunucu (`/purchase`)
/// Apple/Google'a sorup doğrular ve `entitlements/{uid}` yazar → ancak o zaman satın alma
/// tamamlanır (`completePurchase`). Sunucuya ulaşılamazsa satın alma TAMAMLANMAZ: mağaza onu
/// bir sonraki açılışta yeniden verir, doğrulama yeniden denenir (para alınıp hak verilmemesi olmaz).
///
/// Satın alma hesaba bağlanır: Android `obfuscatedAccountId` = sha256(uid), iOS `appAccountToken`
/// = sha256(uid)'den UUID; sunucu aynısını hesaplayıp karşılaştırır (src/odeme_kural.js).
///
/// Full Umre mağazadan satılmaz (fiziksel hizmet): [PersonalPlanProvider.requestFull].
class MagazaOdemeService extends ChangeNotifier {
  MagazaOdemeService._();
  static final MagazaOdemeService instance = MagazaOdemeService._();

  /// Mağazalarda tanımlanacak ürün kimlikleri (iki mağazada aynı).
  static const urunler = {PaketId.umre: 'umre_paketi_30g', PaketId.aile: 'aile_paketi_30g'};

  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  bool _hazir = false;

  /// Mağaza kullanılabilir mi (cihazda hesap yoksa / emülatörde false).
  bool magazaVar = false;
  final Map<PaketId, ProductDetails> _detay = {};

  OdemeDurum durum = OdemeDurum.bos;
  PaketId? islemdeki;
  String? hataKodu;

  /// Mağazanın yerel para birimiyle fiyatı ("₺454,99"); ürün yüklenmediyse null.
  String? fiyat(PaketId id) => _detay[id]?.price;
  bool urunHazir(PaketId id) => _detay.containsKey(id);

  static bool get _destekli => !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  /// Uygulama açılışında bir kez (main): bekleyen satın almalar akışa düşer ve doğrulanır.
  Future<void> baslat() async {
    if (_hazir || !_destekli) return;
    _hazir = true;
    _sub = _iap.purchaseStream.listen(_akis, onError: (Object e) => debugPrint('Mağaza akışı: $e'));
    await urunleriYukle();
  }

  Future<void> urunleriYukle() async {
    if (!_destekli) return;
    try {
      magazaVar = await _iap.isAvailable();
      if (!magazaVar) {
        notifyListeners();
        return;
      }
      final r = await _iap.queryProductDetails(urunler.values.toSet());
      if (r.notFoundIDs.isNotEmpty) debugPrint('Mağazada olmayan ürünler: ${r.notFoundIDs}');
      for (final p in r.productDetails) {
        final id = urunler.entries.where((e) => e.value == p.id).map((e) => e.key).firstOrNull;
        if (id != null) _detay[id] = p;
      }
    } catch (e) {
      debugPrint('Mağaza ürünleri alınamadı: $e');
    }
    notifyListeners();
  }

  /// Mağaza satın alma penceresini açar. Sonuç [durum] ile izlenir.
  /// Oturumdaki uid: API kipinde kendi oturumumuz, değilse Firebase.
  static String? get _uid => ApiAuthService.enabled ? SessionStore.instance.uid : FirebaseAuth.instance.currentUser?.uid;

  Future<bool> satinAl(PaketId id) async {
    final uid = _uid;
    final urun = _detay[id];
    if (uid == null || urun == null || durum == OdemeDurum.magazada || durum == OdemeDurum.dogrulaniyor) {
      return false;
    }
    islemdeki = id;
    hataKodu = null;
    _durum(OdemeDurum.magazada);
    try {
      final param = PurchaseParam(productDetails: urun, applicationUserName: hesapIsareti(uid));
      // Süreli paket tekrar alınabilsin: tüketilebilir ürün (sunucu doğrulayınca tüketilir).
      final ok = await _iap.buyConsumable(purchaseParam: param);
      if (!ok) _durum(OdemeDurum.bos);
      return ok;
    } catch (e) {
      debugPrint('Satın alma başlatılamadı: $e');
      hataKodu = 'start';
      _durum(OdemeDurum.hata);
      return false;
    }
  }

  /// "Satın alımları geri yükle": tamamlanmamış satın almaları mağazadan yeniden ister ve
  /// hakkı sunucudan yeniler (hak hesaba bağlıdır; başka cihazda girişle de gelir).
  Future<void> geriYukle() async {
    if (_destekli && magazaVar) {
      try {
        await _iap.restorePurchases();
      } catch (e) {
        debugPrint('Geri yükleme: $e');
      }
    }
    await personalPlan.refreshFromServer();
  }

  void durumuSifirla() {
    if (durum == OdemeDurum.magazada || durum == OdemeDurum.dogrulaniyor) return;
    islemdeki = null;
    hataKodu = null;
    _durum(OdemeDurum.bos);
  }

  Future<void> _akis(List<PurchaseDetails> list) async {
    for (final p in list) {
      switch (p.status) {
        case PurchaseStatus.pending:
          _durum(OdemeDurum.bekliyor); // ör. aile onayı (Ask to Buy), havale
        case PurchaseStatus.canceled:
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          _durum(OdemeDurum.bos);
        case PurchaseStatus.error:
          hataKodu = p.error?.code ?? 'store';
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          _durum(OdemeDurum.hata);
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _dogrula(p);
      }
    }
  }

  Future<void> _dogrula(PurchaseDetails p) async {
    if (_uid == null) return; // girişten sonra mağaza yeniden verir
    _durum(OdemeDurum.dogrulaniyor);
    try {
      final (kod, err) = await gonder(
        ios: Platform.isIOS,
        productId: p.productID,
        transactionId: p.purchaseID,
        purchaseToken: p.verificationData.serverVerificationData,
      );
      if (kod == 200) {
        await _iap.completePurchase(p);
        await personalPlan.refreshFromServer();
        _durum(OdemeDurum.basarili);
        return;
      }
      if (kod == 202) {
        _durum(OdemeDurum.bekliyor); // mağazada ödeme henüz kesinleşmedi; tamamlanmaz
        return;
      }
      debugPrint('Satın alma doğrulanamadı: $kod $err');
      hataKodu = err;
      // Kalıcı ret (başka hesabın satın alması, ürün uyuşmazlığı, iptal): tekrar tekrar
      // gelmesin diye tamamlanır. 'retry' ve sunucu hataları tamamlanmaz (yeniden denenir).
      if (kod == 403 || kod == 404 || (kod == 409 && err != 'retry')) await _iap.completePurchase(p);
      _durum(OdemeDurum.hata);
    } catch (e) {
      debugPrint('Satın alma doğrulama isteği: $e');
      hataKodu = 'network';
      _durum(OdemeDurum.hata);
    }
  }

  /// Doğrulama isteği → (HTTP durumu, hata kodu). API kipinde `POST /v1/purchases/verify`,
  /// değilse eski Worker `/purchase` (Firebase ID token ile). Yanıt anlamları ikisinde aynı.
  @visibleForTesting
  static Future<(int, String)> gonder({
    required bool ios,
    required String productId,
    String? transactionId,
    String? purchaseToken,
    ApiClient? client,
  }) async {
    if (ApiAuthService.enabled || client != null) {
      try {
        final j = ApiClient.asMap(
          await (client ?? ApiClient.instance).post(
            '/purchases/verify',
            body: {
              'platform': ios ? 'ios' : 'android',
              'product_id': productId,
              if (ios) 'transaction_id': transactionId,
              if (!ios) 'purchase_token': purchaseToken,
            },
          ).timeout(const Duration(seconds: 25)),
        );
        // 202: ödeme mağazada henüz kesinleşmedi.
        return j['error'] == 'pending' ? (202, 'pending') : (200, '');
      } on ApiException catch (e) {
        return (e.statusCode ?? 500, e.code);
      }
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return (401, 'session');
    final idToken = await user.getIdToken();
    final res = await http
        .post(
          Uri.parse(WorkerConfig.purchaseEndpoint),
          headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $idToken'},
          body: jsonEncode({
            'platform': ios ? 'ios' : 'android',
            'productId': productId,
            if (ios) 'transactionId': transactionId,
            if (!ios) 'purchaseToken': purchaseToken,
          }),
        )
        .timeout(const Duration(seconds: 25));
    return (res.statusCode, res.statusCode == 200 ? '' : _errorOf(res.body));
  }

  static String _errorOf(String body) {
    try {
      final j = jsonDecode(body);
      if (j is Map && j['error'] is String) return j['error'] as String;
    } catch (_) {}
    return 'server';
  }

  void _durum(OdemeDurum d) {
    durum = d;
    notifyListeners();
  }

  /// Hesap işareti: Android sha256(uid) hex; iOS sha256(uid)'nin ilk 16 baytından UUID (v4 bitleri).
  /// Sunucudaki accountHash / accountUuid ile birebir aynı olmalı.
  @visibleForTesting
  static String hesapIsareti(String uid, {bool? ios}) {
    final h = sha256.convert(utf8.encode(uid)).bytes;
    if (!(ios ?? (!kIsWeb && Platform.isIOS))) {
      return h.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    }
    final b = List<int>.from(h.sublist(0, 16));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final x = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${x.substring(0, 8)}-${x.substring(8, 12)}-${x.substring(12, 16)}-${x.substring(16, 20)}-${x.substring(20)}';
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// Uygulama genelinde tek örnek.
final magazaOdeme = MagazaOdemeService.instance;
