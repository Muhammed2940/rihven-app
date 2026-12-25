import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/features/auth/models/user_model.dart';
import 'package:umrerehberim/features/control_center/coupons/coupon_service.dart';
import 'package:umrerehberim/features/control_center/packages/package_service.dart';
import 'package:umrerehberim/features/control_center/settings/platform_settings_service.dart';
import 'package:umrerehberim/features/control_center/shared/audit_log.dart';
import 'package:umrerehberim/features/control_center/shared/cc_api.dart';
import 'package:umrerehberim/features/esnaf/models/coupon.dart';
import 'package:umrerehberim/features/paketler/providers/personal_plan_provider.dart';

/// P7: Kontrol Merkezi API kipi (BACKEND_API_FEATURES=controlCenter). Firestore'a hiç dokunulmaz.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> reqs;
  late Map<String, http.Response Function(http.Request)> routes;
  final actor = UserModel.fromMap('s1', {'user_name': 'Süper', 'user_type': 'super_admin'});

  http.Response json(Object? o, [int code = 200]) =>
      http.Response(jsonEncode(o), code, headers: {'content-type': 'application/json'});
  Map<String, dynamic> body(http.Request r) => jsonDecode(r.body) as Map<String, dynamic>;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    BackendConfig.debugKindOverride = BackendKind.firebase;
    BackendConfig.debugFeaturesOverride = {BackendFeature.controlCenter, BackendFeature.settings};
    reqs = [];
    routes = {};
    final store = SessionStore();
    await store.save(accessToken: 'A', refreshToken: 'R', expiresInSeconds: 900, uid: 's1');
    CcApi.debugClient = ApiClient(
      store: store,
      httpClient: MockClient((r) async {
        reqs.add(r);
        final f = routes['${r.method} ${r.url.path.replaceFirst('/v1', '')}'];
        return f == null ? json({'error': 'not_found', 'message': 'x'}, 404) : f(r);
      }),
    );
  });

  tearDown(() {
    CcApi.debugClient = null;
    BackendConfig.debugApiBaseOverride = null;
    BackendConfig.debugKindOverride = null;
    BackendConfig.debugFeaturesOverride = null;
  });

  test('kupon: yeni kod POST, 409 → CouponCodeTakenException; kullanılmış kupon silme 409 → CouponInUseException', () async {
    expect(CcApi.on, isTrue);
    final c = Coupon.fromMap('YAZ10', {'title': 'Yaz', 'type': 'percent', 'value': 10, 'active': true});
    routes['POST /coupons'] = (_) => json({'coupon': {}}, 201);
    await CouponService.instance.save(actor: actor, coupon: c, isNew: true);
    expect(body(reqs.last)['code'], 'YAZ10');
    expect(body(reqs.last)['value'], 10);

    routes['POST /coupons'] = (_) => json({'error': 'conflict', 'message': 'var'}, 409);
    await expectLater(
      CouponService.instance.save(actor: actor, coupon: c, isNew: true),
      throwsA(isA<CouponCodeTakenException>()),
    );

    routes['DELETE /coupons/YAZ10'] = (_) => json({'error': 'conflict', 'message': 'kullanıldı'}, 409);
    await expectLater(CouponService.instance.delete(actor: actor, coupon: c), throwsA(isA<CouponInUseException>()));
    expect(reqs.where((r) => r.url.path == '/v1/admin/audit-logs'), isEmpty, reason: 'denetim kaydını sunucu yazar');
  });

  test('paket: liste, atama ve iptal /admin/entitlements uçlarına gider', () async {
    routes['GET /admin/entitlements'] = (_) => json({
          'items': [
            {'uid': 'u1', 'name': 'Ali', 'email': 'a@x', 'paket': 'aile', 'status': 'active'},
          ],
        });
    final rows = await PackageService.instance.loadAll();
    expect(rows.single.uid, 'u1');
    expect(rows.single.name, 'Ali');

    routes['PUT /admin/entitlements/u1'] = (_) => json({'entitlement': {}});
    await PackageService.instance.grant(actor: actor, uid: 'u1', name: 'Ali', paket: PaketId.aile, days: 30);
    expect(body(reqs.last), {'paket': 'aile', 'days': 30});

    routes['DELETE /admin/entitlements/u1'] = (_) => json({'error': 'package_gone', 'message': 'yok'}, 404);
    await expectLater(
      PackageService.instance.revoke(actor: actor, row: rows.single),
      throwsA(isA<PackageGoneException>()),
    );
  });

  test('denetim kaydı: sunucunun yazdığı eylem gönderilmez, diğerleri POST edilir; sayfa before_id ile', () async {
    routes['POST /admin/audit-logs'] = (_) => json({'ok': true});
    await AuditLog.write(action: AuditAction.couponCreate, actor: actor);
    expect(reqs, isEmpty);
    await AuditLog.write(action: AuditAction.hatimModerate, actor: actor, targetId: 'g1', details: {'op': 'x'});
    expect(body(reqs.single)['action'], AuditAction.hatimModerate);
    expect(body(reqs.single)['target_id'], 'g1');

    routes['GET /admin/audit-logs'] = (_) => json({
          'items': [
            {'id': '9', 'action': 'user_update', 'actor_name': 'S', 'created_at': '2026-12-25T10:00:00Z'},
          ],
        });
    final page = await AuditLog.apiPage(beforeId: '10', limit: 5);
    expect(page.single.id, '9');
    expect(page.single.createdAt, isNotNull);
    expect(reqs.last.url.queryParameters, {'before_id': '10', 'limit': '5'});
  });

  test('bakım modu ve en düşük sürüm API kipinde girişsiz okunur; hata/zaman aşımında engel yok', () async {
    routes['GET /public/settings/app'] = (r) {
      expect(r.headers['authorization'], isNull, reason: 'girişten önce okunur');
      return json({
        'id': 'app',
        'data': {'maintenance_mode': true, 'maintenance_message': 'Bakım', 'min_build': kAppBuildNumber + 1},
      });
    };
    final s = await PlatformSettingsService.instance.fetchApp();
    expect(s!.maintenanceMode, isTrue);
    expect(s.maintenanceMessage, 'Bakım');
    expect(s.updateRequired, isTrue);

    routes['GET /public/settings/app'] = (_) => json({'error': 'internal', 'message': 'x'}, 500);
    expect(await PlatformSettingsService.instance.fetchApp(), isNull);
  });
}
