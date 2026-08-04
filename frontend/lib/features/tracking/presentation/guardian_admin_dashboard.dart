import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/widgets/flow_header.dart';
import 'package:go_router/go_router.dart';

// --- CONSTANTS & COLORS ---
const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color accentColor = Color(0xFF00FF66); // Verde Neon/Cyber
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class GuardianAdminDashboard extends ConsumerStatefulWidget {
  final int initialTab;
  const GuardianAdminDashboard({Key? key, this.initialTab = 0}) : super(key: key);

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
    // Agora o stream cuida disso, mas mantemos o método para o botão de refresh forçar se necessário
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
        // Pequeno delay para esperar a re-autenticação do novo banco
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) _setupStreams();
        });
      }
    });

    return Scaffold(
      backgroundColor: scaffoldBgColor,
      extendBodyBehindAppBar: true,
      appBar: FlowHeader(
        title: 'FLOW ADMIN',
        icon: Icons.admin_panel_settings,
        automaticallyImplyLeading: false,
        actions: [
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
            physics: const NeverScrollableScrollPhysics(), // Impede swipe para a aba oculta
            children: [
            // ABA: RASTREADORES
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
            
            // ABA: CLIENTES / USUÁRIOS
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
      floatingActionButton: _tabController.length > 0 && _tabController.index == 0 
          ? FloatingActionButton.extended(
              heroTag: 'fab_tracker',
              onPressed: _showAddTrackerBottomSheet,
              backgroundColor: accentColor,
              icon: const Icon(Icons.qr_code_scanner, color: Colors.black),
              label: const Text(
                'Escanear Rastreador',
                style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
              ),
            )
          : FloatingActionButton.extended(
              heroTag: 'fab_client',
              onPressed: _showAddClientBottomSheet,
              backgroundColor: accentColor,
              icon: const Icon(Icons.person_add, color: Colors.black),
              label: const Text(
                'Novo Cliente',
                style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
              ),
            ),
    );
  }

  Widget _buildSummarySection() {
    int countEstoque = _trackers.where((t) => (t['status'] ?? 'inactive') == 'inactive' && t['vehicle'] == null).length;
    int countAtivo = _trackers.where((t) => t['vehicle'] != null || (t['status'] == 'online')).length;
    int countManutencao = _trackers.where((t) => t['status'] == 'offline' || t['status'] == 'no_signal').length;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          double cardWidth = (constraints.maxWidth - 32) / 3;
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSummaryCard('Estoque', countEstoque.toString(), Icons.inventory_2, Colors.orange, cardWidth),
              _buildSummaryCard('Na Rua', countAtivo.toString(), Icons.directions_car, accentColor, cardWidth),
              _buildSummaryCard('Manutenção', countManutencao.toString(), Icons.build, Colors.redAccent, cardWidth),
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
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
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
      statusColor = accentColor;
      statusText = 'Ativo';
    } else if (status == 'offline' || status == 'no_signal') {
      statusColor = Colors.redAccent;
      statusText = 'Desconectado / Sem Sinal';
    } else {
      statusColor = Colors.orange;
      statusText = 'Em Estoque / Inativo';
    }

    return Card(
      color: surfaceColor,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                    color: statusColor.withOpacity(0.5),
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
            if (!hasVehicle)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    onPressed: () => _showAssignTrackerBottomSheet(tracker),
                    icon: const Icon(Icons.link, color: accentColor, size: 18),
                    label: const Text('Vincular', style: TextStyle(color: accentColor, fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.delete_forever, color: Colors.redAccent, size: 20),
                    tooltip: 'Excluir Rastreador',
                    onPressed: () => _confirmDeleteTracker(tracker),
                  ),
                ],
              )
            else
              IconButton(
                icon: const Icon(Icons.link_off, color: Colors.redAccent, size: 20),
                tooltip: 'Desvincular Veículo',
                onPressed: () => _confirmUnlinkTracker(tracker),
              ),
          ],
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
          color: surfaceColor,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                    color: isAtivo ? accentColor.withOpacity(0.2) : Colors.redAccent.withOpacity(0.2),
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
        backgroundColor: surfaceColor,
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
                // 1. Enviar e-mail de reset via Firebase Auth
                await FirebaseAuth.instance.sendPasswordResetEmail(email: email);

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('E-mail de recuperação enviado para $email'),
                      backgroundColor: Colors.green,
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

  void _showAddTrackerBottomSheet() {
    final imeiController = TextEditingController();
    final simController = TextEditingController();
    final modelController = TextEditingController();
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceColor,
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
                      'Novo Equipamento',
                      style: TextStyle(color: textPrimary, fontSize: 20, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    _buildModalTextField(imeiController, 'IMEI', Icons.confirmation_number, keyboardType: TextInputType.number),
                    const SizedBox(height: 16),
                    _buildModalTextField(simController, 'Chip M2M (ICCID/Número)', Icons.sim_card, keyboardType: TextInputType.number),
                    const SizedBox(height: 16),
                    _buildModalTextField(modelController, 'Modelo (Ex: CR300, TK905)', Icons.device_hub),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: isSaving ? null : () async {
                        if (imeiController.text.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('O IMEI é obrigatório.')),
                          );
                          return;
                        }

                        setModalState(() => isSaving = true);
                        try {
                          final convex = ref.read(convexClientProvider);
                          await convex.mutation('gt_trackers:create', {
                            'imei': imeiController.text.trim(),
                            'simCard': simController.text.trim(),
                            'model': modelController.text.trim().isEmpty ? 'Genérico' : modelController.text.trim(),
                          });

                          if (context.mounted) {
                            Navigator.pop(context);
                            _fetchTrackers();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Equipamento salvo com sucesso!'), backgroundColor: Colors.green),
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
                            'Salvar Equipamento',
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

  void _showAddClientBottomSheet() {
    final nameController = TextEditingController();
    final documentController = TextEditingController();
    final emailController = TextEditingController();
    final phoneController = TextEditingController();
    final passwordController = TextEditingController();
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceColor,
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
                        
                        setModalState(() => isSaving = true);
                        try {
                          // 0. Garante que o token do admin esteja atualizado antes da operação
                          final currentUser = FirebaseAuth.instance.currentUser;
                          if (currentUser != null) {
                            final freshToken = await currentUser.getIdToken(true);
                            if (freshToken != null) {
                              ref.read(convexClientProvider).setAuth(freshToken);
                            }
                          }

                          // 1. Criar usuário no Firebase Auth sem deslogar o admin usando FirebaseApp secundário
                          FirebaseApp secondaryApp;
                          try {
                            secondaryApp = Firebase.app('SecondaryApp');
                          } catch (e) {
                            secondaryApp = await Firebase.initializeApp(
                              name: 'SecondaryApp',
                              options: Firebase.app().options,
                            );
                          }
                          
                          final userCredential = await FirebaseAuth.instanceFor(app: secondaryApp)
                              .createUserWithEmailAndPassword(
                                email: emailController.text.trim(),
                                password: passwordController.text,
                              );
                          
                          final uid = userCredential.user?.uid;
                          if (uid == null) throw Exception("Falha ao criar o usuário no Firebase Auth.");
                          
                          // Formato padrão do Convex para tokenIdentifier do Firebase
                          final projectId = Firebase.app().options.projectId;
                          final tokenIdentifier = "https://securetoken.google.com/$projectId|$uid";

                          // 2. Criar cliente no Convex
                          final convex = ref.read(convexClientProvider);
                          await convex.mutation('gt_clients:create', {
                            'name': nameController.text,
                            'document': documentController.text,
                            'email': emailController.text.trim(),
                            'phone': phoneController.text.trim(),
                            'notes': '',
                            'tokenIdentifier': tokenIdentifier,
                          });
                          
                          // 3. Limpar a instância secundária para não vazar memória/sessão
                          await secondaryApp.delete();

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

  void _confirmUnlinkTracker(dynamic tracker) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        title: const Text('Desvincular Rastreador', style: TextStyle(color: textPrimary)),
        content: Text(
          'Tem certeza que deseja desvincular o IMEI ${tracker['imei']} do veículo atual?\n\nO equipamento voltará para o estoque.',
          style: const TextStyle(color: textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar', style: TextStyle(color: textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(context);
              try {
                final convex = ref.read(convexClientProvider);
                await convex.mutation('gt_trackers:unlinkVehicle', {'id': tracker['_id']});
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Rastreador desvinculado e enviado para o estoque.')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Erro ao desvincular: $e'), backgroundColor: Colors.redAccent),
                  );
                }
              }
            },
            child: const Text('Sim, Desvincular', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteTracker(dynamic tracker) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        title: const Text('Excluir Rastreador', style: TextStyle(color: textPrimary)),
        content: Text(
          'Tem certeza que deseja excluir o rastreador com IMEI ${tracker['imei']}?',
          style: const TextStyle(color: textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar', style: TextStyle(color: textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(context);
              try {
                final convex = ref.read(convexClientProvider);
                await convex.mutation('gt_trackers:remove', {'id': tracker['_id'] ?? tracker['id']});
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Rastreador excluído com sucesso!'), backgroundColor: Colors.green),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Erro ao excluir: $e'), backgroundColor: Colors.redAccent),
                  );
                }
              }
            },
            child: const Text('Confirmar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showAssignTrackerBottomSheet(dynamic tracker) {
    final plateController = TextEditingController();
    final brandController = TextEditingController();
    final modelController = TextEditingController();
    final yearController = TextEditingController();
    String? selectedClientId; // Usar ID em vez do objeto completo
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceColor,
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
                    Text(
                      'Instalar no Veículo\n(IMEI: ${tracker['imei']})',
                      style: const TextStyle(color: textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    const Text('Selecione o Cliente:', style: TextStyle(color: textSecondary, fontSize: 12)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: scaffoldBgColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: textSecondary.withOpacity(0.5)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedClientId,
                          dropdownColor: surfaceColor,
                          hint: const Text('Escolha um cliente', style: TextStyle(color: textSecondary)),
                          isExpanded: true,
                          style: const TextStyle(color: textPrimary),
                          items: _clients.map((client) {
                            return DropdownMenuItem<String>(
                              value: client['_id'] as String,
                              child: Text('${client['name']} (${client['document']})'),
                            );
                          }).toList(),
                          onChanged: (val) => setModalState(() => selectedClientId = val),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text('Dados do Veículo:', style: TextStyle(color: textSecondary, fontSize: 12)),
                    const SizedBox(height: 8),
                    _buildModalTextField(plateController, 'Placa (Ex: ABC1D23)', Icons.calendar_view_day),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _buildModalTextField(brandController, 'Marca', Icons.branding_watermark)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildModalTextField(modelController, 'Modelo', Icons.directions_car)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildModalTextField(yearController, 'Ano', Icons.calendar_today, keyboardType: TextInputType.number),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: isSaving ? null : () async {
                        if (selectedClientId == null || plateController.text.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Selecione um cliente e informe a placa.')),
                          );
                          return;
                        }

                        setModalState(() => isSaving = true);
                        try {
                          final convex = ref.read(convexClientProvider);
                          
                          // 1. Cria o veículo vinculado ao cliente e ao rastreador
                          await convex.mutation('gt_vehicles:create', {
                            'plate': plateController.text.trim().toUpperCase(),
                            'brand': brandController.text.trim(),
                            'model': modelController.text.trim(),
                            'year': int.tryParse(yearController.text) ?? DateTime.now().year,
                            'vehicleType': 'motorcycle',
                            'clientId': selectedClientId, // Agora usamos o ID diretamente
                            'trackerId': tracker['_id'],
                          });

                          if (context.mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Rastreador vinculado com sucesso!'), backgroundColor: Colors.green),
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
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: isSaving 
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                        : const Text('Finalizar Instalação', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 32),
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
