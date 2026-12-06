import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';

/// Text field with a label above it, Polaris style.
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.required = false,
    this.keyboardType,
    this.maxLines = 1,
    this.hint,
    this.validator,
    this.obscure = false,
    this.enabled = true,
  });
  final String label;
  final TextEditingController controller;
  final bool required;
  final TextInputType? keyboardType;
  final int maxLines;
  final String? hint;
  final String? Function(String?)? validator;
  final bool obscure;
  final bool enabled;

  @override
  Widget build(BuildContext context) => _Labeled(
        label: required ? '$label *' : label,
        child: TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: obscure ? 1 : maxLines,
          minLines: 1,
          obscureText: obscure,
          enabled: enabled,
          decoration: InputDecoration(hintText: hint),
          validator: (v) {
            if (required && (v == null || v.trim().isEmpty)) return '$label is required';
            return validator?.call(v);
          },
        ),
      );
}

class MoneyField extends StatelessWidget {
  const MoneyField({super.key, required this.label, required this.controller, this.required = false, this.currency});
  final String label;
  final TextEditingController controller;
  final bool required;
  final String? currency;

  @override
  Widget build(BuildContext context) => LabeledField(
        label: currency == null ? label : '$label ($currency)',
        controller: controller,
        required: required,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: (v) {
          if (v == null || v.trim().isEmpty) return null;
          final n = parseAmount(v);
          if (n == null || n < 0) return 'Enter a valid amount';
          return null;
        },
      );
}

class _Labeled extends StatelessWidget {
  const _Labeled({required this.label, required this.child});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 4),
        child,
      ]);
}

class DropdownField<T> extends StatelessWidget {
  const DropdownField({super.key, required this.label, required this.value, required this.items, required this.onChanged, this.required = false, this.itemLabel});
  final String label;
  final T? value;
  final List<T> items;
  final ValueChanged<T?> onChanged;
  final bool required;
  final String Function(T)? itemLabel;

  @override
  Widget build(BuildContext context) => _Labeled(
        label: required ? '$label *' : label,
        child: DropdownButtonFormField<T>(
          initialValue: value,
          isExpanded: true,
          isDense: true,
          icon: const Icon(LucideIcons.chevronsUpDown, size: 16),
          borderRadius: BorderRadius.circular(10),
          items: [for (final i in items) DropdownMenuItem(value: i, child: Text(itemLabel?.call(i) ?? i.toString(), overflow: TextOverflow.ellipsis))],
          onChanged: onChanged,
          validator: (v) => required && v == null ? '$label is required' : null,
        ),
      );
}

class DateField extends StatelessWidget {
  const DateField({super.key, required this.label, required this.value, required this.onChanged, this.required = false});
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool required;

  @override
  Widget build(BuildContext context) => _Labeled(
        label: required ? '$label *' : label,
        child: FormField<DateTime>(
          initialValue: value,
          validator: (_) => required && value == null ? '$label is required' : null,
          builder: (state) => InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: value ?? DateTime.now(),
                firstDate: DateTime(2015),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                onChanged(picked);
                state.didChange(picked);
              }
            },
            child: InputDecorator(
              decoration: InputDecoration(
                errorText: state.errorText,
                suffixIcon: value != null && !required
                    ? IconButton(icon: const Icon(LucideIcons.x, size: 18), onPressed: () => onChanged(null))
                    : const Icon(LucideIcons.calendar, size: 18),
              ),
              child: Text(value == null ? 'Select date' : fmtDate(value)),
            ),
          ),
        ),
      );
}

/// Lays out form fields in two columns on wide screens and one on phones.
class FormGrid extends StatelessWidget {
  const FormGrid({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final two = c.maxWidth >= 560;
        final w = two ? (c.maxWidth - 16) / 2 : c.maxWidth;
        return Wrap(spacing: 16, runSpacing: 14, children: [for (final ch in children) SizedBox(width: ch is FullWidth ? c.maxWidth : w, child: ch)]);
      });
}

/// Marks a child of [FormGrid] to span the full width.
class FullWidth extends StatelessWidget {
  const FullWidth(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

String? emailValidator(String? v) {
  if (v == null || v.trim().isEmpty) return null;
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()) ? null : 'Enter a valid email';
}

String? nullIfEmpty(String s) => s.trim().isEmpty ? null : s.trim();
