/// Formatação tipográfica dos cupons GrillFlow (mesma lógica do desktop / PrintAgent).
class GrillReceiptFormatters {
  GrillReceiptFormatters._();

  static const int width = 42;

  static List<String> kitchenTicket({
    required int tableNumber,
    required List<({String name, int qty, String? obs})> items,
    String? waiterName,
    int? pedidoNumero,
    DateTime? at,
  }) {
    final now = at ?? DateTime.now();
    final stamp =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final header = pedidoNumero != null
        ? 'MESA $tableNumber  PEDIDO #$pedidoNumero'
        : 'MESA $tableNumber';
    final lines = <String>[
      '*** COZINHA ***',
      header,
      if (waiterName != null && waiterName.trim().isNotEmpty) 'Garçom: ${waiterName.trim()}',
      stamp,
      '-' * 32,
    ];
    for (final item in items) {
      lines.add('${item.qty}x  ${item.name}');
      if (item.obs != null && item.obs!.trim().isNotEmpty) {
        lines.add('   obs: ${item.obs!.trim()}');
      }
    }
    lines.add('-' * 32);
    return lines;
  }

  static List<String> consumptionReceipt({
    required String storeName,
    required int tableNumber,
    required List<({String name, int qty, double unitPrice})> items,
    String? waiterName,
    String? customerName,
    DateTime? openedAt,
    DateTime? closedAt,
    int guestCount = 2,
    double serviceFee = 0,
    double discount = 0,
    String? paymentMethodName,
  }) {
    final closed = closedAt ?? DateTime.now();
    final opened = openedAt ?? closed.subtract(const Duration(hours: 1, minutes: 12));
    final subtotal = items.fold<double>(0, (s, i) => s + i.qty * i.unitPrice);
    final total = (subtotal + serviceFee - discount).clamp(0, double.infinity);
    final guests = guestCount < 1 ? 1 : guestCount;
    final perPerson = total / guests;
    final stay = closed.difference(opened);
    final tag = _taglines[(_hash(tableNumber, closed.minute)).abs() % _taglines.length];

    final lines = <String>[
      _center('  )   )  '),
      _center(' (   (   '),
      _center('  )   )  '),
      _center('~~~~~~~~~~~'),
      _center('★ CRONICA DA BRASA ★'),
      _center(_truncate(storeName.toUpperCase(), width)),
      _rule('─'),
      _center('RELATORIO DE CONSUMO'),
      _center('Mesa ${tableNumber.toString().padLeft(2, '0')}'),
      _rule('─'),
      _kv('Abertura', _fmtDateTime(opened)),
      _kv('Fechamento', _fmtDateTime(closed)),
      _kv('Permanencia', _fmtStay(stay)),
      if (waiterName != null && waiterName.trim().isNotEmpty) _kv('Atendente', waiterName.trim()),
      if (customerName != null && customerName.trim().isNotEmpty) _kv('Cliente', customerName.trim()),
      _kv('Pessoas', '$guests'),
      _rule('═'),
      _padCols('ITEM', 'QTD', 'VL UN', 'TOTAL'),
      _rule('─'),
    ];

    if (items.isEmpty) {
      lines.add(_center('(nenhum item lancado)'));
    } else {
      for (final item in items) {
        final lineTotal = item.qty * item.unitPrice;
        lines.add(_padCols(
          _truncate(item.name, 18),
          '${item.qty}',
          _money(item.unitPrice),
          _money(lineTotal),
        ));
      }
    }

    lines.addAll([
      _rule('─'),
      _kv('Subtotal', _money(subtotal)),
      if (serviceFee > 0) _kv('Taxa de servico', _money(serviceFee)),
      if (discount > 0) _kv('Desconto', '-${_money(discount)}'),
      _rule('═'),
      _kv('TOTAL', _money(total.toDouble()), boldLabel: true),
      _kv('Por pessoa ($guests)', _money(perPerson)),
      if (paymentMethodName != null && paymentMethodName.trim().isNotEmpty)
        _kv('Pagamento', paymentMethodName.trim()),
      _rule('─'),
      _center('"""'),
      ..._wrap(tag, width - 4).map(_center),
      _center('"""'),
      _rule('─'),
      _center('*** NAO E DOCUMENTO FISCAL ***'),
      _center('Cupom de cortesia ao cliente'),
      _center('Sem valor fiscal / tributario'),
      _rule('─'),
      _center('Obrigado pela visita!'),
      _center('A brasa continua acesa.'),
      '',
      _center(
        '#${tableNumber.toString().padLeft(2, '0')} · '
        '${closed.hour.toString().padLeft(2, '0')}'
        '${closed.minute.toString().padLeft(2, '0')}'
        '${closed.second.toString().padLeft(2, '0')}',
      ),
    ]);
    return lines;
  }

  /// Exemplo realista para prévia nas Preferências.
  static List<String> sampleKitchen({String storeWaiter = 'João'}) => kitchenTicket(
        tableNumber: 5,
        waiterName: storeWaiter,
        pedidoNumero: 2,
        items: const [
          (name: 'Picanha (porção)', qty: 1, obs: 'ao ponto'),
          (name: 'Farofa bacon', qty: 1, obs: null),
          (name: 'Água sem gás', qty: 2, obs: null),
        ],
      );

  static List<String> sampleConsumption({String storeName = 'GrillFlow'}) => consumptionReceipt(
        storeName: storeName,
        tableNumber: 5,
        waiterName: 'João',
        customerName: 'Mesa família',
        guestCount: 2,
        serviceFee: 12.50,
        discount: 5.00,
        paymentMethodName: 'PIX',
        items: const [
          (name: 'Picanha (porção)', qty: 1, unitPrice: 89.90),
          (name: 'Farofa bacon', qty: 1, unitPrice: 18.00),
          (name: 'Água sem gás', qty: 2, unitPrice: 6.00),
        ],
      );

  static const _taglines = [
    'A brasa apaga. O sabor, nunca.',
    'Voce nao pediu comida — pediu uma historia.',
    'Volte: a grelha ja sente a sua falta.',
    'Fogo, ferro e boa companhia.',
    'Hoje a noite teve cheiro de espeto.',
    'Obrigado por aquecer nossa casa.',
  ];

  static int _hash(int a, int b) => Object.hash(a, b);

  static String _money(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

  static String _fmtDateTime(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} '
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  static String _fmtStay(Duration span) {
    if (span.inSeconds < 60) return 'menos de 1 min';
    if (span.inHours < 1) return '${span.inMinutes} min';
    return '${span.inHours}h ${(span.inMinutes % 60).toString().padLeft(2, '0')}min';
  }

  static String _rule(String c) => c * width;

  static String _truncate(String text, int max) {
    if (text.length <= max) return text;
    if (max <= 1) return text.substring(0, max);
    return '${text.substring(0, max - 1)}.';
  }

  static String _center(String text) {
    final t = _truncate(text, width);
    if (t.length >= width) return t;
    final pad = (width - t.length) ~/ 2;
    return t.padLeft(pad + t.length).padRight(width);
  }

  static String _kv(String key, String value, {bool boldLabel = false}) {
    var left = boldLabel ? key.toUpperCase() : key;
    left = _truncate(left, width - value.length - 1);
    var dots = width - left.length - value.length;
    if (dots < 1) dots = 1;
    return '$left${'.' * dots}$value';
  }

  static String _padCols(String a, String b, String c, String d) {
    final colA = _truncate(a.padRight(18), 18);
    final colB = b.padLeft(3);
    final colC = c.padLeft(8);
    final colD = d.padLeft(9);
    return '$colA $colB $colC$colD';
  }

  static List<String> _wrap(String text, int max) {
    if (text.length <= max) return [text];
    final out = <String>[];
    var rest = text;
    while (rest.length > max) {
      out.add(rest.substring(0, max));
      rest = rest.substring(max);
    }
    if (rest.isNotEmpty) out.add(rest);
    return out;
  }
}
