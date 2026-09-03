import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import '../../core/widgets/animated_background.dart';

class FgaSubscriptionGatePage extends ConsumerStatefulWidget {
  final Map<String, dynamic> subscription;
  final VoidCallback? onUnblocked;

  const FgaSubscriptionGatePage({
    super.key,
    required this.subscription,
    this.onUnblocked,
  });

  @override
  ConsumerState<FgaSubscriptionGatePage> createState() =>
      _FgaSubscriptionGatePageState();
}

class _FgaSubscriptionGatePageState extends ConsumerState<FgaSubscriptionGatePage> {
  Map<String, dynamic>? _pixData;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPix();
  }

  Future<void> _loadPix() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final client = auth.authService.client;
      final pending = widget.subscription['pendingInvoice'];
      final invoiceId = pending is Map ? pending['_id'] ?? pending['id'] : null;
      final result = await client.mutation('fit_billing:createPaymentPix', {
        if (invoiceId != null) 'invoiceId': invoiceId,
      });
      if (!mounted) return;
      setState(() {
        _pixData = Map<String, dynamic>.from(result as Map? ?? {});
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _checkPayment() async {
    final id = _pixData?['subscriptionPaymentId']?.toString();
    if (id == null) return;
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final client = auth.authService.client;
      final status = await client.action('platformSubscription:checkUpgradePaymentStatus', {
        'subscriptionPaymentId': id,
      });
      if (status?['isPaid'] == true && mounted) {
        widget.onUnblocked?.call();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pagamento ainda não confirmado.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final amount = ((_pixData?['amountCents'] as num?) ?? 0) / 100;
    final qrBase64 = _pixData?['mercadopagoQrCodeBase64'] as String?;
    final blockReason = widget.subscription['blockReason']?.toString();

    return Scaffold(
      backgroundColor: const Color(0xFF070709),
      body: AnimatedBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                Text(
                  'Assinatura FGA',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  blockReason == 'setup_overdue'
                      ? 'Regularize a taxa de adesão para continuar usando o app.'
                      : 'Regularize a mensalidade da plataforma para continuar.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60),
                ),
                const SizedBox(height: 32),
                if (_isLoading)
                  const Center(child: CircularProgressIndicator())
                else if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.redAccent))
                else ...[
                  if (qrBase64 != null && qrBase64.isNotEmpty && qrBase64 != 'fake_base64_data')
                    Center(
                      child: Image.memory(
                        base64Decode(qrBase64.split(',').last),
                        width: 220,
                        height: 220,
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16161C),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SelectableText(
                        _pixData?['mercadopagoQrCode']?.toString() ?? 'PIX indisponível',
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'Valor: R\$ ${amount.toStringAsFixed(2)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _checkPayment,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ClientConfig.primaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Já paguei — verificar'),
                  ),
                  TextButton(
                    onPressed: _loadPix,
                    child: const Text('Gerar novo PIX'),
                  ),
                ],
                const Spacer(),
                TextButton(
                  onPressed: () => ref.read(authNotifierProvider.notifier).logout(),
                  child: const Text('Sair', style: TextStyle(color: Colors.redAccent)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
