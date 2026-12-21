import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/autoflow_providers.dart';
import '../data/models.dart';
import 'common.dart';

/// Gera (ou reaproveita) o link InfinityPay da parcela, com QR e revalidação.
class ChargeDialog extends ConsumerStatefulWidget {
  const ChargeDialog(this.installment, {super.key});
  final AutoInstallment installment;

  @override
  ConsumerState<ChargeDialog> createState() => _ChargeDialogState();
}

class _ChargeDialogState extends ConsumerState<ChargeDialog> {
  String? _url;
  String? _error;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _create();
  }

  Future<void> _create() async {
    try {
      final res = asJson(await ref
          .read(autoflowApiProvider)
          .action('infinityPay:createCharge', {'installmentId': widget.installment.id}));
      if (mounted) setState(() => _url = res['checkoutUrl'] as String?);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    }
  }

  Future<void> _refresh() async {
    setState(() => _checking = true);
    final api = ref.read(autoflowApiProvider);
    await guard(context, () async {
      final res = asJson(await api.action('autoflow:refreshPayment', {'installmentId': widget.installment.id}));
      if (!mounted) return;
      if (res['paid'] == true) {
        api.refresh();
        showMessage(context, 'Pagamento confirmado.');
        Navigator.pop(context);
      } else {
        showMessage(context, 'Pagamento ainda não identificado.');
      }
    });
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final url = _url;
    return AlertDialog(
      title: Text('${widget.installment.label} · ${formatCurrency(widget.installment.expectedAmount)}'),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null)
              Text(_error!, textAlign: TextAlign.center)
            else if (url == null)
              const CircularProgressIndicator()
            else ...[
              Container(color: Colors.white, padding: const EdgeInsets.all(8), child: QrImageView(data: url, size: 220)),
              const SizedBox(height: 8),
              const Text('O cliente paga com Pix ou cartão por este link.', textAlign: TextAlign.center),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: url));
                  if (context.mounted) showMessage(context, 'Link copiado.');
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copiar link'),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
        if (url != null) FilledButton(onPressed: _checking ? null : _refresh, child: const Text('Verificar pagamento')),
      ],
    );
  }
}
