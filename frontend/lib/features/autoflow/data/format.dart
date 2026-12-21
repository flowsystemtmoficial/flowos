import 'package:intl/intl.dart';

final _brl = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

String formatCurrency(num value) => _brl.format(value);

/// Aceita "1.234,56", "1234,56", "1234.56" e "1.234".
num? parseMoney(String text) {
  var value = text.replaceAll('R\$', '').replaceAll(RegExp(r'\s'), '');
  if (value.isEmpty) return null;
  if (value.contains(',')) {
    value = value.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(value)) {
    value = value.replaceAll('.', '');
  }
  return num.tryParse(value);
}

/// Valor para preencher um campo de texto.
String moneyInput(num? value) => value == null ? '' : value.toStringAsFixed(2).replaceAll('.', ',');

/// Datas da API são 'AAAA-MM-DD'.
String formatDate(String? iso) {
  if (iso == null || iso.length < 10) return '—';
  return '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(0, 4)}';
}

String isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// Soma meses mantendo o dia; se o mês não tiver o dia, usa o último (igual ao servidor).
String addMonths(String iso, int months) {
  final date = DateTime.parse(iso);
  final lastDay = DateTime.utc(date.year, date.month + months + 1, 0).day;
  return isoDate(DateTime.utc(date.year, date.month + months, date.day > lastDay ? lastDay : date.day));
}
