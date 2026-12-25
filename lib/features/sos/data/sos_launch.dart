import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/global_snackbar.dart';
import '../sos_strings.dart';

/// Arama, SMS ve harita bağlantıları (url_launcher).
class SosLaunch {
  SosLaunch._();

  static String _clean(String phone) => phone.replaceAll(RegExp(r'[^0-9+]'), '');

  static Future<void> call(String phone) => _open(Uri(scheme: 'tel', path: _clean(phone)));

  /// [phone] boşsa SMS uygulaması alıcısız açılır (kişiyi kullanıcı seçer).
  static Future<void> sms(String? phone, String body) {
    final to = phone == null ? '' : _clean(phone);
    // Uri(queryParameters) boşlukları '+' yapar; bazı SMS uygulamaları bunu çözmez.
    return _open(Uri.parse('sms:$to?body=${Uri.encodeComponent(body)}'));
  }

  /// Birden çok alıcıya SMS (kullanıcı SMS uygulamasında gönder'e kendisi basar).
  static Future<void> smsMany(List<String> phones, String body) {
    final to = phones.map(_clean).where((p) => p.isNotEmpty).toList();
    if (to.length <= 1) return sms(to.isEmpty ? null : to.first, body);
    final enc = Uri.encodeComponent(body);
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return _open(Uri.parse('sms:/open?addresses=${to.join(',')}&body=$enc'));
    }
    return _open(Uri.parse('sms:${to.join(',')}?body=$enc'));
  }

  /// WhatsApp sohbeti (Türkiye numarası varsayılır: 0xxx → 90xxx, 10 hane → 90 + numara).
  static Future<void> whatsapp(String phone) {
    var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0')) digits = '90${digits.substring(1)}';
    if (digits.length == 10) digits = '90$digits';
    return _open(Uri.parse('https://wa.me/$digits'));
  }

  static Future<void> directions(double lat, double lng) =>
      _open(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng'));

  static Future<void> _open(Uri uri) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) GlobalSnackbar.showError(SosStrings.launchFailed);
    } catch (e) {
      debugPrint('SosLaunch: $e');
      GlobalSnackbar.showError(SosStrings.launchFailed);
    }
  }
}
