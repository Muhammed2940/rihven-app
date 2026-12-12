import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../models/user_model.dart';

/// Misafir / Yönetici / Esnaf giriş tipi seçici. Kartlar: seçili olan koyu yeşil zemin,
/// altın kenar ve beyaz yazı; diğerleri beyaz (giriş ekranı tasarımı).
class UserTypeSelector extends StatelessWidget {
  final String selectedType;
  final ValueChanged<String> onChanged;

  const UserTypeSelector({super.key, required this.selectedType, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Row(
      children: [
        Expanded(
          child: _RolKarti(
            label: l.authGuest,
            icon: Icons.people_alt_outlined,
            selected: selectedType == UserType.misafir,
            onTap: () => onChanged(UserType.misafir),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _RolKarti(
            label: l.authAdmin,
            icon: Icons.verified_user_outlined,
            selected: selectedType == UserType.yonetici,
            onTap: () => onChanged(UserType.yonetici),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _RolKarti(
            label: l.esnafLoginType,
            icon: Icons.storefront_outlined,
            selected: selectedType == UserType.esnaf,
            onTap: () => onChanged(UserType.esnaf),
          ),
        ),
      ],
    );
  }
}

class _RolKarti extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RolKarti({required this.label, required this.icon, required this.selected, required this.onTap});

  static const _yesil = AppColors.emerald600;
  static const _yesilKoyu = AppColors.emerald800;
  static const _altin = AppColors.gold;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: 96,
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_yesil, _yesilKoyu])
              : null,
          color: selected ? null : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? _altin : const Color(0xFFE6DCC6), width: selected ? 2 : 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: selected ? 0.18 : 0.06),
              blurRadius: selected ? 14 : 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 30, color: selected ? Colors.white : _yesil),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : _yesilKoyu,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
