import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/utils/email_validator.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/theme/flow_background.dart';

// --- CONSTANTS & COLORS ---
const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color accentColor = Color(0xFF00E5FF); // Ciano neon/cyber
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class GuardianAdminDashboard extends ConsumerStatefulWidget {
  final int initialTab;
  final bool embeddedInTriforce;
  const GuardianAdminDashboard({
    super.key,
    this.initialTab = 0,
    this.embeddedInTriforce = false,
  });

  @override
  ConsumerState<GuardianAdminDashboard> createState() => _GuardianAdminDashboardState();
}

class _GuardianAdminDashboardState extends ConsumerState<GuardianAdminDashboard> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  // Dados de Clientes
  List<dynamic> _clients = [];
  bool _isLoadingClients = true;
  String? _clientsError;
  StreamSubscription? _clientsSubscription;

  // Dados de Rastreadores
  List<dynamic> _trackers = [];
  bool _isLoadingTrackers = true;
  String? _trackersError;
  StreamSubscription? _trackersSubscription;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
    _tabController.addListener(() {
      setState(() {});
    });
    _setupStreams();
  }

  @override
  void didUpdateWidget(GuardianAdminDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tabController.index = widget.initialTab;
    }
  }

  @override
  void dispose() {
    _clientsSubscription?.cancel();
    _trackersSubscription?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  void _setupStreams() {
    final convex = ref.read(convexClientProvider);
    
    // Stream de Clientes
    _clientsSubscription = convex.watchQuery('gt_clients:list', {}).listen(
      (result) {
        if (mounted) {
          setState(() {
            _clients = result as List<dynamic>;
            _isLoadingClients = false;
            _clientsError = null;
          });
        }
      },
      onError: (e) {
        if (mounted) {
          setState(() {
            _clientsError = e.toString();
            _isLoadingClients = false;
          });
        }
      },
    );

    // Stream de Rastreadores
    _trackersSubscription = convex.watchQuery('gt_trackers:list', {}).listen(
      (result) {
        if (mounted) {
          setState(() {
            _trackers = result as List<dynamic>;
            _isLoadingTrackers = false;
            _trackersError = null;
          });
        }
      },
      onError: (e) {
        if (mounted) {
          setState(() {
            _trackersError = e.toString();
            _isLoadingTrackers = false;
          });
        }
      },
    );
  }

  Future<void> _fetchClients() async {
    _clientsSubscription?.cancel();
    _setupStreams();
  }

  Future<void> _fetchTrackers() async {
    _trackersSubscription?.cancel();
    _setupStreams();
  }

  @override
  Widget build(BuildContext context) {
    // Escuta mudanças na URL do banco para reiniciar os streams de forma segura
    ref.listen(convexUrlProvider, (prev, next) {
      if (prev != next && mounted) {
        _clientsSubscription?.cancel();
        _trackersSubscription?.cancel();
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) _setupStreams();
        });
      }
    });

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: FlowHeader(
          title: 'PAINEL GUARDIAN',
          icon: Icons.admin_panel_settings,
          automaticallyImplyLeading: !widget.embeddedInTriforce,
          centerTitle: true,
          leading: widget.embeddedInTriforce
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => context.pop(),
                ),
          actions: [
            IconButton(
              icon: const Icon(Icons.add, color: accentColor),
              tooltip: 'Adicionar Rastreador',
              onPressed: () => context.push('/admin/trackers/new'),
            ),
            IconButton(
              icon: const Icon(Icons.map, color: accentColor),
              tooltip: 'Ver Mapa Global',
              onPressed: () => context.push('/admin/map'),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: TabBarView(
              controller: _tabController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                // ABA 0: RASTREADORES
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSummarySection(),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Lista de Rastreadores',
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.refresh, color: accentColor),
                            onPressed: _fetchTrackers,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _buildTrackerList(),
                    ),
                  ],
                ),
                
                // ABA 1: CLIENTES / USUÁRIOS
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Usuários / Clientes',
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.refresh, color: accentColor),
                            onPressed: _fetchClients,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _buildClientsList(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        floatingActionButton: _tabController.index == 1
            ? FloatingActionButton.extended(
                heroTag: 'fab_client',
                onPressed: _showAddClientBottomSheet,
                backgroundColor: accentColor,
                icon: const Icon(Icons.person_add, color: Colors.black),
                label: const Text(
                  'Novo Cliente',
                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildSummarySection() {
    int countEstoque = _trackers.where((t) => (t['status'] ?? 'inactive') == 'inactive' && t['vehicle'] == null).length;
    int countAtivo = _trackers.where((t) => t['vehicle'] != null || (t['status'] == 'online')).length;
    int countManutencao = _trackers.where((t) => t['status'] == 'offline' || t['status'] == 'no_signal').length;
    int countSleeping = _trackers.where((t) => t['status'] == 'sleeping').length;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          double cardWidth = (constraints.maxWidth - 48) / 4;
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSummaryCard('Estoque', countEstoque.toString(), Icons.inventory_2, Colors.orange, cardWidth),
              _buildSummaryCard('Na Rua', countAtivo.toString(), Icons.directions_car, accentColor, cardWidth),
              _buildSummaryCard('Em Descanso', countSleeping.toString(), Icons.bedtime_rounded, const Color(0xFFF59E0B), cardWidth),
              _buildSummaryCard('Problema', countManutencao.toString(), Icons.build, Colors.redAccent, cardWidth),
            ],
          );
        }
      ),
    );
  }

  Widget _buildSummaryCard(String title, String count, IconData icon, Color iconColor, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
      decoration: BoxDecoration(
        color: surfaceColor.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 28),
          const SizedBox(height: 8),
          Text(
            count,
            style: const TextStyle(color: textPrimary, fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(color: textSecondary, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTrackerList() {
    if (_isLoadingTrackers) {
      return const Center(
        child: CircularProgressIndicator(color: accentColor),
      );
    }

    if (_trackersError != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
            const SizedBox(height: 16),
            Text(
              'Erro ao carregar rastreadores:\n$_trackersError',
              textAlign: TextAlign.center,
              style: const TextStyle(color: textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _fetchTrackers,
              style: ElevatedButton.styleFrom(
                backgroundColor: surfaceColor,
                foregroundColor: textPrimary,
              ),
              child: const Text('Tentar Novamente'),
            ),
          ],
        ),
      );
    }

    if (_trackers.isEmpty) {
      return const Center(
        child: Text(
          'Nenhum rastreador cadastrado ainda.',
          style: TextStyle(color: textSecondary),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 80),
      itemCount: _trackers.length,
      itemBuilder: (context, index) {
        final tracker = _trackers[index];
        return _buildTrackerCard(tracker);
      },
    );
  }

  Widget _buildTrackerCard(dynamic tracker) {
    Color statusColor;
    String statusText;
    
    final status = tracker['status'] ?? 'inactive';
    final hasVehicle = tracker['vehicle'] != null;

    if (hasVehicle || status == 'online') {
      statusColor = const Color(0xFF10B981); // Verde Esmeralda
      statusText = 'Ativo';
    } else if (status == 'sleeping') {
      statusColor = const Color(0xFFF59E0B); // Âmbar — modo descanso normal
      statusText = 'Em Descanso';
    } else if (status == 'offline' || status == 'no_signal') {
      statusColor = Colors.redAccent;
      statusText = 'Desconectado / Sem Sinal';
    } else {
      statusColor = Colors.orange;
      statusText = 'Em Estoque';
    }

    return Card(
      color: surfaceColor.withValues(alpha: 0.75),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
      ),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          context.push('/admin/trackers/${tracker['_id']}', extra: tracker);
        },
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: statusColor.withValues(alpha: 0.4),
                      blurRadius: 6,
                      spreadRadius: 1,
                    )
                  ]
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'IMEI: ${tracker['imei']}',
                      style: const TextStyle(color: textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'SIM: ${tracker['simCard'] ?? 'N/A'}',
                      style: const TextStyle(color: textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasVehicle ? 'Veículo: ${tracker['vehicle']?['plate'] ?? tracker['vehicle']?['model'] ?? 'Desconhecido'}' : 'Status: $statusText',
                      style: const TextStyle(color: textSecondary, fontSize: 12, fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white24,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClientsList() {
    if (_isLoadingClients) {
      return const Center(
        child: CircularProgressIndicator(color: accentColor),
      );
    }

    if (_clientsError != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
            const SizedBox(height: 16),
            Text(
              'Erro ao carregar clientes:\n$_clientsError',
              textAlign: TextAlign.center,
              style: const TextStyle(color: textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _fetchClients,
              style: ElevatedButton.styleFrom(
                backgroundColor: surfaceColor,
                foregroundColor: textPrimary,
              ),
              child: const Text('Tentar Novamente'),
            ),
          ],
        ),
      );
    }

    if (_clients.isEmpty) {
      return const Center(
        child: Text(
          'Nenhum cliente cadastrado ainda.',
          style: TextStyle(color: textSecondary),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 80),
      itemCount: _clients.length,
      itemBuilder: (context, index) {
        final client = _clients[index];
        final name = client['name'] ?? 'Sem nome';
        final email = client['email'] ?? 'Sem e-mail';
        final phone = client['phone'] ?? 'Sem telefone';
        final status = client['status'] ?? 'inactive';
        final isAtivo = status == 'active';
        
        return Card(
          color: surfaceColor.withValues(alpha: 0.75),
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
          ),
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: scaffoldBgColor,
                  child: Text(
                    name.substring(0, 1).toUpperCase(),
                    style: const TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(color: textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: const TextStyle(color: textSecondary, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        phone,
                        style: const TextStyle(color: textSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.lock_reset, color: accentColor, size: 22),
                  tooltip: 'Resetar Senha',
                  onPressed: () => _confirmPasswordReset(client),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isAtivo ? accentColor.withValues(alpha: 0.2) : Colors.redAccent.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isAtivo ? accentColor : Colors.redAccent),
                  ),
                  child: Text(
                    isAtivo ? 'ATIVO' : 'INATIVO',
                    style: TextStyle(
                      color: isAtivo ? accentColor : Colors.redAccent,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmPasswordReset(dynamic client) {
    final email = client['email'] ?? '';
    if (email.isEmpty) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E26),
        title: const Text('Resetar Senha', style: TextStyle(color: textPrimary)),
        content: Text(
          'Deseja enviar um e-mail de recuperação de senha para ${client['name']}?\n\nO e-mail será enviado para: $email',
          style: const TextStyle(color: textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar', style: TextStyle(color: textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: accentColor),
            onPressed: () async {
              Navigator.pop(context);
              try {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Para resetar a senha de $email, use o painel Admin > Usuários ou contate o suporte.',
                      ),
                      backgroundColor: Colors.orange,
                      duration: const Duration(seconds: 5),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Erro ao enviar e-mail: $e'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              }
            },
            child: const Text('Enviar E-mail', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showAddClientBottomSheet() {
    final nameController = TextEditingController();
    final documentController = TextEditingController();
    final emailController = TextEditingController();
    final phoneController = TextEditingController();
    final passwordController = TextEditingController();
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E26),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 20,
                right: 20,
                top: 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Novo Cliente Guardian',
                      style: TextStyle(color: textPrimary, fontSize: 20, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    _buildModalTextField(nameController, 'Nome Completo', Icons.person),
                    const SizedBox(height: 16),
                    _buildModalTextField(documentController, 'CPF / CNPJ', Icons.badge),
                    const SizedBox(height: 16),
                    _buildModalTextField(emailController, 'E-mail', Icons.email, keyboardType: TextInputType.emailAddress),
                    const SizedBox(height: 16),
                    _buildModalTextField(phoneController, 'Telefone', Icons.phone, keyboardType: TextInputType.phone),
                    const SizedBox(height: 16),
                    _buildModalTextField(passwordController, 'Senha de Acesso Inicial', Icons.lock, obscureText: true),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: isSaving ? null : () async {
                        if (nameController.text.isEmpty || documentController.text.isEmpty || emailController.text.isEmpty || passwordController.text.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Nome, Documento, E-mail e Senha são obrigatórios para criar o acesso.')),
                          );
                          return;
                        }

                        final emailError = validateEmail(emailController.text);
                        if (emailError != null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(emailError)),
                          );
                          return;
                        }
                        
                        setModalState(() => isSaving = true);
                        try {
                          final prefs = await SharedPreferences.getInstance();
                          final adminToken = prefs.getString('auth_jwt_token') ?? '';
                          await ref.read(authServiceProvider).createUser(
                            token: adminToken,
                            email: emailController.text.trim(),
                            password: passwordController.text,
                            role: 'tracker_user',
                          );

                          final convex = ref.read(convexClientProvider);
                          await convex.mutation('gt_clients:create', {
                            'name': nameController.text,
                            'document': documentController.text,
                            'email': emailController.text.trim(),
                            'phone': phoneController.text.trim(),
                            'notes': '',
                          });

                          if (context.mounted) {
                            Navigator.pop(context);
                            _fetchClients();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Cliente criado com sucesso!'), backgroundColor: Colors.green),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.redAccent),
                            );
                          }
                        } finally {
                          setModalState(() => isSaving = false);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accentColor,
                        foregroundColor: Colors.black,
                        disabledBackgroundColor: Colors.grey,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isSaving 
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                        : const Text(
                            'Salvar Cliente',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          }
        );
      },
    );
  }

  Widget _buildModalTextField(TextEditingController controller, String label, IconData icon, {TextInputType? keyboardType, bool obscureText = false}) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      style: const TextStyle(color: textPrimary),
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: textSecondary),
        prefixIcon: Icon(icon, color: textSecondary),
        filled: true,
        fillColor: surfaceColor,
        enabledBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: textSecondary),
          borderRadius: BorderRadius.circular(12),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: accentColor),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
