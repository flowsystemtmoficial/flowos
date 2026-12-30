import 'package:flow_os/features/grillflow/core/grill_split_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('divide em partes iguais e a última absorve a sobra', () {
    expect(grillSplitParts(8, 3), [2.67, 2.67, 2.66]);
    expect(grillSplitParts(100, 3), [33.33, 33.33, 33.34]);
    expect(grillSplitParts(0.02, 3).fold<double>(0, (s, v) => s + v), closeTo(0.02, 0.001));
  });

  test('total e saldo nunca ficam negativos', () {
    expect(grillSplitTotal(50, 5, 100), 0);
    expect(grillSplitBalance(50, 60), 0);
  });

  test('lê valor em reais ou percentual', () {
    expect(grillParseMoney('R\$ 1.234,50'), 1234.5);
    expect(grillParseMoney('10%', basis: 80), 8);
    expect(grillParseMoney('abc'), isNull);
    expect(grillParseMoney('-1'), isNull);
  });

  test('rateia o valor entre os itens sem passar do total', () {
    final parts = grillScaleAllocations(const [
      GrillAllocation(lineId: 'a', name: 'A', amount: 10),
      GrillAllocation(lineId: 'b', name: 'B', amount: 20),
    ], 10);
    expect(parts.map((p) => p.amount), [3.33, 6.67]);
  });
}
