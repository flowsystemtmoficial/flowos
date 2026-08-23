import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_provider.dart';
import '../../core/services/pdf_generator_service.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/widgets/pdf_preview_page.dart';

class SharePortalPage extends ConsumerStatefulWidget {
  const SharePortalPage({super.key});

  @override
  ConsumerState<SharePortalPage> createState() => _SharePortalPageState();
}

class _SharePortalPageState extends ConsumerState<SharePortalPage> {
  bool _isFetching = true;
  bool _isGenerating = false;
  Map<String, dynamic>? _currentCT;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchCT();
  }

  Future<void> _fetchCT() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      if (token != null) {
        final ctData = await authProvider.authService.client.query('cts:getMyCT', {'token': token});
        if (mounted) {
          setState(() {
            _currentCT = ctData as Map<String, dynamic>?;
            _isFetching = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _errorMessage = 'Não autorizado';
            _isFetching = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Erro ao buscar CT para compartilhamento.';
          _isFetching = false;
        });
      }
    }
  }

  String? _resolveCtLogoUrl({
    required String? logo,
    required String? logoUrl,
    required String? storageUrl,
  }) {
    if (storageUrl != null && storageUrl.isNotEmpty) return storageUrl;
    if (logoUrl != null && logoUrl.isNotEmpty) return logoUrl;
    if (logo != null && logo.startsWith('http')) return logo;
    return null;
  }

  Future<void> _shareStudentPortalPoster(Map<String, dynamic> ct, PosterPageSize pageSize) async {
    final ctName = ct['name'] ?? 'Sua unidade';
    final primaryColor = ct['primaryColor'] as String?;
    final customDomain = ct['customDomain'] as String?;
    final subdomain = ct['subdomain'] as String?;

    final portalUrl = (customDomain != null && customDomain.isNotEmpty)
        ? 'https://$customDomain/autoatendimento'
        : 'https://${subdomain ?? 'unidade'}.fightflow.com.br/autoatendimento';

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final client = authProvider.authService.client;
      final rawCtLogo = ct['logo'] as String?;
      String? storageLogoUrl;
      if (rawCtLogo != null &&
          !rawCtLogo.startsWith('http') &&
          !rawCtLogo.startsWith('data:')) {
        try {
          storageLogoUrl =
              await client.query('auth:getFileUrl', {'storageId': rawCtLogo})
                  as String?;
        } catch (e) {
          debugPrint('LOG_PDF: Erro ao buscar URL no storage: $e');
        }
      }

      final logoUrl = _resolveCtLogoUrl(
        logo: rawCtLogo,
        logoUrl: ct['logoUrl'] as String?,
        storageUrl: storageLogoUrl,
      );

      final pdfBytes = await PdfGeneratorService.generateStudentPortalPosterPdf(
        url: portalUrl,
        ctName: ctName,
        logoUrl: logoUrl,
        primaryColor: primaryColor,
        pageSize: pageSize,
      );

      if (mounted) {
        final sizeSuffix = pageSize == PosterPageSize.a3 ? '-a3' : '-a4';
        final slug = subdomain ?? 'unidade';
        final fileName = 'cartaz-cadastro-$slug$sizeSuffix.pdf';

        await PdfPreviewPage.open(
          context,
          pdfBytes: pdfBytes,
          title: 'Pré-visualização do Cartaz',
          filename: fileName,
        );
      }
    } catch (e, stackTrace) {
      debugPrint('LOG_PDF: Ocorreu uma excecao: $e');
      debugPrint('LOG_PDF: StackTrace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao gerar PDF: ${e.toString().replaceAll('Exception: ', '')}',
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      rethrow;
    }
  }

  Future<void> _copyPortalLink(Map<String, dynamic> ct) async {
    final customDomain = ct['customDomain'] as String?;
    final subdomain = ct['subdomain'] as String?;

    final portalUrl = (customDomain != null && customDomain.isNotEmpty)
        ? 'https://$customDomain/autoatendimento'
        : 'https://${subdomain ?? 'unidade'}.fightflow.com.br/autoatendimento';

    await Clipboard.setData(ClipboardData(text: portalUrl));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Link copiado: $portalUrl'),
          backgroundColor: Colors.greenAccent.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Compartilhar Portal',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.share_outlined,
                  color: Theme.of(context).colorScheme.primary,
                  size: 48,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Divulgue o portal de cadastro, diárias e mensalidades da sua unidade para os seus alunos.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
                const SizedBox(height: 48),
                if (_isFetching)
                  Center(
                    child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
                  )
                else if (_errorMessage != null)
                  Center(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.redAccent, fontSize: 16),
                    ),
                  )
                else ...[
                  // Botão PDF A4
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isGenerating
                        ? null
                        : () async {
                            setState(() {
                              _isGenerating = true;
                            });
                            try {
                              await _shareStudentPortalPoster(
                                _currentCT!,
                                PosterPageSize.a4,
                              );
                            } finally {
                              if (mounted) {
                                setState(() {
                                  _isGenerating = false;
                                });
                              }
                            }
                          },
                    icon: _isGenerating
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.black,
                              ),
                            ),
                          )
                        : const Icon(Icons.qr_code, size: 24),
                    label: Text(
                      _isGenerating
                          ? 'Gerando PDF A4...'
                          : 'Compartilhar PDF A4 (QR Code)',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Botão PDF A3
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isGenerating
                        ? null
                        : () async {
                            setState(() {
                              _isGenerating = true;
                            });
                            try {
                              await _shareStudentPortalPoster(
                                _currentCT!,
                                PosterPageSize.a3,
                              );
                            } finally {
                              if (mounted) {
                                setState(() {
                                  _isGenerating = false;
                                });
                              }
                            }
                          },
                    icon: _isGenerating
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Icon(Icons.qr_code_scanner, size: 24),
                    label: Text(
                      _isGenerating
                          ? 'Gerando PDF A3...'
                          : 'Compartilhar PDF A3 (Placa)',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Botão Copiar Link
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isGenerating
                        ? null
                        : () async {
                            await _copyPortalLink(_currentCT!);
                          },
                    icon: const Icon(Icons.copy, size: 24),
                    label: const Text(
                      'Copiar Link do Portal',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
