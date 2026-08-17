import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import 'package:go_router/go_router.dart';

class PixPaymentBottomSheet extends ConsumerStatefulWidget {
  final String paymentId;
  final bool showProofButton;

  const PixPaymentBottomSheet({
    super.key,
    required this.paymentId,
    this.showProofButton = true,
  });

  @override
  ConsumerState<PixPaymentBottomSheet> createState() => _PixPaymentBottomSheetState();
}

class _PixPaymentBottomSheetState extends ConsumerState<PixPaymentBottomSheet> {
  bool _loading = true;
  bool _isUploadingProof = false;
  String? _error;
  Map<String, dynamic>? _pixData;
  Timer? _pollingTimer;
  bool _isPaid = false;
  String? _paymentType;

  @override
  void initState() {
    super.initState();
    _fetchPix();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      try {
        final authProvider = ref.read(authNotifierProvider.notifier);
        final token = await authProvider.authService.getToken();
        final client = authProvider.authService.client;

        if (token == null) return;

        final confirmation = await client.query('payments:getPaymentConfirmationDetails', {
          'id': widget.paymentId,
          'token': token,
        });

        if (confirmation != null) {
          if (mounted && _paymentType == null) {
            setState(() {
              _paymentType = confirmation['type']?.toString();
            });
          }
          if (confirmation['status'] == 'paid') {
            timer.cancel();
            if (mounted) {
              setState(() {
                _isPaid = true;
              });
            }
          }
        }
      } catch (_) {
        // Ignora erros de rede durante o polling
      }
    });
  }

  Future<void> _fetchPix() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final data = await client.action('mercadopago:preparePixPayment', {
        'token': token,
        'paymentId': widget.paymentId,
      });

      setState(() {
        _pixData = data;
        _loading = false;
      });

      _startPolling();
    } catch (e) {
      final errorStr = e.toString().toLowerCase();
      final isNetwork = errorStr.contains('socketexception') ||
          errorStr.contains('handshakeexception') ||
          errorStr.contains('failed host lookup') ||
          errorStr.contains('certificate_verify_failed') ||
          errorStr.contains('connection failed') ||
          errorStr.contains('clientexception') ||
          errorStr.contains('network') ||
          errorStr.contains('offline') ||
          errorStr.contains('connection closed') ||
          errorStr.contains('connection abort');
      setState(() {
        _error = isNetwork
            ? 'Sem conexão com a internet. Verifique sua conexão e tente novamente.'
            : e.toString().replaceAll('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _attachProof() async {
    final navigator = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final authProvider = ref.read(authNotifierProvider.notifier);
    final ImagePicker picker = ImagePicker();

    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: const Color(0xFF161616),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Material(color: Colors.transparent, child: const ListTile(
                title: Text(
                  'Selecionar Comprovante Pix',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: Color(0xFFFF6D00),
                ),
                title: const Text(
                  'Escolher da Galeria',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => context.pop(ImageSource.gallery),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: Color(0xFFFF6D00),
                ),
                title: const Text(
                  'Tirar Foto',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => context.pop(ImageSource.camera),
              )),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );

    if (source == null) return;

    final XFile? image = await picker.pickImage(
      source: source,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 80,
    );
    if (image == null) return;

    setState(() {
      _isUploadingProof = true;
    });

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // 1. Generate upload URL
      final postUrl = await client.mutation('auth:generateUploadUrl', {
        'token': token,
      });

      // 2. Upload photo bytes
      final bytes = await image.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {'Content-Type': 'image/jpeg'},
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar imagem ao servidor.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'];

      // 3. Submit PIX Proof
      await client.mutation('payments:submitMensalidadePixProof', {
        'token': token,
        'paymentId': widget.paymentId,
        'paymentProofStorageId': storageId,
      });

      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Text('Comprovante enviado com sucesso!'),
              ],
            ),
            backgroundColor: Colors.greenAccent.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
        context.pop(true);
      }
    } catch (e) {
      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao enviar comprovante: '
              '${e.toString().replaceAll('Exception: ', '')}',
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingProof = false;
        });
      }
    }
  }

  void _copyToClipboard(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.copy_all, color: Colors.white),
            SizedBox(width: 8),
            Text('Código Pix Copia e Cola copiado!'),
          ],
        ),
        backgroundColor: Color(0xFFFF6D00),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bool isStore = _pixData?['type'] == 'store' || _paymentType == 'store';
    final bool shouldShowProof = widget.showProofButton && !isStore;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF121212),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 24.0 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white12,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Title
          Text(
            _isPaid ? 'Pagamento Aprovado' : 'Pagamento via PIX',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),

          if (_isPaid) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.1),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.greenAccent.shade700.withValues(alpha: 0.3),
                  width: 2,
                ),
              ),
              child: Icon(
                Icons.check_circle_outline,
                color: Colors.greenAccent.shade700,
                size: 72,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'PAGAMENTO CONFIRMADO!',
              style: TextStyle(
                color: Colors.greenAccent,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                isStore 
                    ? 'Seu pedido foi pago e compensado com sucesso no sistema!'
                    : 'Sua mensalidade foi paga e compensada com sucesso no sistema. O acesso ao CT está liberado!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 28),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: const LinearGradient(
                  colors: [Colors.green, Colors.teal],
                ),
              ),
              child: ElevatedButton(
                onPressed: () => context.pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Concluir',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ] else if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 40.0),
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
                ),
              ),
            )
          else if (_error != null) ...[
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _fetchPix,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6D00)),
              child: const Text('Tentar Novamente'),
            ),
          ] else if (_pixData != null) ...[
            // Amount
            Text(
              'R\$ ${((_pixData!['amount'] ?? 0.0) as num).toDouble().toStringAsFixed(2)}',
              style: const TextStyle(
                color: Color(0xFF00E676),
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            Builder(
              builder: (context) {
                final bool isDynamic = _pixData!['isDynamic'] ?? false;
                final String? qrCode = _pixData!['mercadopagoQrCode'] ?? _pixData!['pixQrCode'];
                final String? qrCodeBase64 = _pixData!['mercadopagoQrCodeBase64'];

                if (qrCode == null || qrCode.isEmpty) {
                  return Column(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent, size: 40),
                      const SizedBox(height: 8),
                      const Text(
                        'Chave Pix estática ou Copia e Cola não configurados pela administração.',
                        style: TextStyle(color: Colors.white60, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () => context.pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white10,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text(
                          'Fechar',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isDynamic) ...[
                      // Dynamic Flow layout
                      if (qrCodeBase64 != null && qrCodeBase64.isNotEmpty) ...[
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Image.memory(
                              base64Decode(qrCodeBase64),
                              width: 200,
                              height: 200,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Aguardando pagamento... (Baixa automática)',
                            style: TextStyle(
                              color: const Color(0xFFFF6D00).withValues(alpha: 0.8),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ] else ...[
                      // Static Flow layout
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Column(
                          children: [
                            _buildReceiverDetail('Recebedor', _pixData!['pixRecipientName'] ?? 'Centro de Treinamento'),
                            if (_pixData!['pixRecipientCpf'] != null) ...[
                              const SizedBox(height: 8),
                              _buildReceiverDetail('CPF/CNPJ', _pixData!['pixRecipientCpf']),
                            ],
                            if (_pixData!['pixBank'] != null) ...[
                              const SizedBox(height: 8),
                              _buildReceiverDetail('Banco', _pixData!['pixBank']),
                            ],
                            if (_pixData!['pixKey'] != null) ...[
                              const SizedBox(height: 8),
                              _buildReceiverDetail('Chave Pix', _pixData!['pixKey']),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Copia e Cola Code
                    const Text(
                      'Código Pix Copia e Cola',
                      style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () => _copyToClipboard(qrCode),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.01),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFF6D00).withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                qrCode,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Icon(Icons.copy, color: Color(0xFFFF6D00), size: 20),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => _copyToClipboard(qrCode),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6D00),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text(
                        'Copiar Código PIX',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (shouldShowProof) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _isUploadingProof ? null : _attachProof,
                        icon: _isUploadingProof
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFFFF6D00),
                                ),
                              )
                            : const Icon(Icons.receipt_long_outlined, size: 18),
                        label: Text(
                          _isUploadingProof
                              ? 'Enviando Comprovante...'
                              : (isDynamic ? 'Teve problemas? Enviar comprovante manual' : 'Anexar Comprovante'),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFFF6D00),
                          side: const BorderSide(color: Color(0xFFFF6D00), width: 1.5),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReceiverDetail(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 12)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
