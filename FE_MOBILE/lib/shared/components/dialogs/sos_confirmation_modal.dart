import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../buttons/custom_button.dart';

class SosConfirmationModal extends StatelessWidget {
  const SosConfirmationModal({super.key, this.description});

  /// Deskripsi konfirmasi; default = teks group (BLE mesh + API).
  final String? description;

  static Future<bool?> show(BuildContext context, {String? description}) {
    return showDialog<bool>(
      context: context,
      builder: (_) => SosConfirmationModal(description: description),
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
      content: Text(
        description ??
            'Sinyal darurat akan dikirim ke anggota grup dan kontak darurat '
                'melalui BLE mesh dan API backend.',
        style: const TextStyle(color: Colors.white70, height: 1.4),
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
