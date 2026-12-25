import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// SOS için hızlı konum: beklemeden gönderebilmek adına en çok [maxWait] boyunca
/// ölçüm toplanır, ±25 m'ye inen ilk ölçümde hemen biter. Taze (≤2 dk) sistem konumu
/// başlangıç değeridir. İzin yoksa bir kez ister; hiç ölçüm yoksa null.
class SosLocation {
  SosLocation._();

  static Future<Position?> quickFix({Duration maxWait = const Duration(seconds: 8)}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return _freshLastKnown();
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;

      Position? best = await _freshLastKnown();
      final done = Completer<void>();
      final sub = Geolocator.getPositionStream(
        locationSettings: defaultTargetPlatform == TargetPlatform.android
            ? AndroidSettings(
                accuracy: LocationAccuracy.best,
                distanceFilter: 0,
                intervalDuration: const Duration(seconds: 1),
              )
            : const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 0),
      ).listen(
        (p) {
          final b = best;
          if (b == null || p.accuracy < b.accuracy || b.timestamp.isBefore(p.timestamp.subtract(const Duration(minutes: 1)))) {
            best = p;
          }
          if (p.accuracy <= 25 && !done.isCompleted) done.complete();
        },
        onError: (Object e) {
          debugPrint('SosLocation: $e');
          if (!done.isCompleted) done.complete();
        },
      );
      await done.future.timeout(maxWait, onTimeout: () {});
      await sub.cancel();
      return best;
    } catch (e) {
      debugPrint('SosLocation.quickFix: $e');
      return _freshLastKnown();
    }
  }

  /// Son bilinen konum (yaşına bakılmaz). Yeni ölçüm alınamazsa "son bilinen konum,
  /// zamanı ve doğruluğu" göstermek için.
  static Future<Position?> lastKnownAny() async {
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (_) {
      return null;
    }
  }

  static Future<Position?> _freshLastKnown() async {
    try {
      final p = await Geolocator.getLastKnownPosition();
      if (p != null && DateTime.now().difference(p.timestamp).inMinutes < 2) return p;
    } catch (_) {}
    return null;
  }
}
