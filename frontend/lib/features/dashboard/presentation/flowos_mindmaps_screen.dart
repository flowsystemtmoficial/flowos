import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/widgets/dictation_button.dart';
import '../../../core/speech/dictation_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';
import '../../alinhamento/presentation/assistente_bot.dart'
    show AssistenteFab, abrirAssistente;
import '../../alinhamento/presentation/widgets/mapa_mental_estrategico_card.dart';
import 'mindmap_api.dart';

Color? _parseHexColor(String? hex) {
  if (hex == null || hex.isEmpty) return null;
  final cleaned = hex.replaceFirst('#', '');
  final value = int.tryParse(cleaned, radix: 16);
  if (value == null) return null;
  return Color(0xFF000000 | value);
}

class FlowOSMindMapsScreen extends ConsumerStatefulWidget {
  /// FGA OS (padrão) ou Triforce.
  final MindMapApi api;
  const FlowOSMindMapsScreen({super.key, this.api = MindMapApi.fga});

  @override
  ConsumerState<FlowOSMindMapsScreen> createState() =>
      _FlowOSMindMapsScreenState();
}

class _FlowOSMindMapsScreenState extends ConsumerState<FlowOSMindMapsScreen> {
  static const _accent = Color(0xFF8B5CF6);

  List<dynamic> _maps = [];
  bool _isLoading = true;
  String? _errorMsg;
  String _selectedFolder = 'Todas';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _fetchMaps();
  }

  Future<void> _fetchMaps() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query(widget.api.path('list'), {});
      if (!mounted) return;
      setState(() {
        _maps = List<dynamic>.from((result as List?) ?? []);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = e.toString();
        _isLoading = false;
      });
    }
  }

  /// Criação de mapas centralizada no Chatbot TRI
  Future<void> _createMap() async {
    await abrirAssistente(context, fluxo: 'mapa_mental');
    if (mounted) _fetchMaps();
  }

  Future<void> _createStrategicMap({String tipo = 'estrategico'}) async {
    await abrirAssistente(
      context,
      fluxo: 'mapa_mental',
      preset: {'tipo': tipo},
    );
    if (mounted) _fetchMaps();
  }

  String _getMapFolder(dynamic map) {
    if (map is! Map) return 'Geral';
    final data = map['data'];
    if (data is Map && data['folder'] != null && data['folder'].toString().trim().isNotEmpty) {
      return data['folder'].toString().trim();
    }
    if (map['folder'] != null && map['folder'].toString().trim().isNotEmpty) {
      return map['folder'].toString().trim();
    }
    return 'Geral';
  }

  List<String> _getFolders() {
    final set = <String>{'Todas'};
    for (final m in _maps) {
      final f = _getMapFolder(m);
      if (f.isNotEmpty) set.add(f);
    }
    return set.toList();
  }

  Future<void> _moverParaPasta(Map<String, dynamic> map) async {
    final folders = _getFolders().where((f) => f != 'Todas').toList();
    if (!folders.contains('Geral')) folders.insert(0, 'Geral');
    final ctrl = TextEditingController();
    String? selected = _getMapFolder(map);

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          backgroundColor: const Color(0xFF151922),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.folder_outlined, color: Color(0xFF8B5CF6), size: 22),
              SizedBox(width: 8),
              Text(
                'Mover para Pasta',
                style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Selecione uma pasta existente:',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: folders.map((f) {
                  final isCur = selected == f && ctrl.text.isEmpty;
                  return ChoiceChip(
                    selected: isCur,
                    label: Text(f),
                    selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                    backgroundColor: const Color(0xFF1E2536),
                    labelStyle: TextStyle(
                      color: isCur ? const Color(0xFFC084FC) : Colors.white70,
                      fontWeight: isCur ? FontWeight.bold : FontWeight.normal,
                    ),
                    onSelected: (_) {
                      setDState(() {
                        selected = f;
                        ctrl.clear();
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Text(
                'Ou crie uma nova pasta:',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: ctrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'Nome da nova pasta...',
                  hintStyle: TextStyle(color: Colors.white30, fontSize: 13),
                  prefixIcon: Icon(Icons.create_new_folder_outlined, color: Color(0xFF8B5CF6), size: 18),
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                  focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF8B5CF6), width: 2)),
                ),
                onChanged: (v) {
                  if (v.isNotEmpty) {
                    setDState(() => selected = null);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6)),
              onPressed: () {
                final nova = ctrl.text.trim().isNotEmpty ? ctrl.text.trim() : selected;
                Navigator.pop(ctx, nova);
              },
              child: const Text('Mover'),
            ),
          ],
        ),
      ),
    );

    if (result == null || result.trim().isEmpty) return;
    try {
      final data = Map<String, dynamic>.from((map['data'] as Map?) ?? {});
      data['folder'] = result.trim();
      final convex = ref.read(convexClientProvider);
      await convex.mutation(widget.api.path('update'), {
        'mapId': map['_id'],
        'data': data,
      });
      await _fetchMaps();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('📁 Mapa movido para "${result.trim()}"')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao mover: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _criarNovaPastaDialog() async {
    final ctrl = TextEditingController();
    final nova = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151922),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Icons.create_new_folder_outlined, color: Color(0xFF8B5CF6), size: 22),
            SizedBox(width: 8),
            Text('Nova Pasta', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            labelText: 'Nome da Pasta',
            labelStyle: TextStyle(color: Color(0xFF8B5CF6)),
            hintText: 'Ex: Vendas, Infraestrutura, Estudos',
            hintStyle: TextStyle(color: Colors.white30, fontSize: 13),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
            focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF8B5CF6), width: 2)),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6)),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Criar'),
          ),
        ],
      ),
    );

    if (nova != null && nova.isNotEmpty) {
      setState(() => _selectedFolder = nova);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('📁 Pasta "$nova" selecionada. Use o TRI para criar mapas aqui.'),
            backgroundColor: const Color(0xFF8B5CF6),
          ),
        );
      }
    }
  }

  Future<void> _renameMap(Map<String, dynamic> map) async {
    final ctrl = TextEditingController(text: map['title']?.toString() ?? '');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1F2833),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Renomear mapa',
          style: TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            labelText: 'Título',
            suffixIcon: DictationButton(controller: ctrl),
            labelStyle: TextStyle(color: Colors.white54),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.white24),
            ),
          ),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _accent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    await DictationSession.shared.release(ctrl);
    if (!mounted || confirmed != true || ctrl.text.trim().isEmpty) return;
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation(widget.api.path('update'), {
        'mapId': map['_id'],
        'title': ctrl.text.trim(),
      });
      await _fetchMaps();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao renomear: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _deleteMap(Map<String, dynamic> map) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1F2833),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Excluir mapa',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Tem certeza que deseja excluir "${map['title']}"? Essa ação não pode ser desfeita.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation(widget.api.path('remove'), {'mapId': map['_id']});
      await _fetchMaps();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao excluir: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  static const _coverGradient = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF1B1633), Color(0xFF0F1220)],
    ),
  );

  Widget _buildCover(Map<String, dynamic> map, {double? width, double? height, double radius = 12}) {
    final data = map['data'];
    final nodes = (data is Map ? data['nodes'] as List? : null) ?? const [];
    final edges = (data is Map ? data['edges'] as List? : null) ?? const [];
    final background = data is Map ? data['background'] : null;

    Widget cover;
    if (nodes.isEmpty) {
      cover = Container(
        decoration: _coverGradient,
        alignment: Alignment.center,
        child: Icon(Icons.hub_outlined, color: _accent.withValues(alpha: 0.6), size: 34),
      );
    } else {
      final painter = CustomPaint(
        painter: _MindMapCoverPainter(nodes: nodes, edges: edges),
      );
      if (background is Map && background['type'] == 'color') {
        cover = ColoredBox(
          color:
              _parseHexColor(background['value']?.toString()) ??
              _accent.withValues(alpha: 0.15),
          child: painter,
        );
      } else if (background is Map &&
          background['type'] == 'image' &&
          (background['value']?.toString().isNotEmpty ?? false)) {
        cover = Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              background['value'].toString(),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Container(color: _accent.withValues(alpha: 0.15)),
            ),
            Container(color: Colors.black38),
            painter,
          ],
        );
      } else {
        cover = Container(
          decoration: _coverGradient,
          child: painter,
        );
      }
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: width, height: height, child: cover),
    );
  }

  String _formatDate(dynamic ms) {
    if (ms == null) return '';
    final value = ms is int ? ms : (ms is num ? ms.toInt() : null);
    if (value == null) return '';
    final date = DateTime.fromMillisecondsSinceEpoch(value);
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: widget.api.titulo,
        actions: [
          if (widget.api == MindMapApi.triforce)
            IconButton(
              icon: const Icon(Icons.school_outlined),
              tooltip: 'Guia do Mapa Mental Estratégico',
              onPressed: () => mostrarMapaMentalEstrategicoModal(
                context,
                onCriarTemplate: () => _createStrategicMap(tipo: 'estrategico'),
                onCriarTemplateHTC: () => _createStrategicMap(tipo: 'htc'),
                onCriarTemplateCicloGanhos: () => _createStrategicMap(tipo: 'sketch_ciclo'),
                onCriarTemplateLacuna: () => _createStrategicMap(tipo: 'sketch_lacuna'),
                onCriarTemplateFluxogramaPCLR: () => _createStrategicMap(tipo: 'fluxograma_pclr'),
                onCriarTemplateTriade: () => _createStrategicMap(tipo: 'fluxograma_triade'),
                onCriarTemplateBrainstorming: () => _createStrategicMap(tipo: 'brainstorming_ideacao'),
                onCriarTemplateMaquinaClientes: () => _createStrategicMap(tipo: 'maquina_clientes'),
              ),
            ),
        ],
      ),
      floatingActionButton: const AssistenteFab(),
      body: FlowBackground(
        child: RefreshIndicator(onRefresh: _fetchMaps, child: _buildBody()),
      ),
    );
  }

  Widget _buildFoldersBar() {
    final folders = _getFolders();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          for (final f in folders) ...[
            _buildFolderChip(
              folder: f,
              count: f == 'Todas'
                  ? _maps.length
                  : _maps.where((m) => _getMapFolder(m) == f).length,
              isSelected: _selectedFolder == f,
              onTap: () => setState(() => _selectedFolder = f),
            ),
            const SizedBox(width: 8),
          ],
          ActionChip(
            avatar: const Icon(Icons.create_new_folder_outlined, size: 16, color: Color(0xFFC084FC)),
            label: const Text('Nova Pasta', style: TextStyle(color: Color(0xFFC084FC), fontSize: 13, fontWeight: FontWeight.w600)),
            backgroundColor: const Color(0xFF191D28),
            side: const BorderSide(color: Color(0xFF8B5CF6), width: 0.9),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            onPressed: _criarNovaPastaDialog,
          ),
        ],
      ),
    );
  }

  Widget _buildFolderChip({
    required String folder,
    required int count,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return FilterChip(
      selected: isSelected,
      showCheckmark: false,
      avatar: Icon(
        isSelected ? Icons.folder_open_rounded : Icons.folder_rounded,
        size: 16,
        color: isSelected ? Colors.white : const Color(0xFFC084FC),
      ),
      label: Text(
        '$folder ($count)',
        style: TextStyle(
          color: isSelected ? Colors.white : Colors.white70,
          fontSize: 13,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        ),
      ),
      selectedColor: const Color(0xFF8B5CF6),
      backgroundColor: const Color(0xFF151924),
      side: BorderSide(
        color: isSelected ? const Color(0xFF8B5CF6) : const Color(0xFF283144),
        width: 1.2,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildMapCard(Map<String, dynamic> map) {
    final title = map['title']?.toString() ?? 'Sem título';
    final description = map['description']?.toString() ?? '';
    final updatedAt = _formatDate(map['updatedAt']);
    final folder = _getMapFolder(map);
    final data = map['data'];
    final nodes = (data is Map ? data['nodes'] as List? : null) ?? const [];
    final nodeCount = nodes.length;

    return _HoverLift(
      builder: (hovered) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          hoverColor: Colors.transparent,
          highlightColor: Colors.transparent,
          onTap: () {
            final mapId = map['_id']?.toString();
            if (mapId != null) {
              context.push(widget.api.editor(mapId), extra: map);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFF121622),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: hovered
                    ? _accent.withValues(alpha: 0.75)
                    : const Color(0xFF232A3B),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: hovered
                      ? _accent.withValues(alpha: 0.28)
                      : Colors.black.withValues(alpha: 0.35),
                  blurRadius: hovered ? 24 : 10,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Preview grande do mapa, com pasta e menu sobrepostos
                SizedBox(
                  height: 124,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildCover(map, radius: 0),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x66000000), Color(0x00000000), Color(0xCC121622)],
                            stops: [0, 0.45, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 10,
                        top: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B0E17).withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: _accent.withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.folder_rounded, size: 12, color: Color(0xFFC084FC)),
                              const SizedBox(width: 5),
                              Text(
                                folder,
                                style: const TextStyle(
                                  color: Color(0xFFE9D5FF),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        right: 4,
                        top: 4,
                        child: PopupMenuButton<String>(
                          tooltip: 'Opções',
                          icon: const Icon(Icons.more_vert, size: 18, color: Colors.white70),
                          color: const Color(0xFF1F2833),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          onSelected: (val) {
                            if (val == 'rename') _renameMap(map);
                            if (val == 'move') _moverParaPasta(map);
                            if (val == 'delete') _deleteMap(map);
                          },
                          itemBuilder: (ctx) => const [
                            PopupMenuItem(
                              value: 'rename',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 16, color: Colors.white70),
                                  SizedBox(width: 8),
                                  Text('Renomear', style: TextStyle(color: Colors.white)),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'move',
                              child: Row(
                                children: [
                                  Icon(Icons.drive_file_move_outlined, size: 16, color: Color(0xFFC084FC)),
                                  SizedBox(width: 8),
                                  Text('Mover para Pasta', style: TextStyle(color: Color(0xFFC084FC))),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                                  SizedBox(width: 8),
                                  Text('Excluir', style: TextStyle(color: Colors.redAccent)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // Título + descrição
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // Rodapé: nós + data
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 14, 12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.hub_outlined, size: 12, color: Color(0xFFC084FC)),
                            const SizedBox(width: 4),
                            Text(
                              '$nodeCount nós',
                              style: const TextStyle(
                                color: Color(0xFFE9D5FF),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (updatedAt.isNotEmpty) ...[
                        const Icon(Icons.schedule_rounded, size: 12, color: Colors.white38),
                        const SizedBox(width: 4),
                        Text(
                          updatedAt,
                          style: const TextStyle(color: Colors.white38, fontSize: 11),
                        ),
                      ],
                      const SizedBox(width: 8),
                      AnimatedSlide(
                        duration: const Duration(milliseconds: 180),
                        offset: hovered ? const Offset(0.25, 0) : Offset.zero,
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 15,
                          color: hovered ? const Color(0xFFC084FC) : Colors.white38,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.hub_outlined,
              color: Colors.white.withValues(alpha: 0.3),
              size: 56,
            ),
            const SizedBox(height: 16),
            Text(
              _selectedFolder == 'Todas'
                  ? 'Nenhum mapa mental criado ainda'
                  : 'Nenhum mapa mental na pasta "$_selectedFolder"',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                'Toque no Chatbot TRI no canto inferior para criar seu mapa com clareza absoluta.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8B5CF6),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
              onPressed: _createMap,
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
              label: const Text('Criar com o TRI'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _maps.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: _accent));
    }

    if (_errorMsg != null && _maps.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Icon(Icons.error_outline, color: Colors.redAccent.shade100, size: 40),
          const SizedBox(height: 12),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Erro ao carregar mapas: $_errorMsg',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: OutlinedButton(
              onPressed: _fetchMaps,
              child: const Text('Tentar novamente'),
            ),
          ),
        ],
      );
    }

    final isTriforce = widget.api == MindMapApi.triforce;
    final q = _query.trim().toLowerCase();
    final filteredMaps = _maps.where((m) {
      if (_selectedFolder != 'Todas' && _getMapFolder(m) != _selectedFolder) {
        return false;
      }
      if (q.isEmpty) return true;
      return '${m['title'] ?? ''} ${m['description'] ?? ''}'
          .toLowerCase()
          .contains(q);
    }).toList();

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Buscar mapa mental...',
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                        prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Colors.white38),
                        filled: true,
                        fillColor: const Color(0xFF121622),
                        contentPadding: EdgeInsets.zero,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFF232A3B)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: _accent),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Text(
                  '${filteredMaps.length} ${filteredMaps.length == 1 ? 'mapa' : 'mapas'}',
                  style: const TextStyle(color: Colors.white54, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: _buildFoldersBar(),
          ),
        ),
        if (isTriforce && _selectedFolder == 'Todas') ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: MapaMentalEstrategicoCard(
                expandidoInicialmente: false,
                onCriarTemplate: () => _createStrategicMap(tipo: 'estrategico'),
                onCriarTemplateHTC: () => _createStrategicMap(tipo: 'htc'),
                onCriarTemplateCicloGanhos: () => _createStrategicMap(tipo: 'sketch_ciclo'),
                onCriarTemplateLacuna: () => _createStrategicMap(tipo: 'sketch_lacuna'),
                onCriarTemplateFluxogramaPCLR: () => _createStrategicMap(tipo: 'fluxograma_pclr'),
                onCriarTemplateTriade: () => _createStrategicMap(tipo: 'fluxograma_triade'),
                onCriarTemplateBrainstorming: () => _createStrategicMap(tipo: 'brainstorming_ideacao'),
                onCriarTemplateMaquinaClientes: () => _createStrategicMap(tipo: 'maquina_clientes'),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 10)),
        ],
        if (filteredMaps.isEmpty)
          SliverToBoxAdapter(child: _buildEmptyState())
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) {
                return SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 400,
                    mainAxisExtent: 258,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildMapCard(filteredMaps[index]),
                    childCount: filteredMaps.length,
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// Eleva levemente o filho ao passar o mouse (desktop/web).
class _HoverLift extends StatefulWidget {
  final Widget Function(bool hovered) builder;
  const _HoverLift({required this.builder});

  @override
  State<_HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<_HoverLift> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        offset: _hovered ? const Offset(0, -0.012) : Offset.zero,
        child: widget.builder(_hovered),
      ),
    );
  }
}

class _MindMapCoverPainter extends CustomPainter {
  final List<dynamic> nodes;
  final List<dynamic> edges;

  _MindMapCoverPainter({required this.nodes, required this.edges});

  @override
  void paint(Canvas canvas, Size size) {
    if (nodes.isEmpty) return;

    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    for (final n in nodes) {
      final x = (n['x'] as num?)?.toDouble() ?? 0;
      final y = (n['y'] as num?)?.toDouble() ?? 0;
      minX = math.min(minX, x);
      maxX = math.max(maxX, x);
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
    }
    final spanX = math.max(maxX - minX, 1.0);
    final spanY = math.max(maxY - minY, 1.0);

    const padding = 18.0;
    final availW = size.width - padding * 2;
    final availH = size.height - padding * 2;
    final scale = math.min(availW / spanX, availH / spanY);
    final offsetX = padding + (availW - spanX * scale) / 2;
    final offsetY = padding + (availH - spanY * scale) / 2;

    Offset project(double x, double y) {
      return Offset(offsetX + (x - minX) * scale, offsetY + (y - minY) * scale);
    }

    final byId = <String, dynamic>{
      for (final n in nodes) (n['id']?.toString() ?? ''): n,
    };

    final linePaint = Paint()
      ..color = Colors.white30
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (final e in edges) {
      final from = byId[e['from']?.toString()];
      final to = byId[e['to']?.toString()];
      if (from == null || to == null) continue;
      final a = project((from['x'] as num).toDouble(), (from['y'] as num).toDouble());
      final b = project((to['x'] as num).toDouble(), (to['y'] as num).toDouble());
      final midX = (a.dx + b.dx) / 2;
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..cubicTo(midX, a.dy, midX, b.dy, b.dx, b.dy),
        linePaint,
      );
    }

    for (final n in nodes) {
      final x = (n['x'] as num?)?.toDouble() ?? 0;
      final y = (n['y'] as num?)?.toDouble() ?? 0;
      final color =
          _parseHexColor(n['color']?.toString()) ?? const Color(0xFF8B5CF6);
      final isRoot = n['isRoot'] == true;
      final c = project(x, y);
      canvas.drawCircle(
        c,
        isRoot ? 9 : 5,
        Paint()..color = color.withValues(alpha: 0.22),
      );
      canvas.drawCircle(c, isRoot ? 4.5 : 3, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _MindMapCoverPainter oldDelegate) => true;
}
