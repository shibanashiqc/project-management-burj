import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/form_fields.dart';

/// Team: users who sign in and employees who are assigned to projects.
class UsersScreen extends ConsumerWidget {
  const UsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final isAdmin = me.role == Role.admin;
    final async = ref.watch(usersProvider);
    return PageBody(
      title: 'Team',
      subtitle: isAdmin ? 'Add sign-in users and site employees' : 'Only the Main Admin can add or change users',
      onRefresh: () async => ref.invalidate(usersProvider),
      actions: [if (isAdmin) FilledButton.icon(onPressed: () => _edit(context, ref, null), icon: const Icon(LucideIcons.userPlus, size: 18), label: const Text('Add person'))],
      children: [
        async.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(usersProvider)),
          data: (users) => Column(children: [
            for (final role in Role.values)
              if (users.any((u) => u.role == role))
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: SectionCard(
                    title: role == Role.employee ? 'Employees (no sign-in)' : role.label,
                    icon: switch (role) {
                      Role.admin => LucideIcons.shieldCheck,
                      Role.manager => LucideIcons.userCog,
                      Role.supervisor => LucideIcons.hardHat,
                      Role.accounts => LucideIcons.landmark,
                      Role.employee => LucideIcons.users,
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Column(children: [
                      for (final u in users.where((u) => u.role == role))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: AppAvatar(u.name.isEmpty ? '?' : u.name, size: 38),
                          title: Text(u.name, style: Theme.of(context).textTheme.titleSmall),
                          subtitle: Text([u.designation, u.email, u.phone].whereType<String>().join(' · ')),
                          trailing: isAdmin && u.id != me.id
                              ? PopupMenuButton<String>(
                                  onSelected: (v) async {
                                    if (v == 'edit') _edit(context, ref, u);
                                    if (v == 'deactivate' &&
                                        await confirm(context, 'Deactivate ${u.name}', 'They will no longer be able to sign in or be assigned. Their history is kept.', confirmLabel: 'Deactivate', destructive: true) &&
                                        context.mounted) {
                                      await runAction(context, () async {
                                        await ref.read(apiProvider).delete('/users/${u.id}');
                                        ref.invalidate(usersProvider);
                                      }, success: '${u.name} deactivated');
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                                    PopupMenuItem(value: 'deactivate', child: Text('Deactivate')),
                                  ],
                                )
                              : null,
                        ),
                    ]),
                  ),
                ),
          ]),
        ),
      ],
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, AppUser? u) async {
    final form = GlobalKey<FormState>();
    final name = TextEditingController(text: u?.name), email = TextEditingController(text: u?.email);
    final phone = TextEditingController(text: u?.phone), designation = TextEditingController(text: u?.designation);
    final password = TextEditingController();
    Role role = u?.role ?? Role.employee;

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AppDialog(
          title: Text(u == null ? 'Add person' : 'Edit ${u.name}'),
          content: SizedBox(
            width: 520,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: FormGrid(children: [
                  FullWidth(DropdownField<Role>(label: 'Role', required: true, value: role, items: Role.values, itemLabel: (r) => r.label, onChanged: (v) => set(() => role = v ?? role))),
                  LabeledField(label: 'Full name', controller: name, required: true),
                  LabeledField(label: 'Designation', controller: designation, hint: 'e.g. Fabricator, Foreman'),
                  LabeledField(label: 'Phone', controller: phone, keyboardType: TextInputType.phone),
                  LabeledField(label: 'Email', controller: email, required: role.canLogin, keyboardType: TextInputType.emailAddress, validator: emailValidator),
                  if (role.canLogin)
                    FullWidth(LabeledField(
                      label: u == null ? 'Password' : 'New password (leave blank to keep)',
                      controller: password,
                      required: u == null,
                      obscure: true,
                      validator: (v) => v != null && v.isNotEmpty && v.length < 8 ? 'At least 8 characters' : null,
                    )),
                  if (!role.canLogin) const FullWidth(Text('Employees do not sign in. Supervisors update their work.')),
                ]),
              ),
            ),
          ),
          actions: [
            OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => form.currentState!.validate() ? Navigator.pop(c, true) : null, child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final body = {
      'name': name.text.trim(),
      'role': role.api,
      'designation': nullIfEmpty(designation.text),
      'phone': nullIfEmpty(phone.text),
      'email': nullIfEmpty(email.text),
      if (password.text.isNotEmpty) 'password': password.text,
    };
    await runAction(context, () async {
      final api = ref.read(apiProvider);
      if (u == null) {
        await api.post('/users', body..removeWhere((k, v) => v == null));
      } else {
        await api.patch('/users/${u.id}', body);
      }
      ref.invalidate(usersProvider);
    }, success: 'Saved');
  }
}
