import 'package:flutter/foundation.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/utils/global_snackbar.dart';
import '../models/currency_model.dart';
import '../data/currency_repository.dart';

/// Acentenin döviz kurları.
class CurrencyProvider extends ChangeNotifier {
  CurrencyProvider();

  List<CurrencyModel> currencies = [];
  bool isLoading = false;
  bool isSaving = false;
  String? _agencyId;

  /// Boş listede önerilen hazır dövizler (emoji, ad).
  static const defaults = [('💵', 'USD'), ('💶', 'EUR'), ('🇸🇦', 'SAR')];

  Future<void> load(String? agencyId) async {
    _agencyId = agencyId;
    if (agencyId == null) {
      currencies = [];
      notifyListeners();
      return;
    }
    isLoading = true;
    notifyListeners();
    try {
      currencies = await CurrencyRepository.instance.getCurrenciesByAgency(agencyId, forceRefresh: true);
    } catch (e) {
      debugPrint('CurrencyProvider.load: $e');
      GlobalSnackbar.showError(l10n.adminCurrencyLoadFailed);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> save(CurrencyModel c) async {
    isSaving = true;
    notifyListeners();
    final isNew = c.id.isEmpty;
    try {
      if (isNew) {
        await CurrencyRepository.instance.createCurrency(c.copyWith(agencyId: _agencyId));
      } else {
        await CurrencyRepository.instance.updateCurrency(c);
      }
      GlobalSnackbar.showSuccess(isNew ? l10n.adminCurrencyAdded : l10n.adminCurrencyUpdated);
      await load(_agencyId);
      return true;
    } catch (e) {
      debugPrint('CurrencyProvider.save: $e');
      GlobalSnackbar.showError(isNew ? l10n.adminCurrencyAddFailed : l10n.adminCurrencyUpdateFailed);
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> delete(CurrencyModel c) async {
    try {
      await CurrencyRepository.instance.deleteCurrency(c.id);
      currencies = currencies.where((e) => e.id != c.id).toList();
      GlobalSnackbar.showSuccess(l10n.adminCurrencyDeleted);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('CurrencyProvider.delete: $e');
      GlobalSnackbar.showError(l10n.adminCurrencyDeleteFailed);
      return false;
    }
  }
}
