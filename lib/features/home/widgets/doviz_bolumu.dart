import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/locale_provider.dart';
import '../providers/home_provider.dart';
import 'basliklar.dart';
import 'doviz_kurlari.dart';

/// Profil sekmesindeki "Döviz" bölümü (girişli ve girişsiz). Kurlar yalnız bölüm
/// görünürken yenilenir: sekme/sayfa arkada kalınca (TickerMode) ya da kapanınca durur.
class DovizBolumu extends StatefulWidget {
  const DovizBolumu({super.key});

  @override
  State<DovizBolumu> createState() => _DovizBolumuState();
}

class _DovizBolumuState extends State<DovizBolumu> {
  HomeProvider? _home;
  bool _gorunur = false;
  bool _basladi = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _home = context.read<HomeProvider>();
    _gorunur = TickerMode.valuesOf(context).enabled;
    // Sağlayıcı dinleyicileri uyarır: build sırasında çağrılmaz.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _gorunur == _basladi) return;
      _basladi = _gorunur;
      _gorunur ? _home!.startRates() : _home!.stopRates();
    });
  }

  @override
  void dispose() {
    if (_basladi) _home?.stopRates();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final home = context.watch<HomeProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: context.l10n.homeSectionCurrency, icon: Icons.currency_exchange_rounded),
        LiveCurrencyCard(rates: home.rates, loading: home.ratesLoading, error: home.ratesError, onRefresh: home.loadRates),
      ],
    );
  }
}
