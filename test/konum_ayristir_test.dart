import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/otelim/utils/konum_ayristir.dart';

void main() {
  test('enlem, boylam metni', () {
    final k = konumAyristir('21.4189, 39.8256')!;
    expect(k.latitude, 21.4189);
    expect(k.longitude, 39.8256);
    expect(konumAyristir('24.4672 39.6111')!.longitude, 39.6111);
  });

  test('Google Haritalar bağlantıları', () {
    expect(
      konumAyristir('https://www.google.com/maps/place/Swissotel/@21.4185,39.8253,17z/data=!3m1!4b1!4m6!3m5!1s0x0:0x0!8m2!3d21.4187!4d39.8259')!
          .latitude,
      21.4187, // !3d!4d (yerin kendisi) @ (harita merkezi) kalıbından önce gelir
    );
    expect(konumAyristir('https://maps.google.com/?q=21.42,39.82')!.longitude, 39.82);
    expect(konumAyristir('https://www.google.com/maps/@24.46,39.61,15z')!.latitude, 24.46);
  });

  test('okunamayanlar null', () {
    expect(konumAyristir(''), isNull);
    expect(konumAyristir('https://maps.app.goo.gl/AbCdEf'), isNull);
    expect(konumAyristir('Mekke'), isNull);
    expect(konumAyristir('120.5, 39.8'), isNull); // enlem > 90
  });
}
