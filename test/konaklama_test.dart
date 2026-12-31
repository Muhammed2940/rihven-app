import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:umrerehberim/features/konaklama/models/konaklama_model.dart';
import 'package:umrerehberim/features/konaklama/utils/konaklama_oteller.dart';
import 'package:umrerehberim/features/paketler/providers/personal_plan_provider.dart';

void main() {
  final bilgi = KonaklamaBilgisi(
    telefon: '+90 555',
    sehir: 'Aksaray',
    ulke: 'Türkiye',
    acilAd: 'Ali',
    acilTelefon: '+90 556',
    gidis: DateTime(2027, 1, 5),
    donus: DateTime(2027, 1, 15),
    mekke: SehirKonaklama(
      ad: 'Hilton',
      adres: 'Ajyad',
      oda: '512',
      konum: const LatLng(21.42, 39.82),
      giris: DateTime(2027, 1, 5),
      cikis: DateTime(2027, 1, 10),
    ),
    medine: const SehirKonaklama(ad: 'Anwar'),
  );

  test('JSON gidiş-dönüş', () {
    final j = bilgi.toJson();
    final b = KonaklamaBilgisi.fromJson(j);
    expect(b.toJson(), j);
    expect(j['gidis'], '2027-01-05');
    expect(b.mekke.konum, const LatLng(21.42, 39.82));
    expect(b.medine.konum, isNull);
    expect(b.medine.giris, isNull);
    expect(KonaklamaBilgisi.fromJson(null).bos, isTrue);
  });

  test('JSON anahtarları kurallardaki listeyle aynı', () {
    expect(bilgi.toJson().keys, [
      'telefon', 'sehir', 'ulke', 'acil_ad', 'acil_telefon', 'gidis', 'donus', 'mekke', 'medine', //
    ]);
    expect(bilgi.mekke.toJson().keys, ['ad', 'adres', 'telefon', 'oda', 'lat', 'lng', 'giris', 'cikis']);
  });

  test('her şehir kendi otelini alır', () {
    final o = bireyselOtelleri(bilgi);
    expect([for (final x in o) (x.mekke, x.ad)], [(true, 'Hilton'), (false, 'Anwar')]);
    expect(o.first.konum, const LatLng(21.42, 39.82));
    expect(o.first.oda, '512');
  });

  test('girilmemiş şehirde plan oteli, hiçbiri yoksa boş', () {
    expect(bireyselOtelleri(const KonaklamaBilgisi()), isEmpty);
    final o = bireyselOtelleri(const KonaklamaBilgisi(), medinePlan: const CityPlan(hotel: 'Plan Otel'));
    expect([for (final x in o) (x.mekke, x.ad)], [(false, 'Plan Otel')]);
  });

  test('kullanıcının oteli plana göre önceliklidir', () {
    final o = bireyselOtelleri(bilgi, mekkePlan: const CityPlan(hotel: 'Eski Otel'));
    expect(o.first.ad, 'Hilton');
    expect(o.first.adres, 'Ajyad');
  });

  test('onaylı Full pakette yönetici oteli geçerli; farklı otelin ayrıntısı karışmaz', () {
    final plan = CityPlan(hotel: 'Full Otel', start: DateTime(2027, 2, 1), end: DateTime(2027, 2, 5));
    final o = bireyselOtelleri(bilgi, mekkePlan: plan, planKesin: true).first;
    expect(o.ad, 'Full Otel');
    expect(o.adres, '');
    expect(o.konum, isNull);
    expect(o.giris, DateTime(2027, 2, 1));

    final ayni = bireyselOtelleri(bilgi, mekkePlan: const CityPlan(hotel: 'hilton'), planKesin: true).first;
    expect(ayni.konum, const LatLng(21.42, 39.82));
  });
}
