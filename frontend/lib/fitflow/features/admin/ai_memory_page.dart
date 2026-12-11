import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/touch_scale_effect.dart';

// ────────────────────────────────────────────────────────────────────
// Modelo de Memória
// ────────────────────────────────────────────────────────────────────
class _MemoryEntry {
  final String id;
  final String title;
  final String body;
  final String category;
  final String scope;   // 'fitflow', 'global', 'sentinela', etc.
  final DateTime createdAt;
  final List<String> tags;
  final String priority; // 'critical', 'high', 'normal', 'low'
  bool isPinned;

  _MemoryEntry({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.scope,
    required this.createdAt,
    required this.tags,
    required this.priority,
    this.isPinned = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'category': category,
    'scope': scope,
    'createdAt': createdAt.toIso8601String(),
    'tags': tags,
    'priority': priority,
    'isPinned': isPinned,
  };
}

// ────────────────────────────────────────────────────────────────────
// Página de Memória da IA
// ────────────────────────────────────────────────────────────────────
class AiMemoryPage extends ConsumerStatefulWidget {
  const AiMemoryPage({super.key});

  @override
  ConsumerState<AiMemoryPage> createState() => _AiMemoryPageState();
}

class _AiMemoryPageState extends ConsumerState<AiMemoryPage> {
  int _selectedTab = 0; // 0 = Memórias, 1 = Adicionar Memória, 2 = Exportar para IA
  String _selectedCategory = 'todas';
  String _searchQuery = '';

  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _bodyCtrl = TextEditingController();
  final TextEditingController _tagsCtrl = TextEditingController();
  String _newCategory = 'regra_negocio';
  String _newPriority = 'normal';

  bool _isSaving = false;

  // Memórias pré-carregadas (representam o estado real do sistema)
  late List<_MemoryEntry> _memories;

  @override
  void initState() {
    super.initState();
    _initDefaultMemories();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  void _initDefaultMemories() {
    _memories = [
      _MemoryEntry(
        id: 'mem_001',
        title: 'Horário de Cobrança Automática de Mensalidades',
        body:
            'O sistema dispara automaticamente mensagens de cobrança de mensalidades via WhatsApp todos os dias às 09:00 (horário local do CT). O disparo só ocorre uma vez por dia por aluno inadimplente. Alunos com opted_out ou billing_paused NÃO recebem. A mensagem inclui opção de pagamento via Pix interativo.',
        category: 'automacao',
        scope: 'fitflow',
        createdAt: DateTime(2026, 10, 14, 9, 0),
        tags: ['cobrança', 'whatsapp', '09:00', 'mensalidade', 'pix'],
        priority: 'critical',
        isPinned: true,
      ),
      _MemoryEntry(
        id: 'mem_002',
        title: 'Relatório Diário de Fechamento — Horário e Destinatários',
        body:
            'O relatório diário de fechamento consolidando faturamento, presenças nos tatames, novos leads e pendências é gerado todos os dias às 20:30 pelo agendador (scheduler.js → runChannelSchedule). É enviado para todos os números cadastrados em comm_admin_numbers do CT. Inclui também: alunos pagantes do dia, mensalidades recebidas e conversas com pendências em atendimento.',
        category: 'automacao',
        scope: 'fitflow',
        createdAt: DateTime(2026, 10, 14, 20, 30),
        tags: ['relatório', 'fechamento', '20:30', 'gestão', 'automação'],
        priority: 'high',
        isPinned: true,
      ),
      _MemoryEntry(
        id: 'mem_003',
        title: 'Fechamento Retroativo de Viagens (Gap de Sleep > 10min)',
        body:
            'Quando um rastreador (Sentinela GPS) entra em modo sleep/descanso após a ignição desligar, a telemetria é cortada. Ao receber novo ping, o backend valida se o gap de inatividade offline foi maior que 10 minutos. Em caso afirmativo, a viagem ativa antiga é encerrada retroativamente no timestamp exato do último ping recebido antes do sleep. Isso evita agrupamento indevido de rotas longas.',
        category: 'bug_fix',
        scope: 'sentinela',
        createdAt: DateTime(2026, 10, 12, 14, 30),
        tags: ['rastreamento', 'viagem', 'sleep', 'gap', 'retroativo'],
        priority: 'critical',
        isPinned: false,
      ),
      _MemoryEntry(
        id: 'mem_004',
        title: 'Pools de Banco PostgreSQL — Separação barberPool vs pool global',
        body:
            'Usar barberPool EXCLUSIVAMENTE para tabelas do ecossistema BarberFlow/FitFlow: organizations, members, services, categories, users locais. Usar pool global APENAS para: auth_users, gt_clients. A tabela organizations NÃO existe no pool global. Confundir os pools causa erros silenciosos de "organização não encontrada" difíceis de depurar.',
        category: 'infraestrutura',
        scope: 'global',
        createdAt: DateTime(2026, 9, 15, 10, 0),
        tags: ['postgresql', 'pool', 'barberPool', 'banco', 'infraestrutura'],
        priority: 'critical',
        isPinned: true,
      ),
      _MemoryEntry(
        id: 'mem_005',
        title: 'Flag --web-renderer removida do Flutter SDK 3.22+',
        body:
            'O SDK Flutter 3.22/3.24+ NÃO aceita mais a flag --web-renderer html/canvaskit. Nunca usar essa flag em builds ou scripts de deploy. O Flutter escolhe o renderizador automaticamente. Para WASM usar --wasm quando aplicável. Entrypoint padrão lib/main.dart NÃO é usado no ecossistema FlowOS — sempre especificar o entrypoint do flavor: flutter build web -t lib/main_barber.dart.',
        category: 'build',
        scope: 'global',
        createdAt: DateTime(2026, 8, 20, 8, 0),
        tags: ['flutter', 'build', 'web-renderer', 'sdk', 'flavor'],
        priority: 'high',
        isPinned: false,
      ),
      _MemoryEntry(
        id: 'mem_006',
        title: 'OOM em Marcadores de Mapa — Dispose obrigatório de ui.Image e ui.Picture',
        body:
            'PictureRecorder/Canvas usados para marcadores de mapa alocam memória gráfica nativa na GPU do navegador. Sem descarte, causa vazamento severo de RAM e crash/reinício do PWA no celular. SEMPRE chamar .dispose() em toda instância temporária de ui.Image e ui.Picture logo após extrair os bytes com toByteData(). Exemplo: picture.dispose(); img.dispose();',
        category: 'bug_fix',
        scope: 'sentinela',
        createdAt: DateTime(2026, 9, 5, 11, 0),
        tags: ['OOM', 'memória', 'gpu', 'mapa', 'dispose', 'flutter-web'],
        priority: 'critical',
        isPinned: false,
      ),
      _MemoryEntry(
        id: 'mem_007',
        title: 'Deploy Frontend via GitHub Actions (sem SSH na rede corporativa)',
        body:
            'Desenvolvedores em redes corporativas que bloqueiam porta 22 (SSH/rsync) devem usar GitHub Actions para deploy na Vercel. Os runners do GitHub executam na nuvem sem restrições de firewall. Segredo necessário: VERCEL_TOKEN nos Secrets do repositório. IDs Vercel: Sentinela prj_lLl9AWWBlIgw6Jvtt0wQHS22Mlcw, Agenda OS prj_bZVWudIfyAUSvKiUcZa6sjMjS39e, FGA OS prj_oT8kX32jRoTnNtsApAvMa1M0SFmi, GrillFlow prj_7sPCDLZIhAgWcssIyrE5hWLRGGJY.',
        category: 'deploy',
        scope: 'global',
        createdAt: DateTime(2026, 9, 28, 15, 0),
        tags: ['deploy', 'vercel', 'github-actions', 'ci-cd', 'corporativo'],
        priority: 'high',
        isPinned: false,
      ),
      _MemoryEntry(
        id: 'mem_008',
        title: 'Terminologia de Negócio (Beleza/Tatuagem) — Usar businessLocalizationProvider',
        body:
            'NUNCA fixar strings estáticas de termos de negócio em listagens, cadastro, agendamento ou menus. Usar SEMPRE businessLocalizationProvider para rótulos dinâmicos: loc.barberText, loc.barbersText, loc.newBarberText, loc.registerBarberText, loc.haircutCompleted. Em callbacks/métodos fora do build (ex: _createBarber), ler com ref.read(businessLocalizationProvider).',
        category: 'regra_negocio',
        scope: 'barberflow',
        createdAt: DateTime(2026, 8, 10, 9, 0),
        tags: ['localização', 'i18n', 'barberflow', 'tattooflow', 'terminologia'],
        priority: 'normal',
        isPinned: false,
      ),
      _MemoryEntry(
        id: 'mem_009',
        title: 'Pipeline de Vendas FitFlow — Estágios e Regras de Transição',
        body:
            'O pipeline de conversão de leads do FitFlow segue os estágios: 1. Novo Contato (WhatsApp), 2. Interesse Confirmado, 3. Experimental Agendada, 4. Experimental Realizada, 5. Proposta Enviada, 6. Matrícula Efetivada, 7. Aluno Ativo. A transição automática ocorre via IA (modo live) ou manualmente pela recepção. Alunos que não avançam do estágio 3 para 4 em 48h recebem lembrete automático.',
        category: 'regra_negocio',
        scope: 'fitflow',
        createdAt: DateTime(2026, 10, 10, 14, 0),
        tags: ['pipeline', 'crm', 'lead', 'conversão', 'estágios', 'whatsapp'],
        priority: 'high',
        isPinned: false,
      ),
      _MemoryEntry(
        id: 'mem_010',
        title: 'Restauração de Preferências de Veículo no Hot Restart',
        body:
            'Durante Hot Restart do Flutter, providers de estado Riverpod (currentUserProvider) começam nulos enquanto a sessão é restaurada assincronamente. Gera chaves vazias de preferências de veículos no mapa. Solução: widgets que realizam consultas por e-mail ou chaves de preferência no primeiro frame devem ler a chave auth_user_email diretamente do SharedPreferences como fallback imediato.',
        category: 'bug_fix',
        scope: 'sentinela',
        createdAt: DateTime(2026, 9, 18, 16, 0),
        tags: ['hot-restart', 'riverpod', 'sharedpreferences', 'sentinela', 'fallback'],
        priority: 'high',
        isPinned: false,
      ),
    ];
  }

  List<_MemoryEntry> get _filteredMemories {
    var list = _selectedCategory == 'todas'
        ? _memories
        : _memories.where((m) => m.category == _selectedCategory).toList();

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((m) =>
        m.title.toLowerCase().contains(q) ||
        m.body.toLowerCase().contains(q) ||
        m.tags.any((t) => t.toLowerCase().contains(q))
      ).toList();
    }

    // Pinned first, then by priority, then by date
    list.sort((a, b) {
      if (a.isPinned && !b.isPinned) return -1;
      if (!a.isPinned && b.isPinned) return 1;
      const order = ['critical', 'high', 'normal', 'low'];
      final pa = order.indexOf(a.priority);
      final pb = order.indexOf(b.priority);
      if (pa != pb) return pa.compareTo(pb);
      return b.createdAt.compareTo(a.createdAt);
    });

    return list;
  }

  String _generateAiExport() {
    final buf = StringBuffer();
    buf.writeln('# MEMÓRIA DO SISTEMA — FlowOS / FitFlow');
    buf.writeln('# Exportado em: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}');
    buf.writeln('# Este documento contém regras, decisões e contexto crítico para a IA.');
    buf.writeln('# LEIA ESTE ARQUIVO ANTES DE FAZER QUALQUER ALTERAÇÃO NO CÓDIGO.\n');

    final categories = {
      'critical': _memories.where((m) => m.priority == 'critical').toList(),
      'high': _memories.where((m) => m.priority == 'high').toList(),
      'normal': _memories.where((m) => m.priority == 'normal').toList(),
      'low': _memories.where((m) => m.priority == 'low').toList(),
    };

    for (final entry in categories.entries) {
      if (entry.value.isEmpty) continue;
      buf.writeln('## ${entry.key.toUpperCase()} PRIORITY\n');
      for (final mem in entry.value) {
        buf.writeln('### ${mem.title}');
        buf.writeln('- **Categoria:** ${mem.category}  |  **Escopo:** ${mem.scope}');
        buf.writeln('- **Tags:** ${mem.tags.join(', ')}');
        buf.writeln('- **Data:** ${DateFormat('dd/MM/yyyy').format(mem.createdAt)}\n');
        buf.writeln(mem.body);
        buf.writeln('\n---\n');
      }
    }

    return buf.toString();
  }

  void _addMemory() {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFEF4444),
          content: Text(
            'Título e conteúdo são obrigatórios.',
            style: GoogleFonts.inter(color: Colors.white),
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final tags = _tagsCtrl.text
        .split(',')
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    final newMem = _MemoryEntry(
      id: 'mem_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      body: body,
      category: _newCategory,
      scope: 'fitflow',
      createdAt: DateTime.now(),
      tags: tags,
      priority: _newPriority,
    );

    Future.delayed(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      setState(() {
        _memories.insert(0, newMem);
        _isSaving = false;
        _titleCtrl.clear();
        _bodyCtrl.clear();
        _tagsCtrl.clear();
        _selectedTab = 0;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          content: Text(
            'Memória "$title" salva com sucesso!',
            style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w600),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070709),
      body: AnimatedBackground(
        child: SafeArea(
          child: Column(
            children: [
              _buildTopBar(),
              Expanded(
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildNavTabs(),
                            const SizedBox(height: 20),
                            if (_selectedTab == 0) _buildMemoriesTab(),
                            if (_selectedTab == 1) _buildAddMemoryTab(),
                            if (_selectedTab == 2) _buildExportTab(),
                            const SizedBox(height: 60),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── TOP BAR ─────────────────────────────────────────────────────
  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0C10).withValues(alpha: 0.95),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Row(
        children: [
          TouchScaleEffect(
            onTap: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/admin/painel');
              }
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: const Icon(CupertinoIcons.arrow_left, color: Colors.white, size: 18),
            ),
          ),
          const SizedBox(width: 16),

          // Ícone cerebro + título
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF8B5CF6), Color(0xFF3B82F6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(Icons.memory_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Memória da IA',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        '${_memories.length} ENTRADAS',
                        style: GoogleFonts.inter(
                          color: const Color(0xFF8B5CF6),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Regras de negócio, decisões de infraestrutura e contexto crítico para a IA ler antes de agir',
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          // Botão Adicionar
          TouchScaleEffect(
            onTap: () => setState(() => _selectedTab = 1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_rounded, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Nova Memória',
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
        ],
      ),
    );
  }

  // ─── ABAS ────────────────────────────────────────────────────────
  Widget _buildNavTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Expanded(child: _tabBtn(0, 'Memórias', Icons.memory_rounded)),
          Expanded(child: _tabBtn(1, 'Adicionar', Icons.add_circle_outline_rounded)),
          Expanded(child: _tabBtn(2, 'Exportar para IA', Icons.ios_share_rounded)),
        ],
      ),
    );
  }

  Widget _tabBtn(int index, String label, IconData icon) {
    final active = _selectedTab == index;
    return TouchScaleEffect(
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF8B5CF6).withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: active ? const Color(0xFF8B5CF6).withValues(alpha: 0.4) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: active ? const Color(0xFF8B5CF6) : Colors.white60),
            const SizedBox(width: 7),
            Text(
              label,
              style: GoogleFonts.inter(
                color: active ? Colors.white : Colors.white60,
                fontSize: 12.5,
                fontWeight: active ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── ABA 1 — MEMÓRIAS ────────────────────────────────────────────
  Widget _buildMemoriesTab() {
    final categories = [
      {'id': 'todas', 'label': 'Todas'},
      {'id': 'automacao', 'label': '🤖 Automação'},
      {'id': 'regra_negocio', 'label': '📋 Regras de Negócio'},
      {'id': 'infraestrutura', 'label': '🏗️ Infraestrutura'},
      {'id': 'bug_fix', 'label': '🐛 Bugs & Fixes'},
      {'id': 'build', 'label': '🔨 Build & Deploy'},
      {'id': 'deploy', 'label': '🚀 Deploy'},
    ];

    final memories = _filteredMemories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Barra de pesquisa
        TextField(
          controller: _searchCtrl,
          onChanged: (val) => setState(() => _searchQuery = val),
          style: GoogleFonts.inter(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Pesquisar memórias, tags ou conteúdo...',
            hintStyle: GoogleFonts.inter(color: Colors.white38, fontSize: 13),
            prefixIcon: const Icon(Icons.search_rounded, color: Colors.white38),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white54),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            filled: true,
            fillColor: const Color(0xFF101217),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 1.5),
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Filtros de categoria
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: categories.map((cat) {
              final sel = _selectedCategory == cat['id'];
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(cat['label']!),
                  selected: sel,
                  onSelected: (_) => setState(() => _selectedCategory = cat['id']!),
                  selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.25),
                  backgroundColor: const Color(0xFF101217),
                  labelStyle: GoogleFonts.inter(
                    color: sel ? const Color(0xFF8B5CF6) : Colors.white70,
                    fontSize: 12,
                    fontWeight: sel ? FontWeight.bold : FontWeight.w500,
                  ),
                  side: BorderSide(
                    color: sel ? const Color(0xFF8B5CF6) : Colors.white.withValues(alpha: 0.08),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
              );
            }).toList(),
          ),
        ),

        const SizedBox(height: 16),

        // Contagem e info
        Row(
          children: [
            Text(
              '${memories.length} memória${memories.length != 1 ? 's' : ''} encontrada${memories.length != 1 ? 's' : ''}',
              style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
            ),
            const Spacer(),
            const Icon(Icons.push_pin_rounded, size: 14, color: Colors.amberAccent),
            const SizedBox(width: 4),
            Text(
              '= Fixada e exibida primeiro',
              style: GoogleFonts.inter(color: Colors.white38, fontSize: 11),
            ),
          ],
        ),

        const SizedBox(height: 12),

        if (memories.isEmpty)
          _buildEmptyState()
        else
          ...memories.map((mem) => _buildMemoryCard(mem)),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 60),
      alignment: Alignment.center,
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.memory_rounded, color: Color(0xFF8B5CF6), size: 32),
          ),
          const SizedBox(height: 14),
          Text(
            'Nenhuma memória encontrada',
            style: GoogleFonts.outfit(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            'Tente ajustar o filtro ou adicione uma nova memória.',
            style: GoogleFonts.inter(color: Colors.white54, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildMemoryCard(_MemoryEntry mem) {
    final priorityColors = {
      'critical': const Color(0xFFEF4444),
      'high': const Color(0xFFF59E0B),
      'normal': const Color(0xFF3B82F6),
      'low': const Color(0xFF6B7280),
    };
    final priorityLabels = {
      'critical': 'CRÍTICO',
      'high': 'ALTO',
      'normal': 'NORMAL',
      'low': 'BAIXO',
    };
    final categoryLabels = {
      'automacao': '🤖 Automação',
      'regra_negocio': '📋 Regra de Negócio',
      'infraestrutura': '🏗️ Infraestrutura',
      'bug_fix': '🐛 Bug & Fix',
      'build': '🔨 Build',
      'deploy': '🚀 Deploy',
    };

    final color = priorityColors[mem.priority] ?? const Color(0xFF6B7280);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        borderRadius: BorderRadius.circular(16),
        border: Border(
          left: BorderSide(color: color, width: 3),
          top: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
          right: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Badge de prioridade
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    priorityLabels[mem.priority] ?? mem.priority.toUpperCase(),
                    style: GoogleFonts.inter(
                      color: color,
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Categoria
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    categoryLabels[mem.category] ?? mem.category,
                    style: GoogleFonts.inter(
                      color: Colors.white60,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Escopo
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    mem.scope.toUpperCase(),
                    style: GoogleFonts.inter(
                      color: Colors.white38,
                      fontSize: 9.5,
                    ),
                  ),
                ),
                const Spacer(),
                // Pin toggle
                TouchScaleEffect(
                  onTap: () => setState(() => mem.isPinned = !mem.isPinned),
                  child: Icon(
                    mem.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                    size: 18,
                    color: mem.isPinned ? Colors.amberAccent : Colors.white38,
                  ),
                ),
                const SizedBox(width: 10),
                // Copiar
                TouchScaleEffect(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: '## ${mem.title}\n\n${mem.body}'));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF16181F),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        content: Text(
                          'Memória copiada!',
                          style: GoogleFonts.inter(color: Colors.white),
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  child: const Icon(Icons.copy_rounded, size: 16, color: Colors.white38),
                ),
                const SizedBox(width: 10),
                // Excluir
                TouchScaleEffect(
                  onTap: () {
                    setState(() => _memories.removeWhere((m) => m.id == mem.id));
                  },
                  child: const Icon(Icons.delete_outline_rounded, size: 16, color: Colors.white38),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Título
            Text(
              mem.title,
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),

            // Corpo
            Text(
              mem.body,
              style: GoogleFonts.inter(
                color: Colors.white70,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),

            // Tags e data
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...mem.tags.map((tag) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.2)),
                  ),
                  child: Text(
                    '#$tag',
                    style: GoogleFonts.inter(
                      color: const Color(0xFF8B5CF6),
                      fontSize: 10.5,
                    ),
                  ),
                )),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    DateFormat('dd/MM/yyyy').format(mem.createdAt),
                    style: GoogleFonts.inter(
                      color: Colors.white38,
                      fontSize: 10.5,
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

  // ─── ABA 2 — ADICIONAR ───────────────────────────────────────────
  Widget _buildAddMemoryTab() {
    final categories = [
      'automacao', 'regra_negocio', 'infraestrutura', 'bug_fix', 'build', 'deploy',
    ];
    final categoryLabels = {
      'automacao': '🤖 Automação',
      'regra_negocio': '📋 Regra de Negócio',
      'infraestrutura': '🏗️ Infraestrutura',
      'bug_fix': '🐛 Bug & Fix',
      'build': '🔨 Build',
      'deploy': '🚀 Deploy',
    };
    final priorities = ['critical', 'high', 'normal', 'low'];
    final priorityColors = {
      'critical': const Color(0xFFEF4444),
      'high': const Color(0xFFF59E0B),
      'normal': const Color(0xFF3B82F6),
      'low': const Color(0xFF6B7280),
    };

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.add_circle_rounded, color: Color(0xFF8B5CF6), size: 22),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Registrar Nova Memória',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Documente uma regra, decisão ou contexto importante para a IA',
                    style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),

          _buildFormLabel('Título da Memória *'),
          const SizedBox(height: 8),
          _buildTextField(
            controller: _titleCtrl,
            hint: 'Ex: Horário de cobrança automática de mensalidades',
            maxLines: 1,
          ),

          const SizedBox(height: 18),
          _buildFormLabel('Conteúdo / Descrição detalhada *'),
          const SizedBox(height: 8),
          _buildTextField(
            controller: _bodyCtrl,
            hint: 'Descreva a regra, a decisão técnica ou o contexto completo que a IA precisa saber...',
            maxLines: 7,
          ),

          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFormLabel('Categoria'),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C0D11),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                      ),
                      child: DropdownButton<String>(
                        value: _newCategory,
                        isExpanded: true,
                        dropdownColor: const Color(0xFF14161C),
                        underline: const SizedBox(),
                        style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
                        onChanged: (val) => setState(() => _newCategory = val!),
                        items: categories.map((cat) => DropdownMenuItem(
                          value: cat,
                          child: Text(categoryLabels[cat] ?? cat),
                        )).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFormLabel('Prioridade'),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C0D11),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: (priorityColors[_newPriority] ?? Colors.white).withValues(alpha: 0.3),
                        ),
                      ),
                      child: DropdownButton<String>(
                        value: _newPriority,
                        isExpanded: true,
                        dropdownColor: const Color(0xFF14161C),
                        underline: const SizedBox(),
                        style: GoogleFonts.inter(
                          color: priorityColors[_newPriority] ?? Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                        onChanged: (val) => setState(() => _newPriority = val!),
                        items: priorities.map((p) => DropdownMenuItem(
                          value: p,
                          child: Text(
                            p.toUpperCase(),
                            style: GoogleFonts.inter(
                              color: priorityColors[p] ?? Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),
          _buildFormLabel('Tags (separadas por vírgula)'),
          const SizedBox(height: 8),
          _buildTextField(
            controller: _tagsCtrl,
            hint: 'Ex: cobrança, whatsapp, 09:00, mensalidade',
            maxLines: 1,
          ),

          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : _addMemory,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8B5CF6),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded, size: 18),
              label: Text(
                _isSaving ? 'Salvando...' : 'Salvar na Memória da IA',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.inter(
        color: Colors.white70,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required int maxLines,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: GoogleFonts.inter(color: Colors.white, fontSize: 13.5, height: 1.5),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.inter(color: Colors.white30, fontSize: 13),
        filled: true,
        fillColor: const Color(0xFF0C0D11),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 1.5),
        ),
      ),
    );
  }

  // ─── ABA 3 — EXPORTAR ────────────────────────────────────────────
  Widget _buildExportTab() {
    final exported = _generateAiExport();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Info box
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF8B5CF6).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.smart_toy_rounded, color: Color(0xFF8B5CF6), size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Como usar este export com a IA',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '1. Copie o bloco abaixo completo\n2. Cole no início de qualquer conversa com a IA (Gemini, Claude, GPT)\n3. Diga: "Leia este contexto antes de me ajudar com o FlowOS"\n4. A IA terá consciência total de todas as regras e decisões do sistema',
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 12.5,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Botão copiar tudo
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: exported));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: const Color(0xFF10B981),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      content: Text(
                        'Memória completa copiada! Cole no chat da IA.',
                        style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                      duration: const Duration(seconds: 3),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF8B5CF6),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.copy_all_rounded, size: 18),
                label: Text(
                  'Copiar Memória Completa para a IA',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Preview do export
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0A0B0E),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.code_rounded, color: Colors.white54, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    'PREVIEW DO BLOCO DE CONTEXTO PARA A IA',
                    style: GoogleFonts.inter(
                      color: Colors.white54,
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${exported.length} chars · ${_memories.length} entradas',
                    style: GoogleFonts.inter(color: Colors.white38, fontSize: 10),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                exported.length > 2000
                    ? '${exported.substring(0, 2000)}...\n\n[${exported.length - 2000} caracteres adicionais — use "Copiar Tudo" para o conteúdo completo]'
                    : exported,
                style: GoogleFonts.sourceCodePro(
                  color: Colors.white70,
                  fontSize: 11,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
