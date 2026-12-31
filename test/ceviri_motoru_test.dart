import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:umrerehberim/features/tercuman/services/ceviri_motoru.dart';
import 'package:umrerehberim/features/tercuman/services/hazir_eslesme.dart';
import 'package:umrerehberim/features/tercuman/services/terim_sozlugu.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('terim koruması', () {
    test('terimler yer tutucuya döner, karşılıkları geri konur', () {
      final k = TerimKorumasi.koru("Tavaf Hacer-i Esved'den değil Hacer-i Esved yanında, Mescid-i Haram içinde.", 'tr', 'ar');
      expect(k.metin, contains('⟦T'));
      expect(k.metin, contains("Hacer-i Esved'den")); // ek almış biçime dokunulmaz
      final s = k.yerineKoy(k.metin)!;
      expect(s, contains('الطواف'));
      expect(s, contains('المسجد الحرام'));
      expect(s, contains('الحجر الأسود'));
    });

    test('Türkçe büyük İ ve gündelik "say"', () {
      expect(TerimKorumasi.koru('İHRAM yasakları', 'tr', 'en').metin, '⟦T1⟧ yasakları');
      expect(TerimKorumasi.koru('Parayı say lütfen', 'tr', 'en').bos, isTrue);
      expect(TerimKorumasi.koru('imamlık', 'tr', 'en').bos, isTrue);
    });

    test('bozulan, kaybolan ya da çoğalan yer tutucu reddedilir', () {
      final k = TerimKorumasi.koru('tavaf ve ihram', 'tr', 'en');
      expect(k.yerineKoy('⟦ T1 ⟧ and ⟦T2⟧'), isNotNull);
      expect(k.yerineKoy('⟦T1⟧ and'), isNull);
      expect(k.yerineKoy('⟦T1⟧ and ⟦T1⟧ ⟦T2⟧'), isNull);
      expect(k.yerineKoy('T1 and ⟦T2⟧'), isNull);
    });
  });

  test('hazır cümle eşleşmesi: noktalama, harf ve cinsiyet', () {
    expect(hazirCeviri('otel nerede', 'tr', 'ar'), 'أين الفندق؟');
    expect(hazirCeviri('  Where is the HOTEL?! ', 'en', 'tr'), 'Otel nerede?');
    expect(hazirCeviri('أين الفندق', 'ar', 'en'), 'Where is the hotel?');
    expect(hazirCeviri('Otel nerede acaba', 'tr', 'ar'), isNull);
  });

  group('sıra ve geri düşüş', () {
    final cagrilar = <String>[];
    setUp(cagrilar.clear);

    CeviriMotoru motor({
      String url = '',
      int durum = 200,
      bool hazir = true,
      String Function(String)? cihaz,
      String? jeton = 'jeton1',
    }) =>
        CeviriMotoru.test(
          ceviriUrl: url,
          jeton: () async => jeton,
          client: MockClient((r) async {
            cagrilar.add('sunucu');
            expect(r.headers['authorization'], 'Bearer jeton1');
            final q = (jsonDecode(r.body) as Map)['q'] as String;
            if (durum == 422 && !q.contains('⟦')) return http.Response.bytes(utf8.encode('{"ceviri":"الطواف"}'), 200);
            return http.Response.bytes(utf8.encode(jsonEncode({'ceviri': 'ترجمة $q'})), durum);
          }),
          cihaz: (m, k, h) async {
            cagrilar.add('cihaz');
            return cihaz?.call(m) ?? 'جهاز $m';
          },
          hazir: (k, h) async => hazir,
        );

    test('hazır cümlede ağ ve model kullanılmaz', () async {
      final s = await motor(url: 'https://w.example/ceviri', hazir: false).cevirAyrintili('Otel nerede?', 'tr', 'ar');
      expect(s.kaynak, CeviriKaynagi.hazir);
      expect(cagrilar, isEmpty);
    });

    test('adres yoksa doğrudan cihaz', () async {
      final s = await motor().cevirAyrintili('Yarın buluşalım', 'tr', 'ar');
      expect(s.kaynak, CeviriKaynagi.cihaz);
      expect(cagrilar, ['cihaz']);
    });

    test('sunucu çalışırsa sunucu, hata verirse cihaz', () async {
      var s = await motor(url: 'https://w.example/ceviri').cevirAyrintili('Yarın buluşalım', 'tr', 'ar');
      expect(s.kaynak, CeviriKaynagi.sunucu);
      cagrilar.clear();
      s = await motor(url: 'https://w.example/ceviri', durum: 500).cevirAyrintili('Yarın buluşalım', 'tr', 'ar');
      expect(s.kaynak, CeviriKaynagi.cihaz);
      expect(cagrilar, ['sunucu', 'cihaz']);
    });

    test('oturum yoksa sunucuya istek atılmaz', () async {
      final s = await motor(url: 'https://w.example/ceviri', jeton: null).cevirAyrintili('Yarın buluşalım', 'tr', 'ar');
      expect(s.kaynak, CeviriKaynagi.cihaz);
      expect(cagrilar, ['cihaz']);
    });

    test('sunucu 422 dönerse terimsiz yeniden sorulur', () async {
      final s = await motor(url: 'https://w.example/ceviri', durum: 422).cevirAyrintili('Yarın tavaf var', 'tr', 'ar');
      expect(s.kaynak, CeviriKaynagi.sunucu);
      expect(s.metin, 'الطواف');
      expect(cagrilar, ['sunucu', 'sunucu']);
    });

    test('model yoksa CeviriPaketiYok', () {
      expect(motor(hazir: false).cevir('Yarın buluşalım', 'tr', 'ar'), throwsA(isA<CeviriPaketiYok>()));
    });

    test('yer tutucu bozulursa terimsiz çeviri', () async {
      final s = await motor(cihaz: (m) => m.contains('⟦') ? 'bozuk' : 'الطواف غدا').cevir('Yarın tavaf var', 'tr', 'ar');
      expect(s, 'الطواف غدا');
      expect(cagrilar, ['cihaz', 'cihaz']);
    });

    test('anlamsız sonuç gösterilmez; hutbede orijinal kalır', () async {
      final m = motor(cihaz: (_) => '  ');
      expect(m.cevir('Yarın buluşalım', 'tr', 'ar'), throwsA(isA<CeviriYapilamadi>()));
      expect(await m.cevir('We meet tomorrow', 'en', 'ar', dini: true), 'We meet tomorrow');
      expect(CeviriMotoru.anlamli('merhaba', 'hello', 'ar'), isFalse);
      expect(CeviriMotoru.anlamli('bir iki üç', 'bir iki üç', 'en'), isFalse);
      expect(CeviriMotoru.anlamli('Ahmet', 'Ahmet', 'en'), isTrue);
    });
  });
}
