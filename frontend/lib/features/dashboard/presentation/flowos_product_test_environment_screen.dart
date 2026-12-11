import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';

const Color _bgCard = Color(0xFF101218);
const Color _bgSurface = Color(0xFF161922);
const Color _cyanAccent = Color(0xFF00E5FF);
const Color _emeraldAccent = Color(0xFF10B981);
const Color _purpleAccent = Color(0xFFA855F7);
const Color _amberAccent = Color(0xFFF59E0B);
const Color _redAccent = Color(0xFFEF4444);

class FlowOSProductTestEnvironmentScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;
  final bool embeddedInTriforce;

  const FlowOSProductTestEnvironmentScreen({
    super.key,
    required this.productId,
    this.productData,
    this.embeddedInTriforce = false,
  });

  @override
  ConsumerState<FlowOSProductTestEnvironmentScreen> createState() =>
      _FlowOSProductTestEnvironmentScreenState();
}

class _FlowOSProductTestEnvironmentScreenState
    extends ConsumerState<FlowOSProductTestEnvironmentScreen> {
  late String _activeProductId;
  List<Map<String, dynamic>> _versions = [];
  Map<String, dynamic>? _selectedVersion;
  List<Map<String, dynamic>> _tasks = [];

  bool _isLoadingVersions = true;
  bool _isLoadingTasks = false;
  String? _errorMessage;

  static const _platforms = [
    ('guardian', 'Sentinela GPS', Color(0xFF00E5FF), Icons.gps_fixed_rounded),
    ('fitflow', 'FitFlow', Color(0xFF10B981), Icons.fitness_center_rounded),
    ('barberflow', 'Agenda OS', Color(0xFF8B5CF6), Icons.calendar_month_rounded),
    ('grillflow', 'GrillFlow', Color(0xFFFF6B00), Icons.restaurant_rounded),
    ('autoflow', 'AutoFlow', Color(0xFF3B82F6), Icons.directions_car_filled_rounded),
  ];

  Color get _themeColor {
    for (final p in _platforms) {
      if (p.$1 == _activeProductId) return p.$3;
    }
    return widget.productData?['color'] as Color? ?? _cyanAccent;
  }

  @override
  void initState() {
    super.initState();
    _activeProductId = widget.productId;
    _fetchVersions();
  }

  Future<void> _fetchVersions() async {
    setState(() {
      _isLoadingVersions = true;
      _errorMessage = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_versions:list', {
        'productId': _activeProductId,
      });
      if (!mounted) return;
      final list = (result as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      setState(() {
        _versions = list;
        _isLoadingVersions = false;
        if (_versions.isEmpty) {
          _selectedVersion = null;
          _tasks = [];
        } else {
          final match = _versions.firstWhere(
            (v) => v['_id'] == _selectedVersion?['_id'],
            orElse: () => _versions.first,
          );
          _selectVersion(match);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Erro ao buscar versões: $e';
        _isLoadingVersions = false;
      });
    }
  }

  Future<void> _selectVersion(Map<String, dynamic> version) async {
    setState(() {
      _selectedVersion = version;
      _isLoadingTasks = true;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_tasks:list', {
        'versionId': version['_id'],
      });
      if (!mounted) return;
      setState(() {
        _tasks = (result as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _isLoadingTasks = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingTasks = false);
    }
  }

  Future<void> _createVersion({
    required String versionName,
    required String releaseTitle,
    required String releaseNotes,
    required String status,
  }) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_versions:create', {
        'productId': _activeProductId,
        'versionName': versionName,
        'releaseTitle': releaseTitle,
        'releaseNotes': releaseNotes,
        'status': status,
      });
      await _fetchVersions();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao criar versão: $e'),
          backgroundColor: _redAccent,
        ),
      );
    }
  }

  Future<void> _deleteVersion(String versionId) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_versions:remove', {'id': versionId});
      setState(() => _selectedVersion = null);
      await _fetchVersions();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao excluir versão: $e'),
          backgroundColor: _redAccent,
        ),
      );
    }
  }

  Future<void> _createTask({
    required String title,
    required String description,
    required String priority,
  }) async {
    final versionId = _selectedVersion?['_id']?.toString();
    if (versionId == null) return;
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:create', {
        'title': title,
        'description': description,
        'status': 'todo',
        'priority': priority,
        'productId': _activeProductId,
        'versionId': versionId,
      });
      await _selectVersion(_selectedVersion!);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao criar tarefa: $e'),
          backgroundColor: _redAccent,
        ),
      );
    }
  }

  Future<void> _updateTaskStatus(String id, String newStatus) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:updateStatus', {
        'id': id,
        'status': newStatus,
      });
      if (_selectedVersion != null) {
        await _selectVersion(_selectedVersion!);
      }
    } catch (_) {}
  }

  Future<void> _deleteTask(String id) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:remove', {'id': id});
      if (_selectedVersion != null) {
        await _selectVersion(_selectedVersion!);
      }
    } catch (_) {}
  }

  Future<void> _openCreateVersionDialog() async {
    final nameCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String status = 'testing';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF13161F),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              ),
              title: Row(
                children: [
                  Icon(Icons.new_releases_rounded, color: _themeColor),
                  const SizedBox(width: 10),
                  Text(
                    'Nova Versão / Build',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _field(nameCtrl, 'Tag da Versão *', 'Ex: v2.4.0'),
                      const SizedBox(height: 10),
                      _field(
                        titleCtrl,
                        'Título do Release *',
                        'Ex: Ajustes de Telemetria & Mapa',
                      ),
                      const SizedBox(height: 10),
                      _field(
                        notesCtrl,
                        'Notas de Release',
                        'Resumo do que deve ser validado neste build...',
                        maxLines: 3,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: status,
                        dropdownColor: const Color(0xFF161922),
                        style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          labelText: 'Estágio',
                          labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.04),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'planning', child: Text('Planejamento')),
                          DropdownMenuItem(value: 'testing', child: Text('Em Testes (QA)')),
                          DropdownMenuItem(value: 'released', child: Text('Produção')),
                        ],
                        onChanged: (v) {
                          if (v != null) setModalState(() => status = v);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (nameCtrl.text.trim().isEmpty ||
                        titleCtrl.text.trim().isEmpty) {
                      return;
                    }
                    Navigator.pop(ctx, true);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _themeColor,
                    foregroundColor: Colors.black,
                  ),
                  child: const Text('Criar Versão', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            );
          },
        );
      },
    );

    if (ok == true) {
      await _createVersion(
        versionName: nameCtrl.text.trim(),
        releaseTitle: titleCtrl.text.trim(),
        releaseNotes: notesCtrl.text.trim(),
        status: status,
      );
    }
  }

  Future<void> _openCreateTaskDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String priority = 'high';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF13161F),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              ),
              title: Row(
                children: [
                  Icon(Icons.playlist_add_check_rounded, color: _themeColor),
                  const SizedBox(width: 10),
                  Text(
                    'Novo Caso de Teste (QA)',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _field(
                      titleCtrl,
                      'O que testar? *',
                      'Ex: Validar bloqueio remoto no J16',
                    ),
                    const SizedBox(height: 10),
                    _field(
                      descCtrl,
                      'Critério de aceite / passos',
                      'Ex: Enviar comando, confirmar resposta e status na UI',
                      maxLines: 3,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: priority,
                      dropdownColor: const Color(0xFF161922),
                      style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: 'Prioridade',
                        labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.04),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'high', child: Text('Alta (Crítica)')),
                        DropdownMenuItem(value: 'medium', child: Text('Média')),
                        DropdownMenuItem(value: 'low', child: Text('Baixa')),
                      ],
                      onChanged: (v) {
                        if (v != null) setModalState(() => priority = v);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (titleCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx, true);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _themeColor,
                    foregroundColor: Colors.black,
                  ),
                  child: const Text('Adicionar Teste', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            );
          },
        );
      },
    );

    if (ok == true) {
      await _createTask(
        title: titleCtrl.text.trim(),
        description: descCtrl.text.trim(),
        priority: priority,
      );
    }
  }

  Widget _field(
    TextEditingController ctrl,
    String label,
    String hint, {
    int maxLines = 1,
  }) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 960;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: widget.embeddedInTriforce
            ? null
            : AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                iconTheme: IconThemeData(color: _themeColor),
                title: Text(
                  'Laboratório de Versões & QA',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              isWide ? 24 : 14,
              isWide ? 18 : 10,
              isWide ? 24 : 14,
              isWide ? 20 : 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(isWide),
                const SizedBox(height: 14),
                _buildPlatformSelector(),
                const SizedBox(height: 14),
                _buildKpiStrip(isWide),
                const SizedBox(height: 14),
                Expanded(child: _buildWorkspace(isWide)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isWide) {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  colors: [_themeColor, _purpleAccent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Icon(
                Icons.science_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Laboratório de Versões & QA',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: isWide ? 20 : 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Homologação de releases, builds e checklist de testes das plataformas',
                  style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: _fetchVersions,
              tooltip: 'Atualizar',
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.06),
              ),
              icon: Icon(Icons.refresh_rounded, color: _themeColor, size: 20),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _openCreateVersionDialog,
              style: ElevatedButton.styleFrom(
                backgroundColor: _themeColor,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(
                'Nova Versão',
                style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 13),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPlatformSelector() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _platforms.map((p) {
          final selected = _activeProductId == p.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () {
                if (_activeProductId == p.$1) return;
                setState(() {
                  _activeProductId = p.$1;
                  _selectedVersion = null;
                  _tasks = [];
                });
                _fetchVersions();
              },
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                decoration: BoxDecoration(
                  color: selected
                      ? p.$3.withValues(alpha: 0.18)
                      : Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected
                        ? p.$3.withValues(alpha: 0.7)
                        : Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(p.$4, size: 14, color: selected ? p.$3 : Colors.white54),
                    const SizedBox(width: 6),
                    Text(
                      p.$2,
                      style: GoogleFonts.inter(
                        color: selected ? p.$3 : Colors.white70,
                        fontSize: 12,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildKpiStrip(bool isWide) {
    final testingCount =
        _versions.where((v) => v['status'] == 'testing').length;
    final doneTasks = _tasks.where((t) => t['status'] == 'done').length;
    final totalTasks = _tasks.length;
    final passRate =
        totalTasks == 0 ? 0 : ((doneTasks / totalTasks) * 100).round();

    final cards = [
      _QaKpiCard(
        label: 'Versões',
        value: '${_versions.length}',
        subtitle: 'Releases registrados',
        icon: Icons.layers_rounded,
        color: _themeColor,
      ),
      _QaKpiCard(
        label: 'Em Testes (QA)',
        value: '$testingCount',
        subtitle: 'Aguardando validação',
        icon: Icons.biotech_rounded,
        color: _amberAccent,
      ),
      _QaKpiCard(
        label: 'Checklist da Versão',
        value: '$doneTasks/$totalTasks',
        subtitle: _selectedVersion?['versionName']?.toString() ?? 'Sem seleção',
        icon: Icons.checklist_rounded,
        color: _purpleAccent,
      ),
      _QaKpiCard(
        label: 'Taxa de Aprovação',
        value: '$passRate%',
        subtitle: 'Casos concluídos',
        icon: Icons.verified_rounded,
        color: _emeraldAccent,
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 12),
          ],
        ],
      );
    }

    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => SizedBox(width: 170, child: cards[i]),
      ),
    );
  }

  Widget _buildWorkspace(bool isWide) {
    if (_isLoadingVersions) {
      return Center(child: CircularProgressIndicator(color: _themeColor));
    }
    if (_errorMessage != null) {
      return Center(
        child: Text(
          _errorMessage!,
          style: const TextStyle(color: Colors.redAccent),
        ),
      );
    }
    if (_versions.isEmpty) {
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
          decoration: BoxDecoration(
            color: _bgCard.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.science_outlined,
                size: 46,
                color: _themeColor.withValues(alpha: 0.55),
              ),
              const SizedBox(height: 12),
              Text(
                'Nenhuma versão cadastrada nesta plataforma',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Crie o primeiro build acima para organizar o checklist de QA.',
                style: GoogleFonts.inter(color: Colors.white54, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    final versionsList = ListView.separated(
      itemCount: _versions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final v = _versions[idx];
        final isSel = v['_id'] == _selectedVersion?['_id'];
        return _VersionCard(
          version: v,
          isSelected: isSel,
          accentColor: _themeColor,
          onTap: () => _selectVersion(v),
          onDelete: () => _deleteVersion(v['_id'].toString()),
        );
      },
    );

    final inspector = _VersionQaInspector(
      version: _selectedVersion,
      tasks: _tasks,
      isLoadingTasks: _isLoadingTasks,
      accentColor: _themeColor,
      onAddTask: _openCreateTaskDialog,
      onUpdateTaskStatus: _updateTaskStatus,
      onDeleteTask: _deleteTask,
    );

    if (!isWide) {
      return Column(
        children: [
          SizedBox(height: 180, child: versionsList),
          const SizedBox(height: 12),
          Expanded(child: inspector),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 4, child: versionsList),
        const SizedBox(width: 14),
        Expanded(flex: 7, child: inspector),
      ],
    );
  }
}

class _QaKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _QaKpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: color.withValues(alpha: 0.85),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VersionCard extends StatelessWidget {
  final Map<String, dynamic> version;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _VersionCard({
    required this.version,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final status = version['status']?.toString() ?? 'planning';
    final (statusLabel, statusColor) = switch (status) {
      'testing' => ('EM TESTES', _amberAccent),
      'released' => ('PRODUÇÃO', _emeraldAccent),
      _ => ('PLANEJAMENTO', _purpleAccent),
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected ? _bgSurface : _bgCard.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? accentColor.withValues(alpha: 0.75)
                  : Colors.white.withValues(alpha: 0.08),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      version['versionName']?.toString() ?? 'v1.0',
                      style: GoogleFonts.jetBrainsMono(
                        color: accentColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      statusLabel,
                      style: GoogleFonts.inter(
                        color: statusColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: onDelete,
                    tooltip: 'Excluir versão',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.white38,
                      size: 18,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                version['releaseTitle']?.toString() ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if ((version['releaseNotes']?.toString() ?? '').isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  version['releaseNotes'].toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _VersionQaInspector extends StatelessWidget {
  final Map<String, dynamic>? version;
  final List<Map<String, dynamic>> tasks;
  final bool isLoadingTasks;
  final Color accentColor;
  final VoidCallback onAddTask;
  final void Function(String id, String newStatus) onUpdateTaskStatus;
  final void Function(String id) onDeleteTask;

  const _VersionQaInspector({
    required this.version,
    required this.tasks,
    required this.isLoadingTasks,
    required this.accentColor,
    required this.onAddTask,
    required this.onUpdateTaskStatus,
    required this.onDeleteTask,
  });

  @override
  Widget build(BuildContext context) {
    if (version == null) {
      return Container(
        decoration: BoxDecoration(
          color: _bgCard.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Center(
          child: Text(
            'Selecione uma versão para gerenciar o checklist de QA',
            style: GoogleFonts.inter(color: Colors.white38, fontSize: 13),
          ),
        ),
      );
    }

    final done = tasks.where((t) => t['status'] == 'done').length;
    final progress = tasks.isEmpty ? 0.0 : done / tasks.length;

    return Container(
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${version!['versionName']} · ${version!['releaseTitle']}',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    ElevatedButton.icon(
                      onPressed: onAddTask,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accentColor,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.add_task_rounded, size: 16),
                      label: Text(
                        'Novo Teste',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if ((version!['releaseNotes']?.toString() ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    version!['releaseNotes'].toString(),
                    style: GoogleFonts.inter(color: Colors.white60, fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            progress >= 1.0 ? _emeraldAccent : accentColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$done/${tasks.length} validados',
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: isLoadingTasks
                ? Center(child: CircularProgressIndicator(color: accentColor))
                : tasks.isEmpty
                    ? Center(
                        child: Text(
                          'Nenhum caso de teste nesta versão. Clique em "Novo Teste".',
                          style: GoogleFonts.inter(
                            color: Colors.white38,
                            fontSize: 13,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: tasks.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final t = tasks[i];
                          final st = t['status']?.toString() ?? 'todo';
                          final isDone = st == 'done';
                          final isTesting = st == 'in_progress';
                          final stColor = isDone
                              ? _emeraldAccent
                              : isTesting
                                  ? _amberAccent
                                  : Colors.white54;
                          final nextStatus = st == 'todo'
                              ? 'in_progress'
                              : st == 'in_progress'
                                  ? 'done'
                                  : 'todo';

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.03),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: stColor.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  onPressed: () => onUpdateTaskStatus(
                                    t['_id'].toString(),
                                    nextStatus,
                                  ),
                                  tooltip: 'Alternar status',
                                  icon: Icon(
                                    isDone
                                        ? Icons.check_circle_rounded
                                        : isTesting
                                            ? Icons.timelapse_rounded
                                            : Icons.radio_button_unchecked_rounded,
                                    color: stColor,
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t['title']?.toString() ?? '',
                                        style: GoogleFonts.inter(
                                          color: isDone
                                              ? Colors.white54
                                              : Colors.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                          decoration: isDone
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                      if ((t['description']?.toString() ?? '')
                                          .isNotEmpty)
                                        Text(
                                          t['description'].toString(),
                                          style: GoogleFonts.inter(
                                            color: Colors.white38,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: stColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    isDone
                                        ? 'APROVADO'
                                        : isTesting
                                            ? 'TESTANDO'
                                            : 'PENDENTE',
                                    style: GoogleFonts.inter(
                                      color: stColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () =>
                                      onDeleteTask(t['_id'].toString()),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: Colors.white30,
                                    size: 18,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
