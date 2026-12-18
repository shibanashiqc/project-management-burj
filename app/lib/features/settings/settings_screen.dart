import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/form_fields.dart';
import '../auth/auth_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return PageBody(
      title: 'Settings',
      subtitle: 'Company preferences, appearance and your account',
      children: [
        SectionCard(
          title: 'Appearance',
          icon: LucideIcons.palette,
          child: Row(children: [
            Expanded(child: Text('Theme', style: Theme.of(context).textTheme.titleSmall)),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.light, icon: Icon(LucideIcons.sun, size: 18), label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, icon: Icon(LucideIcons.moon, size: 18), label: Text('Dark')),
                ButtonSegment(value: ThemeMode.system, icon: Icon(LucideIcons.sunMoon, size: 18), label: Text('Auto')),
              ],
              selected: {ref.watch(themeModeProvider)},
              onSelectionChanged: (v) => ref.read(themeModeProvider.notifier).set(v.first),
            ),
          ]),
        ),
        if (user.role == Role.admin) const _CompanySettings(),
        const _ChangePassword(),
        SectionCard(
          title: 'This device',
          icon: LucideIcons.monitorSmartphone,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            InfoRow('Signed in as', '${user.name} (${user.role.label})'),
            InfoRow('Server', ref.watch(serverUrlProvider)),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(onPressed: () => ref.read(authControllerProvider.notifier).logout(), icon: const Icon(LucideIcons.logOut, size: 18), label: const Text('Sign out'))),
          ]),
        ),
      ],
    );
  }
}

class _CompanySettings extends ConsumerStatefulWidget {
  const _CompanySettings();
  @override
  ConsumerState<_CompanySettings> createState() => _CompanySettingsState();
}

class _CompanySettingsState extends ConsumerState<_CompanySettings> {
  final _form = GlobalKey<FormState>();
  final c = {for (final k in ['companyName', 'companyAddress', 'companyTrn', 'currency', 'vatRate', 'startingSoonDays', 'deadlineWarningDays', 'invoicePendingDays', 'paymentDueDays', 'retentionWarningDays', 'autoArchiveAfterDays']) k: TextEditingController()};
  bool _loaded = false;

  @override
  void dispose() {
    for (final x in c.values) {
      x.dispose();
    }
    super.dispose();
  }

  static const _numeric = {'vatRate', 'startingSoonDays', 'deadlineWarningDays', 'invoicePendingDays', 'paymentDueDays', 'retentionWarningDays', 'autoArchiveAfterDays'};

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(settingsProvider);
    return async.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(e),
      data: (s) {
        if (!_loaded) {
          _loaded = true;
          for (final e in c.entries) {
            final v = s.json[e.key];
            e.value.text = v == null ? '' : '$v';
          }
        }
        String? numV(String? v) => num.tryParse(v ?? '') == null ? 'Enter a number' : null;
        return Form(
          key: _form,
          child: SectionCard(
            title: 'Company settings',
            subtitle: 'Only the Main Admin can change these',
            icon: LucideIcons.building2,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FormGrid(children: [
                LabeledField(label: 'Company name', controller: c['companyName']!, required: true),
                LabeledField(label: 'Company TRN', controller: c['companyTrn']!),
                FullWidth(LabeledField(label: 'Company address', controller: c['companyAddress']!, maxLines: 2)),
                LabeledField(label: 'Currency code', controller: c['currency']!, required: true, hint: 'AED', validator: (v) => v != null && v.trim().length == 3 ? null : 'Use a 3-letter code, e.g. AED'),
                LabeledField(label: 'Default VAT %', controller: c['vatRate']!, required: true, keyboardType: TextInputType.number, validator: numV),
              ]),
              const SizedBox(height: 16),
              Text('Alert timings (days)', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              FormGrid(children: [
                LabeledField(label: 'Project starting soon', controller: c['startingSoonDays']!, keyboardType: TextInputType.number, validator: numV),
                LabeledField(label: 'Deadline approaching', controller: c['deadlineWarningDays']!, keyboardType: TextInputType.number, validator: numV),
                LabeledField(label: 'Invoice pending after completion', controller: c['invoicePendingDays']!, keyboardType: TextInputType.number, validator: numV),
                LabeledField(label: 'Payment due reminder', controller: c['paymentDueDays']!, keyboardType: TextInputType.number, validator: numV),
                LabeledField(label: 'Retention reminder', controller: c['retentionWarningDays']!, keyboardType: TextInputType.number, validator: numV),
                LabeledField(label: 'Archive closed projects after', controller: c['autoArchiveAfterDays']!, keyboardType: TextInputType.number, validator: numV),
              ]),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () async {
                    if (!_form.currentState!.validate()) return;
                    final body = <String, dynamic>{
                      for (final e in c.entries)
                        if (_numeric.contains(e.key)) e.key: num.parse(e.value.text) else e.key: e.value.text.trim(),
                    };
                    await runAction(context, () async {
                      await ref.read(apiProvider).patch('/settings', body);
                      ref.invalidate(settingsProvider);
                    }, success: 'Settings saved');
                  },
                  child: const Text('Save settings'),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

class _ChangePassword extends ConsumerStatefulWidget {
  const _ChangePassword();
  @override
  ConsumerState<_ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends ConsumerState<_ChangePassword> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController(), _next = TextEditingController(), _confirm = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: SectionCard(
          title: 'Change password',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FormGrid(children: [
              FullWidth(LabeledField(label: 'Current password', controller: _current, required: true, obscure: true)),
              LabeledField(label: 'New password', controller: _next, required: true, obscure: true, validator: (v) => (v ?? '').length < 8 ? 'At least 8 characters' : null),
              LabeledField(label: 'Confirm new password', controller: _confirm, required: true, obscure: true, validator: (v) => v != _next.text ? 'Passwords do not match' : null),
            ]),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () async {
                  if (!_form.currentState!.validate()) return;
                  final ok = await runAction(context, () => ref.read(apiProvider).post('/auth/change-password', {'currentPassword': _current.text, 'newPassword': _next.text}), success: 'Password changed');
                  if (ok) {
                    _current.clear();
                    _next.clear();
                    _confirm.clear();
                  }
                },
                child: const Text('Update password'),
              ),
            ),
          ]),
        ),
      );
}
