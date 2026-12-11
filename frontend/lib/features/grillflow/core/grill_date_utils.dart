import 'package:intl/intl.dart';

/// Converte timestamps vindos do servidor (UTC/epoch/ISO) para horário local.
DateTime? parseGrillServerDate(dynamic value) {
  if (value == null) return null;
  if (value is int) {
    return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true).toLocal();
  }
  if (value is num) {
    return DateTime.fromMillisecondsSinceEpoch(value.toInt(), isUtc: true).toLocal();
  }

  final raw = value.toString().trim();
  if (raw.isEmpty) return null;

  final parsed = DateTime.parse(raw);
  return parsed.isUtc ? parsed.toLocal() : parsed;
}

String formatGrillDateTime(DateTime? value, {String pattern = 'HH:mm - dd/MM/yyyy'}) {
  if (value == null) return '—';
  return DateFormat(pattern).format(value);
}

String formatGrillTime(DateTime? value) {
  if (value == null) return '—';
  return DateFormat('HH:mm').format(value);
}
