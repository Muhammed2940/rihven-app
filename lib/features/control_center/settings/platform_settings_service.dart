import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/backend_config.dart';
import '../../admin/data/agency_repository.dart';
import '../shared/cc_api.dart';
import '../../../core/utils/firestore_utils.dart';
import '../../auth/models/user_model.dart';
import '../shared/audit_log.dart';

/// UygulamanÄ±n derleme numarasÄ±. DÄ°KKAT: pubspec.yaml `version: x.y.z+BUILD` iÃ§indeki BUILD
/// ile AYNI olmalÄ± (package_info_plus projede yok). SÃ¼rÃ¼m yÃ¼kseltirken ikisini birlikte
/// gÃ¼ncelle; `derle.ps1` eÅŸit deÄŸilse derlemeyi durdurur.
const int kAppBuildNumber = 2;

/// `platform_settings/app`: bakÄ±m modu, zorunlu gÃ¼ncelleme ve destek iletiÅŸimi.
/// Okuma herkese (oturumsuz dahil) aÃ§Ä±ktÄ±r; yazma yalnÄ±z sÃ¼per admin.
class PlatformAppSettings {
  final bool maintenanceMode;
  final String maintenanceMessage;
  final int minBuild;
  final String updateUrl;
  final String supportPhone1;
  final String supportPhone2;
  final String supportWhatsapp;
  final String supportEmail1;
  final String supportEmail2;

  const PlatformAppSettings({
    this.maintenanceMode = false,
    this.maintenanceMessage = '',
    this.minBuild = 0,
    this.updateUrl = '',
    this.supportPhone1 = '',
    this.supportPhone2 = '',
    this.supportWhatsapp = '',
    this.supportEmail1 = '',
    this.supportEmail2 = '',
  });

  static const empty = PlatformAppSettings();

  bool get updateRequired => minBuild > kAppBuildNumber;

  factory PlatformAppSettings.fromMap(Map<String, dynamic> d) {
    final mb = d['min_build'];
    return PlatformAppSettings(
      maintenanceMode: d['maintenance_mode'] == true,
      maintenanceMessage: toStr(d['maintenance_message']),
      minBuild: mb is num ? mb.toInt() : int.tryParse('$mb') ?? 0,
      updateUrl: toStr(d['update_url']),
      supportPhone1: toStr(d['support_phone_1']),
      supportPhone2: toStr(d['support_phone_2']),
      supportWhatsapp: toStr(d['support_whatsapp']),
      supportEmail1: toStr(d['support_email_1']),
      supportEmail2: toStr(d['support_email_2']),
    );
  }

  Map<String, dynamic> toMap() => {
        'maintenance_mode': maintenanceMode,
        'maintenance_message': maintenanceMessage,
        'min_build': minBuild,
        'update_url': updateUrl,
        'support_phone_1': supportPhone1,
        'support_phone_2': supportPhone2,
        'support_whatsapp': supportWhatsapp,
        'support_email_1': supportEmail1,
        'support_email_2': supportEmail2,
      };
}

class PlatformSettingsService {
  PlatformSettingsService._();
  static final instance = PlatformSettingsService._();

  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('platform_settings');

  /// API kipi: `GET /v1/public/settings/app` (giriÅŸsiz), `GET /v1/settings/{id}`, `PUT /v1/admin/settings/{id}`.
  static bool get _api => BackendConfig.usesApi(BackendFeature.settings);

  static Future<Map<String, dynamic>> _apiGet(String id) async {
    final j = await CcApi.c.getMap(id == 'app' ? '/public/settings/app' : '/settings/$id', auth: id != 'app');
    return ApiClient.asMap(j['data']);
  }

  static Future<void> _apiPut(String id, Map<String, dynamic> data) =>
      CcApi.c.put('/admin/settings/$id', body: {'data': data, 'merge': true});

  /// AÃ§Ä±lÄ±ÅŸ okumasÄ±: hata/zaman aÅŸÄ±mÄ±nda null (engelleme yok).
  Future<PlatformAppSettings?> fetchApp({Duration timeout = const Duration(seconds: 5)}) async {
    try {
      if (_api) return PlatformAppSettings.fromMap(await _apiGet('app').timeout(timeout));
      final snap = await _col.doc('app').get().timeout(timeout);
      return PlatformAppSettings.fromMap(snap.data() ?? const {});
    } catch (_) {
      return null;
    }
  }

  /// YÃ¶netim ekranÄ± okumasÄ± (hata fÄ±rlatÄ±r).
  Future<PlatformAppSettings> loadApp() async {
    if (_api) return PlatformAppSettings.fromMap(await _apiGet('app'));
    final snap = await _col.doc('app').get();
    return PlatformAppSettings.fromMap(snap.data() ?? const {});
  }

  /// AyarlarÄ± kaydeder; deÄŸiÅŸen alanlar denetim kaydÄ±na yazÄ±lÄ±r. DeÄŸiÅŸen alan sayÄ±sÄ±nÄ± dÃ¶ner.
  Future<int> saveApp(PlatformAppSettings next, PlatformAppSettings prev, {required UserModel actor}) async {
    final a = prev.toMap(), b = next.toMap();
    final changed = <String, dynamic>{
      for (final k in b.keys)
        if (a[k] != b[k]) k: {'from': a[k], 'to': b[k]},
    };
    if (_api) {
      await _apiPut('app', b); // sunucu denetim kaydÄ± yazar
      return changed.length;
    }
    await _col.doc('app').set({...b, 'updated_at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    if (changed.isNotEmpty) {
      await AuditLog.write(
        action: AuditAction.platformSettings,
        actor: actor,
        targetType: 'platform_settings',
        targetId: 'app',
        targetName: 'app',
        details: {'changed': changed.keys.toList(), 'values': changed},
      );
    }
    return changed.length;
  }

  /// Pasif acente denetimi: yalnÄ±z misafir, rehber ve acente adminini etkiler. `is_active == false`
  /// ise true. Belge okunamazsa/yoksa false (Ã§evrimdÄ±ÅŸÄ± aÃ§Ä±lÄ±ÅŸ bozulmasÄ±n).
  static Future<bool> isAgencyInactive(UserModel user) async {
    if (!(user.userType == UserType.misafir || user.isAgencyAdmin || user.isRehber)) return false;
    final id = user.agencyId;
    if (id == null || id.isEmpty) return false;
    try {
      if (_api) {
        final a = await AgencyRepository.instance.getAgencyById(id).timeout(const Duration(seconds: 6));
        return a != null && !a.isActive;
      }
      final snap = await FirebaseFirestore.instance
          .collection('agencies')
          .doc(id)
          .get()
          .timeout(const Duration(seconds: 6));
      return snap.exists && snap.data()?['is_active'] == false;
    } catch (_) {
      return false;
    }
  }
}
