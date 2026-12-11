import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../sos_strings.dart';

/// Yanlış basmayı önlemek için 3 sn geri sayım. Süre dolarsa ya da "Hemen gönder"e
/// basılırsa true, "İptal"de false döner.
Future<bool> showSosCountdown(BuildContext context, {int seconds = 3}) async {
  final r = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SosCountdownDialog(seconds: seconds),
  );
  return r ?? false;
}

class _SosCountdownDialog extends StatefulWidget {
  final int seconds;
  const _SosCountdownDialog({required this.seconds});

  @override
  State<_SosCountdownDialog> createState() => _SosCountdownDialogState();
}

class _SosCountdownDialogState extends State<_SosCountdownDialog> {
  late int _left = widget.seconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_left <= 1) {
        t.cancel();
        Navigator.of(context).pop(true);
        return;
      }
      HapticFeedback.selectionClick();
      setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(SosStrings.countdownTitle,
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.bordo, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 96,
              height: 96,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(_left),
                      tween: Tween(begin: _left / widget.seconds, end: (_left - 1) / widget.seconds),
                      duration: const Duration(seconds: 1),
                      builder: (_, v, _) => CircularProgressIndicator(
                        value: v,
                        strokeWidth: 7,
                        color: AppColors.bordo,
                        backgroundColor: AppColors.bordoSoft,
                      ),
                    ),
                  ),
                  Text('$_left',
                      style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: AppColors.bordo)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(SosStrings.countdownBody(_left),
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text)),
          ],
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.text),
            child: const Text(SosStrings.countdownCancel, style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.bordo, foregroundColor: Colors.white),
            child: const Text(SosStrings.countdownSendNow),
          ),
        ],
      ),
    );
  }
}
