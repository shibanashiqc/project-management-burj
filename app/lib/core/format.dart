import 'package:intl/intl.dart';

final _date = DateFormat('d MMM yyyy');
final _dateTime = DateFormat('d MMM yyyy, h:mm a');
final _apiDate = DateFormat('yyyy-MM-dd');

String fmtDate(DateTime? d) => d == null ? '—' : _date.format(d);
String fmtDateTime(DateTime? d) => d == null ? '—' : _dateTime.format(d);
String apiDate(DateTime d) => _apiDate.format(d);

String fmtMoney(num? v, String currency) {
  if (v == null) return '—';
  return '$currency ${NumberFormat('#,##0.00').format(v)}';
}

String fmtSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Parses a user-typed amount like "1,250.50". Returns null when invalid.
double? parseAmount(String? s) {
  if (s == null) return null;
  final t = s.replaceAll(',', '').trim();
  if (t.isEmpty) return null;
  return double.tryParse(t);
}
