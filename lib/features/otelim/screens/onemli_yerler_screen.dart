import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/data/l10n_text.dart';
import '../../info_screen/widgets/gezi_widgets.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../services/otelim_service.dart';
import '../widgets/otelim_widgets.dart';

/// Acil numaralar, en yakın hastane/sağlık ocağı/eczane/karakol (Google Haritalar çevre araması),
/// Harem'e yakın büyük hastaneler ve Türk temsilcilikleri.
///
/// Koordinat uydurmamak için sabit yerler Google Haritalar'a adıyla gönderilir.
/// Telefonlar seyahat rehberindeki (Önemli Telefonlar) doğrulanmış numaralardır.
class OnemliYerlerScreen extends StatefulWidget {
  const OnemliYerlerScreen({super.key});

  @override
  State<OnemliYerlerScreen> createState() => _OnemliYerlerScreenState();
}

class _Yer {
  const _Yer(this.ad, this.sorgu, {this.not});

  final L10nText ad;

  /// Google Haritalar'da aranacak ad (İngilizce, Google en iyi bunu bulur).
  final String sorgu;
  final L10nText? not;
}

class _Tel {
  const _Tel(this.ad, this.numara);

  final L10nText ad;
  final String numara;
}

const _mekkeHastaneleri = [
  _Yer(
    L10nText(tr: 'Ecyad Acil Hastanesi', en: 'Ajyad Emergency Hospital', ar: 'مستشفى أجياد للطوارئ'),
    'Ajyad Emergency Hospital, Makkah',
    not: L10nText(
      tr: "Harem'in hemen yanında (Ecyad)",
      en: 'Right next to the Haram (Ajyad)',
      ar: 'بجوار الحرم مباشرة (أجياد)',
    ),
  ),
  _Yer(
    L10nText(tr: 'Kral Abdullah Tıp Şehri', en: 'King Abdullah Medical City', ar: 'مدينة الملك عبدالله الطبية'),
    'King Abdullah Medical City, Makkah',
  ),
  _Yer(
    L10nText(tr: 'Nur Uzmanlık Hastanesi', en: 'Al Noor Specialist Hospital', ar: 'مستشفى النور التخصصي'),
    'Al Noor Specialist Hospital, Makkah',
  ),
  _Yer(
    L10nText(tr: 'Kral Faysal Hastanesi', en: 'King Faisal Hospital', ar: 'مستشفى الملك فيصل'),
    'King Faisal Hospital, Makkah',
  ),
];

const _medineHastaneleri = [
  _Yer(L10nText(tr: 'Ensar Hastanesi', en: 'Al Ansar Hospital', ar: 'مستشفى الأنصار'), 'Al Ansar Hospital, Madinah'),
  _Yer(
    L10nText(tr: 'Kral Fahd Hastanesi', en: 'King Fahad Hospital', ar: 'مستشفى الملك فهد'),
    'King Fahad Hospital, Madinah',
  ),
  _Yer(
    L10nText(
      tr: 'Kral Selman Tıp Şehri',
      en: 'King Salman bin Abdulaziz Medical City',
      ar: 'مدينة الملك سلمان بن عبدالعزيز الطبية',
    ),
    'King Salman bin Abdulaziz Medical City, Madinah',
  ),
];

const _santral = L10nText(tr: 'Santral', en: 'Switchboard', ar: 'المقسم');

class _OnemliYerlerScreenState extends State<OnemliYerlerScreen> {
  static const _haram = LatLng(21.422517, 39.826182);
  static const _nebevi = LatLng(24.467224, 39.611146);

  /// Konum Medine'ye daha yakınsa Medine hastaneleri önce.
  bool _medineOnce = false;

  @override
  void initState() {
    super.initState();
    GeziKonum.al().then((k) {
      if (!mounted || k == null) return;
      setState(() => _medineOnce = distanceMeters(k, _nebevi) < distanceMeters(k, _haram));
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final hastaneler = [(t.commonMecca, _mekkeHastaneleri), (t.commonMedina, _medineHastaneleri)];
    if (_medineOnce) hastaneler.setAll(0, hastaneler.reversed.toList());
    return Scaffold(
      appBar: AppBar(title: Text(t.onemliTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          InfoCardBox(
            margin: const EdgeInsets.only(top: 4),
            padding: EdgeInsets.zero,
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
              leading: const InfoIconBadge(Icons.medical_information_rounded, color: AppColors.bordo),
              title: Text(t.acilKartTitle, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.text)),
              subtitle: Text(t.acilKartCardSubtitle, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pushNamed(context, '/acil-kart'),
            ),
          ),
          InfoSectionLabel(t.onemliEmergencyTitle, icon: Icons.emergency_rounded),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 0.82,
            children: [
              _AcilKutu(numara: '911', ad: t.onemliEmergency911, icon: Icons.emergency_rounded),
              _AcilKutu(numara: '997', ad: t.onemliAmbulance, icon: Icons.local_hospital_rounded),
              _AcilKutu(numara: '999', ad: t.onemliPolice, icon: Icons.local_police_rounded),
              _AcilKutu(numara: '998', ad: t.onemliCivilDefence, icon: Icons.fire_truck_rounded),
            ],
          ),
          InfoNote(t.infoGuide911Note),
          InfoSectionLabel(t.onemliNearestTitle, icon: Icons.near_me_rounded),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.6,
            children: [
              _AraKutu(ad: t.onemliHospital, icon: Icons.local_hospital_rounded, sorgu: 'hospital'),
              _AraKutu(ad: t.onemliClinic, icon: Icons.medical_services_rounded, sorgu: 'medical center'),
              _AraKutu(ad: t.onemliPharmacy, icon: Icons.local_pharmacy_rounded, sorgu: 'pharmacy'),
              _AraKutu(ad: t.onemliPoliceStation, icon: Icons.local_police_rounded, sorgu: 'police station'),
            ],
          ),
          const SizedBox(height: 6),
          Text(t.onemliNearestHint, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          InfoSectionLabel(t.onemliHospitalsTitle, icon: Icons.local_hospital_rounded),
          for (final (sehir, list) in hastaneler) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 6, left: 2),
              child: Text(
                sehir,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.goldDark),
              ),
            ),
            for (final y in list) _YerSatiri(yer: y),
          ],
          InfoSectionLabel(t.onemliMissionsTitle, icon: Icons.account_balance_rounded),
          const _Temsilcilik(
            ad: L10nText(
              tr: 'T.C. Cidde Başkonsolosluğu',
              en: 'Consulate General of Türkiye in Jeddah',
              ar: 'القنصلية العامة التركية في جدة',
            ),
            sorgu: 'Consulate General of the Republic of Türkiye, Jeddah',
            teller: [
              _Tel(_santral, '+966 12 660 16 07'),
              _Tel(
                L10nText(tr: 'Nöbetçi (acil durum)', en: 'On-duty officer (emergencies)', ar: 'المناوب (للطوارئ)'),
                '+966 556 99 3160',
              ),
            ],
          ),
          const _Temsilcilik(
            ad: L10nText(
              tr: 'Mekke Din Hizmetleri Ataşeliği',
              en: 'Religious Services Attaché, Makkah',
              ar: 'الملحقية الدينية التركية في مكة',
            ),
            teller: [_Tel(_santral, '+966 12 566 82 73')],
          ),
          const _Temsilcilik(
            ad: L10nText(
              tr: 'T.C. Riyad Büyükelçiliği',
              en: 'Embassy of Türkiye in Riyadh',
              ar: 'السفارة التركية في الرياض',
            ),
            sorgu: 'Embassy of the Republic of Türkiye, Riyadh',
            teller: [
              _Tel(_santral, '+966 11 482 01 01'),
              _Tel(
                L10nText(
                  tr: 'Nöbetçi (yalnız acil durumlar)',
                  en: 'On-duty officer (emergencies only)',
                  ar: 'المناوب (للطوارئ فقط)',
                ),
                '+966 53 987 1923',
              ),
            ],
          ),
          const _Temsilcilik(
            ad: L10nText(
              tr: 'Dışişleri Konsolosluk Çağrı Merkezi (7/24)',
              en: 'MFA Consular Call Centre (24/7)',
              ar: 'مركز الاتصال القنصلي (24/7)',
            ),
            teller: [_Tel(L10nText(tr: 'Türkiye', en: 'Türkiye', ar: 'تركيا'), '+90 312 292 29 29')],
          ),
          const SizedBox(height: 6),
          InfoNote(t.onemliLostNote, icon: Icons.hotel_rounded),
          OutlinedButton.icon(
            onPressed: () => otelimeGotur(context),
            icon: const Icon(Icons.directions_rounded),
            label: Text(t.otelGoTitle),
          ),
        ],
      ),
    );
  }
}

class _AcilKutu extends StatelessWidget {
  const _AcilKutu({required this.numara, required this.ad, required this.icon});

  final String numara;
  final String ad;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: kInfoCardShadow),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => telefonAc(context, numara),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.bordo, Color(0xFF8E2A36)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 22),
                const SizedBox(height: 4),
                Text(
                  numara,
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                ),
                Text(
                  ad,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 10.5, height: 1.15),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AraKutu extends StatelessWidget {
  const _AraKutu({required this.ad, required this.icon, required this.sorgu});

  final String ad;
  final IconData icon;
  final String sorgu;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: kInfoCardShadow),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => yakindaAra(context, sorgu),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
            ),
            child: Row(
              children: [
                InfoIconBadge(icon, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ad,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                      height: 1.2,
                    ),
                  ),
                ),
                const Icon(Icons.search_rounded, size: 18, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _YerSatiri extends StatelessWidget {
  const _YerSatiri({required this.yer});

  final _Yer yer;

  @override
  Widget build(BuildContext context) {
    return InfoCardBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: Row(
        children: [
          const InfoIconBadge(Icons.local_hospital_rounded, size: 40, color: AppColors.bordo),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  yer.ad.of(context),
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.text),
                ),
                if (yer.not != null)
                  Text(yer.not!.of(context), style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
              ],
            ),
          ),
          IconButton(
            tooltip: context.l10n.infoDirections,
            color: AppColors.primary,
            icon: const Icon(Icons.directions_rounded),
            onPressed: () => adaYolTarifi(context, yer.sorgu),
          ),
        ],
      ),
    );
  }
}

class _Temsilcilik extends StatelessWidget {
  const _Temsilcilik({required this.ad, required this.teller, this.sorgu});

  final L10nText ad;
  final List<_Tel> teller;
  final String? sorgu;

  @override
  Widget build(BuildContext context) {
    return InfoCardBox(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const InfoIconBadge(Icons.account_balance_rounded, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  ad.of(context),
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.text),
                ),
              ),
              if (sorgu != null)
                IconButton(
                  tooltip: context.l10n.infoDirections,
                  color: AppColors.primary,
                  icon: const Icon(Icons.directions_rounded),
                  onPressed: () => adaYolTarifi(context, sorgu!),
                ),
            ],
          ),
          for (final tel in teller)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => telefonAc(context, tel.numara),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  children: [
                    const Icon(Icons.call_rounded, size: 18, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(tel.ad.of(context), style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                    ),
                    Text(
                      tel.numara,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.text),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
