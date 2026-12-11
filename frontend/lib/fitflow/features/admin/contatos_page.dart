import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/touch_scale_effect.dart';

/// Modelo de Contato Inteligente
class _ContactItem {
  final String id;
  String name;
  String phone;
  String? email;
  String modality;
  String status; // 'active_student', 'hot_lead', 'trial', 'inactive', 'new_lead'
  String origin; // WhatsApp, Instagram, Indicação, Presencial
  String lastInteraction;
  String? notes;
  Color avatarColor;

  _ContactItem({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    required this.modality,
    required this.status,
    required this.origin,
    required this.lastInteraction,
    this.notes,
    required this.avatarColor,
  });
}

class ContatosPage extends ConsumerStatefulWidget {
  const ContatosPage({super.key});

  @override
  ConsumerState<ContatosPage> createState() => _ContatosPageState();
}

class _ContatosPageState extends ConsumerState<ContatosPage> {
  String _selectedSegment = 'all'; // all, active_student, hot_lead, trial, inactive
  String _selectedModality = 'Todas';
  String _searchQuery = '';
  bool _isLoading = false;

  late List<_ContactItem> _contacts;

  @override
  void initState() {
    super.initState();
    _initContacts();
    _loadBackendContacts();
  }

  void _initContacts() {
    _contacts = [
      _ContactItem(
        id: 'c1',
        name: 'Roberto Tuji',
        phone: '(11) 98765-4321',
        email: 'roberto.tuji@email.com',
        modality: 'Jiu-Jitsu',
        status: 'hot_lead',
        origin: 'WhatsApp',
        lastInteraction: 'Hoje às 11:04',
        notes: 'Interessado no plano noturno das 19h com foco em condicionamento físico.',
        avatarColor: const Color(0xFF0D9488),
      ),
      _ContactItem(
        id: 'c2',
        name: 'Giovani John',
        phone: '(11) 99988-7766',
        email: 'giovani.john@email.com',
        modality: 'Muay Thai',
        status: 'trial',
        origin: 'Instagram',
        lastInteraction: 'Hoje às 12:00',
        notes: 'Aula experimental agendada para hoje às 19h30 com o professor Lucas.',
        avatarColor: const Color(0xFFE11D48),
      ),
      _ContactItem(
        id: 'c3',
        name: 'Lucas Vieira',
        phone: '(11) 98888-2211',
        email: 'lucas.vieira@email.com',
        modality: 'Jiu-Jitsu (Faixa Azul)',
        status: 'active_student',
        origin: 'Indicação',
        lastInteraction: 'Ontem às 18:36',
        notes: 'Aluno com plano semestral ativo, frequência de 4x por semana.',
        avatarColor: const Color(0xFF0284C7),
      ),
      _ContactItem(
        id: 'c4',
        name: 'Camila Santos',
        phone: '(11) 97777-3344',
        email: 'camila.s@email.com',
        modality: 'Funcional & Boxe',
        status: 'new_lead',
        origin: 'WhatsApp',
        lastInteraction: 'Ontem às 15:20',
        notes: 'Perguntou sobre treinos aos sábados pela manhã.',
        avatarColor: const Color(0xFF8B5CF6),
      ),
      _ContactItem(
        id: 'c5',
        name: 'Marcos Vinicius',
        phone: '(11) 96666-4455',
        email: 'marcos.v@email.com',
        modality: 'Jiu-Jitsu',
        status: 'hot_lead',
        origin: 'Google',
        lastInteraction: 'Há 2 dias',
        notes: 'Treinou experimental na terça, proposta de plano anual enviada.',
        avatarColor: const Color(0xFFF59E0B),
      ),
      _ContactItem(
        id: 'c6',
        name: 'Juliana Costa',
        phone: '(11) 94444-8899',
        email: 'juliana.costa@email.com',
        modality: 'Boxe',
        status: 'active_student',
        origin: 'Presencial',
        lastInteraction: 'Ontem às 20:10',
        notes: 'Aluna ativa no plano trimestral, treina às 18h.',
        avatarColor: const Color(0xFF10B981),
      ),
      _ContactItem(
        id: 'c7',
        name: 'André Ramos',
        phone: '(11) 93333-1122',
        email: 'andre.ramos@email.com',
        modality: 'Jiu-Jitsu',
        status: 'inactive',
        origin: 'Indicação',
        lastInteraction: 'Há 2 semanas',
        notes: 'Ex-aluno. Parou por conta de viagem a trabalho. Elegível para reativação.',
        avatarColor: const Color(0xFF64748B),
      ),
      _ContactItem(
        id: 'c8',
        name: 'Felipe Alcantara',
        phone: '(11) 95555-6677',
        email: 'felipe.a@email.com',
        modality: 'Muay Thai',
        status: 'trial',
        origin: 'Instagram',
        lastInteraction: 'Ontem às 17:45',
        notes: 'Experimental amanhã às 18h. Primeira experiência com artes marciais.',
        avatarColor: const Color(0xFFD97706),
      ),
    ];
  }

  Future<void> _loadBackendContacts() async {
    setState(() => _isLoading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) return;
      final client = auth.authService.client;

      // 1. Busca conversas do WhatsApp
      final remoteList = await client.query('communications:listConversations', {'token': token});
      if (remoteList is List && remoteList.isNotEmpty && mounted) {
        final List<_ContactItem> backendContacts = [];
        for (var i = 0; i < remoteList.length; i++) {
          final c = Map<String, dynamic>.from(remoteList[i]);
          final phone = '${c['remoteJid'] ?? ''}'.split('@').first;
          final name = (c['memberName'] ?? c['contactName'] ?? (phone.isNotEmpty ? phone : 'Contato $i')).toString();

          String status = 'new_lead';
          if (c['serviceStatus'] == 'new_interest') {
            status = 'new_lead';
          } else if (c['serviceStatus'] == 'waiting_team' || c['mode'] == 'human') {
            status = 'hot_lead';
          } else if (c['serviceStatus'] == 'resolved') {
            status = 'active_student';
          }

          backendContacts.add(_ContactItem(
            id: (c['id'] ?? 'crm_contact_$i').toString(),
            name: name,
            phone: phone.isNotEmpty ? phone : '(WhatsApp)',
            modality: 'Lutas & Fitness',
            status: status,
            origin: 'WhatsApp',
            lastInteraction: 'Recente no WhatsApp',
            notes: (c['lastBody'] ?? 'Conversa registrada no atendimento').toString(),
            avatarColor: Colors.primaries[i % Colors.primaries.length],
          ));
        }

        // Unifica com a base local evitando duplicados
        final existingNames = _contacts.map((x) => x.name.toLowerCase()).toSet();
        for (final bc in backendContacts) {
          if (!existingNames.contains(bc.name.toLowerCase())) {
            _contacts.insert(0, bc);
          }
        }
      }

      // 2. Busca alunos cadastrados da academia via members se houver
      try {
        final membersData = await client.query('members:listByCTPaginated', {
          'token': token,
          'role': 'student',
          'paginationOpts': {'numItems': 20},
        });
        if (membersData is Map && membersData['page'] is List && mounted) {
          final members = membersData['page'] as List;
          final existingPhones = _contacts.map((x) => x.phone.replaceAll(RegExp(r'\D'), '')).toSet();
          for (final m in members) {
            final mName = (m['name'] ?? 'Aluno').toString();
            final mPhone = (m['phone'] ?? '').toString();
            final rawPhone = mPhone.replaceAll(RegExp(r'\D'), '');
            if (rawPhone.isNotEmpty && !existingPhones.contains(rawPhone)) {
              _contacts.insert(
                0,
                _ContactItem(
                  id: (m['_id'] ?? m['id'] ?? 'm_${DateTime.now().millisecondsSinceEpoch}').toString(),
                  name: mName,
                  phone: mPhone,
                  email: m['email']?.toString(),
                  modality: (m['modality'] ?? 'Jiu-Jitsu').toString(),
                  status: (m['active'] == false || m['isDefaulter'] == true) ? 'inactive' : 'active_student',
                  origin: 'Cadastro CT',
                  lastInteraction: 'Matrícula Ativa',
                  notes: 'Aluno registrado no sistema da academia.',
                  avatarColor: const Color(0xFF10B981),
                ),
              );
            }
          }
        }
      } catch (_) {}
    } catch (e) {
      debugPrint('Erro ao carregar contatos do backend: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openCreateContactModal() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String selectedModality = 'Jiu-Jitsu';
    String selectedStatus = 'hot_lead';
    String selectedOrigin = 'WhatsApp';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF101217),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              20,
              24,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF22C55E).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.person_add_alt_1_rounded, color: Color(0xFF22C55E), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Novo Contato',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Cadastre um aluno ou lead na base',
                            style: GoogleFonts.inter(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  _buildInputLabel('Nome Completo'),
                  _buildTextField(nameCtrl, 'Ex: Carlos Eduardo'),
                  const SizedBox(height: 14),

                  _buildInputLabel('WhatsApp / Telefone'),
                  _buildTextField(phoneCtrl, 'Ex: (11) 98765-4321', keyboardType: TextInputType.phone),
                  const SizedBox(height: 14),

                  _buildInputLabel('E-mail (opcional)'),
                  _buildTextField(emailCtrl, 'Ex: carlos@email.com', keyboardType: TextInputType.emailAddress),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildInputLabel('Modalidade'),
                            _buildDropdown(
                              value: selectedModality,
                              items: ['Jiu-Jitsu', 'Muay Thai', 'Boxe', 'Funcional', 'Musculação'],
                              onChanged: (v) => setModalState(() => selectedModality = v!),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildInputLabel('Segmento / Status'),
                            _buildDropdown(
                              value: selectedStatus,
                              items: const [
                                'hot_lead',
                                'active_student',
                                'trial',
                                'new_lead',
                                'inactive',
                              ],
                              labels: const {
                                'hot_lead': 'Lead Quente',
                                'active_student': 'Aluno Ativo',
                                'trial': 'Experimental',
                                'new_lead': 'Novo Contato',
                                'inactive': 'Inativo',
                              },
                              onChanged: (v) => setModalState(() => selectedStatus = v!),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  _buildInputLabel('Observações'),
                  _buildTextField(notesCtrl, 'Ex: Veio por indicação, quer treinar às 19h...', maxLines: 2),
                  const SizedBox(height: 22),

                  TouchScaleEffect(
                    onTap: () {
                      if (nameCtrl.text.trim().isEmpty) return;
                      final newContact = _ContactItem(
                        id: 'c_${DateTime.now().millisecondsSinceEpoch}',
                        name: nameCtrl.text.trim(),
                        phone: phoneCtrl.text.trim(),
                        email: emailCtrl.text.trim().isNotEmpty ? emailCtrl.text.trim() : null,
                        modality: selectedModality,
                        status: selectedStatus,
                        origin: selectedOrigin,
                        lastInteraction: 'Cadastrado agora',
                        notes: notesCtrl.text.trim(),
                        avatarColor: const Color(0xFF22C55E),
                      );

                      setState(() {
                        _contacts.insert(0, newContact);
                      });
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Contato salvo com sucesso!')),
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: Text(
                          'Salvar Contato',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showContactDetailModal(_ContactItem contact) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF101217),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: contact.avatarColor,
                  child: Text(
                    contact.name.isNotEmpty ? contact.name[0].toUpperCase() : 'C',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        contact.name,
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        contact.phone,
                        style: GoogleFonts.inter(
                          color: const Color(0xFF22C55E),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildStatusBadge(contact.status),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(color: Colors.white12),
            const SizedBox(height: 12),

            _buildDetailRow('Modalidade de Treino', contact.modality, Icons.sports_martial_arts),
            const SizedBox(height: 10),
            _buildDetailRow('Canal de Origem', contact.origin, Icons.hub_outlined),
            const SizedBox(height: 10),
            _buildDetailRow('Última Interação', contact.lastInteraction, Icons.access_time_rounded),
            if (contact.email != null) ...[
              const SizedBox(height: 10),
              _buildDetailRow('E-mail', contact.email!, Icons.email_outlined),
            ],
            if (contact.notes != null && contact.notes!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Observações & Histórico',
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF161822),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: Text(
                  contact.notes!,
                  style: GoogleFonts.inter(color: Colors.white70, fontSize: 12.5, height: 1.35),
                ),
              ),
            ],
            const SizedBox(height: 24),

            // Ações principais
            Row(
              children: [
                Expanded(
                  child: TouchScaleEffect(
                    onTap: () {
                      Navigator.pop(ctx);
                      context.go('/admin/painel/operacao/atendimento');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            'Abrir WhatsApp',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TouchScaleEffect(
                    onTap: () {
                      Navigator.pop(ctx);
                      context.go('/admin/painel/operacao/pipeline');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3B82F6).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF3B82F6).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(CupertinoIcons.rectangle_split_3x1, color: Color(0xFF60A5FA), size: 16),
                          const SizedBox(width: 8),
                          Text(
                            'Ver no Funil',
                            style: GoogleFonts.inter(
                              color: const Color(0xFF60A5FA),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.white38),
        const SizedBox(width: 10),
        Text(
          '$label: ',
          style: GoogleFonts.inter(color: Colors.white38, fontSize: 12),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildInputLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: Colors.white70,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController ctrl, String hint, {TextInputType? keyboardType, int maxLines = 1}) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF161822),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: TextField(
        controller: ctrl,
        keyboardType: keyboardType,
        maxLines: maxLines,
        style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 13),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required String value,
    required List<String> items,
    Map<String, String>? labels,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF161822),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          dropdownColor: const Color(0xFF161822),
          style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
          items: items.map((m) {
            return DropdownMenuItem(
              value: m,
              child: Text(labels?[m] ?? m),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredContacts = _contacts.where((c) {
      if (_selectedSegment != 'all' && c.status != _selectedSegment) {
        return false;
      }
      if (_selectedModality != 'Todas' && !c.modality.contains(_selectedModality)) {
        return false;
      }
      if (_searchQuery.isNotEmpty &&
          !c.name.toLowerCase().contains(_searchQuery.toLowerCase()) &&
          !c.phone.contains(_searchQuery)) {
        return false;
      }
      return true;
    }).toList();

    // Métricas
    final totalCount = _contacts.length;
    final activeStudentsCount = _contacts.where((c) => c.status == 'active_student').length;
    final hotLeadsCount = _contacts.where((c) => c.status == 'hot_lead' || c.status == 'trial').length;
    final inactiveCount = _contacts.where((c) => c.status == 'inactive').length;

    return Scaffold(
      backgroundColor: const Color(0xFF070709),
      body: AnimatedBackground(
        child: Column(
          children: [
            // Top Bar
            _buildTopHeader(),

            // KPIs Estratégicos
            _buildKpisBar(
              totalCount: totalCount,
              activeCount: activeStudentsCount,
              hotLeadsCount: hotLeadsCount,
              inactiveCount: inactiveCount,
            ),

            // Segmentos / Abas de Audiência Inteligente
            _buildSegmentsTabBar(),

            // Barra de Busca e Filtro de Modalidade
            _buildFiltersBar(),

            // Lista de Contatos
            Expanded(
              child: _isLoading && _contacts.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : filteredContacts.isEmpty
                      ? _buildEmptyState()
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          physics: const BouncingScrollPhysics(),
                          itemCount: filteredContacts.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final contact = filteredContacts[index];
                            return _buildContactCard(contact);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  // --- HEADER PRINCIPAL ---
  Widget _buildTopHeader() {
    return Container(
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF101217).withValues(alpha: 0.95),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
      ),
      child: Row(
        children: [
          TouchScaleEffect(
            onTap: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/admin/painel/operacao');
              }
            },
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF16161C),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1),
                ),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFF06B6D4).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFF06B6D4).withValues(alpha: 0.3),
              ),
            ),
            child: const Icon(
              Icons.contacts_rounded,
              color: Color(0xFF06B6D4),
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'Base de Contatos',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF06B6D4).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'AUDIÊNCIA & CRM',
                        style: GoogleFonts.inter(
                          color: const Color(0xFF22D3EE),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Central inteligente de alunos, leads de WhatsApp e histórico',
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          // Botão Exportar
          IconButton(
            tooltip: 'Exportar Lista',
            icon: Icon(Icons.download_rounded, color: Colors.white.withValues(alpha: 0.6), size: 20),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Lista de contatos copiada para exportação!')),
              );
            },
          ),
          const SizedBox(width: 8),

          // Botão Novo Contato
          TouchScaleEffect(
            onTap: _openCreateContactModal,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF22C55E).withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.person_add_rounded, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Novo Contato',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- KPIS NO TOPO ---
  Widget _buildKpisBar({
    required int totalCount,
    required int activeCount,
    required int hotLeadsCount,
    required int inactiveCount,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0F14).withValues(alpha: 0.7),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.05),
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildKpiCard(
              label: 'BASE TOTAL',
              value: '$totalCount contatos',
              icon: Icons.people_alt_outlined,
              color: const Color(0xFF06B6D4),
            ),
            _buildKpiDivider(),
            _buildKpiCard(
              label: 'ALUNOS ATIVOS',
              value: '$activeCount matriculados',
              badgeText: 'Em treino',
              icon: Icons.verified_rounded,
              color: const Color(0xFF10B981),
            ),
            _buildKpiDivider(),
            _buildKpiCard(
              label: 'LEADS QUENTES',
              value: '$hotLeadsCount no funil',
              badgeText: 'Oportunidades',
              icon: CupertinoIcons.flame_fill,
              color: const Color(0xFF8B5CF6),
            ),
            _buildKpiDivider(),
            _buildKpiCard(
              label: 'REATIVAÇÃO / INATIVOS',
              value: '$inactiveCount ex-alunos',
              badgeText: 'Campanha',
              icon: Icons.replay_circle_filled_rounded,
              color: const Color(0xFFF59E0B),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    String? badgeText,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  color: Colors.white.withValues(alpha: 0.45),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              Row(
                children: [
                  Text(
                    value,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (badgeText != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badgeText,
                        style: GoogleFonts.inter(
                          color: color,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKpiDivider() {
    return Container(
      height: 28,
      width: 1,
      color: Colors.white.withValues(alpha: 0.08),
    );
  }

  // --- ABAS DE SEGMENTO INTELIGENTE ---
  Widget _buildSegmentsTabBar() {
    final segments = [
      {'id': 'all', 'label': 'Todos'},
      {'id': 'active_student', 'label': 'Alunos Ativos 🥋'},
      {'id': 'hot_lead', 'label': 'Leads Quentes 🔥'},
      {'id': 'trial', 'label': 'Experimentais ⏳'},
      {'id': 'inactive', 'label': 'Inativos / Reativação 🔄'},
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      decoration: const BoxDecoration(
        color: Color(0xFF0F1117),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: segments.map((seg) {
            final isSelected = _selectedSegment == seg['id'];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TouchScaleEffect(
                onTap: () => setState(() => _selectedSegment = seg['id']!),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF06B6D4).withValues(alpha: 0.15)
                        : const Color(0xFF161822),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF06B6D4)
                          : Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Text(
                    seg['label']!,
                    style: GoogleFonts.inter(
                      color: isSelected ? Colors.white : Colors.white60,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // --- FILTROS E BUSCA ---
  Widget _buildFiltersBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1117),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.05),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF161822),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Icon(Icons.search, size: 16, color: Colors.white.withValues(alpha: 0.4)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: GoogleFonts.inter(color: Colors.white, fontSize: 12.5),
                      decoration: InputDecoration(
                        hintText: 'Pesquisar por nome ou WhatsApp...',
                        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 12),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF161822),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedModality,
                dropdownColor: const Color(0xFF161822),
                style: GoogleFonts.inter(color: Colors.white, fontSize: 12),
                icon: const Icon(Icons.arrow_drop_down, color: Colors.white54, size: 18),
                items: ['Todas', 'Jiu-Jitsu', 'Muay Thai', 'Boxe', 'Funcional']
                    .map((m) => DropdownMenuItem(value: m, child: Text('Modalidade: $m')))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedModality = val);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- CARD DO CONTATO ---
  Widget _buildContactCard(_ContactItem contact) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF101217).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Row(
        children: [
          // Avatar com Badge do WhatsApp
          Stack(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: contact.avatarColor,
                child: Text(
                  contact.name.isNotEmpty ? contact.name[0].toUpperCase() : 'C',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: Color(0xFF101217),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.chat, size: 11, color: Color(0xFF22C55E)),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),

          // Informações do Contato
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        contact.name,
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildStatusBadge(contact.status),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(
                      contact.phone,
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 3,
                      height: 3,
                      decoration: const BoxDecoration(color: Colors.white24, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.sports_martial_arts, size: 12, color: Colors.white.withValues(alpha: 0.45)),
                    const SizedBox(width: 4),
                    Text(
                      contact.modality,
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
                if (contact.notes != null && contact.notes!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    contact.notes!,
                    style: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Ações Rápidas
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Botão Conversar no WhatsApp
              TouchScaleEffect(
                onTap: () {
                  context.go('/admin/painel/operacao/atendimento');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF22C55E).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF22C55E).withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF22C55E), size: 14),
                      const SizedBox(width: 6),
                      Text(
                        'WhatsApp',
                        style: GoogleFonts.inter(
                          color: const Color(0xFF22C55E),
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Botão Detalhes
              TouchScaleEffect(
                onTap: () => _showContactDetailModal(contact),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: const Icon(Icons.remove_red_eye_outlined, color: Colors.white70, size: 16),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    String text;

    switch (status) {
      case 'active_student':
        color = const Color(0xFF10B981);
        text = 'ALUNO ATIVO';
        break;
      case 'hot_lead':
        color = const Color(0xFF8B5CF6);
        text = 'LEAD QUENTE';
        break;
      case 'trial':
        color = const Color(0xFFF59E0B);
        text = 'EXPERIMENTAL';
        break;
      case 'inactive':
        color = const Color(0xFFEF4444);
        text = 'INATIVO';
        break;
      default:
        color = const Color(0xFF06B6D4);
        text = 'CONTATO';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.person_search_rounded, size: 48, color: Colors.white.withValues(alpha: 0.2)),
          const SizedBox(height: 12),
          Text(
            'Nenhum contato encontrado neste filtro.',
            style: GoogleFonts.inter(color: Colors.white54, fontSize: 13),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () {
              setState(() {
                _selectedSegment = 'all';
                _selectedModality = 'Todas';
                _searchQuery = '';
              });
            },
            child: const Text('Limpar filtros'),
          ),
        ],
      ),
    );
  }
}
