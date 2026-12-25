import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../models/cami.dart';

/// Cami bilgisi ekle/düzelt formu (alt sayfa). Kaydedince [CamiBilgisi] döner.
/// Yönetici için "Yayınla", diğer kullanıcılar için "Öneri gönder" der.
class CamiBilgiFormu extends StatefulWidget {
  const CamiBilgiFormu({super.key, required this.baslangic, required this.yonetici});
  final CamiBilgisi baslangic;
  final bool yonetici;

  @override
  State<CamiBilgiFormu> createState() => _CamiBilgiFormuState();
}

class _CamiBilgiFormuState extends State<CamiBilgiFormu> {
  late final _vakifAdi = TextEditingController(text: widget.baslangic.vakifAdi);
  late final _vakifTel = TextEditingController(text: widget.baslangic.vakifTelefon);
  late final _vakifIban = TextEditingController(text: widget.baslangic.vakifIban);
  late final _vakifWeb = TextEditingController(text: widget.baslangic.vakifWeb);
  late final _otopark = TextEditingController(text: widget.baslangic.otoparkBilgi);
  late final _kuran = TextEditingController(text: widget.baslangic.kuranKursuBilgi);
  late final _genclik = TextEditingController(text: widget.baslangic.genclikBilgi);
  late final _kutuphane = TextEditingController(text: widget.baslangic.kutuphaneBilgi);
  late final _aciklama = TextEditingController(text: widget.baslangic.aciklama);
  late final Map<String, bool> _oz = {...widget.baslangic.ozellikler};

  @override
  void dispose() {
    for (final c in [_vakifAdi, _vakifTel, _vakifIban, _vakifWeb, _otopark, _kuran, _genclik, _kutuphane, _aciklama]) {
      c.dispose();
    }
    super.dispose();
  }

  void _kaydet() {
    Navigator.of(context).pop(
      CamiBilgisi(
        vakifAdi: _vakifAdi.text.trim(),
        vakifTelefon: _vakifTel.text.trim(),
        vakifIban: _vakifIban.text.trim().toUpperCase(),
        vakifWeb: _vakifWeb.text.trim(),
        otoparkBilgi: _otopark.text.trim(),
        kuranKursuBilgi: _kuran.text.trim(),
        genclikBilgi: _genclik.text.trim(),
        kutuphaneBilgi: _kutuphane.text.trim(),
        aciklama: _aciklama.text.trim(),
        ozellikler: _oz,
      ),
    );
  }

  String _ozAdi(String k) {
    final l = context.l10n;
    return switch (k) {
      'kadin_bolumu' => l.camiFeatWomen,
      'abdesthane' => l.camiFeatAblution,
      'engelli_erisim' => l.camiFeatAccessible,
      'otopark' => l.camiFeatParking,
      'kuran_kursu' => l.camiFeatQuranCourse,
      'genclik_merkezi' => l.camiFeatYouth,
      'kutuphane' => l.camiFeatLibrary,
      'cocuk_alani' => l.camiFeatKids,
      'klima' => l.camiFeatAc,
      'gasilhane' => l.camiFeatFuneral,
      _ => k,
    };
  }

  Widget _alan(
    TextEditingController c,
    String etiket,
    IconData icon, {
    int maxLength = 120,
    int maxLines = 1,
    TextInputType? klavye,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        maxLength: maxLength,
        maxLines: maxLines,
        keyboardType: klavye,
        decoration: InputDecoration(
          labelText: etiket,
          prefixIcon: Icon(icon, color: AppColors.primary),
          counterText: '',
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.divider),
          ),
        ),
      ),
    );
  }

  Widget _baslik(String s) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
    child: Text(
      s,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.emerald700),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, sc) => ListView(
          controller: sc,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.yonetici ? l.camiEditInfo : l.camiSuggestInfo,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.text),
            ),
            if (!widget.yonetici)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(l.camiSuggestNote, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
              ),
            _baslik(l.camiFeatures),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final k in CamiBilgisi.ozellikAnahtarlari)
                  FilterChip(
                    label: Text(_ozAdi(k)),
                    selected: _oz[k] == true,
                    selectedColor: AppColors.mint,
                    checkmarkColor: AppColors.emerald700,
                    onSelected: (v) => setState(() => v ? _oz[k] = true : _oz.remove(k)),
                  ),
              ],
            ),
            _baslik(l.camiFoundation),
            _alan(_vakifAdi, l.camiFoundationName, Icons.account_balance_rounded),
            _alan(_vakifTel, l.camiPhone, Icons.call_rounded, maxLength: 20, klavye: TextInputType.phone),
            _alan(_vakifIban, 'IBAN', Icons.credit_card_rounded, maxLength: 34),
            _alan(_vakifWeb, l.camiWebsite, Icons.language_rounded, maxLength: 200, klavye: TextInputType.url),
            _baslik(l.camiNearby),
            _alan(_otopark, l.camiFeatParking, Icons.local_parking_rounded, maxLength: 300, maxLines: 2),
            _alan(_kuran, l.camiFeatQuranCourse, Icons.menu_book_rounded, maxLength: 300, maxLines: 2),
            _alan(_genclik, l.camiFeatYouth, Icons.groups_rounded, maxLength: 300, maxLines: 2),
            _alan(_kutuphane, l.camiLibraryReading, Icons.local_library_rounded, maxLength: 300, maxLines: 2),
            _baslik(l.camiNotes),
            _alan(_aciklama, l.camiNotesHint, Icons.notes_rounded, maxLength: 1000, maxLines: 4),
            const SizedBox(height: 6),
            FilledButton.icon(
              onPressed: _kaydet,
              icon: Icon(widget.yonetici ? Icons.publish_rounded : Icons.send_rounded),
              label: Text(widget.yonetici ? l.camiPublish : l.camiSendSuggestion),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
