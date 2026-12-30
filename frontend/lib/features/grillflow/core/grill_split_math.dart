/// Contas do "Dividir a conta": as mesmas regras de `TableCheckoutMath` (PDV Windows).
library;

const grillSplitEps = 0.005;

double grillRound(double value) => (value * 100).round() / 100;

/// Total = itens + serviço − desconto (nunca negativo).
double grillSplitTotal(double subtotal, double service, double discount) {
  final total = grillRound(subtotal + service - discount);
  return total < 0 ? 0 : total;
}

double grillSplitBalance(double total, double paid) {
  final balance = grillRound(total - paid);
  return balance < 0 ? 0 : balance;
}

/// Partes iguais, arredondadas ao centavo; a última absorve a sobra (8,00 ÷ 3 = 2,67 + 2,67 + 2,66).
List<double> grillSplitParts(double total, int parts) {
  if (parts < 1 || parts > 99) throw RangeError.range(parts, 1, 99, 'parts');
  final cents = (total * 100).round();
  var base = (cents / parts).round();
  // Total minúsculo com muitas partes: o arredondamento passaria do total.
  if (base * (parts - 1) > cents) base = cents ~/ parts;
  return [
    for (var i = 0; i < parts - 1; i++) base / 100,
    (cents - base * (parts - 1)) / 100,
  ];
}

/// Aceita "10", "10,50", "R$ 10,50" ou "10%" (percentual de [basis]). Nulo se inválido.
double? grillParseMoney(String text, {double basis = 0}) {
  var s = text.replaceAll('R\$', '').trim();
  final percent = s.endsWith('%');
  if (percent) s = s.substring(0, s.length - 1).trim();
  if (s.contains(',')) s = s.replaceAll('.', '').replaceAll(',', '.');
  final value = double.tryParse(s);
  if (value == null || !value.isFinite || value < 0) return null;
  return grillRound(percent ? basis * value / 100 : value);
}

/// Quanto de um item está sendo quitado por uma parcela.
class GrillAllocation {
  const GrillAllocation({required this.lineId, required this.name, required this.amount});

  final String lineId;
  final String name;
  final double amount;

  Map<String, dynamic> toMap() => {'lineId': lineId, 'name': name, 'amount': amount};
}

/// Distribui [amount] entre as entradas, proporcional ao valor de cada uma.
List<GrillAllocation> grillScaleAllocations(List<GrillAllocation> entries, double amount) {
  final target = grillRound(amount);
  final sum = entries.fold<double>(0, (s, e) => s + e.amount);
  if (entries.isEmpty || sum <= 0 || target <= 0) return const [];

  final result = <GrillAllocation>[];
  var given = 0.0;
  for (var i = 0; i < entries.length; i++) {
    final e = entries[i];
    final part = i == entries.length - 1
        ? grillRound(target - given)
        : grillRound(target * e.amount / sum);
    given += part;
    if (part > 0) result.add(GrillAllocation(lineId: e.lineId, name: e.name, amount: part));
  }
  return result;
}
