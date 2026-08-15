import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../buttons/custom_button.dart';

class SosConfirmationModal extends StatelessWidget {
  const SosConfirmationModal({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (_) => const SosConfirmationModal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: AppColors.neutralDark,
      title: const Row(
        children: [
          Icon(Icons.emergency, color: AppColors.tertiary),
          SizedBox(width: 8),
          Text('Aktifkan SOS?', style: TextStyle(color: Colors.white)),
        ],
      ),
      content: const Text(
        'Sinyal darurat akan dikirim ke anggota grup dan kontak darurat '
        'melalui BLE mesh dan API backend.',
        style: TextStyle(color: Colors.white70),
      ),
      actions: [
        CustomButton(
          label: 'Batal',
          variant: CustomButtonVariant.outline,
          isExpanded: false,
          onPressed: () => Navigator.pop(context, false),
        ),
        CustomButton(
          label: 'Kirim SOS',
          variant: CustomButtonVariant.danger,
          isExpanded: false,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    );
  }
}
