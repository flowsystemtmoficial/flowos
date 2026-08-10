import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/network/convex_client.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class FlowOSProductDetailsScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? productData;

  const FlowOSProductDetailsScreen({super.key, this.productData});

  @override
  ConsumerState<FlowOSProductDetailsScreen> createState() => _FlowOSProductDetailsScreenState();
}

class _FlowOSProductDetailsScreenState extends ConsumerState<FlowOSProductDetailsScreen> {
  final _monthlyPriceController = TextEditingController();
  final _setupFeeController = TextEditingController();

  bool _isLoading = true;
  bool _isSavingPricing = false;
  String? _pricingErrorMessage;
  String? _pricingSuccessMessage;

  // Kanban Tasks State
  List<dynamic> _productTasks = [];
  bool _isLoadingTasks = false;
  String? _taskErrorMessage;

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
    _fetchProductTasks();
  }

  @override
  void dispose() {
    _monthlyPriceController.dispose();
    _setupFeeController.dispose();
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
      default:
        return productId;
    }
  }

  Future<void> _fetchCurrentConfig() async {
    if (widget.productData == null) return;
    final productId = widget.productData!['id'] as String;
    final ecosystem = _getEcosystemName(productId);

    setState(() {
      _isLoading = true;
    });

    try {
      final masterUrl = () {
        if (kIsWeb) {
          final host = Uri.base.host;
          if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
            return "";
          }
        }
        return "http://167.172.136.42:4000";
      }();
      final masterClient = ConvexClient(masterUrl);

      final result = await masterClient.query('system:getConfigByEcosystem', {
        'ecosystem': ecosystem,
      });

      if (result != null) {
        setState(() {
          final double defaultPrice = (widget.productData!['monthly_price'] as num?)?.toDouble() ?? 0.0;
          final double defaultSetup = (widget.productData!['setup_fee'] as num?)?.toDouble() ?? 0.0;

          final double dbPrice = (result['monthlyPrice'] as num?)?.toDouble() ?? 0.0;
          final double dbSetup = (result['setupFee'] as num?)?.toDouble() ?? 0.0;

          _monthlyPriceController.text = dbPrice > 0 ? dbPrice.toStringAsFixed(2) : defaultPrice.toStringAsFixed(2);
          _setupFeeController.text = dbSetup > 0 ? dbSetup.toStringAsFixed(2) : defaultSetup.toStringAsFixed(2);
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

  Future<void> _savePricingChanges() async {
    if (widget.productData == null) return;
    final productId = widget.productData!['id'] as String;
    final ecosystem = _getEcosystemName(productId);

    setState(() {
      _isSavingPricing = true;
      _pricingErrorMessage = null;
      _pricingSuccessMessage = null;
    });

    try {
      final masterUrl = () {
        if (kIsWeb) {
          final host = Uri.base.host;
          if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
            return "";
          }
        }
        return "http://167.172.136.42:4000";
      }();
      final masterClient = ConvexClient(masterUrl);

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

      await masterClient.mutation('system:updateEcosystemVisuals', {
        'ecosystem': ecosystem,
        'logoUrl': currentLogo,
        'videoUrl': currentVideo,
        'primaryColor': currentColor,
        'monthlyPrice': monthlyPrice,
        'setupFee': setupFee,
      });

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
    if (widget.productData == null) {
      return Scaffold(
        backgroundColor: scaffoldBgColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: const Center(
          child: Text('Produto não encontrado.', style: TextStyle(color: textPrimary)),
        ),
      );
    }

    final String name = widget.productData!['name'] ?? 'Produto';
    final String description = widget.productData!['description'] ?? '';
    final IconData icon = widget.productData!['icon'] ?? Icons.apps;
    final Color color = widget.productData!['color'] ?? Colors.blueAccent;
    final List<String> features = List<String>.from(widget.productData!['features'] ?? []);

    return Scaffold(
      backgroundColor: scaffoldBgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: color),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 8),
            Text(
              name,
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
                    _buildHeroSection(name, description, icon, color),
                    const SizedBox(height: 32),
                    _buildBrandingCard(widget.productData!['id'], color),
                    const SizedBox(height: 32),
                    _buildPricingSection(color),
                    const SizedBox(height: 32),
                    _buildFeaturesList(features, color),
                    const SizedBox(height: 32),
                    _buildFinanceSection(widget.productData!['id'], color),
                    const SizedBox(height: 32),
                    _buildTasksSection(widget.productData!['id'], color),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildHeroSection(String name, String description, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: surfaceColor.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.1),
            blurRadius: 20,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 64),
          ),
          const SizedBox(height: 24),
          Text(
            name,
            style: const TextStyle(
              color: textPrimary,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            description,
            style: const TextStyle(
              color: textSecondary,
              fontSize: 16,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildBrandingCard(String productId, Color color) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isWeb = screenWidth >= 900;
    final double cardHeight = isWeb ? 180.0 : 160.0;

    return Container(
      height: cardHeight,
      decoration: BoxDecoration(
        color: const Color(0xFF16161C).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FractionallySizedBox(
                    widthFactor: 0.7,
                    child: ShaderMask(
                      shaderCallback: (rect) {
                        return LinearGradient(
                          begin: Alignment.centerRight,
                          end: Alignment.centerLeft,
                          colors: [
                            Colors.black.withValues(alpha: 0.55),
                            Colors.transparent,
                          ],
                        ).createShader(rect);
                      },
                      blendMode: BlendMode.dstIn,
                      child: Image.asset(
                        'assets/imagens/fga_culture_cover.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: color.withValues(alpha: 0.2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      context.push('/admin/products/$productId/branding', extra: widget.productData);
                    },
                    borderRadius: BorderRadius.circular(24),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'VISUAL E PERSONALIZAÇÃO',
                                  style: GoogleFonts.inter(
                                    color: color,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Personalização de Marca',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: isWeb ? 22 : 20,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Defina o logotipo do produto, vídeo de login, cor primária e mídias do ecossistema.',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: Colors.white.withValues(alpha: 0.6),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios,
                            color: Colors.white.withValues(alpha: 0.3),
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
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



  Widget _buildFeaturesList(List<String> features, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Principais Funcionalidades',
          style: TextStyle(
            color: textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        ...features.map((feature) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surfaceColor.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.1)),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle, color: color, size: 24),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    feature,
                    style: const TextStyle(
                      color: textPrimary,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  // --- KANBAN TASKS LOGIC ---

  Future<void> _fetchProductTasks() async {
    if (widget.productData == null) return;
    final productId = widget.productData!['id'] as String;

    setState(() {
      _isLoadingTasks = true;
      _taskErrorMessage = null;
    });

    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_tasks:list', {'productId': productId});
      if (mounted) {
        setState(() {
          _productTasks = List<dynamic>.from(result ?? []).where((t) => t['productId'] == productId).toList();
          _isLoadingTasks = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _taskErrorMessage = e.toString();
          _isLoadingTasks = false;
        });
      }
    }
  }


  
  Future<void> _updateTaskStatus(String id, String newStatus) async {
    setState(() {
      final idx = _productTasks.indexWhere((t) => t['_id'] == id);
      if (idx != -1) {
        _productTasks[idx]['status'] = newStatus;
      }
    });
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:updateStatus', {
        'id': id,
        'status': newStatus,
      });
      _fetchProductTasks();
    } catch (e) {
      _fetchProductTasks();
    }
  }

  Future<void> _deleteTask(String id) async {
    setState(() => _isLoadingTasks = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:remove', {'id': id});
      _fetchProductTasks();
    } catch (e) {
      setState(() => _isLoadingTasks = false);
    }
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

  Widget _buildTasksSection(String productId, Color color) {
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.assignment_rounded, color: color, size: 24),
                  const SizedBox(width: 10),
                  const Text(
                    'Tarefas do Produto (Kanban)',
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: Icon(Icons.add_circle, color: color),
                onPressed: () async {
                  final result = await context.push<bool>(
                    '/admin/products/$productId/tasks/new',
                    extra: widget.productData,
                  );
                  if (result == true) {
                    _fetchProductTasks();
                  }
                },
                tooltip: 'Nova Tarefa',
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Estas tarefas serão exibidas no quadro Kanban global.',
            style: TextStyle(color: textSecondary, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 16),
          if (_isLoadingTasks)
            const Center(child: Padding(padding: EdgeInsets.all(16.0), child: CircularProgressIndicator()))
          else if (_taskErrorMessage != null)
            Center(child: Padding(padding: const EdgeInsets.all(16.0), child: Text('Erro: $_taskErrorMessage', style: const TextStyle(color: Colors.redAccent))))
          else if (_productTasks.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 32.0),
                child: Text('Nenhuma tarefa cadastrada para este produto.', style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _productTasks.length,
              separatorBuilder: (context, index) => const Divider(color: Colors.white10, height: 1),
              itemBuilder: (context, index) {
                final task = _productTasks[index];
                final status = task['status'] ?? 'todo';
                final priority = task['priority'] ?? 'medium';
                
                String statusText = 'A FAZER';
                Color statusColor = Colors.blueGrey;
                if (status == 'in_progress') { statusText = 'EM PROGRESSO'; statusColor = Colors.amber; }
                else if (status == 'review') { statusText = 'EM REVISÃO'; statusColor = Colors.purpleAccent; }
                else if (status == 'done') { statusText = 'CONCLUÍDO'; statusColor = const Color(0xFF007788); }

                Color priorityColor = Colors.blueAccent;
                if (priority == 'high') priorityColor = Colors.redAccent;
                if (priority == 'low') priorityColor = Colors.greenAccent;

                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(task['title'] ?? '', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (task['description'] != null && task['description'].toString().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4.0, bottom: 8.0),
                          child: Text(task['description'], style: const TextStyle(color: textSecondary, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis),
                        ),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(4)),
                            child: Text(statusText, style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.flag, color: priorityColor, size: 14),
                        ],
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.move_up, color: Colors.white54, size: 20),
                        color: surfaceColor,
                        tooltip: 'Mover Status',
                        onSelected: (newStatus) => _updateTaskStatus(task['_id'], newStatus),
                        itemBuilder: (context) => [
                          if (status != 'todo') const PopupMenuItem(value: 'todo', child: Text('A Fazer', style: TextStyle(color: Colors.white))),
                          if (status != 'in_progress') const PopupMenuItem(value: 'in_progress', child: Text('Em Progresso', style: TextStyle(color: Colors.white))),
                          if (status != 'review') const PopupMenuItem(value: 'review', child: Text('Em Revisão', style: TextStyle(color: Colors.white))),
                          if (status != 'done') const PopupMenuItem(value: 'done', child: Text('Concluído', style: TextStyle(color: Colors.white))),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.white30, size: 20),
                        onPressed: () => _deleteTask(task['_id']),
                        tooltip: 'Excluir',
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
