import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../alinhamento/data/business.dart';
import '../../alinhamento/data/infra_competitors.dart';
import '../../alinhamento/data/infra_products.dart';
import '../../alinhamento/data/mentor_repository.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import 'flowos_mindmap_export.dart';
import 'mindmap_api.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/widgets/dictation_button.dart';
import '../../../core/speech/dictation_session.dart';
import 'mindmap_layout.dart';
import 'mindmap_text.dart';
import '../../alinhamento/data/creative_journey.dart';
import '../../alinhamento/presentation/creative_journey_screen.dart';
import '../../alinhamento/presentation/widgets/mapa_mental_estrategico_card.dart';

part 'mindmap_learning_tools.dart';
part 'mindmap_study_tools.dart';
part 'mindmap_annotations.dart';
part 'mindmap_creative_tools.dart';
part 'mindmap_persistence.dart';
part 'mindmap_outline.dart';
part 'mindmap_workspace.dart';
part 'mindmap_business_tools.dart';
part 'mindmap_mentor_tools.dart';
part 'mindmap_quick_edit.dart';
part 'mindmap_motion.dart';
part 'mindmap_presentation.dart';

class FlowOSMindMapEditorScreen extends ConsumerStatefulWidget {
  final String mapId;
  final Map<String, dynamic>? initialMap;

  /// FGA OS (padrão) ou Triforce.
  final MindMapApi api;

  /// Concorrentes que podem ser vinculados aos nós (só nos mapas de infra).
  /// Nulo esconde o recurso.
  final List<Competitor>? competitors;

  const FlowOSMindMapEditorScreen({
    super.key,
    required this.mapId,
    this.initialMap,
    this.api = MindMapApi.fga,
    this.competitors,
  });

  @override
  ConsumerState<FlowOSMindMapEditorScreen> createState() =>
      _FlowOSMindMapEditorScreenState();
}

const _kNodeWidth = 160.0;
const _kNodeHeight = 56.0;
const _kNodeImageHeight = 100.0;
const _kCanvasCenter = 20000.0;
const _kCanvasSize = 40000.0;
const _kMinScale = 0.05;
const _kMaxScale = 3.5;

const _kPalette = [
  Color(0xFF3B82F6),
  Color(0xFF10B981),
  Color(0xFFF59E0B),
  Color(0xFFEC4899),
  Color(0xFF8B5CF6),
  Color(0xFF06B6D4),
  Color(0xFFEF4444),
];

// Conjunto fixo (chave -> IconData) para o ícone lateral do nó. Precisa ser um
// conjunto estático referenciado diretamente no código — persistir um IconData
// arbitrário por codePoint quebra em release com tree-shaking de ícones.
const Map<String, IconData> _kIconOptions = {
  'star': Icons.star,
  'flag': Icons.flag,
  'lightbulb': Icons.lightbulb,
  'warning': Icons.warning_amber_rounded,
  'check': Icons.check_circle,
  'priority': Icons.priority_high,
  'money': Icons.attach_money,
  'people': Icons.people,
  'rocket': Icons.rocket_launch,
  'target': Icons.track_changes,
  'calendar': Icons.event,
  'chat': Icons.chat_bubble,
  'phone': Icons.phone,
  'link': Icons.link,
  'question': Icons.help,
  'heart': Icons.favorite,
  'trending_up': Icons.trending_up,
  'trending_down': Icons.trending_down,
  'bolt': Icons.bolt,
  'fire': Icons.local_fire_department,
  'shield': Icons.shield,
  'lock': Icons.lock,
  'key': Icons.vpn_key,
  'settings': Icons.settings,
  'build': Icons.build,
  'code': Icons.code,
  'cloud': Icons.cloud,
  'mail': Icons.email,
  'shopping': Icons.shopping_cart,
  'store': Icons.store,
  'restaurant': Icons.restaurant,
  'car': Icons.directions_car,
  'home': Icons.home,
  'school': Icons.school,
  'work': Icons.work,
  'chart': Icons.bar_chart,
  'pie': Icons.pie_chart,
  'camera': Icons.photo_camera,
  'video': Icons.videocam,
  'music': Icons.music_note,
  'map': Icons.place,
  'clock': Icons.schedule,
  'trophy': Icons.emoji_events,
  'thumb_up': Icons.thumb_up,
  'thumb_down': Icons.thumb_down,
  'ai': Icons.auto_awesome,
  'search': Icons.search,
  'bug': Icons.bug_report,
  'download': Icons.download,
  'edit': Icons.edit,
  'close': Icons.cancel,
  'gift': Icons.card_giftcard,
  'handshake': Icons.handshake,
};

/// Cores extras além de [_kPalette] (o seletor livre cobre o resto).
const _kExtraColors = [
  Color(0xFFF97316),
  Color(0xFFEAB308),
  Color(0xFF84CC16),
  Color(0xFF14B8A6),
  Color(0xFF0EA5E9),
  Color(0xFF6366F1),
  Color(0xFFA855F7),
  Color(0xFFD946EF),
  Color(0xFFF43F5E),
  Color(0xFF78716C),
  Color(0xFF64748B),
  Color(0xFF1F2937),
  Color(0xFFFFFFFF),
];

const _kDescButtonHeight = 26.0;

/// Botão compacto que mostra a descrição do nó num popup (hover ou clique).
class _NodeDescriptionButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final Widget body;
  final Color color;
  const _NodeDescriptionButton({
    required this.label,
    required this.icon,
    required this.body,
    required this.color,
  });

  @override
  State<_NodeDescriptionButton> createState() => _NodeDescriptionButtonState();
}

class _NodeDescriptionButtonState extends State<_NodeDescriptionButton> {
  final _link = LayerLink();
  OverlayEntry? _entry;
  Timer? _closeTimer;
  bool _pinned = false;

  void _open() {
    _closeTimer?.cancel();
    if (_entry != null) return;
    _entry = OverlayEntry(
      builder: (_) => Positioned(
        left: 0,
        top: 0,
        child: CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: Alignment.bottomLeft,
          followerAnchor: Alignment.topLeft,
          offset: const Offset(0, 6),
          child: MouseRegion(
            onEnter: (_) => _closeTimer?.cancel(),
            onExit: (_) => _scheduleClose(),
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: 300,
                constraints: const BoxConstraints(maxHeight: 280),
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF151B26),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: widget.color.withValues(alpha: 0.6)),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 16),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(widget.icon, size: 14, color: widget.color),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: _close,
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(Icons.close, size: 15, color: Colors.white54),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(right: 6),
                        child: widget.body,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_entry!);
    setState(() {});
  }

  void _close() {
    _closeTimer?.cancel();
    _pinned = false;
    _entry?.remove();
    _entry = null;
    if (mounted) setState(() {});
  }

  void _scheduleClose() {
    if (_pinned) return;
    _closeTimer?.cancel();
    _closeTimer = Timer(const Duration(milliseconds: 250), _close);
  }

  @override
  void dispose() {
    _closeTimer?.cancel();
    _entry?.remove();
    _entry = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final open = _entry != null;
    return CompositedTransformTarget(
      link: _link,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _open(),
        onExit: (_) => _scheduleClose(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_pinned) {
              _close();
            } else {
              _pinned = true;
              _open();
            }
          },
          child: Container(
            height: _kDescButtonHeight,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(
              color: open
                  ? widget.color.withValues(alpha: 0.35)
                  : const Color(0xFF12161C).withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: open ? widget.color : Colors.white24,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 13, color: Colors.white70),
                const SizedBox(width: 5),
                Text(
                  widget.label,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// RepaintBoundary que consegue rasterizar só um recorte do conteúdo — o
/// canvas tem 6000x6000, e capturá-lo inteiro estouraria a memória.
class _RegionRepaintBoundary extends SingleChildRenderObjectWidget {
  const _RegionRepaintBoundary({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRegionRepaintBoundary();
}

class _RenderRegionRepaintBoundary extends RenderRepaintBoundary {
  Future<ui.Image> toImageRegion(Rect region, {double pixelRatio = 1.0}) {
    final offsetLayer = layer! as OffsetLayer;
    return offsetLayer.toImage(region, pixelRatio: pixelRatio);
  }
}

class _MindMapSnapshot {
  final List<Map<String, dynamic>> nodes;
  final List<Map<String, dynamic>> edges;
  final Map<String, dynamic>? background;
  final Map<String, dynamic> tools;

  _MindMapSnapshot({
    required this.nodes,
    required this.edges,
    required this.background,
    required this.tools,
  });
}

class _FlowOSMindMapEditorScreenState
    extends ConsumerState<FlowOSMindMapEditorScreen>
    with TickerProviderStateMixin {
  static const _uuid = Uuid();

  // Edição no próprio nó, teclado e arrasto.
  String? _inlineId, _dropTargetId;
  bool _inlineIsNew = false;
  final TextEditingController _inlineCtrl = TextEditingController();
  final FocusNode _inlineFocus = FocusNode();
  final FocusNode _canvasFocus = FocusNode(debugLabel: 'mindmap-canvas');

  // Animações.
  late final AnimationController _motion, _camera;
  Animation<Matrix4>? _cameraTween;
  Map<String, Offset> _motionFrom = {};
  Set<String> _lastVisible = {};

  // Apresentação.
  List<String>? _slides;
  int _slide = 0;
  ({
    List<Map<String, dynamic>> nodes,
    String? selected,
    String? focus,
    String? study,
    bool list,
    Matrix4 camera,
  })?
  _restore;

  bool _isLoading = true;
  String? _errorMsg;
  bool _saving = false;
  bool _dirty = false;
  int _editGeneration = 0, _serverRevision = 0;
  Future<void>? _saveFuture;
  Future<void> _draftWrites = Future.value();
  bool _draftChecked = false, _listMode = false;
  String _draftOwner = '', _searchText = '';
  String? _saveWarning, _focusRootId;
  Map<String, dynamic> _documentExtras = {};
  final List<_MindMapSnapshot> _redoStack = [];

  String _title = 'Mapa Mental';
  List<Map<String, dynamic>> _nodes = [];
  List<Map<String, dynamic>> _edges = [];
  String? _selectedNodeId;
  final Set<String> _groupSelection = {};
  Map<String, dynamic>? _background;
  Map<String, dynamic> _tools = {};
  String? _studyNodeId;
  String? _studyRootId;
  bool _showFlowchartLegend = false;

  void _change(VoidCallback action) => setState(action);
  final List<_MindMapSnapshot> _undoStack = [];

  Timer? _autosaveTimer;
  final TransformationController _transformCtrl = TransformationController();
  final GlobalKey _viewerKey = GlobalKey();
  final GlobalKey _canvasKey = GlobalKey();
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _camera =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 280),
        )..addListener(() {
          final value = _cameraTween?.value;
          if (value != null) _transformCtrl.value = value;
        });
    _draftOwner = ref.read(currentUserProvider)?.email ?? '';
    if (widget.initialMap != null && widget.initialMap!['data'] != null) {
      _hydrate(widget.initialMap!);
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _centerView();
        _recoverDraft();
      });
    } else {
      _fetchMap();
    }
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    if (_dirty) unawaited(_storeDraft());
    _transformCtrl.dispose();
    _motion.dispose();
    _camera.dispose();
    _inlineCtrl.dispose();
    _inlineFocus.dispose();
    _canvasFocus.dispose();
    super.dispose();
  }

  void _hydrate(Map<String, dynamic> map) {
    _title = map['title']?.toString() ?? 'Mapa Mental';
    _serverRevision = (map['revision'] as num?)?.toInt() ?? _serverRevision;
    final data = map['data'];
    _documentExtras = data is Map ? Map<String, dynamic>.from(data) : {};
    final rawNodes = (data is Map ? data['nodes'] : null) as List?;
    final rawEdges = (data is Map ? data['edges'] : null) as List?;
    _nodes = (rawNodes ?? [])
        .map((n) => Map<String, dynamic>.from(n as Map))
        .toList();
    _edges = (rawEdges ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final rawTools = data is Map ? data['tools'] : null;
    _tools = rawTools is Map ? Map<String, dynamic>.from(rawTools) : {};
    final rawBackground = data is Map ? data['background'] : null;
    _background = rawBackground is Map
        ? Map<String, dynamic>.from(rawBackground)
        : null;
    if (_nodes.isEmpty) {
      _nodes.add({
        'id': 'root',
        'text': _title,
        'x': 0.0,
        'y': 0.0,
        'color': '#3B82F6',
        'isRoot': true,
      });
    }
  }

  Future<void> _fetchMap() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query(widget.api.path('get'), {
        'mapId': widget.mapId,
      });
      if (!mounted) return;
      setState(() {
        _hydrate(Map<String, dynamic>.from(result as Map));
        _isLoading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _centerView();
        _recoverDraft();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = e.toString();
        _isLoading = false;
      });
    }
  }

  void _markDirty() {
    if (_studyNodeId != null && _nodeById(_studyNodeId!) == null) {
      _change(() => _studyNodeId = null);
    }
    _dirty = true;
    _editGeneration++;
    unawaited(_storeDraft());
    if (mounted) setState(() {});
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(milliseconds: 900), _save);
  }

  Future<void> _save() => _saveDocument();

  Map<String, dynamic>? _nodeById(String id) {
    for (final n in _nodes) {
      if (n['id'] == id) return n;
    }
    return null;
  }

  void _toggleGroupSelection(String id) {
    setState(() {
      if (!_groupSelection.remove(id)) {
        _groupSelection.add(id);
      }
      _selectedNodeId = id;
    });
  }

  static const _kMaxUndoDepth = 50;

  List<Map<String, dynamic>> _deepCopyNodeList(
    List<Map<String, dynamic>> list,
  ) {
    return (jsonDecode(jsonEncode(list)) as List).map((m) => Map<String, dynamic>.from(m as Map)).toList();
  }

  /// Guarda um snapshot do estado atual antes de uma mudança, para permitir
  /// desfazer com Ctrl+Z. Chamar SEMPRE antes de mutar `_nodes`/`_edges`/`_background`.
  void _pushUndo() {
    _redoStack.clear();
    _undoStack.add(
      _MindMapSnapshot(
        tools: jsonDecode(jsonEncode(_tools)) as Map<String, dynamic>,
        nodes: _deepCopyNodeList(_nodes),
        edges: _deepCopyNodeList(_edges),
        background: _background == null
            ? null
            : Map<String, dynamic>.from(_background!),
      ),
    );
    if (_undoStack.length > _kMaxUndoDepth) {
      _undoStack.removeAt(0);
    }
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(_snapshot());
    final snapshot = _undoStack.removeLast();
    setState(() {
      _nodes = snapshot.nodes;
      _edges = snapshot.edges;
      _background = snapshot.background;
      _tools = snapshot.tools;
      _studyNodeId = null;
      _selectedNodeId = null;
      _groupSelection.clear();
    });
    _markDirty();
  }

  /// Colapsa/expande o ramo abaixo do nó, escondendo (ou revelando) seus
  /// descendentes sem apagar os dados deles.
  void _toggleCollapse(String id) {
    final node = _nodeById(id);
    if (node == null) return;
    final collapsing = node['collapsed'] != true;
    _pushUndo();
    setState(() {
      node['collapsed'] = collapsing;
      if (collapsing) {
        final hidden = _descendantsOf(id);
        if (_selectedNodeId != null && hidden.contains(_selectedNodeId)) {
          _selectedNodeId = null;
        }
        _groupSelection.removeWhere(hidden.contains);
      }
      _relayoutTree();
    });
    _markDirty();
  }

  /// IDs de todos os nós escondidos por algum ancestral colapsado.
  Set<String> _hiddenNodeIds() {
    final hidden = <String>{};
    for (final n in _nodes) {
      if (n['collapsed'] == true) {
        hidden.addAll(_descendantsOf(n['id'] as String));
      }
    }
    if (_studyNodeId != null) {
      hidden.addAll(
        _nodes
            .where((n) => n['id'] != _studyNodeId)
            .map((n) => n['id'] as String),
      );
      hidden.remove(_studyNodeId);
    }
    return hidden;
  }

  static const _kTextHorizontalPadding = 28.0;
  static const _kTextVerticalPadding = 32.0;

  // Mesmo estilo usado no Text renderizado do nó — precisa ser idêntico ao da
  // medição, já que a fonte padrão do app (Inter, via GoogleFonts) tem métricas
  // diferentes da fonte padrão do Flutter usada por um TextStyle "cru".
  TextStyle _nodeTextStyle(Map<String, dynamic> node) {
    final isRoot = node['isRoot'] == true;
    final scale = _nodeScale(node);
    final color = _colorFromHex(node['color']?.toString());
    final isLight = color.computeLuminance() > 0.45;
    return GoogleFonts.inter(
      color: isLight ? const Color(0xFF0F172A) : Colors.white,
      fontWeight: node['bold'] == true
          ? FontWeight.w900
          : (isRoot ? FontWeight.bold : FontWeight.w600),
      fontSize: (isRoot ? 15 : 13) * scale,
      height: 1.3,
    );
  }

  bool get _isLightBackground {
    final bg = _background;
    if (bg == null) return false;
    final type = bg['type']?.toString();
    if (type == 'sketch_dots') return true;
    if (type == 'color') {
      final c = _colorFromHex(bg['value']?.toString());
      return c.computeLuminance() > 0.5;
    }
    return false;
  }

  static const _kMinNodeScale = 0.6;
  static const _kMaxNodeScale = 2.0;

  /// Fator de tamanho do nó (`node['scale']`, 1.0 = padrão): multiplica
  /// largura, altura mínima, imagem e fontes.
  double _nodeScale(Map<String, dynamic> node) {
    final raw = (node['scale'] as num?)?.toDouble() ?? 1.0;
    return raw.clamp(_kMinNodeScale, _kMaxNodeScale);
  }

  double _nodeWidth(Map<String, dynamic> node) {
    final scale = _nodeScale(node);
    final text = node['text']?.toString() ?? '';
    if (node['isRoot'] == true) {
      return math.max(_kNodeWidth, math.min(260.0, text.length * 9.5)) * scale;
    }
    double baseWidth = _kNodeWidth;
    if (text.length > 28) {
      baseWidth = 210.0;
    } else if (text.length > 16) {
      baseWidth = 185.0;
    }
    return baseWidth * scale;
  }

  double _measureTextHeight(String text, TextStyle style, double maxWidth) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: null,
      textScaler: TextScaler.noScaling,
    )..layout(maxWidth: math.max(30.0, maxWidth));
    return painter.height;
  }

  double _nodeBoxHeight(Map<String, dynamic> node) {
    final imageUrl = node['imageUrl']?.toString();
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final scale = _nodeScale(node);
    final text = node['text']?.toString() ?? '';
    final textHeight = _measureTextHeight(
      text,
      _nodeTextStyle(node),
      _nodeWidth(node) - _kTextHorizontalPadding,
    );
    final textAreaHeight = math.max(
      _kNodeHeight * scale,
      textHeight + _kTextVerticalPadding,
    );
    return (hasImage ? _kNodeImageHeight * scale : 0) + textAreaHeight;
  }

  List<String> _nodeBullets(Map<String, dynamic> node) {
    final raw = node['bullets'];
    if (raw is! List) return const [];
    return raw
        .map((b) => b?.toString() ?? '')
        .where((b) => b.trim().isNotEmpty)
        .toList();
  }

  String _nodeDescription(Map<String, dynamic> node) =>
      (node['description']?.toString() ?? '').trim();

  /// Altura da linha de botões (Descrição/Tópicos) abaixo do nó (0 se vazia).
  double _bulletsPanelHeight(Map<String, dynamic> node) {
    if (_nodeDescription(node).isEmpty && _nodeBullets(node).isEmpty) return 0;
    // margem 6 + botão 26 + folga 4
    return 6.0 + _kDescButtonHeight + 4.0;
  }

  /// Extensão vertical (acima/abaixo do centro `y`) ocupada visualmente pelo nó,
  /// incluindo o painel de bullets — usado para evitar sobreposição entre nós.
  (double above, double below) _nodeVerticalExtent(Map<String, dynamic> node) {
    final boxHeight = _nodeBoxHeight(node);
    return (boxHeight / 2, boxHeight / 2 + _bulletsPanelHeight(node));
  }

  static const _kLevelSpacing = 240.0;
  static const _kLeafGap = 36.0;

  /// Reorganiza a árvore inteira a partir da raiz: cada nível de profundidade
  /// fica numa coluna (x fixo), e os nós-folha são empilhados de cima a baixo
  /// sem sobreposição (considerando bullets/imagem de cada um); nós internos
  /// ficam centralizados entre seus filhos. Isso evita que um novo nó "fuja"
  /// para longe do seu pai quando um ramo vizinho na mesma coluna está no caminho.
  /// Nós órfãos (sem ligação com a raiz) não são tocados.
  void _computeLayout() {
    if (_nodes.isEmpty) return;
    final mode = _tools['layout']?.toString() ?? 'logical';
    if (mode != 'logical') {
      arrangeMindMap(
        _nodes,
        _edges,
        mode,
        sizeOf: (n) => Size(
          _nodeWidth(n),
          _nodeVerticalExtent(n).$1 + _nodeVerticalExtent(n).$2,
        ),
      );
      return;
    }
    final root = _nodes.firstWhere(
      (n) => n['isRoot'] == true,
      orElse: () => _nodes.first,
    );
    final rootId = root['id'] as String;
    final rootX = (root['x'] as num).toDouble();

    final childrenOf = <String, List<String>>{};
    for (final e in _edges) {
      childrenOf
          .putIfAbsent(e['from'] as String, () => [])
          .add(e['to'] as String);
    }

    List<String> visibleChildren(Map<String, dynamic> node) =>
        node['collapsed'] == true
        ? const <String>[]
        : (childrenOf[node['id']] ?? [])
              .where((cid) => _nodeById(cid) != null)
              .toList();

    // Largura da coluna de cada profundidade = maior nó nela, para que nós
    // aumentados empurrem as colunas seguintes em vez de se sobreporem.
    final columnWidths = <double>[];
    final measured = <String>{};
    void measure(String id, int depth) {
      final node = _nodeById(id);
      if (node == null || !measured.add(id)) return;
      if (columnWidths.length <= depth) columnWidths.add(0);
      columnWidths[depth] = math.max(columnWidths[depth], _nodeWidth(node));
      for (final c in visibleChildren(node)) {
        measure(c, depth + 1);
      }
    }

    measure(rootId, 0);
    const columnGap = _kLevelSpacing - _kNodeWidth;
    final columnX = <double>[rootX];
    for (var d = 1; d < columnWidths.length; d++) {
      columnX.add(
        columnX[d - 1] +
            columnWidths[d - 1] / 2 +
            columnGap +
            columnWidths[d] / 2,
      );
    }

    double cursorY = 0.0;
    final visited = <String>{};

    final allRoots = <String>[rootId];
    for (final n in _nodes) {
      final nid = n['id'] as String;
      if (nid == rootId) continue;
      final hasParent = _edges.any((e) => e['to'] == nid);
      if (!hasParent) {
        allRoots.add(nid);
      }
    }

    for (final currentRootId in allRoots) {
      if (visited.contains(currentRootId)) continue;
      final curRoot = _nodeById(currentRootId);
      if (curRoot == null) continue;

      final curRootX = (curRoot['x'] as num).toDouble();
      final curRootY = (curRoot['y'] as num).toDouble();

      final colWidths = <double>[];
      final localMeasured = <String>{};
      void measureLocal(String id, int depth) {
        final node = _nodeById(id);
        if (node == null || !localMeasured.add(id)) return;
        if (colWidths.length <= depth) colWidths.add(0);
        colWidths[depth] = math.max(colWidths[depth], _nodeWidth(node));
        for (final c in visibleChildren(node)) {
          measureLocal(c, depth + 1);
        }
      }

      measureLocal(currentRootId, 0);
      final colX = <double>[curRootX];
      for (var d = 1; d < colWidths.length; d++) {
        colX.add(
          colX[d - 1] +
              colWidths[d - 1] / 2 +
              columnGap +
              colWidths[d] / 2,
        );
      }

      final children = visibleChildren(curRoot);
      double curCursorY = curRootY;
      if (currentRootId == rootId) {
        curCursorY = 0.0;
      } else if (children.isNotEmpty) {
        double totalH = 0;
        for (final c in children) {
          final cNode = _nodeById(c);
          if (cNode != null) {
            final (a, b) = _nodeVerticalExtent(cNode);
            totalH += (a + b + _kLeafGap);
          }
        }
        curCursorY = curRootY - totalH / 2;
      }

      final depthBottoms = <int, double>{};

      double layoutSubtree(String id, int depth) {
        final node = _nodeById(id);
        if (node == null || !visited.add(id)) {
          return (node?['y'] as num?)?.toDouble() ?? 0.0;
        }
        if (depth > 0 || currentRootId == rootId) {
          node['x'] = colX[depth];
        }
        final cList = visibleChildren(node);
        final (above, below) = _nodeVerticalExtent(node);

        double y;
        if (cList.isEmpty) {
          y = (currentRootId == rootId)
              ? cursorY + above
              : curCursorY + above;
        } else {
          final childYs = [for (final c in cList) layoutSubtree(c, depth + 1)];
          y = (childYs.first + childYs.last) / 2;
        }

        // Garante que o nó nunca colida com o nó anterior na mesma coluna/profundidade:
        final prevBottom = depthBottoms[depth];
        if (prevBottom != null) {
          final minY = prevBottom + _kLeafGap + above;
          if (y < minY) {
            final shift = minY - y;
            y = minY;
            if (cList.isNotEmpty) {
              void shiftSubtree(String nid) {
                final n = _nodeById(nid);
                if (n != null) {
                  n['y'] = (n['y'] as num).toDouble() + shift;
                  for (final cid in visibleChildren(n)) {
                    shiftSubtree(cid);
                  }
                }
              }

              for (final c in cList) {
                shiftSubtree(c);
              }
              cursorY += shift;
              curCursorY += shift;
            }
          }
        }

        if (depth > 0 || currentRootId == rootId) {
          node['y'] = y;
        }

        depthBottoms[depth] = y + below;

        if (currentRootId == rootId) {
          cursorY = math.max(cursorY, y + below + _kLeafGap);
        } else {
          curCursorY = math.max(curCursorY, y + below + _kLeafGap);
        }

        return y;
      }

      layoutSubtree(currentRootId, 0);
    }
  }

  /// Com [after], o novo nó entra logo depois desse irmão.
  void _addChildNode(String? parentId, {String? after}) {
    _commitInline();
    final parent = parentId != null ? _nodeById(parentId) : null;
    final basisNode =
        parent ??
        _nodes.firstWhere(
          (n) => n['isRoot'] == true,
          orElse: () => _nodes.first,
        );
    final basisId = basisNode['id'] as String;

    final newId = _uuid.v4();
    final color = _kPalette[_nodes.length % _kPalette.length];
    final colorHex = '#${color.toARGB32().toRadixString(16).substring(2)}';

    final basisX = (basisNode['x'] as num).toDouble();
    final basisY = (basisNode['y'] as num).toDouble();
    final existingChildren = _edges.where((e) => e['from'] == basisId).length;
    final initialX = basisX + _kLevelSpacing;
    final initialY = basisY + (existingChildren * 40.0);

    _pushUndo();
    setState(() {
      _nodes.add({
        'id': newId,
        'text': 'Nova ideia',
        'x': initialX,
        'y': initialY,
        'color': colorHex,
        'isRoot': false,
      });
      final index = after == null
          ? -1
          : _edges.indexWhere((e) => e['to'] == after);
      final edge = {'from': basisId, 'to': newId};
      index < 0 ? _edges.add(edge) : _edges.insert(index + 1, edge);
      basisNode['collapsed'] = false;
      _relayoutTree();
      _selectedNodeId = newId;
    });
    _markDirty();
    _listMode
        ? _editNodeText(newId, focusImmediately: true)
        : _startInlineEdit(newId, isNew: true);
  }

  void _applyTemplate(Map<String, dynamic> template) {
    _pushUndo();
    setState(() {
      _hydrate(template);
      _relayoutTree();
    });
    _markDirty();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _centerView();
    });
  }

  void _openStrategicGuideModal() {
    mostrarMapaMentalEstrategicoModal(
      context,
      onInserirNo: _insertStrategicNode,
      onCriarTemplate: () => _applyTemplate(gerarTemplateMapaMentalEstrategico()),
      onCriarTemplateHTC: () => _applyTemplate(gerarTemplateGuiaEstudoHTC()),
      onCriarTemplateCicloGanhos: () => _applyTemplate(gerarTemplateSketchCicloGanhos()),
      onCriarTemplateLacuna: () => _applyTemplate(gerarTemplateSketchLacuna()),
      onCriarTemplateFluxogramaPCLR: () => _applyTemplate(gerarTemplateFluxogramaPCLR()),
      onCriarTemplateTriade: () => _applyTemplate(gerarTemplateTriadeAprendizado()),
      onCriarTemplateBrainstorming: () => _applyTemplate(gerarTemplateBrainstormingIdeacao()),
      onCriarTemplateMaquinaClientes: () => _applyTemplate(gerarTemplateMaquinaPrimeirosClientes()),
    );
  }

  void _insertStrategicNode(String tipo) {
    final parentId = _selectedNodeId;
    final parent = parentId != null ? _nodeById(parentId) : null;
    final basisNode =
        parent ??
        _nodes.firstWhere(
          (n) => n['isRoot'] == true,
          orElse: () => _nodes.first,
        );
    final basisId = basisNode['id'] as String;

    String texto;
    String colorHex;
    String? shape;
    bool isFlow = false;
    switch (tipo) {
      case 'keyword':
        texto = '🏷️ Palavra-Chave';
        colorHex = '#F59E0B';
        break;
      case 'focus_question':
        texto = '💬 Pergunta / Afirmação Foco';
        colorHex = '#8B5CF6';
        break;
      case 'ted':
        texto = '⚡ Alavancagem TED (Recursos)';
        colorHex = '#10B981';
        break;
      case 'htc_topic':
        texto = '📚 Tópico Principal (Área)';
        colorHex = '#06B6D4';
        break;
      case 'htc_subtopic':
        texto = '🎯 Subtópico (Pilar)';
        colorHex = '#D946EF';
        break;
      case 'htc_concept':
        texto = '💡 Conceito Acionável';
        colorHex = '#10B981';
        break;
      case 'htc_info':
        texto = '📌 Informação do Conceito';
        colorHex = '#F97316';
        break;
      case 'sketch_pill':
        texto = '🖍️ PÍLULA SKETCH';
        colorHex = '#FACC15';
        break;
      case 'sketch_pain':
        texto = '🏷️ DOR DA LACUNA';
        colorHex = '#FDA4AF';
        break;
      case 'flow_cylinder':
        texto = '🛢️ BANCO DE DADOS';
        colorHex = '#0284C7';
        shape = 'cylinder';
        isFlow = true;
        break;
      case 'flow_circle':
        texto = '⭕ CAMADA / GRUPO';
        colorHex = '#8B5CF6';
        shape = 'circle';
        isFlow = true;
        break;
      case 'flow_step':
        texto = '▭ ETAPA DO PROCESSO';
        colorHex = '#22C55E';
        shape = 'rectangle';
        isFlow = true;
        break;
      case 'flow_substep':
        texto = '▢ SUB-ETAPA';
        colorHex = '#EAB308';
        shape = 'rounded';
        isFlow = true;
        break;
      case 'flow_triangle':
        texto = '🔺 TRÍADE / NÍVEL';
        colorHex = '#EF4444';
        shape = 'triangle';
        isFlow = true;
        break;
      case 'flow_square':
        texto = '🟧 CHECKLIST / MATRIZ';
        colorHex = '#F97316';
        shape = 'square';
        isFlow = true;
        break;
      // 💡 Brainstorming / Ideação (Divergente & Convergente)
      case 'brainstorm_central':
        texto = '💡 IDEIA / PROBLEMA CENTRAL';
        colorHex = '#FACC15';
        break;
      case 'brainstorm_divergent':
        texto = '🌌 HIPÓTESE / OPORTUNIDADE';
        colorHex = '#38BDF8';
        break;
      case 'brainstorm_ranking':
        texto = '📄 1º RANKING (MAIS PROMISSORA)';
        colorHex = '#A855F7';
        break;
      case 'brainstorm_test':
        texto = '✍🏻 TESTE & RESULTADOS';
        colorHex = '#FB7185';
        break;
      case 'brainstorm_conclusion':
        texto = '✅ CONCLUSÃO LÓGICA DO PADRÃO';
        colorHex = '#10B981';
        break;
      default:
        texto = 'Nova ideia estratégica';
        colorHex = '#F5C542';
    }

    final newId = _uuid.v4();
    final basisX = (basisNode['x'] as num).toDouble();
    final basisY = (basisNode['y'] as num).toDouble();
    final existingChildren = _edges.where((e) => e['from'] == basisId).length;
    final initialX = basisX + _kLevelSpacing;
    final initialY = basisY + (existingChildren * 40.0);

    _pushUndo();
    setState(() {
      _nodes.add({
        'id': newId,
        'text': texto,
        'x': initialX,
        'y': initialY,
        'color': colorHex,
        'isRoot': false,
        if (shape != null) 'shape': shape,
      });
      _edges.add({
        'from': basisId,
        'to': newId,
        if (isFlow) 'arrow': true,
      });
      _relayoutTree();
      _selectedNodeId = newId;
    });
    _markDirty();
    _editNodeText(newId, focusImmediately: true);
  }

  Set<String> _descendantsOf(String id) {
    final result = <String>{};
    final queue = [id];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      for (final e in _edges) {
        if (e['from'] == current && !result.contains(e['to'])) {
          result.add(e['to'] as String);
          queue.add(e['to'] as String);
        }
      }
    }
    return result;
  }

  void _deleteNode(String id) {
    final node = _nodeById(id);
    if (node == null || node['isRoot'] == true || node['fixed'] == true) return;

    // Identifica o pai anterior (quem apontava para este nó)
    final parentEdgeIndex = _edges.indexWhere((e) => e['to'] == id);
    final parentId =
        parentEdgeIndex >= 0 ? _edges[parentEdgeIndex]['from'] as String : null;

    // Identifica todos os filhos diretos (quem saía deste nó)
    final childEdges = _edges.where((e) => e['from'] == id).toList();

    _pushUndo();
    setState(() {
      // Emenda/reconecta os filhos diretamente no pai anterior:
      if (parentId != null) {
        for (final childEdge in childEdges) {
          final childId = childEdge['to'] as String;
          if (childId != parentId) {
            final alreadyConnected = _edges.any(
              (e) => e['from'] == parentId && e['to'] == childId,
            );
            if (!alreadyConnected) {
              _edges.add({
                'from': parentId,
                'to': childId,
                if (childEdge['label'] != null) 'label': childEdge['label'],
              });
            }
          }
        }
      }

      // Remove apenas o nó excluído
      _nodes.removeWhere((n) => n['id'] == id);

      // Remove as conexões antigas deste nó
      _edges.removeWhere((e) => e['from'] == id || e['to'] == id);

      if (_selectedNodeId == id) {
        _selectedNodeId = null;
      }
      _groupSelection.remove(id);

      _relayoutTree();
    });
    _markDirty();
  }

  /// Exclui o(s) nó(s) atualmente selecionado(s) emendando as conexões automaticamente.
  void _deleteSelectedNodes() {
    final idsToDelete = _groupSelection.isNotEmpty
        ? Set<String>.from(_groupSelection)
        : (_selectedNodeId != null ? {_selectedNodeId!} : <String>{});
    if (idsToDelete.isEmpty) return;

    for (final id in idsToDelete) {
      _deleteNode(id);
    }
  }

  Future<String?> _uploadImageBytes(Uint8List bytes) async {
    final token = ref.read(authTokenProvider);
    if (token == null || token.isEmpty) {
      throw Exception('Sessão expirada. Faça login novamente.');
    }
    final auth = ref.read(authServiceProvider);
    return auth.uploadFile(
      token: token,
      fileBytes: bytes,
      filename: 'mindmap_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
  }

  Future<String> _uploadPdfBytes(Uint8List bytes, String originalName) async {
    final token = ref.read(authTokenProvider);
    if (token == null || token.isEmpty) {
      throw Exception('Sessão expirada. Faça login novamente.');
    }
    final auth = ref.read(authServiceProvider);
    // O servidor preserva a extensão do nome enviado — precisa terminar em .pdf
    // para o arquivo ser servido como application/pdf.
    final base = originalName.toLowerCase().endsWith('.pdf')
        ? originalName.substring(0, originalName.length - 4)
        : originalName;
    final safeBase = base.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    return auth.uploadFile(
      token: token,
      fileBytes: bytes,
      filename:
          'mindmap_${safeBase}_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  /// Pede URL + nome. Com [isPdf] falso é um link comum: aceita endereço sem
  /// esquema (`site.com.br`) e usa o domínio como nome padrão.
  Future<Map<String, String>?> _askLink(
    BuildContext dialogContext, {
    required bool isPdf,
  }) async {
    final urlCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String? error;
    final result = await showDialog<Map<String, String>>(
      context: dialogContext,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLinkState) => AlertDialog(
          backgroundColor: const Color(0xFF1F2833),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            isPdf ? 'Vincular PDF por link' : 'Adicionar link',
            style: const TextStyle(color: Colors.white),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: urlCtrl,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: isPdf ? 'URL do PDF' : 'URL',
                  hintText: 'https://...',
                  errorText: error,
                  labelStyle: const TextStyle(color: Colors.white54),
                  hintStyle: const TextStyle(color: Colors.white24),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Nome (opcional)',
                  labelStyle: TextStyle(color: Colors.white54),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Cancelar',
                style: TextStyle(color: Colors.white54),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8B5CF6),
              ),
              onPressed: () {
                var url = urlCtrl.text.trim();
                if (!isPdf && url.isNotEmpty && !url.contains('://')) {
                  url = 'https://$url';
                }
                final uri = Uri.tryParse(url);
                if (uri == null ||
                    !(uri.scheme == 'http' || uri.scheme == 'https') ||
                    uri.host.isEmpty ||
                    (!isPdf && (url.contains(' ') || !uri.host.contains('.')))) {
                  setLinkState(() => error = 'Informe um link http(s) válido');
                  return;
                }
                final name = nameCtrl.text.trim();
                final fallbackName = isPdf && uri.pathSegments.isNotEmpty
                    ? Uri.decodeComponent(uri.pathSegments.last)
                    : uri.host;
                Navigator.pop(ctx, {
                  'name': name.isEmpty ? fallbackName : name,
                  'url': url,
                });
              },
              child: const Text('Vincular'),
            ),
          ],
        ),
      ),
    );
    urlCtrl.dispose();
    nameCtrl.dispose();
    return result;
  }

  Future<void> _openUrl(String url) async {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir o link.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  /// Abre o único item direto; com vários (PDFs ou links), mostra a lista.
  void _showNodeFiles(
    List<Map<String, String>> items, {
    IconData icon = Icons.picture_as_pdf,
    Color color = const Color(0xFFEF4444),
  }) {
    if (items.length == 1) {
      _openUrl(items.first['url']!);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1F2833),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in items)
              ListTile(
                leading: Icon(icon, color: color),
                title: Text(
                  item['name']!,
                  style: const TextStyle(color: Colors.white),
                ),
                trailing: const Icon(Icons.open_in_new, color: Colors.white54),
                onTap: () {
                  Navigator.pop(ctx);
                  _openUrl(item['url']!);
                },
              ),
          ],
        ),
      ),
    );
  }

  // ── Links entre nós e para outros mapas ────────────────────────────────────

  /// IDs dos nós para os quais este nó aponta (`node['links']`), ignorando
  /// nós que já foram excluídos.
  List<String> _nodeLinkIds(Map<String, dynamic> node) {
    final raw = node['links'];
    if (raw is! List) return const [];
    return raw
        .map((l) => l?.toString() ?? '')
        .where((l) => l.isNotEmpty && l != node['id'] && _nodeById(l) != null)
        .toList();
  }

  /// Seleciona o nó e move a câmera até ele (mantendo o zoom atual),
  /// expandindo ramos colapsados que o escondam.
  void _focusNode(String id) {
    final target = _nodeById(id);
    if (target == null) return;
    final parentOf = {
      for (final e in _edges) e['to'] as String: e['from'] as String,
    };
    var expanded = false;
    var current = parentOf[id];
    final seen = <String>{};
    while (current != null && seen.add(current)) {
      final ancestor = _nodeById(current);
      if (ancestor != null && ancestor['collapsed'] == true) {
        if (!expanded) _pushUndo();
        ancestor['collapsed'] = false;
        expanded = true;
      }
      current = parentOf[current];
    }
    setState(() {
      if (expanded) _relayoutTree();
      _selectedNodeId = id;
      _groupSelection.clear();
    });
    if (expanded) _markDirty();

    final box = _viewerKey.currentContext?.findRenderObject() as RenderBox?;
    final size = box?.size ?? MediaQuery.of(context).size;
    final scale = _transformCtrl.value.getMaxScaleOnAxis();
    final canvasX = _kCanvasCenter + (target['x'] as num).toDouble();
    final canvasY = _kCanvasCenter + (target['y'] as num).toDouble();
    setState(() {
      _transformCtrl.value = Matrix4.identity()
        ..translateByDouble(
          size.width / 2 - scale * canvasX,
          size.height / 2 - scale * canvasY,
          0,
          1,
        )
        ..scaleByDouble(scale, scale, scale, 1);
    });
  }

  void _showNodeLinks(List<String> ids) {
    if (ids.length == 1) {
      _focusNode(ids.first);
      return;
    }
    _showLinkSheet(
      items: [
        for (final id in ids)
          (
            icon: Icons.call_made,
            label: _nodeById(id)?['text']?.toString() ?? '',
            onTap: () => _focusNode(id),
          ),
      ],
    );
  }

  Future<void> _openLinkedMap(String mapId) async {
    if (mapId == widget.mapId) return;
    if (_dirty) await _save();
    if (!mounted) return;
    context.push(widget.api.editor(mapId));
  }

  void _showMapLinks(List<Map<String, String>> links) {
    if (links.length == 1) {
      _openLinkedMap(links.first['id']!);
      return;
    }
    _showLinkSheet(
      items: [
        for (final link in links)
          (
            icon: Icons.account_tree,
            label: link['title']!,
            onTap: () => _openLinkedMap(link['id']!),
          ),
      ],
    );
  }

  void _showLinkSheet({
    required List<({IconData icon, String label, VoidCallback onTap})> items,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1F2833),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in items)
              ListTile(
                leading: Icon(item.icon, color: Colors.white70),
                title: Text(
                  item.label,
                  style: const TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  item.onTap();
                },
              ),
          ],
        ),
      ),
    );
  }

  /// Lista pesquisável genérica usada para escolher o nó/mapa a vincular.
  Future<T?> _pickFromList<T>({
    required BuildContext dialogContext,
    required String title,
    required List<({T value, String label, String? subtitle})> options,
    String emptyText = 'Nada para vincular.',
  }) {
    final searchCtrl = TextEditingController();
    return showDialog<T>(
      context: dialogContext,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPickState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = options
              .where((o) => q.isEmpty || o.label.toLowerCase().contains(q))
              .toList();
          return AlertDialog(
            backgroundColor: const Color(0xFF1F2833),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(title, style: const TextStyle(color: Colors.white)),
            content: SizedBox(
              width: 420,
              height: 380,
              child: Column(
                children: [
                  TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    style: const TextStyle(color: Colors.white),
                    onChanged: (_) => setPickState(() {}),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search, color: Colors.white54),
                      hintText: 'Buscar...',
                      hintStyle: TextStyle(color: Colors.white38),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              emptyText,
                              style: const TextStyle(color: Colors.white54),
                            ),
                          )
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final o = filtered[i];
                              return ListTile(
                                dense: true,
                                title: Text(
                                  o.label,
                                  style: const TextStyle(color: Colors.white),
                                ),
                                subtitle: o.subtitle == null
                                    ? null
                                    : Text(
                                        o.subtitle!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white38,
                                        ),
                                      ),
                                onTap: () => Navigator.pop(ctx, o.value),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Cancelar',
                  style: TextStyle(color: Colors.white54),
                ),
              ),
            ],
          );
        },
      ),
    ).whenComplete(searchCtrl.dispose);
  }

  Future<String?> _pickNodeToLink(
    BuildContext dialogContext,
    String sourceId,
    List<String> alreadyLinked,
  ) {
    final parentOf = {for (final e in _edges) e['to']: e['from']};
    return _pickFromList<String>(
      dialogContext: dialogContext,
      title: 'Vincular a outro nó',
      emptyText: 'Nenhum outro nó disponível.',
      options: [
        for (final n in _nodes)
          if (n['id'] != sourceId && !alreadyLinked.contains(n['id']))
            (
              value: n['id'] as String,
              label: n['text']?.toString() ?? '',
              subtitle: parentOf[n['id']] == null
                  ? null
                  : 'em: ${_nodeById(parentOf[n['id']] as String)?['text'] ?? ''}',
            ),
      ],
    );
  }

  Competitor? _competitorByName(String name) {
    final key = name.trim().toLowerCase();
    for (final c in widget.competitors ?? const <Competitor>[]) {
      if (c.nome.trim().toLowerCase() == key) return c;
    }
    return null;
  }

  Future<String?> _pickCompetitorToLink(
    BuildContext dialogContext,
    List<String> alreadyLinked,
  ) {
    return _pickFromList<String>(
      dialogContext: dialogContext,
      title: 'Vincular concorrente',
      emptyText:
          'Nenhum concorrente disponível. Cadastre em Mapeamento › Concorrentes.',
      options: [
        for (final c in widget.competitors ?? const <Competitor>[])
          if (!alreadyLinked.contains(c.nome))
            (
              value: c.nome,
              label: c.nome,
              subtitle: c.tipo.isEmpty ? null : c.tipo,
            ),
      ],
    );
  }

  /// Resumo dos concorrentes vinculados, sem sair do mapa.
  void _showCompetitors(List<String> names) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1F2833),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.8,
          ),
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.all(20),
            itemCount: names.length,
            separatorBuilder: (_, _) =>
                const Divider(color: Colors.white24, height: 28),
            itemBuilder: (_, i) => _competitorSummary(names[i]),
          ),
        ),
      ),
    );
  }

  Widget _competitorSummary(String name) {
    final c = _competitorByName(name);
    final site = c?.site ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          c?.nome ?? name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (c == null)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Concorrente renomeado ou removido. Edite o nó para vincular de novo.',
              style: TextStyle(color: Colors.white54, fontSize: 13),
            ),
          )
        else
          for (final (label, value) in [
            ('Tipo', c.tipo),
            ('Menor preço', c.menorPreco),
            ('Força', c.forca),
            ('Fraqueza', c.fraqueza),
            ('Brecha para nós', c.brecha),
            ('O que copiar', c.copiar),
          ])
            if (value.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$label: ',
                        style: const TextStyle(
                          color: Color(0xFFFBBF24),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(text: value),
                    ],
                  ),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
        if (site.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: OutlinedButton.icon(
              onPressed: () =>
                  _openUrl(site.contains('://') ? site : 'https://$site'),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Abrir site'),
            ),
          ),
      ],
    );
  }

  Future<Map<String, String>?> _pickMapToLink(
    BuildContext dialogContext,
    List<Map<String, String>> alreadyLinked,
  ) async {
    List<dynamic> maps;
    try {
      final result = await ref
          .read(convexClientProvider)
          .query(widget.api.path('list'), {});
      maps = List<dynamic>.from((result as List?) ?? []);
    } catch (e) {
      if (dialogContext.mounted) {
        ScaffoldMessenger.of(dialogContext).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar mapas: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return null;
    }
    if (!dialogContext.mounted) return null;
    final linkedIds = alreadyLinked.map((l) => l['id']).toSet();
    return _pickFromList<Map<String, String>>(
      dialogContext: dialogContext,
      title: 'Vincular outro mapa mental',
      emptyText: 'Nenhum outro mapa disponível.',
      options: [
        for (final m in maps.whereType<Map>())
          if (m['_id']?.toString() != widget.mapId &&
              !linkedIds.contains(m['_id']?.toString()))
            (
              value: {
                'id': m['_id'].toString(),
                'title': m['title']?.toString() ?? 'Mapa',
              },
              label: m['title']?.toString() ?? 'Mapa',
              subtitle: (m['description']?.toString().isNotEmpty ?? false)
                  ? m['description'].toString()
                  : null,
            ),
      ],
    );
  }

  // ── Exportação ─────────────────────────────────────────────────────────────

  /// Rasteriza o mapa visível (recortado aos nós, com o fundo aplicado) em PNG.
  Future<({Uint8List png, double width, double height})?>
  _captureMapPng() async {
    final hidden = _hiddenNodeIds();
    final visible = _nodes.where((n) => !hidden.contains(n['id'])).toList();
    if (visible.isEmpty) return null;

    // Tira destaques de seleção da imagem exportada.
    setState(() {
      _selectedNodeId = null;
      _groupSelection.clear();
    });
    await WidgetsBinding.instance.endOfFrame;

    final boundary =
        _canvasKey.currentContext?.findRenderObject()
            as _RenderRegionRepaintBoundary?;
    if (boundary == null) return null;

    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    for (final n in visible) {
      final x = (n['x'] as num).toDouble();
      final y = (n['y'] as num).toDouble();
      final (above, below) = _nodeVerticalExtent(n);
      // ±12 pelos botões/ícones laterais; +10 na base pelo selo de PDF.
      minX = math.min(minX, x - _nodeWidth(n) / 2 - 12);
      maxX = math.max(maxX, x + _nodeWidth(n) / 2 + 12);
      minY = math.min(minY, y - above - 12);
      maxY = math.max(maxY, y + below + 10);
    }
    for (final rect in _annotationRects(visible)) {
      minX = math.min(minX, rect.left - _kCanvasCenter);
      maxX = math.max(maxX, rect.right - _kCanvasCenter);
      minY = math.min(minY, rect.top - _kCanvasCenter);
      maxY = math.max(maxY, rect.bottom - _kCanvasCenter);
    }
    const padding = 40.0;
    final region = Rect.fromLTRB(
      _kCanvasCenter + minX - padding,
      _kCanvasCenter + minY - padding,
      _kCanvasCenter + maxX + padding,
      _kCanvasCenter + maxY + padding,
    );

    const maxPixels = 8000.0;
    final pixelRatio = math
        .min(2.0, maxPixels / math.max(region.width, region.height))
        .clamp(0.5, 2.0);
    final content = await boundary.toImageRegion(
      region,
      pixelRatio: pixelRatio,
    );

    final bg = _background?['type'] == 'color'
        ? _colorFromHex(_background?['value']?.toString())
        : const Color(0xFF0B0C10);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, content.width.toDouble(), content.height.toDouble()),
      Paint()..color = bg,
    );
    canvas.drawImage(content, Offset.zero, Paint());
    final composed = await recorder.endRecording().toImage(
      content.width,
      content.height,
    );
    content.dispose();
    final data = await composed.toByteData(format: ui.ImageByteFormat.png);
    composed.dispose();
    if (data == null) return null;
    return (
      png: data.buffer.asUint8List(),
      width: region.width,
      height: region.height,
    );
  }

  Future<void> _export(String format) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      late final Uint8List bytes;
      late final String fileName;
      late final String mimeType;
      if (format == 'md') {
        bytes = utf8Bytes(
          buildMindMapMarkdown(
            _title,
            buildMindMapOutline(_exportLearningNodes(), _edges),
          ),
        );
        fileName = mindMapExportFileName(_title, 'md');
        mimeType = 'text/markdown';
      } else {
        final capture = await _captureMapPng();
        if (capture == null) throw Exception('Não há nós para exportar.');
        if (format == 'png') {
          bytes = capture.png;
          fileName = mindMapExportFileName(_title, 'png');
          mimeType = 'image/png';
        } else {
          bytes = await buildMindMapPdf(
            title: _title,
            mapPng: capture.png,
            imageWidth: capture.width,
            imageHeight: capture.height,
            outline: buildMindMapOutline(_exportLearningNodes(), _edges),
          );
          fileName = mindMapExportFileName(_title, 'pdf');
          mimeType = 'application/pdf';
        }
      }
      final savedTo = await saveMindMapExport(
        bytes: bytes,
        fileName: fileName,
        mimeType: mimeType,
      );
      if (mounted && savedTo != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Exportado: $savedTo')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao exportar: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _editEdgeLabel(Map<String, dynamic> edge) async {
    final fromNode = _nodeById(edge['from'] as String);
    final toNode = _nodeById(edge['to'] as String);
    final currentLabel = edge['label']?.toString() ?? '';
    final ctrl = TextEditingController(text: currentLabel);
    bool hasArrow = edge['arrow'] == true || edge['directed'] == true;

    final quickSuggestions = [
      '5%', '10%', '20%', '45%', '50%', '80%', '100%',
      'Sim', 'Não', 'Conversão', 'Lead', 'Funil', 'Etapa 1', 'Meta',
    ];

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF151821),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.linear_scale, color: Color(0xFF8B5CF6), size: 20),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Linha e Conexão',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (fromNode != null && toNode != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Conexão: "${fromNode['text']}" ➔ "${toNode['text']}"',
                      style: const TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                  ),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    labelText: 'Número ou Palavra no meio da linha',
                    hintText: 'Ex: 5%, 45%, Sim, Conversão',
                    hintStyle: TextStyle(color: Colors.white30, fontSize: 13),
                    labelStyle: TextStyle(color: Color(0xFF8B5CF6)),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Color(0xFF8B5CF6), width: 2),
                    ),
                  ),
                  onSubmitted: (_) => Navigator.pop(ctx, true),
                ),
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    setDialogState(() {
                      hasArrow = !hasArrow;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F2430),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: hasArrow ? const Color(0xFF8B5CF6) : Colors.white12,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          hasArrow ? Icons.arrow_forward : Icons.arrow_forward_outlined,
                          color: hasArrow ? const Color(0xFF22D3EE) : Colors.white54,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Flecha Direcional Sequencial (➔)',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Switch(
                          value: hasArrow,
                          activeColor: const Color(0xFF22D3EE),
                          onChanged: (val) {
                            setDialogState(() {
                              hasArrow = val;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Sugestões rápidas:',
                  style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: quickSuggestions.map((sug) {
                    return ActionChip(
                      backgroundColor: const Color(0xFF1F2430),
                      side: BorderSide(
                        color: ctrl.text == sug ? const Color(0xFF8B5CF6) : Colors.white12,
                      ),
                      label: Text(
                        sug,
                        style: TextStyle(
                          color: ctrl.text == sug ? const Color(0xFFA78BFA) : Colors.white70,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () {
                        ctrl.text = sug;
                        setDialogState(() {});
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            if (currentLabel.isNotEmpty)
              TextButton(
                onPressed: () {
                  _pushUndo();
                  setState(() {
                    edge.remove('label');
                    edge['arrow'] = hasArrow;
                  });
                  _markDirty();
                  Navigator.pop(ctx, false);
                },
                child: const Text('Remover da linha', style: TextStyle(color: Colors.redAccent)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      final text = ctrl.text.trim();
      _pushUndo();
      setState(() {
        if (text.isEmpty) {
          edge.remove('label');
        } else {
          edge['label'] = text;
        }
        edge['arrow'] = hasArrow;
      });
      _markDirty();
    }
  }

  Future<void> _editNodeText(String id, {bool focusImmediately = false}) async {
    final node = _nodeById(id);
    if (node == null) return;
    final parentEdgeIndex = _edges.indexWhere((e) => e['to'] == id);
    final parentEdge = parentEdgeIndex >= 0 ? _edges[parentEdgeIndex] : null;
    final edgeLabelCtrl = TextEditingController(
      text: parentEdge?['label']?.toString() ?? '',
    );
    final ctrl = TextEditingController(text: node['text']?.toString() ?? '');
    final descCtrl = TextEditingController(text: _nodeDescription(node));
    Color selectedColor = _colorFromHex(node['color']?.toString());
    String? pendingImageUrl = node['imageUrl']?.toString();
    String? pendingIcon = node['icon']?.toString();
    final emojiCtrl = TextEditingController(
      text: (pendingIcon != null && pendingIcon.startsWith('emoji:'))
          ? pendingIcon.substring(6)
          : '',
    );
    bool uploading = false;
    bool uploadingPdf = false;
    final pendingPdfs = mindMapNodePdfs(node);
    final pendingUrls = mindMapNodeUrls(node);
    final pendingCompetitors = mindMapNodeCompetitors(node);
    final pendingLinks = [..._nodeLinkIds(node)];
    final pendingMapLinks = mindMapNodeMapLinks(node);
    bool pendingBold = node['bold'] == true;
    double pendingScale = _nodeScale(node);
    final bulletCtrls = _nodeBullets(
      node,
    ).map((b) => TextEditingController(text: b)).toList();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Theme(
          data: _nodeDialogTheme(ctx),
          child: AlertDialog(
          backgroundColor: const Color(0xFF151B26),
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          constraints: const BoxConstraints(maxWidth: 560),
          titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 6),
          contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 8, 20, 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: selectedColor.withValues(alpha: 0.35)),
          ),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: selectedColor.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: selectedColor.withValues(alpha: 0.6)),
                ),
                child: Icon(Icons.edit_note_rounded, color: selectedColor, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Editar nó',
                  style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        autofocus: focusImmediately,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: pendingBold
                              ? FontWeight.w900
                              : FontWeight.normal,
                        ),
                        minLines: 1,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: 'Texto do nó',
                          suffixIcon: DictationButton(controller: ctrl),
                          labelStyle: const TextStyle(color: Colors.white54),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.06),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 1.5),
                          ),
                        ),
                        onSubmitted: (_) => Navigator.pop(ctx, true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Negrito',
                      isSelected: pendingBold,
                      style: IconButton.styleFrom(
                        backgroundColor: pendingBold
                            ? const Color(0xFF8B5CF6)
                            : Colors.white10,
                      ),
                      icon: const Icon(Icons.format_bold, color: Colors.white),
                      onPressed: () =>
                          setDialogState(() => pendingBold = !pendingBold),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  minLines: 3,
                  maxLines: 8,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    labelText: 'Descrição',
                    hintText: 'Detalhes, explicação ou observações deste nó',
                    alignLabelWithHint: true,
                    suffixIcon: DictationButton(controller: descCtrl),
                    labelStyle: const TextStyle(color: Colors.white54),
                    hintStyle: const TextStyle(color: Colors.white30, fontSize: 12),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.06),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 1.5),
                    ),
                  ),
                ),
                if (parentEdge != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161922),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: const [
                            Icon(Icons.linear_scale, color: Color(0xFF8B5CF6), size: 16),
                            SizedBox(width: 6),
                            Text(
                              'Texto / Número no meio da linha',
                              style: TextStyle(
                                color: Color(0xFFA78BFA),
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          controller: edgeLabelCtrl,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Ex: 5%, 45%, 50%, Lead, Sim, Conversão',
                            suffixIcon: DictationButton(controller: edgeLabelCtrl),
                            hintStyle: TextStyle(color: Colors.white30, fontSize: 12),
                            isDense: true,
                            enabledBorder: UnderlineInputBorder(
                              borderSide: BorderSide(color: Colors.white24),
                            ),
                            focusedBorder: UnderlineInputBorder(
                              borderSide: BorderSide(color: Color(0xFF8B5CF6), width: 1.5),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            '5%', '10%', '20%', '45%', '50%', 'Sim', 'Não', 'Conversão',
                          ].map((sug) {
                            final isCur = edgeLabelCtrl.text == sug;
                            return InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () {
                                edgeLabelCtrl.text = sug;
                                setDialogState(() {});
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isCur
                                      ? const Color(0xFF8B5CF6).withValues(alpha: 0.3)
                                      : Colors.white10,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isCur ? const Color(0xFF8B5CF6) : Colors.white12,
                                  ),
                                ),
                                child: Text(
                                  sug,
                                  style: TextStyle(
                                    color: isCur ? const Color(0xFFA78BFA) : Colors.white70,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
                _dlgHeader('Aparência', Icons.palette_outlined),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Diminuir',
                      icon: const Icon(
                        Icons.remove_circle_outline,
                        color: Colors.white70,
                        size: 20,
                      ),
                      onPressed: pendingScale <= _kMinNodeScale
                          ? null
                          : () => setDialogState(
                              () => pendingScale = math.max(
                                _kMinNodeScale,
                                ((pendingScale - 0.1) * 10).round() / 10,
                              ),
                            ),
                    ),
                    Expanded(
                      child: Slider(
                        value: pendingScale,
                        min: _kMinNodeScale,
                        max: _kMaxNodeScale,
                        divisions: 14,
                        activeColor: const Color(0xFF8B5CF6),
                        label: '${(pendingScale * 100).round()}%',
                        onChanged: (v) =>
                            setDialogState(() => pendingScale = v),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Aumentar',
                      icon: const Icon(
                        Icons.add_circle_outline,
                        color: Colors.white70,
                        size: 20,
                      ),
                      onPressed: pendingScale >= _kMaxNodeScale
                          ? null
                          : () => setDialogState(
                              () => pendingScale = math.min(
                                _kMaxNodeScale,
                                ((pendingScale + 0.1) * 10).round() / 10,
                              ),
                            ),
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${(pendingScale * 100).round()}%',
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    ...[..._kPalette, ..._kExtraColors].map((c) {
                      final isSelected = c.toARGB32() == selectedColor.toARGB32();
                      return GestureDetector(
                        onTap: () => setDialogState(() => selectedColor = c),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected ? Colors.white : Colors.transparent,
                              width: 2.5,
                            ),
                            boxShadow: isSelected
                                ? [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 10)]
                                : null,
                          ),
                          child: isSelected
                              ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                              : null,
                        ),
                      );
                    }),
                    Builder(builder: (_) {
                      final isCustom = ![..._kPalette, ..._kExtraColors]
                          .any((c) => c.toARGB32() == selectedColor.toARGB32());
                      return Tooltip(
                        message: 'Cor personalizada',
                        child: GestureDetector(
                          onTap: () async {
                            final c = await _pickCustomColor(ctx, selectedColor);
                            if (c != null) setDialogState(() => selectedColor = c);
                          },
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const SweepGradient(colors: [
                                Color(0xFFEF4444),
                                Color(0xFFF59E0B),
                                Color(0xFF10B981),
                                Color(0xFF06B6D4),
                                Color(0xFF3B82F6),
                                Color(0xFF8B5CF6),
                                Color(0xFFEC4899),
                                Color(0xFFEF4444),
                              ]),
                              border: Border.all(
                                color: isCustom ? Colors.white : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                            child: Icon(
                              isCustom ? Icons.check_rounded : Icons.colorize_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
                _dlgHeader('Ícone lateral', Icons.emoji_symbols_rounded),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SizedBox(
                      width: 330,
                      child: TextField(
                        controller: emojiCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 18),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Digite/cole qualquer emoji ou símbolo (😀 🔥 ₿ ✔)',
                          hintStyle: const TextStyle(color: Colors.white30, fontSize: 12),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.06),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (v) {
                          final t = v.characters.take(2).toString().trim();
                          setDialogState(
                            () => pendingIcon = t.isEmpty ? null : 'emoji:$t',
                          );
                        },
                      ),
                    ),
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    GestureDetector(
                      onTap: () => setDialogState(() {
                        pendingIcon = null;
                        emojiCtrl.clear();
                      }),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white10,
                          shape: BoxShape.circle,
                          border: pendingIcon == null
                              ? Border.all(color: Colors.white, width: 2)
                              : null,
                        ),
                        child: const Icon(
                          Icons.block,
                          size: 16,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                    ..._kIconOptions.entries.map((entry) {
                      final isSelected = pendingIcon == entry.key;
                      return GestureDetector(
                        onTap: () => setDialogState(() {
                          pendingIcon = entry.key;
                          emojiCtrl.clear();
                        }),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: selectedColor.withValues(alpha: 0.25),
                            shape: BoxShape.circle,
                            border: isSelected
                                ? Border.all(color: Colors.white, width: 2)
                                : null,
                          ),
                          child: Icon(
                            entry.value,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
                _dlgHeader('Imagem', Icons.image_outlined),
                if (pendingImageUrl != null && pendingImageUrl!.isNotEmpty)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        // SizedBox em vez de width: infinity direto na Image:
                        // o AlertDialog usa IntrinsicWidth e a largura
                        // intrínseca infinita quebrava o layout (diálogo em branco).
                        child: SizedBox(
                          width: double.infinity,
                          height: 110,
                          child: Image.network(
                            pendingImageUrl!,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => Container(
                              color: Colors.black26,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.broken_image,
                                color: Colors.white38,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: GestureDetector(
                          onTap: () =>
                              setDialogState(() => pendingImageUrl = null),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.black87,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: uploading
                          ? null
                          : () async {
                              final picker = ImagePicker();
                              final file = await picker.pickImage(
                                source: ImageSource.gallery,
                                imageQuality: 85,
                              );
                              if (file == null) return;
                              final bytes = await file.readAsBytes();
                              setDialogState(() => uploading = true);
                              try {
                                final url = await _uploadImageBytes(bytes);
                                setDialogState(() {
                                  pendingImageUrl = url;
                                  uploading = false;
                                });
                              } catch (e) {
                                setDialogState(() => uploading = false);
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: Text('Falha no upload: $e'),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              }
                            },
                      icon: uploading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.image_outlined),
                      label: Text(
                        uploading ? 'Enviando...' : 'Adicionar imagem',
                      ),
                    ),
                  ),
                _dlgHeader('Links', Icons.link_rounded),
                if (pendingLinks.isNotEmpty ||
                    pendingMapLinks.isNotEmpty ||
                    pendingUrls.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final link in pendingUrls)
                          InputChip(
                            backgroundColor: const Color(
                              0xFF3B82F6,
                            ).withValues(alpha: 0.2),
                            avatar: const Icon(
                              Icons.link,
                              size: 16,
                              color: Color(0xFF60A5FA),
                            ),
                            label: Text(
                              link['name']!,
                              style: const TextStyle(color: Colors.white),
                            ),
                            tooltip: link['url'],
                            onPressed: () => _openUrl(link['url']!),
                            deleteIconColor: Colors.white54,
                            onDeleted: () => setDialogState(
                              () => pendingUrls.remove(link),
                            ),
                          ),
                        for (final linkId in pendingLinks)
                          InputChip(
                            backgroundColor: const Color(
                              0xFF06B6D4,
                            ).withValues(alpha: 0.2),
                            avatar: const Icon(
                              Icons.call_made,
                              size: 16,
                              color: Color(0xFF22D3EE),
                            ),
                            label: Text(
                              _nodeById(linkId)?['text']?.toString() ?? '',
                              style: const TextStyle(color: Colors.white),
                            ),
                            deleteIconColor: Colors.white54,
                            onDeleted: () => setDialogState(
                              () => pendingLinks.remove(linkId),
                            ),
                          ),
                        for (final mapLink in pendingMapLinks)
                          InputChip(
                            backgroundColor: const Color(
                              0xFF8B5CF6,
                            ).withValues(alpha: 0.2),
                            avatar: const Icon(
                              Icons.account_tree,
                              size: 16,
                              color: Color(0xFFA78BFA),
                            ),
                            label: Text(
                              mapLink['title']!,
                              style: const TextStyle(color: Colors.white),
                            ),
                            deleteIconColor: Colors.white54,
                            onDeleted: () => setDialogState(
                              () => pendingMapLinks.remove(mapLink),
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final target = await _pickNodeToLink(
                            ctx,
                            id,
                            pendingLinks,
                          );
                          if (target != null) {
                            setDialogState(() => pendingLinks.add(target));
                          }
                        },
                        icon: const Icon(Icons.call_made),
                        label: const Text('Vincular nó'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final target = await _pickMapToLink(
                            ctx,
                            pendingMapLinks,
                          );
                          if (target != null) {
                            setDialogState(() => pendingMapLinks.add(target));
                          }
                        },
                        icon: const Icon(Icons.account_tree),
                        label: const Text('Vincular mapa'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final link = await _askLink(ctx, isPdf: false);
                      if (link != null) {
                        setDialogState(() => pendingUrls.add(link));
                      }
                    },
                    icon: const Icon(Icons.add_link),
                    label: const Text('Adicionar link'),
                  ),
                ),
                if (widget.competitors != null) ...[
                  _dlgHeader('Concorrentes', Icons.groups_2_rounded),
                  if (pendingCompetitors.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final name in pendingCompetitors)
                            InputChip(
                              backgroundColor: const Color(
                                0xFFF59E0B,
                              ).withValues(alpha: 0.2),
                              label: Text(
                                name,
                                style: const TextStyle(color: Colors.white),
                              ),
                              deleteIconColor: Colors.white54,
                              onDeleted: () => setDialogState(
                                () => pendingCompetitors.remove(name),
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final name = await _pickCompetitorToLink(
                          ctx,
                          pendingCompetitors,
                        );
                        if (name != null) {
                          setDialogState(() => pendingCompetitors.add(name));
                        }
                      },
                      icon: const Icon(Icons.groups_2_rounded),
                      label: const Text('Vincular concorrente'),
                    ),
                  ),
                ],
                _dlgHeader('PDFs vinculados', Icons.picture_as_pdf_outlined),
                ...pendingPdfs.asMap().entries.map((entry) {
                  final pdf = entry.value;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.picture_as_pdf,
                        color: Color(0xFFEF4444),
                      ),
                      title: Text(
                        pdf['name']!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white),
                      ),
                      onTap: () => _openUrl(pdf['url']!),
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.close,
                          size: 18,
                          color: Colors.white54,
                        ),
                        tooltip: 'Remover vínculo',
                        onPressed: () => setDialogState(
                          () => pendingPdfs.removeAt(entry.key),
                        ),
                      ),
                    ),
                  );
                }),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: uploadingPdf
                            ? null
                            : () async {
                                final picked = await FilePicker.pickFile(
                                  type: FileType.custom,
                                  allowedExtensions: ['pdf'],
                                );
                                if (picked == null) return;
                                final bytes = await picked.readAsBytes();
                                setDialogState(() => uploadingPdf = true);
                                try {
                                  final url = await _uploadPdfBytes(
                                    bytes,
                                    picked.name,
                                  );
                                  setDialogState(() {
                                    pendingPdfs.add({
                                      'name': picked.name,
                                      'url': url,
                                    });
                                    uploadingPdf = false;
                                  });
                                } catch (e) {
                                  setDialogState(() => uploadingPdf = false);
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text('Falha no upload: $e'),
                                        backgroundColor: Colors.redAccent,
                                      ),
                                    );
                                  }
                                }
                              },
                        icon: uploadingPdf
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.upload_file),
                        label: Text(
                          uploadingPdf ? 'Enviando...' : 'Enviar PDF',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final link = await _askLink(ctx, isPdf: true);
                          if (link != null) {
                            setDialogState(() => pendingPdfs.add(link));
                          }
                        },
                        icon: const Icon(Icons.link),
                        label: const Text('Colar link'),
                      ),
                    ),
                  ],
                ),
                _dlgHeader('Bullets', Icons.format_list_bulleted_rounded),
                ...bulletCtrls.asMap().entries.map((entry) {
                  final index = entry.key;
                  final controller = entry.value;
                  return Padding(
                    key: ValueKey(controller),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: controller,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: 'Bullet',
                              suffixIcon: DictationButton(controller: controller),
                              hintStyle: TextStyle(color: Colors.white38),
                              enabledBorder: UnderlineInputBorder(
                                borderSide: BorderSide(color: Colors.white24),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close,
                            size: 18,
                            color: Colors.white54,
                          ),
                          onPressed: () => setDialogState(() {
                            unawaited(DictationSession.shared.release(controller));
                            controller.dispose();
                            bulletCtrls.removeAt(index);
                          }),
                        ),
                      ],
                    ),
                  );
                }),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setDialogState(
                      () => bulletCtrls.add(TextEditingController()),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Adicionar bullet'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (node['isRoot'] != true && node['fixed'] != true)
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx, false);
                  _deleteNode(id);
                },
                child: const Text(
                  'Excluir',
                  style: TextStyle(color: Colors.redAccent),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(
                'Cancelar',
                style: TextStyle(color: Colors.white54),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8B5CF6),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
          ),
        ),
      ),
    );

    await DictationSession.shared.release(ctrl);
    await DictationSession.shared.release(edgeLabelCtrl);
    await DictationSession.shared.release(descCtrl);
    final descText = descCtrl.text.trim();
    descCtrl.dispose();
    for (final controller in bulletCtrls) {
      await DictationSession.shared.release(controller);
    }
    final bulletTexts = bulletCtrls
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    for (final c in bulletCtrls) {
      c.dispose();
    }
    final edgeText = edgeLabelCtrl.text.trim();
    edgeLabelCtrl.dispose();

    if (result == true && mounted) {
      if (parentEdge != null) {
        if (edgeText.isEmpty) {
          parentEdge.remove('label');
        } else {
          parentEdge['label'] = edgeText;
        }
      }
      final colorHex =
          '#${selectedColor.toARGB32().toRadixString(16).substring(2)}';
      _pushUndo();
      setState(() {
        if (node['fixed'] != true) {
          node['text'] = ctrl.text.trim().isEmpty
              ? 'Sem título'
              : ctrl.text.trim();
        }
        node['color'] = colorHex;
        node['imageUrl'] = pendingImageUrl;
        node['icon'] = pendingIcon;
        node['bullets'] = bulletTexts;
        if (descText.isEmpty) {
          node.remove('description');
        } else {
          node['description'] = descText;
        }
        node['pdfs'] = pendingPdfs;
        node['urls'] = pendingUrls;
        node['competitors'] = pendingCompetitors;
        node['links'] = pendingLinks;
        node['mapLinks'] = pendingMapLinks;
        node['bold'] = pendingBold;
        node['scale'] = pendingScale;
        // Reorganiza a árvore para acomodar bullets, imagens e dimensões
        // sem sobreposição com os nós vizinhos.
        _relayoutTree();
      });
      _markDirty();
    }
  }

  void _openImageViewer(String url) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.pop(ctx),
        child: Material(
          color: Colors.transparent,
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4,
                  child: Image.network(
                    url,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.broken_image,
                      color: Colors.white38,
                      size: 64,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 40,
                right: 16,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 28),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Ponto (em coordenadas do canvas) que está atualmente no centro da tela visível.
  Offset _viewportCenterInScene() {
    final box = _viewerKey.currentContext?.findRenderObject() as RenderBox?;
    final size = box?.size ?? MediaQuery.of(context).size;
    final viewportCenter = Offset(size.width / 2, size.height / 2);
    return MatrixUtils.transformPoint(
      Matrix4.inverted(_transformCtrl.value),
      viewportCenter,
    );
  }

  /// Cria um nó solto, sem nenhuma conexão, perto do centro da área visível.
  void _addFreeNode() {
    final scenePoint = _viewportCenterInScene();
    final jitter = (_nodes.length % 5) * 24.0;
    final x = scenePoint.dx - _kCanvasCenter + jitter;
    final y = scenePoint.dy - _kCanvasCenter + jitter;

    final newId = _uuid.v4();
    final color = _kPalette[_nodes.length % _kPalette.length];
    final colorHex = '#${color.toARGB32().toRadixString(16).substring(2)}';

    _pushUndo();
    setState(() {
      _nodes.add({
        'id': newId,
        'text': 'Nova ideia',
        'x': x,
        'y': y,
        'color': colorHex,
        'isRoot': false,
      });
      _selectedNodeId = newId;
      _groupSelection.clear();
    });
    _markDirty();
    _listMode
        ? _editNodeText(newId, focusImmediately: true)
        : _startInlineEdit(newId, isNew: true);
  }

  void _zoomBy(double factor) {
    final scenePoint = _viewportCenterInScene();

    final currentScale = _transformCtrl.value.getMaxScaleOnAxis();
    final targetScale = (currentScale * factor).clamp(_kMinScale, _kMaxScale);
    final actualFactor = targetScale / currentScale;
    if ((actualFactor - 1.0).abs() < 0.001) return;

    final updated = Matrix4.copy(_transformCtrl.value)
      ..translateByDouble(scenePoint.dx, scenePoint.dy, 0, 1)
      ..scaleByDouble(actualFactor, actualFactor, actualFactor, 1)
      ..translateByDouble(-scenePoint.dx, -scenePoint.dy, 0, 1);

    setState(() => _transformCtrl.value = updated);
  }

  /// Centraliza e ajusta o zoom para enquadrar todos os nós visíveis do mapa.
  void _centerView() {
    final hidden = _hiddenNodeIds();
    final matrix = _matrixFor(_nodes.where((n) => !hidden.contains(n['id'])));
    if (matrix == null) return;
    _camera.stop();
    setState(() => _transformCtrl.value = matrix);
  }

  /// Abre um seletor de cor livre (roda + hex). Retorna null se cancelado.
  Future<Color?> _pickCustomColor(BuildContext ctx, Color initial) {
    Color picked = initial;
    return showDialog<Color>(
      context: ctx,
      builder: (dctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cor personalizada', style: TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: ColorPicker(
            pickerColor: initial,
            onColorChanged: (c) => picked = c,
            enableAlpha: false,
            displayThumbColor: true,
            hexInputBar: true,
            labelTypes: const [],
            pickerAreaHeightPercent: 0.7,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6)),
            onPressed: () => Navigator.pop(dctx, picked),
            child: const Text('Usar cor'),
          ),
        ],
      ),
    );
  }

  Color _colorFromHex(String? hex) {
    if (hex == null || hex.isEmpty) return _kPalette.first;
    final cleaned = hex.replaceFirst('#', '');
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) return _kPalette.first;
    return Color(0xFF000000 | value);
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _canvasFocus,
      autofocus: true,
      onKeyEvent: _handleCanvasKey,
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return PopScope(
      canPop: !_dirty && _slides == null,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && _slides != null) {
          _stopPresentation();
          return;
        }
        if (!didPop && _dirty) {
          final navigator = Navigator.of(context);
          await _save();
          if (mounted && !_dirty) navigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _slides != null ? null : AppBar(
          backgroundColor: const Color(0xFF0D1117),
          title: FlowAppBarTitle(title: _title, icon: Icons.account_tree),
          bottom: _workspaceBar(),
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            if (MediaQuery.sizeOf(context).width >= 600)
              IconButton(
                icon: const Icon(Icons.school_outlined, color: Color(0xFFF5C542)),
                tooltip: 'Guia do Mapa Mental Estratégico',
                onPressed: _openStrategicGuideModal,
              ),
            if (MediaQuery.sizeOf(context).width >= 600)
              IconButton(
                icon: Icon(
                  _showFlowchartLegend ? Icons.legend_toggle : Icons.legend_toggle_outlined,
                  color: _showFlowchartLegend ? const Color(0xFF22D3EE) : Colors.white70,
                ),
                tooltip: 'Legenda do Fluxograma',
                onPressed: () {
                  setState(() {
                    _showFlowchartLegend = !_showFlowchartLegend;
                  });
                },
              ),
            _workspaceMenu(),
            _learningMenu(),
            if (MediaQuery.sizeOf(context).width >= 600)
              IconButton(
                icon: const Icon(Icons.undo),
                tooltip: 'Desfazer (Ctrl+Z)',
                onPressed: _undoStack.isEmpty ? null : _undo,
              ),
            if (MediaQuery.sizeOf(context).width >= 600)
              IconButton(
                icon: const Icon(Icons.wallpaper_outlined),
                tooltip: 'Fundo do mapa',
                onPressed: _editBackground,
              ),
            if (_exporting)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white54,
                    ),
                  ),
                ),
              )
            else
              PopupMenuButton<String>(
                icon: const Icon(Icons.ios_share),
                tooltip: 'Exportar',
                color: const Color(0xFF1F2833),
                enabled: !_isLoading && _errorMsg == null,
                onSelected: _export,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'png',
                    child: ListTile(
                      leading: Icon(
                        Icons.image_outlined,
                        color: Colors.white70,
                      ),
                      title: Text(
                        'Exportar imagem (PNG)',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'pdf',
                    child: ListTile(
                      leading: Icon(
                        Icons.picture_as_pdf_outlined,
                        color: Colors.white70,
                      ),
                      title: Text(
                        'Exportar PDF',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'md',
                    child: ListTile(
                      leading: Icon(
                        Icons.description_outlined,
                        color: Colors.white70,
                      ),
                      title: Text(
                        'Exportar Markdown',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            if (_saving)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white54,
                    ),
                  ),
                ),
              )
            else if (MediaQuery.sizeOf(context).width >= 600)
              IconButton(
                icon: const Icon(Icons.save_outlined),
                tooltip: 'Salvar',
                onPressed: _dirty ? _save : null,
              ),
          ],
        ),
        floatingActionButton: _slides != null ? null : Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (_selectedNodeId != null) ...[
              Builder(
                builder: (context) {
                  final parentEdgeIndex = _edges.indexWhere((e) => e['to'] == _selectedNodeId);
                  if (parentEdgeIndex < 0) return const SizedBox.shrink();
                  final parentEdge = _edges[parentEdgeIndex];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FloatingActionButton.small(
                      heroTag: 'mindmap_edit_edge_fab',
                      backgroundColor: const Color(0xFF1F2833),
                      foregroundColor: const Color(0xFFA78BFA),
                      tooltip: 'Texto na linha (ex: 5%, 45%)',
                      onPressed: () => _editEdgeLabel(parentEdge),
                      child: const Icon(Icons.linear_scale),
                    ),
                  );
                },
              ),
            ],
            FloatingActionButton.small(
              heroTag: 'mindmap_free_node_fab',
              backgroundColor: const Color(0xFF1F2833),
              foregroundColor: Colors.white70,
              tooltip: 'Nó solto (sem conexão)',
              onPressed: _addFreeNode,
              child: const Icon(Icons.add_circle_outline),
            ),
            const SizedBox(height: 12),
            FloatingActionButton.extended(
              heroTag: 'mindmap_add_child_fab',
              backgroundColor: const Color(0xFF8B5CF6),
              onPressed: () => _addChildNode(_selectedNodeId),
              icon: const Icon(Icons.add),
              label: Text(
                _selectedNodeId == null ? 'Adicionar ideia' : 'Adicionar filho',
              ),
            ),
          ],
        ),
        body: _buildMapBackground(
          child: Stack(
            children: [
              _listMode ? _buildOutline() : _buildBody(),
              if (_slides == null && !_listMode && !_isLoading && _errorMsg == null) _buildZoomControls(),
              if (_groupSelection.isNotEmpty) _buildGroupSelectionBanner(),
              if (_studyNodeId != null) _studyControls(),
              if (_slides == null && !_isLoading && _errorMsg == null) _buildFlowchartLegendCard(),
              if (_slides == null &&
                  !_listMode &&
                  !_isLoading &&
                  _errorMsg == null &&
                  _inlineId == null &&
                  _lastVisible.contains(_selectedNodeId))
                Positioned.fill(child: _buildSelectedNodeFloatingToolbar()),
              if (_slides != null) _presentationOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF8B5CF6)),
      );
    }
    if (_errorMsg != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                color: Colors.redAccent.shade100,
                size: 40,
              ),
              const SizedBox(height: 12),
              Text(
                'Erro ao carregar mapa: $_errorMsg',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _fetchMap,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    final hidden = _hiddenNodeIds();
    if (_focusRootId != null) {
      final scope = {_focusRootId!, ..._descendantsOf(_focusRootId!)};
      hidden.addAll(_nodes.map((n) => n['id'] as String).where((id) => !scope.contains(id)));
    }
    final visibleNodes = _nodes
        .where((n) => !hidden.contains(n['id']))
        .toList();
    _lastVisible = {for (final n in visibleNodes) n['id'] as String};
    final visibleEdges = _edges
        .where((e) => !hidden.contains(e['from']) && !hidden.contains(e['to']))
        .toList();

    final nodeBoxSizes = {
      for (final n in visibleNodes)
        n['id'] as String: Size(
          _nodeWidth(n),
          _nodeBoxHeight(n),
        ),
    };

    return GestureDetector(
      onTap: () {
        _canvasFocus.requestFocus();
        setState(() {
          _selectedNodeId = null;
          _groupSelection.clear();
        });
      },
      child: InteractiveViewer(
        key: _viewerKey,
        transformationController: _transformCtrl,
        boundaryMargin: const EdgeInsets.all(double.infinity),
        minScale: _kMinScale,
        maxScale: _kMaxScale,
        constrained: false,
        onInteractionStart: (_) => _camera.stop(),
        child: _RegionRepaintBoundary(
          key: _canvasKey,
          child: AnimatedBuilder(
            animation: _motion,
            builder: (context, _) {
              final shown = [
                for (final n in visibleNodes)
                  {
                    ..._shownNode(n),
                    if (_slides != null) '_dim': !_isInSlide(n['id'] as String),
                  },
              ];
              return SizedBox(
            width: _kCanvasSize,
            height: _kCanvasSize,
            child: Stack(
              children: [
                ..._annotationWidgets(shown),
                ..._tableWidgets(shown),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _MindMapEdgePainter(
                      nodes: shown,
                      edges: visibleEdges,
                      boxSizes: nodeBoxSizes,
                      isLightBackground: _isLightBackground,
                      crossLinks: [
                        for (final n in shown)
                          for (final target in _nodeLinkIds(n))
                            if (!hidden.contains(target))
                              (n['id'] as String, target),
                      ],
                    ),
                  ),
                ),
                ..._buildEdgeLabelWidgets(
                  shown,
                  visibleEdges,
                  nodeBoxSizes,
                ),
                for (final node in [
                  ...shown.where((n) => n['id'] != _selectedNodeId),
                  ...shown.where((n) => n['id'] == _selectedNodeId),
                ])
                  _buildNode(node),
                for (final node in shown)
                  if (node['id'] == _inlineId) _buildInlineEditor(node),
              ],
            ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMapBackground({required Widget child}) {
    final bg = _background;
    if (bg == null) {
      return FlowBackground(child: child);
    }
    final type = bg['type']?.toString();
    if (type == 'sketch_dots') {
      return Container(
        color: const Color(0xFFFEFCE8),
        child: CustomPaint(
          painter: const _SketchDotGridPainter(),
          child: child,
        ),
      );
    }
    if (type == 'color') {
      return ColoredBox(
        color: _colorFromHex(bg['value']?.toString()),
        child: child,
      );
    }
    if (type == 'image') {
      final url = bg['value']?.toString();
      return Container(
        decoration: BoxDecoration(
          color: Colors.black,
          image: (url != null && url.isNotEmpty)
              ? DecorationImage(image: NetworkImage(url), fit: BoxFit.cover)
              : null,
        ),
        child: child,
      );
    }
    return FlowBackground(child: child);
  }

  Future<void> _editBackground() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1F2833),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Fundo do mapa',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.brush_outlined,
                color: Color(0xFFFACC15),
              ),
              title: const Text(
                'Caderno Sketch (Dot Grid Amarelo)',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: const Text(
                'Estilo Sketchwow para conceitos visuais',
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
              onTap: () => Navigator.pop(ctx, 'sketch_dots'),
            ),
            ListTile(
              leading: const Icon(
                Icons.palette_outlined,
                color: Colors.white70,
              ),
              title: const Text(
                'Cor sólida',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () => Navigator.pop(ctx, 'color'),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined, color: Colors.white70),
              title: const Text(
                'Imagem',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () => Navigator.pop(ctx, 'image'),
            ),
            if (_background != null)
              ListTile(
                leading: const Icon(
                  Icons.restore_outlined,
                  color: Colors.redAccent,
                ),
                title: const Text(
                  'Remover fundo personalizado',
                  style: TextStyle(color: Colors.redAccent),
                ),
                onTap: () => Navigator.pop(ctx, 'clear'),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white54),
            ),
          ),
        ],
      ),
    );

    if (choice == 'clear') {
      _pushUndo();
      setState(() => _background = null);
      _markDirty();
    } else if (choice == 'sketch_dots') {
      _pushUndo();
      setState(() => _background = {'type': 'sketch_dots'});
      _markDirty();
    } else if (choice == 'color') {
      await _pickBackgroundColor();
    } else if (choice == 'image') {
      await _pickBackgroundImage();
    }
  }

  Future<void> _pickBackgroundColor() async {
    Color pickerColor = _background?['type'] == 'color'
        ? _colorFromHex(_background?['value']?.toString())
        : const Color(0xFF0B0C10);

    final applied = await showDialog<Color>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Cor de fundo',
            style: TextStyle(color: Colors.white),
          ),
          content: SingleChildScrollView(
            child: ColorPicker(
              pickerColor: pickerColor,
              onColorChanged: (c) => setDialogState(() => pickerColor = c),
              enableAlpha: false,
              displayThumbColor: true,
              labelTypes: const [],
              pickerAreaHeightPercent: 0.7,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Cancelar',
                style: TextStyle(color: Colors.white54),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: pickerColor),
              onPressed: () => Navigator.pop(ctx, pickerColor),
              child: Text(
                'Aplicar',
                style: TextStyle(
                  color: pickerColor.computeLuminance() > 0.5
                      ? Colors.black
                      : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (applied != null) {
      final hex =
          '#${(applied.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
      _pushUndo();
      setState(() => _background = {'type': 'color', 'value': hex});
      _markDirty();
    }
  }

  Future<void> _pickBackgroundImage() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Enviando imagem de fundo...'),
        duration: Duration(seconds: 2),
      ),
    );
    try {
      final url = await _uploadImageBytes(bytes);
      if (!mounted) return;
      _pushUndo();
      setState(() => _background = {'type': 'image', 'value': url});
      _markDirty();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Falha no upload: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Widget _buildZoomControls() {
    return Positioned(
      left: 16,
      bottom: 24,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1F2833).withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.center_focus_strong, color: Colors.white),
              tooltip: 'Centralizar visualização',
              onPressed: _centerView,
            ),
            Container(height: 1, width: 28, color: Colors.white12),
            IconButton(
              icon: const Icon(Icons.add, color: Colors.white),
              tooltip: 'Aumentar zoom',
              onPressed: () => _zoomBy(1.2),
            ),
            Container(height: 1, width: 28, color: Colors.white12),
            IconButton(
              icon: const Icon(Icons.remove, color: Colors.white),
              tooltip: 'Diminuir zoom',
              onPressed: () => _zoomBy(1 / 1.2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupSelectionBanner() {
    final count = _groupSelection.length;
    return Positioned(
      top: 12,
      left: 16,
      right: 16,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF1F2833).withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFFFD60A).withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle,
                color: Color(0xFFFFD60A),
                size: 18,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  count == 1
                      ? '1 nó selecionado — toque em outros para agrupar'
                      : '$count nós selecionados — arraste um deles para mover juntos',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.crop_square_rounded, size: 18, color: Color(0xFF22D3EE)),
                tooltip: 'Criar Quadro com Tema',
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                onPressed: () => _createThemeFrame(targetNodeIds: _groupSelection.toList()),
              ),
              const SizedBox(width: 4),
              TextButton(
                onPressed: () => setState(() => _groupSelection.clear()),
                child: const Text('Limpar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNode(Map<String, dynamic> node) {
    final id = node['id'] as String;
    final x = (node['x'] as num).toDouble();
    final y = (node['y'] as num).toDouble();
    final color = _colorFromHex(node['color']?.toString());
    final isSelected = _selectedNodeId == id;
    final isGroupSelected = _groupSelection.contains(id);
    final isRoot = node['isRoot'] == true;
    final imageUrl = node['imageUrl']?.toString();
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final boxHeight = _nodeBoxHeight(node);
    final bullets = _nodeBullets(node);
    final iconKey = node['icon']?.toString();
    final iconEmoji = (iconKey != null && iconKey.startsWith('emoji:'))
        ? iconKey.substring(6)
        : null;
    final iconData = iconEmoji == null ? _kIconOptions[iconKey] : null;
    final childCount = _edges.where((e) => e['from'] == id).length;
    final isCollapsed = node['collapsed'] == true;
    final pdfs = mindMapNodePdfs(node);
    final urls = mindMapNodeUrls(node);
    final competitors = widget.competitors == null
        ? const <String>[]
        : mindMapNodeCompetitors(node);
    final mapLinks = mindMapNodeMapLinks(node);
    final nodeLinks = _nodeLinkIds(node);
    final scale = _nodeScale(node);
    final width = _nodeWidth(node);
    final textAreaMinHeight = math.max(
      _kNodeHeight * scale,
      boxHeight - (hasImage ? _kNodeImageHeight * scale : 0),
    );

    return Positioned(
      key: ValueKey('node-$id'),
      left: _kCanvasCenter + x - width / 2,
      top: _kCanvasCenter + y - boxHeight / 2,
      child: GestureDetector(
        onTap: () {
          _canvasFocus.requestFocus();
          if (HardwareKeyboard.instance.isControlPressed) {
            _toggleGroupSelection(id);
          } else {
            setState(() {
              _selectedNodeId = id;
              if (!_groupSelection.contains(id)) {
                _groupSelection.clear();
              }
            });
          }
        },
        onDoubleTap: () => _startInlineEdit(id),
        onLongPress: () => _toggleGroupSelection(id),
        onPanStart: (_) {
          _canvasFocus.requestFocus();
          _motionFrom = {};
          _pushUndo();
          setState(() {
            _selectedNodeId = id;
            if (!_groupSelection.contains(id)) {
              _groupSelection.clear();
            }
          });
        },
        onPanUpdate: (details) {
          final scale = _transformCtrl.value.getMaxScaleOnAxis();
          final dx = details.delta.dx / scale;
          final dy = details.delta.dy / scale;
          final targetNode = _nodeById(id);
          if (targetNode == null) return;
          setState(() {
            _dropTargetId = _dropTargetAt(id, details.globalPosition);
            if (_groupSelection.length > 1 && _groupSelection.contains(id)) {
              for (final groupId in _groupSelection) {
                final groupNode = _nodeById(groupId);
                if (groupNode == null) continue;
                groupNode['x'] = (groupNode['x'] as num).toDouble() + dx;
                groupNode['y'] = (groupNode['y'] as num).toDouble() + dy;
              }
            } else {
              targetNode['x'] = (targetNode['x'] as num).toDouble() + dx;
              targetNode['y'] = (targetNode['y'] as num).toDouble() + dy;
            }
          });
          _markDirty();
        },
        onPanEnd: (_) => _finishDrag(id),
        onPanCancel: () => _dropTargetId = null,
        child: Opacity(
          opacity: node['_dim'] == true ? 0.18 : 1,
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Builder(
                  builder: (context) {
                    final shape = node['shape']?.toString();
                    final isDropTarget = _dropTargetId == id;
                    final borderColor = isDropTarget
                        ? const Color(0xFF34D399)
                        : isGroupSelected
                        ? const Color(0xFFFFD60A)
                        : (isSelected ? Colors.white : Colors.white24);
                    final borderWidth = isDropTarget
                        ? 4.0
                        : (isGroupSelected ? 3.0 : (isSelected ? 2.5 : 1.0));

                    BorderRadius borderRadius;
                    if (shape == 'circle') {
                      borderRadius = BorderRadius.circular(999);
                    } else if (shape == 'rectangle') {
                      borderRadius = BorderRadius.circular(3);
                    } else if (shape == 'rounded') {
                      borderRadius = BorderRadius.circular(22);
                    } else if (shape == 'square') {
                      borderRadius = BorderRadius.circular(4);
                    } else {
                      borderRadius = BorderRadius.circular(isRoot ? 18 : 14);
                    }

                    final nodeColumn = Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (hasImage)
                          ClipRRect(
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(shape == 'rectangle'
                                  ? 3
                                  : (shape == 'square'
                                      ? 4
                                      : (shape == 'rounded'
                                          ? 21
                                          : (isRoot ? 17 : 13)))),
                            ),
                            child: GestureDetector(
                              onTap: () => _openImageViewer(imageUrl),
                              child: Image.network(
                                imageUrl,
                                width: width,
                                height: _kNodeImageHeight * scale,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => Container(
                                  width: width,
                                  height: _kNodeImageHeight * scale,
                                  color: Colors.black26,
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.broken_image,
                                    color: Colors.white38,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Container(
                          constraints: BoxConstraints(minHeight: textAreaMinHeight),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          child: Text(
                            node['text']?.toString() ?? '',
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            softWrap: true,
                            style: _nodeTextStyle(node),
                          ),
                        ),
                      ],
                    );

                    if (shape == 'cylinder') {
                      return CustomPaint(
                        painter: _CylinderPainter(
                          color: color,
                          borderColor: borderColor,
                          borderWidth: borderWidth,
                          isSelected: isSelected || isGroupSelected,
                        ),
                        child: Container(
                          width: width,
                          constraints: BoxConstraints(minHeight: boxHeight),
                          padding: const EdgeInsets.only(top: 8),
                          child: nodeColumn,
                        ),
                      );
                    } else if (shape == 'triangle') {
                      return CustomPaint(
                        painter: _TrianglePainter(
                          color: color,
                          borderColor: borderColor,
                          borderWidth: borderWidth,
                          isSelected: isSelected || isGroupSelected,
                        ),
                        child: Container(
                          width: width,
                          constraints: BoxConstraints(minHeight: boxHeight),
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                          child: nodeColumn,
                        ),
                      );
                    } else {
                      return Container(
                        width: width,
                        constraints: BoxConstraints(minHeight: boxHeight),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: isRoot ? 0.95 : 0.85),
                          borderRadius: borderRadius,
                          border: Border.all(
                            color: borderColor,
                            width: borderWidth,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.4),
                              blurRadius: isSelected ? 16 : 6,
                            ),
                          ],
                        ),
                        child: nodeColumn,
                      );
                    }
                  },
                ),
                if (isGroupSelected)
                  Positioned(
                    top: -8,
                    left: -8,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFD60A),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check,
                        size: 14,
                        color: Colors.black,
                      ),
                    ),
                  ),
                if (iconData != null || iconEmoji != null)
                  Positioned(
                    left: -12,
                    top: boxHeight / 2 - 12,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                        boxShadow: const [
                          BoxShadow(color: Colors.black38, blurRadius: 4),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: iconEmoji != null
                          ? Text(
                              iconEmoji,
                              style: const TextStyle(fontSize: 13, height: 1),
                            )
                          : Icon(iconData, size: 13, color: Colors.white),
                    ),
                  ),
                if (pdfs.isNotEmpty ||
                    urls.isNotEmpty ||
                    competitors.isNotEmpty ||
                    mapLinks.isNotEmpty ||
                    nodeLinks.isNotEmpty)
                  Positioned(
                    right: 14,
                    bottom: -9,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (nodeLinks.isNotEmpty)
                          _buildLinkBadge(
                            color: const Color(0xFF06B6D4),
                            icon: Icons.call_made,
                            label: nodeLinks.length == 1
                                ? 'Nó'
                                : '${nodeLinks.length} nós',
                            tooltip: nodeLinks
                                .map((l) => _nodeById(l)?['text'] ?? '')
                                .join('\n'),
                            onTap: () => _showNodeLinks(nodeLinks),
                          ),
                        if (mapLinks.isNotEmpty)
                          _buildLinkBadge(
                            color: const Color(0xFF8B5CF6),
                            icon: Icons.account_tree,
                            label: mapLinks.length == 1
                                ? 'Mapa'
                                : '${mapLinks.length} mapas',
                            tooltip: mapLinks.map((m) => m['title']).join('\n'),
                            onTap: () => _showMapLinks(mapLinks),
                          ),
                        if (competitors.isNotEmpty)
                          _buildLinkBadge(
                            color: const Color(0xFFD97706),
                            icon: Icons.groups_2_rounded,
                            label: competitors.length == 1
                                ? (competitors.first.length > 14
                                      ? '${competitors.first.substring(0, 13)}…'
                                      : competitors.first)
                                : '${competitors.length} concorrentes',
                            tooltip: competitors.join('\n'),
                            onTap: () => _showCompetitors(competitors),
                          ),
                        if (urls.isNotEmpty)
                          _buildLinkBadge(
                            color: const Color(0xFF3B82F6),
                            icon: Icons.link,
                            label: urls.length == 1
                                ? 'Link'
                                : '${urls.length} links',
                            tooltip: urls.map((u) => u['name']).join('\n'),
                            onTap: () => _showNodeFiles(
                              urls,
                              icon: Icons.link,
                              color: const Color(0xFF60A5FA),
                            ),
                          ),
                        if (pdfs.isNotEmpty)
                          _buildLinkBadge(
                            color: const Color(0xFFEF4444),
                            icon: Icons.picture_as_pdf,
                            label: pdfs.length == 1
                                ? 'PDF'
                                : '${pdfs.length} PDFs',
                            tooltip: pdfs.map((p) => p['name']).join('\n'),
                            onTap: () => _showNodeFiles(pdfs),
                          ),
                      ],
                    ),
                  ),
                if (childCount > 0)
                  Positioned(
                    right: -12,
                    top: boxHeight / 2 - 12,
                    child: GestureDetector(
                      onTap: () => _toggleCollapse(id),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F2833),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white54, width: 1.5),
                          boxShadow: const [
                            BoxShadow(color: Colors.black38, blurRadius: 4),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: isCollapsed
                            ? Text(
                                '${_descendantsOf(id).length}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : const Icon(
                                Icons.remove,
                                size: 14,
                                color: Colors.white70,
                              ),
                      ),
                    ),
                  ),
              ],
            ),
            if (_nodeDescription(node).isNotEmpty || bullets.isNotEmpty)
              _buildNodeInfoButtons(node, bullets),
          ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedNodeFloatingToolbar() {
    final id = _selectedNodeId;
    if (id == null) return const SizedBox.shrink();
    final node = _nodeById(id);
    if (node == null) return const SizedBox.shrink();

    final x = (node['x'] as num).toDouble();
    final y = (node['y'] as num).toDouble();
    final nodeH = _nodeBoxHeight(node);
    final canvasX = _kCanvasCenter + x;
    final canvasY = _kCanvasCenter + y;
    const toolbarH = 46.0;

    final isRoot = node['isRoot'] == true;
    final currentColor = _colorFromHex(node['color']?.toString());
    final isBold = node['bold'] == true;
    final currentScale = _nodeScale(node);

    // Desenhada fora do canvas: não cresce com o zoom nem sai da área visível.
    return AnimatedBuilder(
      animation: _transformCtrl,
      builder: (context, child) => CustomSingleChildLayout(
        delegate: _NodeToolbarLayout(
          nodeTop: MatrixUtils.transformPoint(
            _transformCtrl.value,
            Offset(canvasX, canvasY - nodeH / 2),
          ),
          nodeBottom: MatrixUtils.transformPoint(
            _transformCtrl.value,
            Offset(canvasX, canvasY + nodeH / 2),
          ),
        ),
        child: child,
      ),
      child: Material(
        color: Colors.transparent,
        child: Container(
          height: toolbarH,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFF13161F).withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.65),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
              // Cores Rápidas
              for (final c in _kPalette.take(5))
                GestureDetector(
                  onTap: () {
                    _pushUndo();
                    setState(() {
                      node['color'] =
                          '#${c.toARGB32().toRadixString(16).substring(2)}';
                    });
                    _markDirty();
                  },
                  child: Container(
                    width: 18,
                    height: 18,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: (currentColor.toARGB32() == c.toARGB32())
                            ? Colors.white
                            : Colors.white24,
                        width:
                            (currentColor.toARGB32() == c.toARGB32()) ? 2.2 : 0.8,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              Container(width: 1, height: 18, color: Colors.white12),
              const SizedBox(width: 4),

              // Botão Negrito
              Tooltip(
                message: 'Negrito (B)',
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () {
                    _pushUndo();
                    setState(() {
                      node['bold'] = !isBold;
                      _relayoutTree();
                    });
                    _markDirty();
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(
                      color: isBold
                          ? const Color(0xFF8B5CF6).withValues(alpha: 0.35)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color:
                            isBold ? const Color(0xFF8B5CF6) : Colors.transparent,
                      ),
                    ),
                    child: const Icon(
                      Icons.format_bold,
                      size: 17,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Container(width: 1, height: 18, color: Colors.white12),
              const SizedBox(width: 2),

              // Diminuir Tamanho
              Tooltip(
                message: 'Diminuir tamanho',
                child: IconButton(
                  icon: const Icon(Icons.remove, size: 15),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 22, minHeight: 22),
                  color: Colors.white70,
                  onPressed: currentScale <= _kMinNodeScale
                      ? null
                      : () {
                          _pushUndo();
                          setState(() {
                            node['scale'] = math.max(
                              _kMinNodeScale,
                              ((currentScale - 0.1) * 10).round() / 10,
                            );
                            _relayoutTree();
                          });
                          _markDirty();
                        },
                ),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  '${(currentScale * 100).round()}%',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              // Aumentar Tamanho
              Tooltip(
                message: 'Aumentar tamanho',
                child: IconButton(
                  icon: const Icon(Icons.add, size: 15),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 22, minHeight: 22),
                  color: Colors.white70,
                  onPressed: currentScale >= _kMaxNodeScale
                      ? null
                      : () {
                          _pushUndo();
                          setState(() {
                            node['scale'] = math.min(
                              _kMaxNodeScale,
                              ((currentScale + 0.1) * 10).round() / 10,
                            );
                            _relayoutTree();
                          });
                          _markDirty();
                        },
                ),
              ),
              const SizedBox(width: 2),
              Container(width: 1, height: 18, color: Colors.white12),
              const SizedBox(width: 2),

              // Botão Quadro com Tema
              Tooltip(
                message: 'Quadro com Tema (Seção)',
                child: IconButton(
                  icon: const Icon(Icons.crop_square_rounded, size: 18),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 26, minHeight: 26),
                  color: const Color(0xFF22D3EE),
                  onPressed: () {
                    final targetIds = [id, ..._descendantsOf(id)];
                    _createThemeFrame(targetNodeIds: targetIds);
                  },
                ),
              ),

              // Botão Forma Geométrica de Fluxograma
              Tooltip(
                message: 'Forma Geométrica (Fluxograma / DB / Tríade)',
                child: IconButton(
                  icon: const Icon(Icons.category_outlined, size: 18),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 26, minHeight: 26),
                  color: const Color(0xFFF59E0B),
                  onPressed: () => _selectNodeShape(node),
                ),
              ),

              // Botão Editar Detalhes
              Tooltip(
                message: 'Editar detalhes do nó',
                child: IconButton(
                  icon: const Icon(Icons.edit_note, size: 20),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 26, minHeight: 26),
                  color: Colors.white70,
                  onPressed: () => _editNodeText(id),
                ),
              ),

              // Botão Excluir e Emendar
              if (!isRoot && node['fixed'] != true)
                Tooltip(
                  message: 'Excluir nó (emendar conexões)',
                  child: IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18),
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 26, minHeight: 26),
                    color: Colors.redAccent,
                    onPressed: () => _deleteNode(id),
                  ),
                ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  void _selectNodeShape(Map<String, dynamic> node) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF13161F),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final currentShape = node['shape']?.toString();
        final shapes = [
          ('cylinder', '🛢️ Cilindro', 'Banco de Dados', const Color(0xFF0284C7)),
          ('circle', '⭕ Círculo', 'Camadas de Organização / Grupo', const Color(0xFF8B5CF6)),
          ('rectangle', '▭ Retângulo', 'Etapas do Processo', const Color(0xFF22C55E)),
          ('rounded', '▢ Arredondado', 'Sub-etapas do Processo', const Color(0xFFEAB308)),
          ('triangle', '🔺 Triângulo', 'Pirâmides ou Tríades (Aprendizado)', const Color(0xFFEF4444)),
          ('square', '🟧 Quadrado', 'Checklists, Quadrantes ou Matrizes', const Color(0xFFF97316)),
          ('default', '▢ Padrão', 'Retângulo Suave Padrão', const Color(0xFF64748B)),
        ];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.category, color: Color(0xFF22D3EE), size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        'Forma Geométrica do Fluxo',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white54, size: 20),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...shapes.map((item) {
                    final (shapeKey, title, subtitle, color) = item;
                    final isSelected = currentShape == shapeKey ||
                        (currentShape == null && shapeKey == 'default');
                    return ListTile(
                      dense: true,
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      leading: Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: color.withValues(alpha: 0.6)),
                        ),
                        child: Text(
                          title.split(' ')[0],
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      title: Text(
                        title,
                        style: TextStyle(
                          color: isSelected
                              ? const Color(0xFF22D3EE)
                              : Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        subtitle,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11.5,
                        ),
                      ),
                      trailing: isSelected
                          ? const Icon(
                              Icons.check_circle,
                              color: Color(0xFF22D3EE),
                              size: 18,
                            )
                          : null,
                      onTap: () {
                        _pushUndo();
                        setState(() {
                          if (shapeKey == 'default') {
                            node.remove('shape');
                          } else {
                            node['shape'] = shapeKey;
                          }
                          _relayoutTree();
                        });
                        _markDirty();
                        Navigator.pop(ctx);
                      },
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFlowchartLegendCard() {
    final hasFlowNodes = _nodes.any((n) => n['shape'] != null);
    if (!_showFlowchartLegend && !hasFlowNodes) return const SizedBox.shrink();

    if (!_showFlowchartLegend) {
      return Positioned(
        left: 16,
        bottom: 24,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() => _showFlowchartLegend = true),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFF13161F).withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFF22D3EE).withValues(alpha: 0.6),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.5),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.category_outlined, size: 14, color: Color(0xFF22D3EE)),
                  SizedBox(width: 6),
                  Text(
                    'Legenda de Fluxo',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Positioned(
      left: 16,
      bottom: 24,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 270,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF13161F).withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFF22D3EE).withValues(alpha: 0.7),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 18,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.swap_vert, size: 16, color: Color(0xFF22D3EE)),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Legenda do Fluxograma',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _showFlowchartLegend = false),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(Icons.close, size: 15, color: Colors.white54),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(color: Colors.white12, height: 1),
              const SizedBox(height: 8),
              _legendItem('🛢️', 'Cilindro', 'Banco de Dados', const Color(0xFF0284C7)),
              _legendItem('⭕', 'Círculo', 'Camadas / Conjunto', const Color(0xFF8B5CF6)),
              _legendItem('▭', 'Retângulo', 'Etapas do Processo', const Color(0xFF22C55E)),
              _legendItem('▢', 'Arredondado', 'Sub-etapas', const Color(0xFFEAB308)),
              _legendItem('🔺', 'Triângulo', 'Pirâmides / Tríades', const Color(0xFFEF4444)),
              _legendItem('🟧', 'Quadrado', 'Matrizes / Checklists', const Color(0xFFF97316)),
              _legendItem('➔', 'Flechas', 'Fluxo Sequencial', const Color(0xFF22D3EE)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _legendItem(String symbol, String shape, String meaning, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(symbol, style: const TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 8),
          Text(
            shape,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Text(' = ', style: TextStyle(color: Colors.white38, fontSize: 11)),
          Expanded(
            child: Text(
              meaning,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkBadge({
    required Color color,
    required IconData icon,
    required String label,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: GestureDetector(
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Container(
            height: 18,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: Colors.white, width: 1),
              boxShadow: const [
                BoxShadow(color: Colors.black38, blurRadius: 4),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 11, color: Colors.white),
                const SizedBox(width: 3),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Botões "Descrição" e "Tópicos": hover ou clique abre um popup com o texto.
  Widget _buildNodeInfoButtons(Map<String, dynamic> node, List<String> bullets) {
    final color = _colorFromHex(node['color']?.toString());
    final desc = _nodeDescription(node);
    const bodyStyle = TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4);
    return Container(
      width: _nodeWidth(node),
      margin: const EdgeInsets.only(top: 6),
      alignment: Alignment.centerLeft,
      child: Wrap(
        spacing: 6,
        children: [
          if (desc.isNotEmpty)
            _NodeDescriptionButton(
              label: 'Descrição',
              icon: Icons.notes_rounded,
              color: color,
              body: SelectableText(desc, style: bodyStyle),
            ),
          if (bullets.isNotEmpty)
            _NodeDescriptionButton(
              label: 'Tópicos (${bullets.length})',
              icon: Icons.format_list_bulleted_rounded,
              color: color,
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final b in bullets)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('•  ', style: bodyStyle),
                          Expanded(child: SelectableText(b, style: bodyStyle)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Rect? _calcBoxRect(String id, List<Map<String, dynamic>> nodes, Map<String, Size> boxSizes) {
    for (final n in nodes) {
      if (n['id'] == id) {
        final size = boxSizes[id] ?? const Size(_kNodeWidth, _kNodeHeight);
        return Rect.fromCenter(
          center: Offset(
            _kCanvasCenter + (n['x'] as num).toDouble(),
            _kCanvasCenter + (n['y'] as num).toDouble(),
          ),
          width: size.width,
          height: size.height,
        );
      }
    }
    return null;
  }

  Offset? _calcEdgeMidPoint(
    Map<String, dynamic> edge,
    List<Map<String, dynamic>> nodes,
    Map<String, Size> boxSizes,
  ) {
    final fromRect = _calcBoxRect(edge['from'] as String, nodes, boxSizes);
    final toRect = _calcBoxRect(edge['to'] as String, nodes, boxSizes);
    if (fromRect == null || toRect == null) return null;
    final isChildOnRight = toRect.center.dx >= fromRect.center.dx;
    final from = isChildOnRight
        ? Offset(fromRect.right, fromRect.center.dy)
        : Offset(fromRect.left, fromRect.center.dy);
    final to = isChildOnRight
        ? Offset(toRect.left, toRect.center.dy)
        : Offset(toRect.right, toRect.center.dy);
    return Offset((from.dx + to.dx) / 2, (from.dy + to.dy) / 2);
  }

  List<Widget> _buildEdgeLabelWidgets(
    List<Map<String, dynamic>> nodes,
    List<Map<String, dynamic>> edges,
    Map<String, Size> boxSizes,
  ) {
    final widgets = <Widget>[];

    for (final edge in edges) {
      final mid = _calcEdgeMidPoint(edge, nodes, boxSizes);
      if (mid == null) continue;

      final label = edge['label']?.toString().trim() ?? '';
      final isConnectedToSelected = _selectedNodeId != null &&
          (edge['from'] == _selectedNodeId || edge['to'] == _selectedNodeId);

      if (label.isNotEmpty) {
        widgets.add(
          Positioned(
            left: mid.dx - 60,
            top: mid.dy - 16,
            child: SizedBox(
              width: 120,
              height: 32,
              child: Center(
                child: GestureDetector(
                  onTap: () => _editEdgeLabel(edge),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _isLightBackground ? Colors.white : const Color(0xFF0F1218),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isConnectedToSelected
                            ? const Color(0xFF22D3EE)
                            : (_isLightBackground
                                ? const Color(0xFF1E293B)
                                : const Color(0xFF8B5CF6).withValues(alpha: 0.9)),
                        width: isConnectedToSelected ? 2 : 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isConnectedToSelected
                                  ? const Color(0xFF22D3EE)
                                  : (_isLightBackground
                                      ? Colors.black12
                                      : const Color(0xFF8B5CF6)))
                              .withValues(alpha: 0.35),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: _isLightBackground ? const Color(0xFF0F172A) : Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.edit,
                          size: 11,
                          color: _isLightBackground ? Colors.black45 : Colors.white54,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      } else if (isConnectedToSelected) {
        widgets.add(
          Positioned(
            left: mid.dx - 18,
            top: mid.dy - 18,
            child: Tooltip(
              message: 'Adicionar texto na linha (ex: 5%, Lead)',
              child: GestureDetector(
                onTap: () => _editEdgeLabel(edge),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E2230),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF8B5CF6).withValues(alpha: 0.8),
                      width: 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(color: Colors.black45, blurRadius: 4),
                    ],
                  ),
                  child: const Icon(
                    Icons.add,
                    size: 18,
                    color: Color(0xFFA78BFA),
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    return widgets;
  }
}

class _CylinderPainter extends CustomPainter {
  final Color color;
  final Color borderColor;
  final double borderWidth;
  final bool isSelected;

  const _CylinderPainter({
    required this.color,
    required this.borderColor,
    required this.borderWidth,
    required this.isSelected,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const ellipseH = 14.0;
    final r = ellipseH / 2;
    final w = size.width;
    final h = size.height;

    // Sombra
    final shadowPaint = Paint()
      ..color = color.withValues(alpha: isSelected ? 0.45 : 0.25)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, isSelected ? 12 : 6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), Radius.circular(r)),
      shadowPaint,
    );

    // Corpo do cilindro
    final bodyPaint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        Offset(w, 0),
        [
          color.withValues(alpha: 0.95),
          color.withValues(alpha: 0.8),
        ],
      )
      ..style = PaintingStyle.fill;

    final bodyPath = Path()
      ..moveTo(0, r)
      ..lineTo(0, h - r)
      ..arcTo(Rect.fromLTWH(0, h - ellipseH, w, ellipseH), math.pi, -math.pi, false)
      ..lineTo(w, r)
      ..arcTo(Rect.fromLTWH(0, 0, w, ellipseH), 0, math.pi, false)
      ..close();
    canvas.drawPath(bodyPath, bodyPaint);

    // Topo elipse preenchida
    final topPaint = Paint()
      ..color = color.withValues(alpha: 0.98)
      ..style = PaintingStyle.fill;
    canvas.drawOval(Rect.fromLTWH(0, 0, w, ellipseH), topPaint);

    // Borda
    final strokePaint = Paint()
      ..color = borderColor
      ..strokeWidth = borderWidth
      ..style = PaintingStyle.stroke;

    // Contorno do corpo
    final strokePath = Path()
      ..moveTo(0, r)
      ..lineTo(0, h - r)
      ..arcTo(Rect.fromLTWH(0, h - ellipseH, w, ellipseH), math.pi, -math.pi, false)
      ..lineTo(w, r);
    canvas.drawPath(strokePath, strokePaint);

    // Borda da elipse superior
    canvas.drawOval(Rect.fromLTWH(0, 0, w, ellipseH), strokePaint);
  }

  @override
  bool shouldRepaint(covariant _CylinderPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.borderWidth != borderWidth ||
      oldDelegate.isSelected != isSelected;
}

class _TrianglePainter extends CustomPainter {
  final Color color;
  final Color borderColor;
  final double borderWidth;
  final bool isSelected;

  const _TrianglePainter({
    required this.color,
    required this.borderColor,
    required this.borderWidth,
    required this.isSelected,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const insetTop = 16.0;

    final fillPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(w / 2, 0),
        Offset(w / 2, h),
        [
          color.withValues(alpha: 0.95),
          color.withValues(alpha: 0.85),
        ],
      )
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(insetTop + 8, 0)
      ..lineTo(w - insetTop - 8, 0)
      ..quadraticBezierTo(w - insetTop, 0, w - insetTop + 4, 6)
      ..lineTo(w - 4, h - 6)
      ..quadraticBezierTo(w, h, w - 8, h)
      ..lineTo(8, h)
      ..quadraticBezierTo(0, h, 4, h - 6)
      ..lineTo(insetTop - 4, 6)
      ..quadraticBezierTo(insetTop, 0, insetTop + 8, 0)
      ..close();

    final shadowPaint = Paint()
      ..color = color.withValues(alpha: isSelected ? 0.45 : 0.25)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, isSelected ? 12 : 6);
    canvas.drawPath(path, shadowPaint);
    canvas.drawPath(path, fillPaint);

    final strokePaint = Paint()
      ..color = borderColor
      ..strokeWidth = borderWidth
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.borderWidth != borderWidth ||
      oldDelegate.isSelected != isSelected;
}

class _MindMapEdgePainter extends CustomPainter {
  final List<Map<String, dynamic>> nodes;
  final List<Map<String, dynamic>> edges;

  /// Tamanho da caixa de cada nó (sem o painel de bullets).
  final Map<String, Size> boxSizes;

  /// Ligações livres nó → nó (`node['links']`), desenhadas tracejadas com seta.
  final List<(String from, String to)> crossLinks;

  /// Se o fundo for claro (como o Caderno Sketch dot grid amarelo), usa traço escuro estilo caneta.
  final bool isLightBackground;

  _MindMapEdgePainter({
    required this.nodes,
    required this.edges,
    required this.boxSizes,
    required this.crossLinks,
    this.isLightBackground = false,
  });

  Rect? _boxRect(String id) {
    for (final n in nodes) {
      if (n['id'] == id) {
        final size = boxSizes[id] ?? const Size(_kNodeWidth, _kNodeHeight);
        return Rect.fromCenter(
          center: Offset(
            _kCanvasCenter + (n['x'] as num).toDouble(),
            _kCanvasCenter + (n['y'] as num).toDouble(),
          ),
          width: size.width,
          height: size.height,
        );
      }
    }
    return null;
  }

  /// Ponto onde o segmento do centro de [rect] até [target] cruza a borda.
  static Offset _borderPoint(Rect rect, Offset target) {
    final c = rect.center;
    final d = target - c;
    if (d.dx == 0 && d.dy == 0) return c;
    final tx = d.dx == 0 ? double.infinity : (rect.width / 2) / d.dx.abs();
    final ty = d.dy == 0 ? double.infinity : (rect.height / 2) / d.dy.abs();
    return c + d * math.min(1.0, math.min(tx, ty));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isLightBackground
          ? const Color(0xFF1E293B).withValues(alpha: 0.85)
          : Colors.white24
      ..strokeWidth = isLightBackground ? 2.4 : 2.0
      ..style = PaintingStyle.stroke;

    // Âncoras estritamente laterais — da lateral do pai até a lateral do filho,
    // garantindo curvatura horizontal suave sem entrar por cima nem por baixo dos nós.
    for (final edge in edges) {
      final fromRect = _boxRect(edge['from'] as String);
      final toRect = _boxRect(edge['to'] as String);
      if (fromRect == null || toRect == null) continue;
      final isChildOnRight = toRect.center.dx >= fromRect.center.dx;
      final from = isChildOnRight
          ? Offset(fromRect.right, fromRect.center.dy)
          : Offset(fromRect.left, fromRect.center.dy);
      final to = isChildOnRight
          ? Offset(toRect.left, toRect.center.dy)
          : Offset(toRect.right, toRect.center.dy);

      final path = Path()..moveTo(from.dx, from.dy);
      final controlX = (from.dx + to.dx) / 2;
      path.cubicTo(controlX, from.dy, controlX, to.dy, to.dx, to.dy);
      canvas.drawPath(path, paint);

      // Flecha Direcional Sequencial (Fluxogramas / Relações direcionadas)
      final hasArrow = edge['arrow'] == true ||
          edge['directed'] == true ||
          edge['mode'] == 'flowchart';
      if (hasArrow) {
        final arrowPaint = Paint()
          ..color = isLightBackground
              ? const Color(0xFF1E293B)
              : const Color(0xFF8B5CF6).withValues(alpha: 0.95)
          ..style = PaintingStyle.fill;
        const arrowLen = 9.0;
        const arrowSpread = 4.5;
        final dir = isChildOnRight ? 1.0 : -1.0;
        final arrowPath = Path()
          ..moveTo(to.dx, to.dy)
          ..lineTo(to.dx - dir * arrowLen, to.dy - arrowSpread)
          ..lineTo(to.dx - dir * (arrowLen * 0.7), to.dy)
          ..lineTo(to.dx - dir * arrowLen, to.dy + arrowSpread)
          ..close();
        canvas.drawPath(arrowPath, arrowPaint);
      }

      final label = edge['label']?.toString().trim();
      if (label != null && label.isNotEmpty) {
        final mid = Offset((from.dx + to.dx) / 2, (from.dy + to.dy) / 2);
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: isLightBackground ? const Color(0xFF0F172A) : Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.2,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        const padH = 8.0;
        const padV = 3.5;
        final pillRect = Rect.fromCenter(
          center: mid,
          width: tp.width + padH * 2,
          height: tp.height + padV * 2,
        );

        final bgPaint = Paint()
          ..color = isLightBackground ? Colors.white : const Color(0xFF0F1218)
          ..style = PaintingStyle.fill;
        final borderPaint = Paint()
          ..color = isLightBackground
              ? const Color(0xFF1E293B)
              : const Color(0xFF8B5CF6).withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;

        final rrect = RRect.fromRectAndRadius(pillRect, const Radius.circular(8));
        canvas.drawRRect(rrect, bgPaint);
        canvas.drawRRect(rrect, borderPaint);
        tp.paint(canvas, Offset(pillRect.left + padH, pillRect.top + padV));
      }
    }

    final linkPaint = Paint()
      ..color = isLightBackground
          ? const Color(0xFF0F172A).withValues(alpha: 0.85)
          : const Color(0xFF22D3EE).withValues(alpha: 0.8)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final arrowPaint = Paint()
      ..color = isLightBackground
          ? const Color(0xFF0F172A)
          : const Color(0xFF22D3EE).withValues(alpha: 0.9)
      ..style = PaintingStyle.fill;

    for (final (fromId, toId) in crossLinks) {
      final fromRect = _boxRect(fromId);
      final toRect = _boxRect(toId);
      if (fromRect == null || toRect == null || fromId == toId) continue;

      // Curva levemente arqueada para não coincidir com as arestas da árvore.
      final mid = (fromRect.center + toRect.center) / 2;
      final dir = toRect.center - fromRect.center;
      final normal =
          Offset(-dir.dy, dir.dx) / (dir.distance == 0 ? 1 : dir.distance);
      final control = mid + normal * math.min(80.0, dir.distance * 0.25);
      final start = _borderPoint(fromRect, control);
      final end = _borderPoint(toRect, control);

      final curve = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
      for (final metric in curve.computeMetrics()) {
        const dash = 8.0, gap = 6.0;
        var distance = 0.0;
        while (distance < metric.length) {
          final next = math.min(distance + dash, metric.length);
          canvas.drawPath(metric.extractPath(distance, next), linkPaint);
          distance = next + gap;
        }
      }

      final back = end - control;
      final angle = math.atan2(back.dy, back.dx);
      const arrowLen = 11.0, arrowSpread = 0.45;
      final arrow = Path()
        ..moveTo(end.dx, end.dy)
        ..lineTo(
          end.dx - arrowLen * math.cos(angle - arrowSpread),
          end.dy - arrowLen * math.sin(angle - arrowSpread),
        )
        ..lineTo(
          end.dx - arrowLen * math.cos(angle + arrowSpread),
          end.dy - arrowLen * math.sin(angle + arrowSpread),
        )
        ..close();
      canvas.drawPath(arrow, arrowPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MindMapEdgePainter oldDelegate) => true;
}

/// Fundo de grade pontilhada (dot grid) estilo Sketchwow / caderno de desenho.
class _SketchDotGridPainter extends CustomPainter {
  const _SketchDotGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFCA8A04).withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;

    const step = 28.0;
    for (double x = step / 2; x < size.width; x += step) {
      for (double y = step / 2; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.4, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}


/// Cabeçalho de seção dos diálogos do editor (ícone, título em caixa alta e filete).
Widget _dlgHeader(String title, IconData icon) => Padding(
  padding: const EdgeInsets.only(top: 22, bottom: 10),
  child: Row(
    children: [
      Icon(icon, size: 15, color: const Color(0xFFA78BFA)),
      const SizedBox(width: 8),
      Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: Colors.white60,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
      const SizedBox(width: 10),
      const Expanded(child: Divider(color: Colors.white12, height: 1)),
    ],
  ),
);

/// Põe a barra acima do nó (abaixo, se faltar espaço), sempre dentro da área visível.
class _NodeToolbarLayout extends SingleChildLayoutDelegate {
  const _NodeToolbarLayout({required this.nodeTop, required this.nodeBottom});

  final Offset nodeTop, nodeBottom;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen().deflate(const EdgeInsets.all(8));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    var top = nodeTop.dy - childSize.height - 12;
    if (top < 8) top = nodeBottom.dy + 12;
    return Offset(
      (nodeTop.dx - childSize.width / 2)
          .clamp(8.0, math.max(8.0, size.width - childSize.width - 8)),
      top.clamp(8.0, math.max(8.0, size.height - childSize.height - 8)),
    );
  }

  @override
  bool shouldRelayout(_NodeToolbarLayout old) =>
      old.nodeTop != nodeTop || old.nodeBottom != nodeBottom;
}

/// Tema do diálogo "Editar nó": botões arredondados e consistentes.
ThemeData _nodeDialogTheme(BuildContext context) {
  final base = Theme.of(context);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return base.copyWith(
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white70,
        side: const BorderSide(color: Colors.white24),
        shape: shape,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: shape)),
  );
}
