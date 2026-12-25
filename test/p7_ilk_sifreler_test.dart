import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:umrerehberim/common/services/ilk_sifre_service.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/core/providers/app_state_provider.dart';
import 'package:umrerehberim/features/admin/screens/users/ilk_sifreler_screen.dart';
import 'package:umrerehberim/features/auth/models/user_model.dart';
import 'package:umrerehberim/l10n/gen/app_localizations.dart';

/// P7: taşıma sonrası yeni PIN'lerin acenteye gösterilmesi (`GET|DELETE /v1/ilk-sifreler`).
void main() {
  testWidgets('İlk Şifreler: liste, ID ve PIN görünür, "İletildi" kaydı kaldırır', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    addTearDown(() => BackendConfig.debugApiBaseOverride = null);
    final store = SessionStore();
    await store.save(accessToken: 'A', refreshToken: 'R', expiresInSeconds: 900, uid: 'aa');
    var items = [
      {'user_id': 'u1', 'user_name': 'Mehmet Demir', 'user_type': 'misafir', 'login_id': '5210116', 'sifre': '482913'},
    ];
    final deleted = <String>[];
    final api = ApiClient(
      store: store,
      httpClient: MockClient((r) async {
        if (r.method == 'GET' && r.url.path == '/v1/ilk-sifreler') {
          return http.Response(jsonEncode({'items': items}), 200, headers: {'content-type': 'application/json'});
        }
        if (r.method == 'DELETE' && r.url.path == '/v1/ilk-sifreler/u1') {
          deleted.add('u1');
          items = [];
          return http.Response(jsonEncode({'ok': true}), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('{"error":"not_found","message":"x"}', 404, headers: {'content-type': 'application/json'});
      }),
    );
    final app = AppStateProvider()
      ..setUser(UserModel.fromMap('aa', {'user_name': 'Acente', 'user_type': 'acente_admin', 'agency_id': 'ag'}));

    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: app,
      child: MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: IlkSifrelerScreen(service: IlkSifreService(client: api)),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Mehmet Demir'), findsOneWidget);
    expect(find.text('482913'), findsOneWidget);
    expect(find.textContaining('5210116'), findsOneWidget);

    await tester.tap(find.text('İletildi'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'İletildi'));
    await tester.pumpAndSettle();
    expect(deleted, ['u1']);
    expect(find.text('Dağıtılmayı bekleyen şifre yok.'), findsOneWidget);
  });
}
