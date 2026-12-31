import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../../paketler/providers/personal_plan_provider.dart';
import '../models/konaklama_model.dart';
import '../providers/konaklama_provider.dart';
import '../widgets/konum_secici.dart';

/// Bireysel kullanıcının "Konaklama ve Profil Bilgilerim" ekranı: profil, seyahat tarihleri,
/// acil durum kişisi, Mekke ve Medine otelleri. Hiçbir alan zorunlu değildir; yalnız otelin
/// başka bilgisi girildiyse adı istenir.
class KonaklamaScreen extends StatefulWidget {
  const KonaklamaScreen({super.key});

  @override
  State<KonaklamaScreen> createState() => _KonaklamaScreenState();
}

/// Bir şehrin form durumu.
class _Sehir {
  _Sehir(SehirKonaklama s, CityPlan plan, {required this.kilitli})
    : ad = TextEditingController(text: (kilitli && plan.hotel.isNotEmpty) || s.ad.isEmpty ? plan.hotel : s.ad),
      adres = TextEditingController(text: s.adres),
      telefon = TextEditingController(text: s.telefon),
      oda = TextEditingController(text: s.oda),
      konum = s.konum {
    final giris = kilitli ? plan.start ?? s.giris : s.giris ?? plan.start;
    final cikis = kilitli ? plan.end ?? s.cikis : s.cikis ?? plan.end;
    if (giris != null && cikis != null && !cikis.isBefore(giris)) tarih = DateTimeRange(start: giris, end: cikis);
  }

  /// Onaylı Full pakette otel adı ve tarihleri yönetici belirler.
  final bool kilitli;
  final TextEditingController ad, adres, telefon, oda;
  DateTimeRange? tarih;
  LatLng? konum;

  SehirKonaklama get deger => SehirKonaklama(
    ad: ad.text.trim(),
    adres: adres.text.trim(),
    telefon: telefon.text.trim(),
    oda: oda.text.trim(),
    konum: konum,
    giris: tarih?.start,
    cikis: tarih?.end,
  );

  /// Adres, telefon, oda ya da konum girilip ad boş bırakılmış mı?
  bool get adEksik {
    final d = deger;
    return d.ad.isEmpty && (d.adres.isNotEmpty || d.telefon.isNotEmpty || d.oda.isNotEmpty || d.konum != null);
  }

  void dispose() {
    for (final c in [ad, adres, telefon, oda]) {
      c.dispose();
    }
  }
}

class _KonaklamaScreenState extends State<KonaklamaScreen> {
  final _telefon = TextEditingController();
  final _sehirAdi = TextEditingController();
  final _ulke = TextEditingController();
  final _acilAd = TextEditingController();
  final _acilTelefon = TextEditingController();
  DateTimeRange? _seyahat;
  _Sehir? _mekke;
  _Sehir? _medine;
  bool _kaydediliyor = false;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final uid = context.read<AppStateProvider>().currentUser?.id;
    if (uid != null) {
      await konaklamaProvider.sunucuyuBekle(uid);
      await personalPlan.loadFor(uid);
    }
    if (!mounted) return;
    final b = konaklamaProvider.bilgi;
    final kilitli = personalPlan.isApprovedFull;
    setState(() {
      _telefon.text = b.telefon;
      _sehirAdi.text = b.sehir;
      _ulke.text = b.ulke;
      _acilAd.text = b.acilAd;
      _acilTelefon.text = b.acilTelefon;
      final g = b.gidis, d = b.donus;
      if (g != null && d != null && !d.isBefore(g)) _seyahat = DateTimeRange(start: g, end: d);
      _mekke = _Sehir(b.mekke, personalPlan.mekke, kilitli: kilitli);
      _medine = _Sehir(b.medine, personalPlan.medine, kilitli: kilitli);
    });
  }

  @override
  void dispose() {
    for (final c in [_telefon, _sehirAdi, _ulke, _acilAd, _acilTelefon]) {
      c.dispose();
    }
    _mekke?.dispose();
    _medine?.dispose();
    super.dispose();
  }

  Future<DateTimeRange?> _tarihSec(DateTimeRange? secili) {
    final now = DateTime.now();
    final ilk = DateTime(now.year - 1);
    final son = DateTime(now.year + 3);
    final gecerli = secili != null && !secili.start.isBefore(ilk) && !secili.end.isAfter(son);
    return showDateRangePicker(context: context, firstDate: ilk, lastDate: son, initialDateRange: gecerli ? secili : null);
  }

  /// "Şu an buradayım, burası otelim": anlık konumu otelin konumu yapar.
  Future<void> _buradayim(_Sehir s) async {
    final t = context.l10n;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        GlobalSnackbar.showError(t.konaklamaLocationFailed);
        return;
      }
      var izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) izin = await Geolocator.requestPermission();
      if (izin != LocationPermission.always && izin != LocationPermission.whileInUse) {
        GlobalSnackbar.showError(t.konaklamaLocationFailed);
        return;
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
      if (mounted) setState(() => s.konum = LatLng(p.latitude, p.longitude));
    } catch (e) {
      debugPrint('Otel konumu alınamadı: $e');
      GlobalSnackbar.showError(t.konaklamaLocationFailed);
    }
  }

  Future<void> _haritadaSec(_Sehir s, {required bool mekke}) async {
    final k = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => KonumSecici(mekke: mekke, baslangic: s.konum)),
    );
    if (k != null && mounted) setState(() => s.konum = k);
  }

  Future<void> _kaydet() async {
    final t = context.l10n;
    final mekke = _mekke!, medine = _medine!;
    if (mekke.adEksik || medine.adEksik) {
      GlobalSnackbar.showError(t.konaklamaNameRequired);
      return;
    }
    setState(() => _kaydediliyor = true);
    final sonuc = await konaklamaProvider.kaydet(
      KonaklamaBilgisi(
        telefon: _telefon.text.trim(),
        sehir: _sehirAdi.text.trim(),
        ulke: _ulke.text.trim(),
        acilAd: _acilAd.text.trim(),
        acilTelefon: _acilTelefon.text.trim(),
        gidis: _seyahat?.start,
        donus: _seyahat?.end,
        mekke: mekke.deger,
        medine: medine.deger,
      ),
    );
    if (!mounted) return;
    setState(() => _kaydediliyor = false);
    switch (sonuc) {
      case KonaklamaKayit.tamam:
        GlobalSnackbar.showSuccess(t.konaklamaSaved);
      case KonaklamaKayit.bekliyor:
        GlobalSnackbar.showInfo(t.konaklamaSavedOffline);
      case KonaklamaKayit.hata:
        GlobalSnackbar.showError(t.konaklamaSaveFailed);
        return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final mekke = _mekke, medine = _medine;
    return Scaffold(
      appBar: AppBar(title: Text(t.konaklamaTitle)),
      body: mekke == null || medine == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Text(t.konaklamaIntro, style: const TextStyle(fontSize: 14, height: 1.45, color: AppColors.textMuted)),
                InfoSectionLabel(t.commonMecca, icon: FlutterIslamicIcons.solidKaaba),
                _otelKutusu(mekke, mekkeMi: true),
                InfoSectionLabel(t.commonMedina, icon: FlutterIslamicIcons.solidMosque),
                _otelKutusu(medine, mekkeMi: false),
                InfoSectionLabel(t.konaklamaTravelSection, icon: Icons.flight_takeoff_rounded),
                InfoCardBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _tarihDugmesi(_seyahat, t.konaklamaTravelDates, () async {
                        final r = await _tarihSec(_seyahat);
                        if (r != null && mounted) setState(() => _seyahat = r);
                      }),
                    ],
                  ),
                ),
                InfoSectionLabel(t.konaklamaProfileSection, icon: Icons.badge_rounded),
                InfoCardBox(
                  child: Column(
                    children: [
                      _alan(_telefon, t.homePhone, Icons.phone_rounded, KonaklamaBilgisi.telefonMax, telefon: true),
                      const SizedBox(height: 12),
                      _alan(_sehirAdi, t.konaklamaCity, Icons.location_city_rounded, KonaklamaBilgisi.sehirMax),
                      const SizedBox(height: 12),
                      _alan(_ulke, t.konaklamaCountry, Icons.public_rounded, KonaklamaBilgisi.sehirMax),
                    ],
                  ),
                ),
                InfoSectionLabel(t.konaklamaEmergencySection, icon: Icons.contact_emergency_rounded),
                InfoCardBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _alan(_acilAd, t.konaklamaContactName, Icons.person_rounded, KonaklamaBilgisi.kisiAdMax),
                      const SizedBox(height: 12),
                      _alan(
                        _acilTelefon,
                        t.konaklamaContactPhone,
                        Icons.call_rounded,
                        KonaklamaBilgisi.telefonMax,
                        telefon: true,
                      ),
                      const SizedBox(height: 8),
                      Text(t.konaklamaContactHint, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
                  child: Text(t.konaklamaPrivacy, style: const TextStyle(fontSize: 12.5, height: 1.45, color: AppColors.textMuted)),
                ),
                ElevatedButton.icon(
                  onPressed: _kaydediliyor ? null : _kaydet,
                  icon: const Icon(Icons.save_rounded),
                  label: Text(t.konaklamaSave),
                ),
              ],
            ),
    );
  }

  Widget _otelKutusu(_Sehir s, {required bool mekkeMi}) {
    final t = context.l10n;
    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _alan(s.ad, t.paketlerPlanHotel, Icons.hotel_rounded, KonaklamaBilgisi.otelAdMax, kilitli: s.kilitli),
          const SizedBox(height: 12),
          _alan(s.adres, t.konaklamaAddress, Icons.place_outlined, KonaklamaBilgisi.adresMax, satir: 2),
          const SizedBox(height: 12),
          _alan(s.telefon, t.konaklamaHotelPhone, Icons.call_outlined, KonaklamaBilgisi.telefonMax, telefon: true),
          const SizedBox(height: 12),
          _alan(s.oda, t.konaklamaRoom, Icons.meeting_room_rounded, KonaklamaBilgisi.odaMax),
          const SizedBox(height: 12),
          _tarihDugmesi(
            s.tarih,
            t.konaklamaStayDates,
            s.kilitli
                ? null
                : () async {
                    final r = await _tarihSec(s.tarih);
                    if (r != null && mounted) setState(() => s.tarih = r);
                  },
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                s.konum == null ? Icons.location_off_outlined : Icons.check_circle_rounded,
                size: 20,
                color: s.konum == null ? AppColors.textMuted : AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.konum == null ? t.konaklamaLocationNone : t.konaklamaLocationSet,
                  style: const TextStyle(fontSize: 13.5, color: AppColors.text),
                ),
              ),
              if (s.konum != null)
                TextButton(onPressed: () => setState(() => s.konum = null), child: Text(t.konaklamaLocationRemove)),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _buradayim(s),
            style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
            icon: const Icon(Icons.my_location_rounded),
            label: Text(t.konaklamaImHere),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _haritadaSec(s, mekke: mekkeMi),
            style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
            icon: const Icon(Icons.map_outlined),
            label: Text(t.konaklamaPickOnMap),
          ),
        ],
      ),
    );
  }

  Widget _tarihDugmesi(DateTimeRange? r, String bos, VoidCallback? onTap) {
    final fmt = DateFormat('d MMM yyyy', localeProvider.locale.languageCode);
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48), alignment: Alignment.centerLeft),
      icon: const Icon(Icons.date_range_rounded),
      label: Text(r == null ? bos : '${fmt.format(r.start)} – ${fmt.format(r.end)}'),
    );
  }

  Widget _alan(
    TextEditingController c,
    String etiket,
    IconData ikon,
    int uzunluk, {
    bool telefon = false,
    bool kilitli = false,
    int satir = 1,
  }) => TextField(
    controller: c,
    maxLength: uzunluk,
    readOnly: kilitli,
    minLines: 1,
    maxLines: satir,
    keyboardType: telefon ? TextInputType.phone : TextInputType.text,
    textCapitalization: telefon ? TextCapitalization.none : TextCapitalization.words,
    decoration: InputDecoration(labelText: etiket, prefixIcon: Icon(ikon), counterText: ''),
  );
}
