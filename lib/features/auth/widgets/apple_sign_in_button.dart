import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';

/// "Apple ile Giriş Yap" düğmesi (yalnız iOS). Apple'ın İnsan Arayüzü Yönergeleri:
/// siyah zemin, beyaz Apple logosu ve metin; diğer giriş düğmeleriyle aynı boy ve
/// en az onlar kadar belirgin (Google düğmesinin ÜSTÜNDE durur). [GoogleSignInButton]
/// ile aynı boy (54) ve köşe (14).
class AppleSignInButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool loading;

  const AppleSignInButton({super.key, required this.onPressed, this.loading = false});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.black54,
          disabledForegroundColor: Colors.white70,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.apple, size: 24),
            const SizedBox(width: 10),
            Flexible(child: Text(context.l10n.bireyselAppleContinue, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}
