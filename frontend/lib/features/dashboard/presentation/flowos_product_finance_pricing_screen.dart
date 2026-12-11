import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';
import 'agenda_os_plans_provider.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class FlowOSProductFinancePricingScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;
  final bool embeddedInTriforce;

  const FlowOSProductFinancePricingScreen({
    super.key,
    required this.productId,
    this.productData,
    this.embeddedInTriforce = false,
  });

  @override
  ConsumerState<FlowOSProductFinancePricingScreen> createState() => _FlowOSProductFinancePricingScreenState();
}

class _FlowOSProductFinancePricingScreenState extends ConsumerState<FlowOSProductFinancePricingScreen> {
  final _monthlyPriceController = TextEditingController();
  final _setupFeeController = TextEditingController();
  final _basicPriceController = TextEditingController();
  final _premiumPriceController = TextEditingController();

  bool _isLoading = true;
  bool _isSavingPricing = false;
  String? _pricingErrorMessage;
  String? _pricingSuccessMessage;
  List<dynamic> _payments = [];
  bool _isLoadingPayments = false;
  Map<String, dynamic>? _fitflowDashboard;
  bool _isLoadingDashboard = false;

  bool _basicPlanAllowServices = true;
  bool _basicPlanAllowMembers = true;
  bool _basicPlanAllowFinance = false;
  bool _basicPlanOnlyBarbers = true;

  @override
  void initState() {
    super.initState();
    if (widget.productData != null) {
      final double monthlyPrice = (widget.productData!['monthly_price'] as num?)?.toDouble() ?? 0.0;
      final double setupFee = (widget.productData!['setup_fee'] as num?)?.toDouble() ?? 0.0;

      _monthlyPriceController.text = monthlyPrice.toStringAsFixed(2);
      _setupFeeController.text = setupFee.toStringAsFixed(2);
    }
    _fetchCurrentConfig();

    if (widget.productId == 'barberflow') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final pricing = ref.read(agendaOsPricingProvider);
        _basicPriceController.text = pricing['basic']!.toStringAsFixed(2);
        _premiumPriceController.text = pricing['premium']!.toStringAsFixed(2);
      });
    }

    if (widget.productId == 'guardian' || widget.productId == 'fitflow') {
      _fetchPayments();
      if (widget.productId == 'fitflow') {
        _fetchFitflowDashboard();
      }
    }
  }

  @override
  void dispose() {
    _monthlyPriceController.dispose();
    _setupFeeController.dispose();
    _basicPriceController.dispose();
    _premiumPriceController.dispose();
    super.dispose();
  }

  String _getEcosystemName(String productId) {
    switch (productId) {
      case 'guardian':
        return 'guardian_tracker';
      case 'barberflow':
        return 'barber_flow';
      case 'grillflow':
        return 'grill_flow';
      case 'fitflow':
        return 'fit_flow';
      default:
        return productId;
    }
  }

  Future<void> _fetchCurrentConfig() async {
    final ecosystem = _getEcosystemName(widget.productId);

    setState(() {
      _isLoading = true;
      _pricingErrorMessage = null;
    });

    try {
      final masterClient = ref.read(convexClientProvider);

      final result = await masterClient.query('system:getConfigByEcosystem', {
        'ecosystem': ecosystem,
      });

      if (result != null) {
        setState(() {
          final double defaultPrice = (widget.productData?['monthly_price'] as num?)?.toDouble() ?? 0.0;
          final double defaultSetup = (widget.productData?['setup_fee'] as num?)?.toDouble() ?? 0.0;

          final double dbPrice = (result['monthlyPrice'] as num?)?.toDouble() ?? 0.0;
          final double dbSetup = (result['setupFee'] as num?)?.toDouble() ?? 0.0;

          _monthlyPriceController.text = dbPrice > 0 ? dbPrice.toStringAsFixed(2) : defaultPrice.toStringAsFixed(2);
          _setupFeeController.text = dbSetup > 0 ? dbSetup.toStringAsFixed(2) : defaultSetup.toStringAsFixed(2);
          
          if (widget.productId == 'barberflow') {
            final pricing = ref.read(agendaOsPricingProvider);
            _basicPriceController.text = pricing['basic']!.toStringAsFixed(2);
            _premiumPriceController.text = pricing['premium']!.toStringAsFixed(2);

            if (result['agendaOsFeatures'] != null) {
              try {
                final String featuresStr = result['agendaOsFeatures'] as String;
                final Map<String, dynamic> featuresMap = jsonDecode(featuresStr) as Map<String, dynamic>;
                final List<dynamic> basicPlanFeatures = featuresMap['basicPlanFeatures'] as List<dynamic>? ?? [];
                
                _basicPlanAllowServices = basicPlanFeatures.contains('/members/services');
                _basicPlanAllowMembers = basicPlanFeatures.contains('/members/directory');
                _basicPlanAllowFinance = basicPlanFeatures.contains('/finance');
                _basicPlanOnlyBarbers = featuresMap['basicPlanOnlyBarbers'] as bool? ?? true;
              } catch (e) {
                debugPrint('Erro ao decodificar agendaOsFeatures: $e');
              }
            } else {
              _basicPlanAllowServices = true;
              _basicPlanAllowMembers = true;
              _basicPlanAllowFinance = false;
              _basicPlanOnlyBarbers = true;
            }
          }
        });
      }
    } catch (e) {
      setState(() {
        _pricingErrorMessage = 'Falha ao buscar configurações: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchFitflowDashboard() async {
    setState(() => _isLoadingDashboard = true);
    try {
      final masterClient = ref.read(convexClientProvider);
      final result = await masterClient.query('fit_billing:getDashboard', {});
      if (result != null && mounted) {
        setState(() => _fitflowDashboard = Map<String, dynamic>.from(result as Map));
      }
    } catch (e) {
      debugPrint('Erro ao buscar dashboard FitFlow: $e');
    } finally {
      if (mounted) setState(() => _isLoadingDashboard = false);
    }
  }

  Future<void> _generateMonthlyInvoices() async {
    try {
      final masterClient = ref.read(convexClientProvider);
      final result = await masterClient.mutation('fit_billing:generateMonthlyInvoices', {});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${result?['created'] ?? 0} mensalidade(s) gerada(s).')),
      );
      await _fetchPayments();
      await _fetchFitflowDashboard();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro: $e')),
      );
    }
  }

  Future<void> _fetchPayments() async {
    if (widget.productId != 'guardian' && widget.productId != 'fitflow') return;
    
    setState(() {
      _isLoadingPayments = true;
    });

    try {
      final masterClient = ref.read(convexClientProvider);

      final result = await masterClient.query(
        widget.productId == 'guardian'
            ? 'gt_billing:listAllInvoices'
            : 'fit_billing:listAllInvoices',
        {},
      );

      if (result != null) {
        setState(() {
          _payments = List<dynamic>.from(result);
        });
      }
    } catch (e) {
      debugPrint('Erro ao buscar pagamentos: $e');
    } finally {
      setState(() {
        _isLoadingPayments = false;
      });
    }
  }

  Future<void> _markAsPaid(String invoiceId) async {
    setState(() {
      _isLoadingPayments = true;
    });

    try {
      final masterClient = ref.read(convexClientProvider);

      if (widget.productId == 'guardian') {
        await masterClient.mutation('gt_billing:markAsPaid', {
          'invoiceId': invoiceId,
        });
      } else if (widget.productId == 'fitflow') {
        await masterClient.mutation('platformSubscription:markAsPaid', {
          'subscriptionPaymentId': invoiceId,
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fatura marcada como paga com sucesso!'),
            backgroundColor: Colors.green,
          ),
        );
      }
      
      await _fetchPayments();
    } catch (e) {
      debugPrint('Erro ao marcar fatura como paga: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Falha ao marcar fatura como paga: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      setState(() {
        _isLoadingPayments = false;
      });
    }
  }

  void _showConfirmMarkAsPaidDialog(String invoiceId) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: surfaceColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.amberAccent),
              SizedBox(width: 8),
              Text(
                'Confirmar Pagamento',
                style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: const Text(
            'Tem certeza que deseja marcar esta fatura como paga manualmente? Esta ação irá ativar ou estender a assinatura do cliente correspondente.',
            style: TextStyle(color: textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('CANCELAR', style: TextStyle(color: textSecondary)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                _markAsPaid(invoiceId);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00E5FF),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('CONFIRMAR', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteInvoice(String invoiceId) async {
    setState(() {
      _isLoadingPayments = true;
    });

    try {
      final masterClient = ref.read(convexClientProvider);

      if (widget.productId == 'guardian') {
        await masterClient.mutation('gt_billing:deleteInvoice', {
          'invoiceId': invoiceId,
        });
      } else if (widget.productId == 'fitflow') {
        await masterClient.mutation('fit_billing:deleteInvoice', {
          'invoiceId': invoiceId,
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fatura excluída com sucesso!'),
            backgroundColor: Colors.green,
          ),
        );
      }
      
      await _fetchPayments();
    } catch (e) {
      debugPrint('Erro ao excluir fatura: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Falha ao excluir fatura: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      setState(() {
        _isLoadingPayments = false;
      });
    }
  }

  void _showConfirmDeleteDialog(String invoiceId) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: surfaceColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
              SizedBox(width: 8),
              Text(
                'Confirmar Exclusão',
                style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: const Text(
            'Tem certeza que deseja excluir esta fatura permanentemente? Esta ação não pode ser desfeita.',
            style: TextStyle(color: textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('CANCELAR', style: TextStyle(color: textSecondary)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                _deleteInvoice(invoiceId);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('EXCLUIR', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  String _formatTimestamp(int timestampMs) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final String day = date.day.toString().padLeft(2, '0');
    final String month = date.month.toString().padLeft(2, '0');
    final String year = date.year.toString();
    final String hour = date.hour.toString().padLeft(2, '0');
    final String minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  Widget _buildStatusBadge(String status) {
    Color badgeColor;
    Color textColor;
    String label;

    switch (status) {
      case 'paid':
        badgeColor = Colors.green.withValues(alpha: 0.15);
        textColor = Colors.greenAccent;
        label = 'PAGO';
        break;
      case 'pending':
        badgeColor = Colors.amber.withValues(alpha: 0.15);
        textColor = Colors.amberAccent;
        label = 'PENDENTE';
        break;
      case 'expired':
        badgeColor = Colors.red.withValues(alpha: 0.15);
        textColor = Colors.redAccent;
        label = 'EXPIRADO';
        break;
      case 'failed':
        badgeColor = Colors.red.withValues(alpha: 0.15);
        textColor = Colors.redAccent;
        label = 'FALHOU';
        break;
      default:
        badgeColor = Colors.grey.withValues(alpha: 0.15);
        textColor = Colors.grey;
        label = status.toUpperCase();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: badgeColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: textColor.withValues(alpha: 0.3), width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Future<void> _savePricingChanges() async {
    final ecosystem = _getEcosystemName(widget.productId);

    setState(() {
      _isSavingPricing = true;
      _pricingErrorMessage = null;
      _pricingSuccessMessage = null;
    });

    try {
      final masterClient = ref.read(convexClientProvider);

      String currentLogo = '';
      String currentVideo = '';
      String currentColor = '';

      try {
        final currentConfig = await masterClient.query('system:getConfigByEcosystem', {
          'ecosystem': ecosystem,
        });
        if (currentConfig != null) {
          currentLogo = currentConfig['logoUrl'] as String? ?? '';
          currentVideo = currentConfig['videoUrl'] as String? ?? '';
          currentColor = currentConfig['primaryColor'] as String? ?? '';
        }
      } catch (e) {
        debugPrint('Erro ao obter marca atual: $e');
      }

      final double monthlyPrice = double.tryParse(_monthlyPriceController.text.trim()) ?? 0.0;
      final double setupFee = double.tryParse(_setupFeeController.text.trim()) ?? 0.0;

      final List<String> basicPlanFeatures = ['/appointments', '/plans'];
      if (_basicPlanAllowServices) basicPlanFeatures.add('/members/services');
      if (_basicPlanAllowMembers) basicPlanFeatures.add('/members/directory');
      if (_basicPlanAllowFinance) {
        basicPlanFeatures.add('/finance');
        basicPlanFeatures.add('/finance/summary');
        basicPlanFeatures.add('/finance/metrics');
      }

      final String agendaOsFeaturesJson = jsonEncode({
        'basicPlanFeatures': basicPlanFeatures,
        'basicPlanOnlyBarbers': _basicPlanOnlyBarbers,
      });

      await masterClient.mutation('system:updateEcosystemVisuals', {
        'ecosystem': ecosystem,
        'logoUrl': currentLogo,
        'videoUrl': currentVideo,
        'primaryColor': currentColor,
        'monthlyPrice': monthlyPrice,
        'setupFee': setupFee,
        'agendaOsFeatures': agendaOsFeaturesJson,
      });

      if (widget.productId == 'barberflow') {
        final double basicVal = double.tryParse(_basicPriceController.text.trim()) ?? 39.90;
        final double premiumVal = double.tryParse(_premiumPriceController.text.trim()) ?? 79.90;
        await ref.read(agendaOsPricingProvider.notifier).updatePrices(basicVal, premiumVal);
      }

      setState(() {
        _pricingSuccessMessage = 'Configurações de precificação salvas com sucesso!';
      });
    } catch (e) {
      setState(() {
        _pricingErrorMessage = 'Falha ao salvar precificação: $e';
      });
    } finally {
      setState(() {
        _isSavingPricing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final String productName = widget.productData?['name'] ?? 'Produto';
    final Color color = widget.productData?['color'] ?? Colors.blueAccent;
    final IconData icon = widget.productData?['icon'] ?? Icons.apps;

    return Scaffold(
      backgroundColor: scaffoldBgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: !widget.embeddedInTriforce,
        iconTheme: IconThemeData(color: color),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 8),
            Text(
              'Finanças e Precificação - $productName',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: Colors.white))
            : SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPricingSection(color),
                    const SizedBox(height: 32),
                    _buildFinanceSection(widget.productId, color),
                    if (widget.productId == 'fitflow') ...[
                      const SizedBox(height: 32),
                      _buildFitflowDashboardSection(color),
                    ],
                    if (widget.productId == 'guardian' || widget.productId == 'fitflow') ...[
                      const SizedBox(height: 32),
                      _buildPaymentsSection(color),
                    ],
                    const SizedBox(height: 32),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildPricingSection(Color color) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surfaceColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.attach_money, color: color, size: 24),
              const SizedBox(width: 10),
              const Text(
                'Configuração de Preço e Margem',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Defina os valores financeiros do produto que serão utilizados para o cálculo do fluxo de caixa e ROI.',
            style: TextStyle(color: textSecondary, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _buildPricingInputField(
                  controller: _monthlyPriceController,
                  label: 'Mensalidade (R\$)',
                  hint: 'Ex: 149.90',
                  icon: Icons.monetization_on_outlined,
                  accentColor: color,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                  child: _buildPricingInputField(
                    controller: _setupFeeController,
                    label: 'Taxa de Adesão (R\$)',
                    hint: 'Ex: 150.00',
                    icon: Icons.vpn_key_outlined,
                    accentColor: color,
                  ),
                ),
              ],
            ),
            if (widget.productId == 'barberflow') ...[
              const SizedBox(height: 24),
              const Divider(color: Colors.white12, height: 1),
              const SizedBox(height: 20),
              const Text(
                'Valores dos Planos do Agenda OS',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildPricingInputField(
                      controller: _basicPriceController,
                      label: 'Plano Básico (R\$)',
                      hint: 'Ex: 39.90',
                      icon: Icons.star_border_rounded,
                      accentColor: color,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildPricingInputField(
                      controller: _premiumPriceController,
                      label: 'Plano Premium (R\$)',
                      hint: 'Ex: 79.90',
                      icon: Icons.star_rounded,
                      accentColor: color,
                    ),
                  ),
                ],
              ),
            ],
            if (widget.productId == 'barberflow') ...[
              const SizedBox(height: 28),
              const Divider(color: Colors.white12, height: 1),
              const SizedBox(height: 24),
              const Text(
                'Liberação de Recursos no Plano Básico',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Selecione quais telas e recursos os assinantes do Plano Básico terão acesso.',
                style: TextStyle(color: textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0C10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                ),
                child: Column(
                  children: [
                    _buildFeatureToggle(
                      title: 'Agendamentos e Calendário',
                      subtitle: 'Essencial e sempre liberado',
                      value: true,
                      enabled: false,
                      accentColor: color,
                      onChanged: (_) {},
                    ),
                    const Divider(color: Colors.white12, height: 1),
                    _buildFeatureToggle(
                      title: 'Planos de Assinatura',
                      value: true,
                      enabled: false,
                      accentColor: color,
                      onChanged: (_) {},
                    ),
                    const Divider(color: Colors.white12, height: 1),
                    _buildFeatureToggle(
                      title: 'Catálogo de Serviços',
                      value: _basicPlanAllowServices,
                      enabled: true,
                      accentColor: color,
                      onChanged: (val) {
                        setState(() => _basicPlanAllowServices = val);
                      },
                    ),
                    const Divider(color: Colors.white12, height: 1),
                    _buildFeatureToggle(
                      title: 'Membros e Equipe',
                      value: _basicPlanAllowMembers,
                      enabled: true,
                      accentColor: color,
                      onChanged: (val) {
                        setState(() {
                          _basicPlanAllowMembers = val;
                          if (!val) {
                            _basicPlanOnlyBarbers = true;
                          }
                        });
                      },
                    ),
                    if (_basicPlanAllowMembers) ...[
                      const Divider(color: Colors.white12, height: 1),
                      Padding(
                        padding: const EdgeInsets.only(left: 16.0),
                        child: _buildFeatureToggle(
                          title: 'Restringir Equipe apenas a Barbeiros',
                          subtitle: 'Oculta Clientes e Administradores no Plano Básico',
                          value: _basicPlanOnlyBarbers,
                          enabled: true,
                          accentColor: color,
                          onChanged: (val) {
                            setState(() => _basicPlanOnlyBarbers = val);
                          },
                        ),
                      ),
                    ],
                    const Divider(color: Colors.white12, height: 1),
                    _buildFeatureToggle(
                      title: 'Painel Financeiro (Caixa e Gráficos)',
                      value: _basicPlanAllowFinance,
                      enabled: true,
                      accentColor: color,
                      onChanged: (val) {
                        setState(() => _basicPlanAllowFinance = val);
                      },
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
          Row(
            children: [
              Icon(Icons.info_outline, color: color.withValues(alpha: 0.7), size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'A Margem Bruta é calculada automaticamente baseada nos custos fixos recorrentes lançados para este produto.',
                  style: TextStyle(color: textSecondary, fontSize: 12),
                ),
              ),
            ],
          ),
          if (_pricingErrorMessage != null) ...[
            const SizedBox(height: 16),
            Text(
              _pricingErrorMessage!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 14),
            ),
          ],
          if (_pricingSuccessMessage != null) ...[
            const SizedBox(height: 16),
            Text(
              _pricingSuccessMessage!,
              style: const TextStyle(color: Colors.green, fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ],
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _isSavingPricing ? null : _savePricingChanges,
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: _isSavingPricing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text(
                      'SALVAR PRECIFICAÇÃO',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureToggle({
    required String title,
    String? subtitle,
    required bool value,
    required bool enabled,
    required Color accentColor,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      title: Text(
        title,
        style: TextStyle(
          color: enabled ? textPrimary : textPrimary.withValues(alpha: 0.5),
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                color: enabled ? textSecondary.withValues(alpha: 0.7) : textSecondary.withValues(alpha: 0.4),
                fontSize: 11,
              ),
            )
          : null,
      value: value,
      activeColor: accentColor,
      activeTrackColor: accentColor.withValues(alpha: 0.3),
      inactiveThumbColor: Colors.grey,
      inactiveTrackColor: Colors.white10,
      onChanged: enabled ? onChanged : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }

  Widget _buildPricingInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required Color accentColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white30),
            prefixIcon: Icon(icon, color: Colors.white38, size: 20),
            filled: true,
            fillColor: const Color(0xFF0B0C10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: accentColor, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildFitflowDashboardSection(Color color) {
    final dash = _fitflowDashboard;
    final lifecycle = Map<String, dynamic>.from(dash?['lifecycleCounts'] as Map? ?? {});
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surfaceColor.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_outlined, color: color),
              const SizedBox(width: 10),
              const Text(
                'MRR e CTs FitFlow',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              if (_isLoadingDashboard)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (dash != null) ...[
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _dashChip('MRR', 'R\$ ${(dash['mrr'] as num?)?.toStringAsFixed(2) ?? '0.00'}', color),
                _dashChip('Ativos', '${lifecycle['active'] ?? 0}', Colors.greenAccent),
                _dashChip('Pilotos', '${lifecycle['pilot'] ?? 0}', Colors.amberAccent),
                _dashChip('Parcerias', '${lifecycle['partnership'] ?? 0}', Colors.purpleAccent),
                _dashChip('Encerrados', '${lifecycle['closed'] ?? 0}', Colors.white38),
                _dashChip('Inadimplentes', '${dash['overdueCount'] ?? 0}', Colors.redAccent),
                _dashChip(
                  'Receita mês',
                  'R\$ ${(((dash['revenueThisMonth']?['setup'] as num?) ?? 0) + ((dash['revenueThisMonth']?['monthly'] as num?) ?? 0)).toStringAsFixed(2)}',
                  Colors.tealAccent,
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _generateMonthlyInvoices,
              icon: const Icon(Icons.calendar_month),
              label: const Text('Gerar mensalidades do dia'),
              style: ElevatedButton.styleFrom(backgroundColor: color),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dashChip(String label, String value, Color chipColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: chipColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: chipColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: chipColor, fontSize: 10, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildFinanceSection(String productId, Color color) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surfaceColor.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_balance_wallet, color: color, size: 28),
              const SizedBox(width: 12),
              const Text(
                'Painel Financeiro',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Visualize e gerencie os custos e despesas vinculados diretamente a este produto.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                context.push('/admin/products/$productId/finance', extra: widget.productData);
              },
              icon: const Icon(Icons.attach_money, color: Colors.black),
              label: const Text(
                'VER CUSTOS VINCULADOS',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentsSection(Color color) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surfaceColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.15), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.payment_rounded, color: color, size: 26),
              const SizedBox(width: 12),
              Text(
                widget.productId == 'guardian'
                    ? 'Histórico de Pagamentos (Sentinela GPS)'
                    : 'Histórico de Pagamentos (FitFlow)',
                style: const TextStyle(
                  color: textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              if (_isLoadingPayments)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(color: color, strokeWidth: 2),
                )
              else
                IconButton(
                  onPressed: _fetchPayments,
                  icon: Icon(Icons.refresh_rounded, color: color, size: 20),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            widget.productId == 'guardian'
                ? 'Todos os pagamentos e faturas geradas pelos clientes que assinam o rastreamento veicular.'
                : 'Todos os pagamentos e faturas geradas pelas academias que assinam o FitFlow ou seus adicionais.',
            style: const TextStyle(color: textSecondary, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 24),
          if (_isLoadingPayments && _payments.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 32.0),
                child: CircularProgressIndicator(color: Colors.white),
              ),
            )
          else if (_payments.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 32.0),
                child: Column(
                  children: [
                    Icon(Icons.receipt_long_outlined, color: Colors.white24, size: 48),
                    SizedBox(height: 12),
                    Text(
                      'Nenhum pagamento registrado no momento.',
                      style: TextStyle(color: textSecondary, fontSize: 14),
                    ),
                  ],
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: constraints.maxWidth,
                    ),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(color.withValues(alpha: 0.1)),
                      dataRowMinHeight: 48,
                      dataRowMaxHeight: 56,
                      columnSpacing: 20,
                      columns: const [
                        DataColumn(
                          label: Text(
                            'Cliente',
                            style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Plano',
                            style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Valor',
                            style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Status',
                            style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Método',
                            style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Criado em',
                            style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Pago em',
                            style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Ações',
                            style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                      rows: _payments.map((payment) {
                        final String clientName = payment['clientName'] ?? 'Cliente Desconhecido';
                        final String clientEmail = payment['clientEmail'] ?? '';
                        final String planName = payment['planName'] ?? 'N/A';
                        final double amount = (payment['amount'] as num?)?.toDouble() ?? 0.0;
                        final String status = payment['status'] ?? 'pending';
                        final String paymentMethod = payment['paymentMethod'] ?? 'N/A';
                        
                        final int? createdAtTimestamp = payment['createdAt'] as int?;
                        final int? paidAtTimestamp = payment['paidAt'] as int?;
                        
                        final String createdAtStr = createdAtTimestamp != null
                            ? _formatTimestamp(createdAtTimestamp)
                            : 'N/A';
                        final String paidAtStr = paidAtTimestamp != null
                            ? _formatTimestamp(paidAtTimestamp)
                            : 'N/A';

                        return DataRow(
                          cells: [
                            DataCell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    clientName,
                                    style: const TextStyle(color: textPrimary, fontWeight: FontWeight.w500),
                                  ),
                                  if (clientEmail.isNotEmpty)
                                    Text(
                                      clientEmail,
                                      style: const TextStyle(color: textSecondary, fontSize: 11),
                                    ),
                                ],
                              ),
                            ),
                            DataCell(
                              Text(
                                planName,
                                style: const TextStyle(color: textSecondary),
                              ),
                            ),
                            DataCell(
                              Text(
                                'R\$ ${amount.toStringAsFixed(2)}',
                                style: const TextStyle(color: textPrimary, fontWeight: FontWeight.w500),
                              ),
                            ),
                            DataCell(
                              _buildStatusBadge(status),
                            ),
                            DataCell(
                              Text(
                                paymentMethod.toUpperCase(),
                                style: const TextStyle(color: textSecondary),
                              ),
                            ),
                            DataCell(
                              Text(
                                createdAtStr,
                                style: const TextStyle(color: textSecondary),
                              ),
                            ),
                            DataCell(
                              Text(
                                paidAtStr,
                                style: TextStyle(
                                  color: paidAtTimestamp != null ? Colors.greenAccent : textSecondary,
                                  fontWeight: paidAtTimestamp != null ? FontWeight.w500 : FontWeight.normal,
                                ),
                              ),
                            ),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (status == 'pending') ...[
                                    TextButton.icon(
                                      onPressed: _isLoadingPayments
                                          ? null
                                          : () => _showConfirmMarkAsPaidDialog(payment['_id'] as String),
                                      icon: Icon(Icons.check_circle_outline, color: color, size: 16),
                                      label: Text(
                                        'Marcar Pago',
                                        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  IconButton(
                                    onPressed: _isLoadingPayments
                                        ? null
                                        : () => _showConfirmDeleteDialog(payment['_id'] as String),
                                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    tooltip: 'Excluir Fatura',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
