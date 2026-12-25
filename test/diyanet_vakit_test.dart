import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/cami/models/cami.dart';
import 'package:umrerehberim/features/cami/services/cami_service.dart';
import 'package:umrerehberim/features/vakitler/services/diyanet_vakit_service.dart';

void main() {
  test('Diyanet yanıtı ayrıştırılır (gerçek yanıt biçimi)', () {
    final g = DiyanetVakitService.parseVakitler([
      {
        'HicriTarihUzun': '10 Recep 1448',
        'MiladiTarihKisa': '19.12.2026',
        'Aksam': '17:45',
        'Gunes': '08:18',
        'Ikindi': '15:24',
        'Imsak': '06:45',
        'Ogle': '13:05',
        'Yatsi': '19:12',
      },
      {
        'HicriTarihUzun': '9 Recep 1448',
        'MiladiTarihKisa': '18.12.2026',
        'Aksam': '17:44',
        'Gunes': '08:17',
        'Ikindi': '15:24',
        'Imsak': '06:44',
        'Ogle': '13:05',
        'Yatsi': '19:11',
      },
      {'MiladiTarihKisa': 'bozuk'},
    ]);
    expect(g.length, 2);
    expect(g.first.date, '2026-12-18');
    expect(g.first.day, 'Cuma');
    expect(g.first.imsak, '06:44');
    expect(g.first.yatsi, '19:11');
    expect(DiyanetVakitService.gunFor(g, DateTime(2026, 12, 19))?.aksam, '17:45');
  });

  test('Türkçe başlık ve eşleştirme', () {
    expect(turkceBaslik('BAŞAKŞEHİR'), 'Başakşehir');
    expect(turkceBaslik('AFYONKARAHİSAR'), 'Afyonkarahisar');
    expect(turkceBaslik('KARAISALI'), 'Karaısalı');
    final ilceler = [
      const VakitYeri(id: '1', ad: 'Arnavutkoy'),
      const VakitYeri(id: '2', ad: 'İstanbul'),
      const VakitYeri(id: '3', ad: 'Şile'),
    ];
    expect(DiyanetVakitService.eslestir(ilceler, ['Arnavutköy'])?.id, '1');
    expect(DiyanetVakitService.eslestir(ilceler, ['ŞİLE'])?.id, '3');
    expect(DiyanetVakitService.eslestir(ilceler, ['Kadıköy']), isNull);
    expect(DiyanetVakitService.eslestir(ilceler, [null, 'İstanbul İli'])?.id, '2');
  });

  test('Cami çevresi tesis türleri', () {
    expect(CamiService.tesisTuru({'amenity': 'parking'}), TesisTuru.otopark);
    expect(CamiService.tesisTuru({'amenity': 'school', 'name': "Fatih Kur'an Kursu"}), TesisTuru.kuranKursu);
    expect(CamiService.tesisTuru({'name': 'Kadıköy Gençlik Merkezi'}), TesisTuru.genclikMerkezi);
    expect(CamiService.tesisTuru({'amenity': 'cafe', 'name': 'Bizim Kitap Kafe'}), TesisTuru.kutuphane);
    expect(
      CamiService.tesisTuru({'amenity': 'community_centre', 'name': 'Cami Yaptırma Derneği'}),
      TesisTuru.vakifDernek,
    );
    expect(CamiService.tesisTuru({'amenity': 'drinking_water'}), TesisTuru.cesme);
    expect(CamiService.tesisTuru({'amenity': 'bench'}), isNull);
  });
}
