import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../../konaklama/providers/konaklama_provider.dart';
import '../services/otelim_service.dart';

/// Acil durum / yolcu kartı (şartname §18): ad, kan grubu, alerji, hastalık/ilaç, acil kişi,
/// rehber ve otel. Bilgiler YALNIZ cihazda saklanır (SharedPreferences), hiçbir yere gönderilmez.
/// Görünüm Arapça başlıklı ve büyük yazılıdır; sağlık görevlisine/polise gösterilmek içindir.
class AcilKartScreen extends StatefulWidget {
  const AcilKartScreen({super.key});

  @override
  State<AcilKartScreen> createState() => _AcilKartScreenState();
}

class _AcilKartScreenState extends State<AcilKartScreen> {
  static const _key = 'acil_kart_v1';
  static const _alanlar = ['ad', 'kan', 'alerji', 'saglik', 'kisi', 'kisiTel', 'rehberTel'];

  final Map<String, TextEditingController> _c = {for (final a in _alanlar) a: TextEditingController()};
  bool _duzenle = false;
  bool _yuklendi = false;

  @override
  void initState() {
    super.initState();
    _oku();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _oku() async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_key);
      if (s != null) {
        final m = (jsonDecode(s) as Map).cast<String, dynamic>();
        for (final a in _alanlar) {
          _c[a]!.text = (m[a] as String?) ?? '';
        }
      }
    } catch (_) {}
    if (!mounted) return;
    final u = context.read<AppStateProvider>().currentUser;
    if (_c['ad']!.text.isEmpty && u != null) _c['ad']!.text = u.userName;
    // Bireysel: "Konaklama ve Profil Bilgilerim"deki acil durum kişisi boş alanları doldurur.
    if (u != null && u.isBireysel) {
      await konaklamaProvider.loadFor(u.id);
      if (!mounted) return;
      final b = konaklamaProvider.bilgi;
      if (_c['kisi']!.text.isEmpty) _c['kisi']!.text = b.acilAd;
      if (_c['kisiTel']!.text.isEmpty) _c['kisiTel']!.text = b.acilTelefon;
    }
    setState(() {
      _yuklendi = true;
      _duzenle = _c.values.every((c) => c.text.trim().isEmpty) || _c['kan']!.text.isEmpty && _c['kisiTel']!.text.isEmpty;
    });
  }

  Future<void> _kaydet() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, jsonEncode({for (final a in _alanlar) a: _c[a]!.text.trim()}));
    } catch (_) {}
    if (mounted) setState(() => _duzenle = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Scaffold(
      backgroundColor: _duzenle ? AppColors.background : AppColors.krem,
      appBar: AppBar(
        title: Text(t.acilKartTitle),
        actions: [
          if (_yuklendi && !_duzenle)
            IconButton(tooltip: t.acilKartEdit, onPressed: () => setState(() => _duzenle = true), icon: const Icon(Icons.edit_rounded)),
        ],
      ),
      body: !_yuklendi
          ? const Center(child: CircularProgressIndicator())
          : (_duzenle ? _form() : _kart()),
    );
  }

  Widget _form() {
    final t = context.l10n;
    InputDecoration d(String l, IconData i) => InputDecoration(labelText: l, prefixIcon: Icon(i));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Text(t.acilKartPrivacy, style: const TextStyle(fontSize: 13, color: AppColors.textMuted, height: 1.4)),
        const SizedBox(height: 14),
        TextField(controller: _c['ad'], decoration: d(t.acilKartName, Icons.person_rounded)),
        const SizedBox(height: 12),
        TextField(controller: _c['kan'], decoration: d(t.acilKartBlood, Icons.bloodtype_rounded)),
        const SizedBox(height: 12),
        TextField(controller: _c['alerji'], decoration: d(t.acilKartAllergy, Icons.warning_amber_rounded)),
        const SizedBox(height: 12),
        TextField(controller: _c['saglik'], maxLines: 2, decoration: d(t.acilKartHealth, Icons.medication_rounded)),
        const SizedBox(height: 12),
        TextField(controller: _c['kisi'], decoration: d(t.acilKartContact, Icons.contact_emergency_rounded)),
        const SizedBox(height: 12),
        TextField(controller: _c['kisiTel'], keyboardType: TextInputType.phone, decoration: d(t.acilKartContactPhone, Icons.call_rounded)),
        const SizedBox(height: 12),
        TextField(controller: _c['rehberTel'], keyboardType: TextInputType.phone, decoration: d(t.acilKartGuidePhone, Icons.support_agent_rounded)),
        const SizedBox(height: 20),
        ElevatedButton.icon(onPressed: _kaydet, icon: const Icon(Icons.save_rounded), label: Text(t.cumaEditSave)),
      ],
    );
  }

  Widget _kart() {
    final t = context.l10n;
    context.watch<KonaklamaProvider>();
    final oteller = otellerim(context);
    final otel = oteller.isEmpty ? null : oteller.firstWhere((o) => o.suAn, orElse: () => oteller.first);
    String v(String a) => _c[a]!.text.trim();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.bordo.withValues(alpha: 0.5), width: 2),
            boxShadow: kInfoCardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.medical_information_rounded, color: AppColors.bordo, size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(t.acilKartTitle,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.bordo)),
                  ),
                  const Text('بطاقة طوارئ',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontFamily: 'Amiri', fontSize: 20, color: AppColors.bordo)),
                ],
              ),
              const Divider(height: 24),
              _satir('الاسم', t.acilKartName, v('ad')),
              _satir('فصيلة الدم', t.acilKartBlood, v('kan'), buyuk: true),
              _satir('الحساسية', t.acilKartAllergy, v('alerji')),
              _satir('الأمراض والأدوية', t.acilKartHealth, v('saglik')),
              _satir('جهة الاتصال للطوارئ', t.acilKartContact, [v('kisi'), v('kisiTel')].where((s) => s.isNotEmpty).join(' · '),
                  tel: v('kisiTel')),
              _satir('هاتف المرشد', t.acilKartGuidePhone, v('rehberTel'), tel: v('rehberTel')),
              if (otel != null) _satir('الفندق', t.otelInfoTitle, [otel.ad, otel.adres].where((s) => s.isNotEmpty).join('\n')),
            ],
          ),
        ),
      ],
    );
  }

  Widget _satir(String ar, String tr, String deger, {bool buyuk = false, String tel = ''}) {
    if (deger.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(tr, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    const Spacer(),
                    Text(ar,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(fontFamily: 'Amiri', fontSize: 15, color: AppColors.goldDark)),
                  ],
                ),
                const SizedBox(height: 2),
                Text(deger,
                    style: TextStyle(
                        fontSize: buyuk ? 30 : 19, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.3)),
              ],
            ),
          ),
          if (tel.isNotEmpty)
            IconButton(
              onPressed: () => telefonAc(context, tel),
              icon: const Icon(Icons.call_rounded, color: AppColors.primary),
            ),
        ],
      ),
    );
  }
}
