import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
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
    builder: (c) => AppDialog(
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
        OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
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
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return PageBody(
      title: 'Clients',
      subtitle: 'Companies you work for, with TRN and PEPPOL details for invoicing',
      onRefresh: () async => ref.invalidate(clientsProvider),
      actions: [FilledButton.icon(onPressed: () => showClientDialog(context, ref), icon: const Icon(LucideIcons.plus, size: 18), label: const Text('New client'))],
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: wide ? 360 : double.infinity,
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(LucideIcons.search, size: 16), hintText: 'Search clients', isDense: true),
              onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
            ),
          ),
        ),
        async.when(
          loading: () => const LoadingView(rows: 4),
          error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(clientsProvider)),
          data: (all) {
            final list = all.where((c) => _search.isEmpty || c.companyName.toLowerCase().contains(_search)).toList();
            if (list.isEmpty) {
              return EmptyState('Add your first client to start creating projects.',
                  title: 'No clients yet',
                  icon: LucideIcons.building2,
                  tone: BadgeTone.brand,
                  action: FilledButton.icon(onPressed: () => showClientDialog(context, ref), icon: const Icon(LucideIcons.plus, size: 18), label: const Text('New client')));
            }
            return ResponsiveGrid(minItemWidth: 300, children: [for (final c in list) _ClientCard(c)]);
          },
        ),
      ],
    );
  }
}

class _ClientCard extends ConsumerWidget {
  const _ClientCard(this.c);
  final Client c;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    Widget line(IconData icon, String? text) => text == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Icon(icon, size: 15, color: p.faint),
              const SizedBox(width: 8),
              Expanded(child: Text(text, style: context.tt.bodySmall?.copyWith(color: p.text), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
          );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(S.radius), border: Border.all(color: p.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          AppAvatar(c.companyName, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.companyName, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(c.trn == null ? 'No TRN' : 'TRN ${c.trn}', style: context.tt.bodySmall),
            ]),
          ),
          PopupMenuButton<String>(
            icon: Icon(LucideIcons.ellipsis, color: p.muted),
            onSelected: (v) async {
              if (v == 'edit') showClientDialog(context, ref, c);
              if (v == 'delete' &&
                  await confirm(context, 'Delete client', 'Delete ${c.companyName}?', destructive: true, confirmLabel: 'Delete') &&
                  context.mounted) {
                await runAction(context, () async {
                  await ref.read(apiProvider).delete('/clients/${c.id}');
                  ref.invalidate(clientsProvider);
                });
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              if (c.projectCount == 0) const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ]),
        const SizedBox(height: 8),
        line(LucideIcons.user, c.contactPerson),
        line(LucideIcons.phone, c.contactNumber),
        line(LucideIcons.mail, c.email),
        if (c.peppolId != null) line(LucideIcons.network, 'PEPPOL ${c.peppolId}'),
        const SizedBox(height: 12),
        Divider(height: 1, color: p.border),
        const SizedBox(height: 10),
        Row(children: [
          Flexible(child: StatusBadge('${c.projectCount} ${c.projectCount == 1 ? 'project' : 'projects'}', tone: c.projectCount > 0 ? BadgeTone.brand : BadgeTone.neutral)),
          const Spacer(),
          TextButton(onPressed: () => context.go('/projects?search=${Uri.encodeQueryComponent(c.companyName)}'), child: const Text('View projects')),
        ]),
      ]),
    );
  }
}
