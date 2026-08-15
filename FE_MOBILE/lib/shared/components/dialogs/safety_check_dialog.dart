import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../buttons/custom_button.dart';

class SafetyCheckDialog extends StatelessWidget {
  const SafetyCheckDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const SafetyCheckDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Icon(Icons.health_and_safety, color: AppColors.primary),
          const SizedBox(width: 8),
          const Text('Apakah Anda Aman?'),
        ],
      ),
      content: const Text(
        'Silakan konfirmasi kondisi Anda. Jika tidak merespons, '
        'sistem akan mengirim peringatan ke kontak darurat.',
      ),
      actions: [
        CustomButton(
          label: 'Butuh Bantuan',
          variant: CustomButtonVariant.danger,
          isExpanded: false,
          onPressed: () => Navigator.pop(context, false),
        ),
        const SizedBox(width: 8),
        CustomButton(
          label: 'Saya Aman',
          isExpanded: false,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    );
  }
}
