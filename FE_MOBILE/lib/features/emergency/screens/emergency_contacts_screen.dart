import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/repositories/emergency_contact_repository.dart';
import '../../../core/utils/validators.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../shared/components/headers/jejakaman_status_bar.dart';

class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  State<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = context.read<EmergencyContactRepository>();
    final items = await repo.listLocal();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  Future<void> _syncFromServer() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isLoggedIn) {
      _toast('Login diperlukan untuk sync dari server.');
      return;
    }
    setState(() => _syncing = true);
    try {
      final count = await context
          .read<EmergencyContactRepository>()
          .syncFromServer();
      await _load();
      _toast(
        count == 0
            ? 'Tidak ada kontak dari server.'
            : '$count kontak disinkronkan.',
      );
    } catch (_) {
      _toast('Gagal sync. Periksa koneksi atau token login.');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _addOrEdit({Map<String, dynamic>? existing}) async {
    if (existing == null &&
        _items.length >= AppConstants.maxEmergencyContacts) {
      _toast('Maksimal ${AppConstants.maxEmergencyContacts} kontak darurat.');
      return;
    }

    final nameCtrl = TextEditingController(
      text: existing?['name']?.toString() ?? '',
    );
    final phoneCtrl = TextEditingController(
      text: existing?['phone']?.toString() ?? '',
    );
    final relationCtrl = TextEditingController(
      text: existing?['relationship']?.toString() ?? '',
    );
    var isPrimary = (existing?['is_primary'] as num?)?.toInt() == 1;
    final formKey = GlobalKey<FormState>();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.marginMobile,
            right: AppSpacing.marginMobile,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: StatefulBuilder(
            builder: (ctx, setModal) {
              return Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      existing == null ? 'Tambah Kontak' : 'Edit Kontak',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: nameCtrl,
                      validator: (v) => Validators.required(v, field: 'Nama'),
                      decoration: const InputDecoration(labelText: 'Nama'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      validator: Validators.phone,
                      decoration: const InputDecoration(labelText: 'Telepon'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: relationCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Hubungan (opsional)',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Jadikan kontak utama'),
                      value: isPrimary,
                      onChanged: (v) => setModal(() => isPrimary = v),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.pill,
                          ),
                        ),
                        onPressed: () {
                          if (!formKey.currentState!.validate()) return;
                          Navigator.pop(ctx, true);
                        },
                        child: const Text('Simpan'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );

    if (saved != true || !mounted) {
      nameCtrl.dispose();
      phoneCtrl.dispose();
      relationCtrl.dispose();
      return;
    }

    final repo = context.read<EmergencyContactRepository>();
    final name = nameCtrl.text.trim();
    final phone = phoneCtrl.text.trim();
    final relation = relationCtrl.text.trim();
    nameCtrl.dispose();
    phoneCtrl.dispose();
    relationCtrl.dispose();

    await repo.saveLocal(
      name: name,
      phone: phone,
      relationship: relation.isEmpty ? null : relation,
      isPrimary: isPrimary,
      clientUuid: existing?['client_uuid']?.toString(),
    );

    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    if (auth.isLoggedIn && existing == null) {
      try {
        await repo.pushToServer(
          name: name,
          phone: phone,
          relationship: relation.isEmpty ? null : relation,
          isPrimary: isPrimary,
        );
      } catch (_) {
        // Local save already succeeded; server push is best-effort.
      }
    }

    await _load();
  }

  Future<void> _delete(String clientUuid) async {
    await context.read<EmergencyContactRepository>().deleteLocal(clientUuid);
    await _load();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const JejakAmanStatusBar(
        showBack: true,
        centerTitle: 'Kontak Darurat',
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addOrEdit(),
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.marginMobile),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Emergency Contacts',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sync dari server',
                      onPressed: _syncing ? null : _syncFromServer,
                      icon: _syncing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cloud_download_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Disimpan lokal dulu. Sync ke Laravel saat sudah login & online.',
                  style: TextStyle(color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                if (_items.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      border: Border.all(color: AppColors.outlineVariant),
                    ),
                    child: const Text(
                      'Belum ada kontak darurat. Tambahkan minimal satu sebelum hiking.',
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  ..._items.map((item) {
                    final id = '${item['client_uuid']}';
                    final primary = (item['is_primary'] as num?)?.toInt() == 1;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(AppRadius.xl),
                        border: Border.all(color: AppColors.outlineVariant),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: primary
                              ? AppColors.secondaryContainer
                              : AppColors.surfaceContainer,
                          child: Icon(
                            Icons.contact_phone,
                            color: primary
                                ? AppColors.onSecondaryContainer
                                : AppColors.primary,
                          ),
                        ),
                        title: Text(
                          '${item['name']}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          [
                            '${item['phone']}',
                            if ((item['relationship'] as String?)?.isNotEmpty ==
                                true)
                              item['relationship'],
                            if (primary) 'Utama',
                          ].join(' · '),
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'edit') _addOrEdit(existing: item);
                            if (value == 'delete') _delete(id);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Hapus'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
