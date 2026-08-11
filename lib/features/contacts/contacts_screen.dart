import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;

import '../../core/models/trusted_contact.dart';
import '../../core/repositories/contacts_repository.dart';
import '../../core/theme/app_theme.dart';

class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key, required this.repo});

  final ContactsRepository repo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Trusted Contacts'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => _AddTrustedContactScreen(repo: repo),
            ),
          );
        },
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add Contact'),
      ),
      body: StreamBuilder<List<TrustedContact>>(
        stream: repo.watch(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'Could not load contacts.',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final contacts = snapshot.data ?? const <TrustedContact>[];

          if (contacts.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.group_add_rounded,
                      size: 64,
                      color: AppTheme.brandPink,
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Build your safety circle',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Add people you trust so Suraksha can notify them during an SOS.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => _AddTrustedContactScreen(repo: repo),
                          ),
                        );
                      },
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: const Text('Add your first contact'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            itemCount: contacts.length,
            onReorder: (oldIndex, newIndex) async {
              final list = [...contacts];
              if (newIndex > oldIndex) newIndex--;
              final item = list.removeAt(oldIndex);
              list.insert(newIndex, item);
              await repo.reorder(list);
            },
            itemBuilder: (context, index) {
              final contact = contacts[index];
              final trimmed = contact.name.trim();
              final initial = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();

              return Card(
                key: ValueKey(contact.id),
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.brandPurple,
                    child: Text(
                      initial,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  title: Text(contact.name),
                  subtitle: Text(
                    '${contact.phone}\n${index == 0 ? 'Primary emergency contact' : 'Priority ${index + 1}'}',
                  ),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () async {
                          await repo.remove(contact.id);
                        },
                      ),
                      const Icon(Icons.drag_indicator_rounded),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _AddTrustedContactScreen extends StatefulWidget {
  const _AddTrustedContactScreen({required this.repo});

  final ContactsRepository repo;

  @override
  State<_AddTrustedContactScreen> createState() =>
      _AddTrustedContactScreenState();
}

class _AddTrustedContactScreenState extends State<_AddTrustedContactScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickFromPhonebook() async {
    if (_saving) return;

    final allowed = await fc.FlutterContacts.requestPermission();
    if (!allowed) return;

    final picked = await fc.FlutterContacts.openExternalPick();
    if (picked == null || picked.phones.isEmpty) return;

    final phone = picked.phones.first.number.trim();
    if (phone.isEmpty) return;

    final name =
        picked.displayName.trim().isEmpty ? 'Contact' : picked.displayName.trim();

    setState(() => _saving = true);

    await widget.repo.add(
      TrustedContact(id: '', name: name, phone: phone),
    );

    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _saveManual() async {
    if (_saving) return;

    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a phone number first.')),
      );
      return;
    }

    final rawName = _nameController.text.trim();
    final name = rawName.isEmpty ? 'Contact' : rawName;

    setState(() => _saving = true);

    await widget.repo.add(
      TrustedContact(id: '', name: name, phone: phone),
    );

    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Add Trusted Contact'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          OutlinedButton.icon(
            onPressed: _saving ? null : _pickFromPhonebook,
            icon: const Icon(Icons.contacts_rounded),
            label: const Text('Choose from phone contacts'),
          ),
          const SizedBox(height: 24),
          const Text(
            'OR ENTER MANUALLY',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _nameController,
            enabled: !_saving,
            decoration: const InputDecoration(
              labelText: 'Name',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _phoneController,
            enabled: !_saving,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Phone number',
              hintText: '+91 98765 43210',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: _saving ? null : _saveManual,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: Text(_saving ? 'Saving...' : 'Save Trusted Contact'),
          ),
        ],
      ),
    );
  }
}
