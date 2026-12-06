import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/form_fields.dart';
import 'auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(_email.text, _password.text);
    } catch (e) {
      setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDemoRole() async {
    const roles = [
      ('ADMIN', 'Main Admin', 'Everything, including team and company settings', LucideIcons.shieldCheck),
      ('MANAGER', 'Project Manager', 'Clients, projects, assignments and closing', LucideIcons.briefcase),
      ('SUPERVISOR', 'Site Supervisor', 'Own sites: daily reports, photos, snags', LucideIcons.hardHat),
      ('ACCOUNTS', 'Accounts', 'Invoices, payments, expenses and profit', LucideIcons.receiptText),
    ];
    final role = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Explore the demo', style: c.tt.titleLarge),
            const SizedBox(height: 4),
            Text('Pick a login type. You will see sample projects, invoices and alerts. Nothing is sent to a server.', style: c.tt.bodySmall),
            const SizedBox(height: 14),
            for (final (api, label, desc, icon) in roles)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: c.pal.surface,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: c.pal.border)),
                  child: InkWell(
                    key: Key('demo-$api'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.pop(c, api),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        IconBadge(icon, tone: BadgeTone.info, size: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(label, style: c.tt.titleSmall),
                            Text(desc, style: c.tt.bodySmall),
                          ]),
                        ),
                        Icon(LucideIcons.chevronRight, size: 18, color: c.pal.faint),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
    if (role != null) ref.read(authControllerProvider.notifier).startDemo(role);
  }

  Future<void> _editServer() async {
    final ctrl = TextEditingController(text: ref.read(serverUrlProvider));
    final url = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Server address'),
        content: SizedBox(
          width: 400,
          child: LabeledField(label: 'API URL', controller: ctrl, hint: 'https://pm.yourcompany.com'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text), child: const Text('Save')),
        ],
      ),
    );
    if (url != null && url.trim().isNotEmpty) await ref.read(serverUrlProvider.notifier).set(url);
  }

  Widget _buildForm(BuildContext context) {
    final p = context.pal;
    return Form(
      key: _form,
      child: AutofillGroup(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Welcome back', style: context.tt.headlineMedium),
          const SizedBox(height: 6),
          Text('Sign in to your workspace to continue', style: context.tt.bodyMedium?.copyWith(color: p.muted)),
          const SizedBox(height: 28),
          LabeledField(label: 'Email', controller: _email, required: true, keyboardType: TextInputType.emailAddress, validator: emailValidator, hint: 'you@company.com'),
          const SizedBox(height: 16),
          LabeledField(label: 'Password', controller: _password, required: true, obscure: true),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _error == null
                ? const SizedBox(width: double.infinity)
                : Container(
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: p.dangerSoft, borderRadius: BorderRadius.circular(10)),
                    child: Row(children: [
                      Icon(LucideIcons.circleAlert, size: 18, color: p.danger),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_error!, style: TextStyle(color: p.danger, fontWeight: FontWeight.w500))),
                    ]),
                  ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('login-button'),
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: p.onBrand))
                  : const Text('Sign in'),
            ),
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: Divider(color: p.border)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('or', style: context.tt.bodySmall)),
            Expanded(child: Divider(color: p.border)),
          ]),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('demo-button'),
              onPressed: _pickDemoRole,
              icon: const Icon(LucideIcons.flaskConical, size: 16),
              label: const Text('Explore demo, no server needed'),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              onPressed: _editServer,
              icon: Icon(LucideIcons.server, size: 16, color: p.muted),
              label: Text('Server: ${ref.watch(serverUrlProvider)}', overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final w = MediaQuery.sizeOf(context).width;
    const gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF09090B), Color(0xFF0B1630), Color(0xFF0E2350)],
    );

    if (w >= 900) {
      return Scaffold(
        backgroundColor: p.surface,
        body: Row(children: [
          Expanded(
            flex: 5,
            child: Container(
              decoration: const BoxDecoration(gradient: gradient),
              padding: const EdgeInsets.all(56),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const BrandMark(size: 40),
                  const SizedBox(width: 12),
                  Text('Burj Project Manager', style: context.tt.titleLarge?.copyWith(color: Colors.white)),
                ]),
                const Spacer(),
                Text('Every site, every task,\nevery dirham. In one place.',
                    style: context.tt.displaySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700, height: 1.15)),
                const SizedBox(height: 16),
                Text('Plan projects, assign crews, log daily progress and get paid on time.',
                    style: context.tt.titleMedium?.copyWith(color: Colors.white.withValues(alpha: 0.75), fontWeight: FontWeight.w400)),
                const SizedBox(height: 40),
                for (final (icon, text) in const [
                  (LucideIcons.chartLine, 'Live dashboards for progress, cash flow and profit'),
                  (LucideIcons.camera, 'Site photos, daily reports and snag lists'),
                  (LucideIcons.receiptText, 'VAT invoices, payments and automatic reminders'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                        child: Icon(icon, size: 18, color: Colors.white),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 15))),
                    ]),
                  ),
                const Spacer(),
                Text('© ${DateTime.now().year} Burj Sydney', style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13)),
              ]),
            ),
          ),
          Expanded(
            flex: 4,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(40),
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 380), child: _buildForm(context)),
              ),
            ),
          ),
        ]),
      );
    }

    // Mobile: gradient header with the form on a rounded white sheet that
    // runs to the bottom of the screen.
    return Scaffold(
      backgroundColor: p.surface,
      body: Stack(children: [
        Container(height: MediaQuery.sizeOf(context).height * 0.5, decoration: const BoxDecoration(gradient: gradient)),
        SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: IntrinsicHeight(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 36, 28, 32),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const BrandMark(size: 48),
                        const SizedBox(height: 20),
                        Text('Burj Project\nManager', style: context.tt.headlineLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w700, height: 1.1)),
                        const SizedBox(height: 8),
                        Text('Your sites, crews and invoices in your pocket.', style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 15)),
                      ]),
                    ),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(color: p.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
                        padding: EdgeInsets.fromLTRB(24, 28, 24, 24 + MediaQuery.paddingOf(context).bottom),
                        child: _buildForm(context),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
