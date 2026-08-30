import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/utils/document_validator.dart';
import '../domain/sentinela_contract.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class GuardianContractAgreementScreen extends ConsumerStatefulWidget {
  const GuardianContractAgreementScreen({super.key});

  @override
  ConsumerState<GuardianContractAgreementScreen> createState() => _GuardianContractAgreementScreenState();
}

class _GuardianContractAgreementScreenState extends ConsumerState<GuardianContractAgreementScreen> {
  final ScrollController _scrollController = ScrollController();
  final _formKey = GlobalKey<FormState>();
  final _docController = TextEditingController();
  
  bool _hasScrolledToBottom = false;
  bool _accepted = false;
  bool _submitting = false;
  bool _loadingClient = true;
  bool _isDownloadingPdf = false;
  
  String _clientName = '';
  String _clientEmail = '';
  String _currentDoc = '';
  int? _contractAcceptedAt;
  String? _contractVersion;
  String? _contractIpAddress;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadClientData();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _docController.dispose();
    super.dispose();
  }

  Future<void> _downloadContractPdf() async {
    setState(() => _isDownloadingPdf = true);
    try {
      final pdf = pw.Document();
      
      // Carrega a fonte Nunito do Google Fonts de forma nativa e web-safe
      final font = await PdfGoogleFonts.nunitoRegular();
      final fontBold = await PdfGoogleFonts.nunitoBold();

      final qualificado = _getFormattedContractText();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(35),
          build: (pw.Context context) {
            return [
              pw.Header(
                level: 0,
                child: pw.Text(
                  'CONTRATO DE PRESTAÇÃO DE SERVIÇOS - SENTINELA GPS',
                  style: pw.TextStyle(font: fontBold, fontSize: 13),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Paragraph(
                text: qualificado,
                style: pw.TextStyle(font: font, fontSize: 9),
              ),
              if (_contractAcceptedAt != null) ...[
                pw.SizedBox(height: 20),
                pw.Divider(),
                pw.SizedBox(height: 10),
                pw.Text(
                  'COMPROVANTE DE ACEITE E ASSINATURA ELETRÔNICA',
                  style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.green),
                ),
                pw.SizedBox(height: 6),
                pw.Text('Assinante: $_clientName', style: pw.TextStyle(font: font, fontSize: 8.5)),
                if (_currentDoc.isNotEmpty)
                  pw.Text('CPF/CNPJ: $_currentDoc', style: pw.TextStyle(font: font, fontSize: 8.5)),
                pw.Text('E-mail: $_clientEmail', style: pw.TextStyle(font: font, fontSize: 8.5)),
                pw.Text('IP do Assinante: ${_contractIpAddress ?? "0.0.0.0"}', style: pw.TextStyle(font: font, fontSize: 8.5)),
                pw.Text('Data/Hora de Aceite: ${DateTime.fromMillisecondsSinceEpoch(_contractAcceptedAt!).toLocal().toString().substring(0, 19)}', style: pw.TextStyle(font: font, fontSize: 8.5)),
                pw.Text('Versão do Contrato: ${_contractVersion ?? SentinelaContract.version}', style: pw.TextStyle(font: font, fontSize: 8.5)),
              ],
            ];
          },
        ),
      );

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
        name: 'Contrato_Sentinela_GPS.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao gerar PDF: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDownloadingPdf = false);
      }
    }
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      final maxScroll = _scrollController.position.maxScrollExtent;
      final currentScroll = _scrollController.offset;
      // Se estiver a menos de 40 pixels do fim, considera que leu tudo
      if (currentScroll >= maxScroll - 40) {
        if (!_hasScrolledToBottom) {
          setState(() {
            _hasScrolledToBottom = true;
          });
        }
      }
    }
  }

  Future<void> _loadClientData() async {
    // 1. Fallback rápido via Riverpod (currentUserProvider)
    final currentUser = ref.read(currentUserProvider);
    if (currentUser != null) {
      setState(() {
        _clientName = currentUser.name ?? currentUser.username ?? '';
        _clientEmail = currentUser.email;
      });
    }

    // 2. Fallback rápido via SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedEmail = prefs.getString('auth_user_email') ?? '';
      if (_clientEmail.isEmpty && cachedEmail.isNotEmpty) {
        setState(() {
          _clientEmail = cachedEmail;
          if (_clientName.isEmpty) {
            _clientName = cachedEmail.split('@')[0];
          }
        });
      }
    } catch (_) {}

    // 3. Consulta de dados atualizados no backend
    try {
      final convex = ref.read(convexClientProvider);
      final clientData = await convex.query("gt_clients:getLoggedClient", <String, dynamic>{});
      if (clientData != null && mounted) {
        final Map<String, dynamic> clientMap = Map<String, dynamic>.from(clientData as Map);
        setState(() {
          _clientName = clientMap['name'] ?? _clientName;
          _clientEmail = clientMap['email'] ?? _clientEmail;
          _currentDoc = clientMap['document'] ?? '';
          _contractAcceptedAt = clientMap['contractAcceptedAt'] != null ? (clientMap['contractAcceptedAt'] as num).toInt() : null;
          _contractVersion = clientMap['contractVersion'] as String?;
          _contractIpAddress = clientMap['contractIpAddress'] as String?;
          
          if (_currentDoc.isNotEmpty && !_currentDoc.startsWith('GT_')) {
            _docController.text = _currentDoc;
          }
          _loadingClient = false;
          
          if (_contractAcceptedAt != null) {
            _accepted = _contractVersion == SentinelaContract.version;
            _hasScrolledToBottom = true;
          }
        });
      } else {
        // Tenta buscar no userContextProvider
        final contextAsync = ref.read(userContextProvider);
        contextAsync.whenData((data) {
          if (data != null && data['user'] != null && mounted) {
            final user = data['user'];
            final gtClient = data['gtClient'];
            setState(() {
              _clientName = user['name'] ?? _clientName;
              _clientEmail = user['email'] ?? _clientEmail;
              _currentDoc = gtClient?['document'] ?? '';
              _contractAcceptedAt = gtClient?['contractAcceptedAt'] != null ? (gtClient['contractAcceptedAt'] as num).toInt() : null;
              _contractVersion = gtClient?['contractVersion'] as String?;
              _contractIpAddress = gtClient?['contractIpAddress'] as String?;
              
              if (_currentDoc.isNotEmpty && !_currentDoc.startsWith('GT_')) {
                _docController.text = _currentDoc;
              }
              _loadingClient = false;

              if (_contractAcceptedAt != null) {
                _accepted = _contractVersion == SentinelaContract.version;
                _hasScrolledToBottom = true;
              }
            });
          } else if (mounted) {
            setState(() => _loadingClient = false);
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingClient = false);
    }
  }

  Future<void> _signContract() async {
    if (_submitting) return;
    if (_docController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, informe seu CPF ou CNPJ para concluir a assinatura digital.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final docValidationError = validateCpfOrCnpj(_docController.text.trim());
    if (docValidationError != null &&
        (_currentDoc.isEmpty || _currentDoc.startsWith('GT_'))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(docValidationError),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (!_accepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Você deve aceitar os termos do contrato para continuar.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _submitting = true);

    try {
      final doc = _docController.text.trim();
      final success = await ref.read(clientContractAcceptedProvider.notifier).acceptContract(
        SentinelaContract.version,
        doc,
      );
      
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Contrato assinado eletronicamente com sucesso!'),
            backgroundColor: Color(0xFF00E5FF),
          ),
        );
        // O redirecionamento será tratado automaticamente pelo GoRouter que reavaliará o provider
      } else if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao processar assinatura do contrato. Tente novamente.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro de conexão: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  String _getFormattedContractText() {
    final String qualificado;
    if (_clientName.isNotEmpty) {
      final docPart = _currentDoc.isNotEmpty && !_currentDoc.startsWith('GT_')
          ? ', CPF/CNPJ: $_currentDoc'
          : (_docController.text.isNotEmpty ? ', CPF/CNPJ: ${_docController.text.trim()}' : '');
      qualificado = '$_clientName (E-mail: $_clientEmail$docPart)';
    } else {
      qualificado = SentinelaContract.clientPlaceholder;
    }

    return SentinelaContract.buildContractText(
      clientQualification: 'o CONTRATANTE (CLIENTE): $qualificado',
    );
  }

  bool get _isCurrentVersionSigned =>
      _contractAcceptedAt != null && _contractVersion == SentinelaContract.version;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isMobile = size.width < 700;

    // Escuta reativamente o contexto do usuário atual como redundância ativa de preenchimento
    final contextAsync = ref.watch(userContextProvider);
    contextAsync.whenData((data) {
      if (data != null && data['user'] != null && mounted) {
        final user = data['user'];
        final gtClient = data['gtClient'];
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && (_clientName.isEmpty || _clientEmail.isEmpty || _currentDoc.isEmpty)) {
            setState(() {
              _clientName = user['name'] ?? _clientName;
              _clientEmail = user['email'] ?? _clientEmail;
              _currentDoc = gtClient?['document'] ?? _currentDoc;
              _contractAcceptedAt = gtClient?['contractAcceptedAt'] != null ? (gtClient['contractAcceptedAt'] as num).toInt() : null;
              _contractVersion = gtClient?['contractVersion'] as String?;
              _contractIpAddress = gtClient?['contractIpAddress'] as String?;
              
              if (_currentDoc.isNotEmpty && !_currentDoc.startsWith('GT_')) {
                _docController.text = _currentDoc;
              }
              if (_contractAcceptedAt != null) {
                _accepted = _contractVersion == SentinelaContract.version;
                _hasScrolledToBottom = true;
              }
            });
          }
        });
      }
    });

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FlowBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: GlassContainer(
                  borderRadius: BorderRadius.circular(16.0),
                  mobileWebBgColor: const Color(0xFF0e0f14),
                  nativeBgColor: const Color(0xFF0e0f14).withOpacity(0.95),
                  blurSigma: 10.0,
                  border: Border.all(
                    color: const Color(0xFF00E5FF).withOpacity(0.15),
                    width: 1.0,
                  ),
                  padding: const EdgeInsets.all(24.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Cabeçalho da Marca
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.security,
                              color: const Color(0xFF00E5FF),
                              size: isMobile ? 32 : 40,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'SENTINELA GPS',
                              style: TextStyle(
                                fontSize: isMobile ? 22 : 28,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 2.0,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Contrato de Prestação de Serviços & Licença de Uso',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withOpacity(0.6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Versão ${SentinelaContract.version} · Atualizado em ${SentinelaContract.lastUpdated}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withOpacity(0.45),
                          ),
                        ),
                        const Divider(
                          color: Color(0xFF00E5FF),
                          indent: 40,
                          endIndent: 40,
                          height: 32,
                          thickness: 1.5,
                        ),

                        if (_loadingClient)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 40.0),
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00E5FF)),
                              ),
                            ),
                          )
                        else ...[
                          // Dados de Identificação do Assinante
                          Container(
                            padding: const EdgeInsets.all(12.0),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.03),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.05),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ASSINANTE IDENTIFICADO:',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF00E5FF).withOpacity(0.8),
                                    letterSpacing: 1.0,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Nome: $_clientName',
                                  style: const TextStyle(color: Colors.white, fontSize: 13),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'E-mail: $_clientEmail',
                                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Caixa do Contrato
                          Container(
                            height: 300,
                            padding: const EdgeInsets.all(12.0),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.4),
                              borderRadius: BorderRadius.circular(8.0),
                              border: Border.all(
                                color: const Color(0xFF00E5FF).withOpacity(0.2),
                              ),
                            ),
                            child: Scrollbar(
                              controller: _scrollController,
                              thumbVisibility: true,
                              trackVisibility: true,
                              child: SingleChildScrollView(
                                controller: _scrollController,
                                padding: const EdgeInsets.only(right: 12.0),
                                child: Text(
                                  _getFormattedContractText(),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12.5,
                                    height: 1.6,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Se o contrato já foi assinado, exibe os logs de aceite e botão voltar
                          if (_isCurrentVersionSigned) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(16.0),
                              decoration: BoxDecoration(
                                color: Colors.greenAccent.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(8.0),
                                border: Border.all(
                                  color: Colors.greenAccent.withOpacity(0.3),
                                  width: 1.0,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 8,
                                    children: const [
                                      Icon(Icons.verified_user_rounded, color: Colors.greenAccent, size: 20),
                                      Text(
                                        'CONTRATO ASSINADO DIGITALMENTE',
                                        style: TextStyle(
                                          color: Colors.greenAccent,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          letterSpacing: 1.0,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  if (_currentDoc.isNotEmpty) ...[
                                    Text(
                                      'CPF/CNPJ do Assinante: $_currentDoc',
                                      style: const TextStyle(color: Colors.white, fontSize: 13),
                                    ),
                                    const SizedBox(height: 6),
                                  ],
                                  Text(
                                    'Versão do Contrato: ${_contractVersion ?? SentinelaContract.version}',
                                    style: const TextStyle(color: Colors.white, fontSize: 13),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'IP do Dispositivo: ${_contractIpAddress ?? "Registrado"}',
                                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Assinado em: ${DateTime.fromMillisecondsSinceEpoch(_contractAcceptedAt!).toLocal().toString().substring(0, 19)}',
                                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              child: Column(
                                children: [
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      onPressed: _isDownloadingPdf ? null : _downloadContractPdf,
                                      icon: _isDownloadingPdf
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                color: Colors.black,
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(Icons.picture_as_pdf_rounded, size: 20),
                                      label: const Text(
                                        'BAIXAR CONTRATO EM PDF',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          letterSpacing: 1.0,
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF00E5FF),
                                        foregroundColor: Colors.black,
                                        padding: const EdgeInsets.symmetric(vertical: 14.0),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8.0),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton(
                                      onPressed: () {
                                        if (context.canPop()) {
                                          context.pop();
                                        } else {
                                          context.go('/');
                                        }
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white.withOpacity(0.1),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(vertical: 14.0),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8.0),
                                          side: BorderSide(color: Colors.white.withOpacity(0.15)),
                                        ),
                                      ),
                                      child: const Text(
                                        'VOLTAR',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          letterSpacing: 1.0,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ] else ...[
                            if (_contractAcceptedAt != null &&
                                _contractVersion != null &&
                                _contractVersion != SentinelaContract.version) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: Colors.amberAccent.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.amberAccent.withOpacity(0.3)),
                                ),
                                child: Text(
                                  'Há uma nova versão do contrato (${SentinelaContract.version}). '
                                  'Leia até o final e assine novamente para continuar usando o app.',
                                  style: TextStyle(
                                    color: Colors.amberAccent.withOpacity(0.95),
                                    fontSize: 12,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                            // Fluxo de Assinatura Pendente
                            // Indicação de Rolagem Necessária
                            if (!_hasScrolledToBottom)
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                children: [
                                  const Icon(
                                    Icons.arrow_downward,
                                    color: Colors.amberAccent,
                                    size: 14,
                                  ),
                                  Text(
                                    'Role o contrato até o final para liberar a assinatura.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.amberAccent.withOpacity(0.9),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              )
                            else
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                children: [
                                  const Icon(
                                    Icons.check_circle_outline,
                                    color: Colors.greenAccent,
                                    size: 14,
                                  ),
                                  Text(
                                    'Leitura concluída. Prossiga para assinar.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.greenAccent.withOpacity(0.9),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 16),

                            // Campo do CPF/CNPJ (apenas se for vazio/provisório)
                            if (_currentDoc.isEmpty || _currentDoc.startsWith('GT_')) ...[
                              TextFormField(
                                controller: _docController,
                                keyboardType: TextInputType.number,
                                style: const TextStyle(color: Colors.white),
                                decoration: InputDecoration(
                                  labelText: 'Informe seu CPF ou CNPJ',
                                  labelStyle: TextStyle(color: Colors.white.withOpacity(0.6)),
                                  helperText: 'Obrigatório para a validade legal da assinatura digital.',
                                  helperStyle: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 11),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8.0),
                                    borderSide: BorderSide(color: Colors.white.withOpacity(0.15)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8.0),
                                    borderSide: const BorderSide(color: Color(0xFF00E5FF)),
                                  ),
                                  errorBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8.0),
                                    borderSide: const BorderSide(color: Colors.redAccent),
                                  ),
                                  focusedErrorBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8.0),
                                    borderSide: const BorderSide(color: Colors.redAccent),
                                  ),
                                ),
                                validator: validateCpfOrCnpj,
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Checkbox de Aceite
                            GestureDetector(
                              onTap: () {
                                if (!_hasScrolledToBottom) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Por favor, role o contrato até o final para efetuar a leitura obrigatória.'),
                                      backgroundColor: Colors.amber,
                                      duration: Duration(seconds: 3),
                                    ),
                                  );
                                  return;
                                }
                                setState(() {
                                  _accepted = !_accepted;
                                });
                              },
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Checkbox(
                                    value: _accepted,
                                    onChanged: _hasScrolledToBottom
                                        ? (val) {
                                            setState(() {
                                              _accepted = val ?? false;
                                            });
                                          }
                                        : null,
                                    activeColor: const Color(0xFF00E5FF),
                                    checkColor: Colors.black,
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 8.0),
                                      child: Text(
                                        'Li, compreendi as limitações técnicas de sinal móvel/GPS, as cláusulas de isenção de seguro veicular e concordo integralmente com os termos deste contrato e a responsabilidade civil do comando de bloqueio.',
                                        style: TextStyle(
                                          color: _hasScrolledToBottom
                                              ? Colors.white.withOpacity(0.9)
                                              : Colors.white.withOpacity(0.4),
                                          fontSize: 11.5,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              child: TextButton.icon(
                                onPressed: _isDownloadingPdf ? null : _downloadContractPdf,
                                icon: _isDownloadingPdf
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          color: Color(0xFF00E5FF),
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                                label: const Text(
                                  'Baixar minuta do contrato em PDF',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF00E5FF),
                                  padding: const EdgeInsets.symmetric(vertical: 12.0),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Botão de Envio
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: (_accepted && !_submitting && (_currentDoc.isNotEmpty || _docController.text.isNotEmpty))
                                    ? _signContract
                                    : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF00E5FF),
                                  foregroundColor: Colors.black,
                                  disabledBackgroundColor: Colors.white.withOpacity(0.08),
                                  disabledForegroundColor: Colors.white.withOpacity(0.2),
                                  padding: const EdgeInsets.symmetric(vertical: 14.0),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8.0),
                                  ),
                                ),
                                child: _submitting
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                                        ),
                                      )
                                    : Text(
                                        SentinelaContract.signButtonLabel,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          letterSpacing: 1.0,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
