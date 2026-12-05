import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/form_fields.dart';

/// Opens the client form. Returns the saved client.
Future<Client?> showClientDialog(BuildContext context, WidgetRef ref, [Client? existing]) async {
  final form = GlobalKey<FormState>();
  TextEditingController t(String? v) => TextEditingController(text: v);
  final name = t(existing?.companyName), address = t(existing?.address), trn = t(existing?.trn), peppol = t(existing?.peppolId);
  final person = t(existing?.contactPerson), phone = t(existing?.contactNumber), email = t(existing?.email);

  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(existing == null ? 'New client' : 'Edit client'),
      content: SizedBox(
        width: 560,
        child: Form(
          key: form,
          child: SingleChildScrollView(
            child: FormGrid(children: [
              FullWidth(LabeledField(label: 'Client / company name', controller: name, required: true)),
              FullWidth(LabeledField(label: 'Company address', controller: address, maxLines: 2)),
              LabeledField(
                label: 'Company TRN',
                controller: trn,
                keyboardType: TextInputType.number,
                validator: (v) => v == null || v.isEmpty || RegExp(r'^\d{15}$').hasMatch(v.trim()) ? null : 'TRN is 15 digits',
              ),
              LabeledField(label: 'ASP / PEPPOL endpoint ID', controller: peppol),
              LabeledField(label: 'Contact person', controller: person),
              LabeledField(label: 'Contact number', controller: phone, keyboardType: TextInputType.phone),
              FullWidth(LabeledField(label: 'Email address', controller: email, keyboardType: TextInputType.emailAddress, validator: emailValidator)),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => form.currentState!.validate() ? Navigator.pop(c, true) : null, child: const Text('Save')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return null;
  Client? saved;
  final body = {
    'companyName': name.text.trim(),
    'address': nullIfEmpty(address.text),
    'trn': nullIfEmpty(trn.text),
    'peppolId': nullIfEmpty(peppol.text),
    'contactPerson': nullIfEmpty(person.text),
    'contactNumber': nullIfEmpty(phone.text),
    'email': nullIfEmpty(email.text),
  };
  await runAction(context, () async {
    final api = ref.read(apiProvider);
    final res = existing == null
        ? await api.post<Map<String, dynamic>>('/clients', body..removeWhere((k, v) => v == null))
        : await api.patch<Map<String, dynamic>>('/clients/${existing.id}', body);
    saved = Client.fromJson(res);
    ref.invalidate(clientsProvider);
  }, success: 'Client saved');
  return saved;
}

class ClientsScreen extends ConsumerStatefulWidget {
  const ClientsScreen({super.key});
  @override
  ConsumerState<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends ConsumerState<ClientsScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(clientsProvider);
    return PageBody(
      title: 'Clients',
      onRefresh: () async => ref.invalidate(clientsProvider),
      actions: [FilledButton.icon(onPressed: () => showClientDialog(context, ref), icon: const Icon(Icons.add, size: 18), label: const Text('New client'))],
      children: [
        Card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Search clients'),
                onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
              ),
            ),
            const Divider(height: 1),
            async.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(clientsProvider)),
              data: (all) {
                final list = all.where((c) => _search.isEmpty || c.companyName.toLowerCase().contains(_search)).toList();
                if (list.isEmpty) return const EmptyState('No clients yet', icon: Icons.business_outlined);
                return Column(children: [
                  for (final (i, c) in list.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      title: Text(c.companyName),
                      subtitle: Text([if (c.trn != null) 'TRN ${c.trn}', c.contactPerson, c.contactNumber, c.email].whereType<String>().join(' · ')),
                      trailing: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
                        TextButton(onPressed: () => context.go('/projects'), child: Text('${c.projectCount} projects')),
                        IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined, size: 18), onPressed: () => showClientDialog(context, ref, c)),
                        if (c.projectCount == 0)
                          IconButton(
                            tooltip: 'Delete',
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () async {
                              if (await confirm(context, 'Delete client', 'Delete ${c.companyName}?', destructive: true, confirmLabel: 'Delete') && context.mounted) {
                                await runAction(context, () async {
                                  await ref.read(apiProvider).delete('/clients/${c.id}');
                                  ref.invalidate(clientsProvider);
                                });
                              }
                            },
                          ),
                      ]),
                    ),
                  ],
                ]);
              },
            ),
          ]),
        ),
      ],
    );
  }
}
