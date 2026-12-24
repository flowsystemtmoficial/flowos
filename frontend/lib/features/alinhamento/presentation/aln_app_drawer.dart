import 'package:flow_os/core/widgets/brand_logo_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/config/app_config.dart';
import '../../../core/config/imob_infra_mode.dart';
import '../data/infra_products.dart';
import '../../../core/config/dynamic_config_service.dart'
    show appEcosystemLogoUrlProvider, appLogoUrlProvider, ecosystemLogosProvider, ecosystemNamesProvider;
import '../../../core/utils/url_helper.dart' show normalizeUrl;
import '../data/alinhamento_repository.dart';
import '../data/atendimento_unread.dart';
import '../data/error_logs_unread.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show AlnBottomNav, AlnSideNav;
import 'infra_workspace_config.dart';
import 'nav_node.dart';
import 'triforce_search_dialog.dart';
import 'zona_acao_screen.dart' show abrirCheckinMatinalGlobal;

/// Drawer Global de Navegação do Triforce.
///
/// O conteúdo vem da árvore de [NavNode] (ver `nav_node.dart`); aqui só há o
/// cabeçalho, a busca e um renderizador recursivo.
class AlnAppDrawer extends ConsumerStatefulWidget {
  const AlnAppDrawer({super.key});

  @override
  ConsumerState<AlnAppDrawer> createState() => _AlnAppDrawerState();
}

class _AlnAppDrawerState extends ConsumerState<AlnAppDrawer> {
  static const _kSecoesFechadasPref = 'aln_drawer_secoes_fechadas';

  /// Ids dos grupos expandidos.
  final Set<String> _abertos = {};

  /// Títulos das seções de topo recolhidas (persistido).
  final Set<String> _secoesFechadas = {};

  // Rolagem automática até o item ativo.
  final GlobalKey _activeItemKey = GlobalKey();
  final ScrollController _scroll = ScrollController();
  bool _activeKeyUsada = false;
  bool _rolouParaAtivo = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final salvas = p.getStringList(_kSecoesFechadasPref);
      if (mounted && salvas != null) {
        setState(() => _secoesFechadas.addAll(salvas));
      }
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    try {
      final uri = GoRouterState.of(context).uri;
      // Itens condicionais (Comece/Check-in) não mudam a estrutura dos grupos.
      for (final secao in triforceNavSecoes(
        produtos: ref.read(infraProductsProvider).valueOrNull ?? const {},
        nomesMarca: ref.read(ecosystemNamesProvider).asData?.value ?? const {},
      )) {
        for (final no in secao.nos) {
          no.expandirPara(uri, _abertos);
        }
      }
    } catch (_) {}
  }

  bool _fechada(String secao) => _secoesFechadas.contains(secao);

  void _alternarSecao(String secao) {
    setState(() {
      if (!_secoesFechadas.remove(secao)) _secoesFechadas.add(secao);
    });
    SharedPreferences.getInstance()
        .then((p) => p.setStringList(_kSecoesFechadasPref, _secoesFechadas.toList()))
        .catchError((_) => false);
  }

  void _alternarGrupo(String id) {
    setState(() {
      if (!_abertos.remove(id)) _abertos.add(id);
    });
  }

  /// Só a primeira folha selecionada recebe a GlobalKey (evita chave duplicada).
  Key? _chaveSeAtivo(bool isSelected) {
    if (isSelected && !_activeKeyUsada) {
      _activeKeyUsada = true;
      return _activeItemKey;
    }
    return null;
  }

  void _abrir(NavNode no) {
    Navigator.pop(context);
    if (no.acao != null) {
      no.acao!();
    } else if (no.rota != null) {
      context.go(no.rota!);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isImobInfraOnlyOf(context)) {
      return const Drawer(width: 300, child: AlnSideNav(index: AlnBottomNav.infraIa, emDrawer: true));
    }
    _activeKeyUsada = false;
    if (!_rolouParaAtivo) {
      _rolouParaAtivo = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _activeItemKey.currentContext;
        if (ctx != null && mounted) {
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.4,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }

    final comeceAquiConcluido =
        ref.watch(comeceConcluidoProvider).asData?.value ?? false;
    final checkinMatinalFeito = ref.watch(checkinMatinalFeitoProvider);
    final perfil = ref.watch(perfilProvider).asData?.value;
    final email = perfil?['email'] as String? ?? '';
    final nome =
        perfil?['nome'] as String? ??
        (email.isNotEmpty ? email.split('@').first : 'Guerreiro');
    final foto = perfil?['fotoUrl'] as String?;
    final uri = GoRouterState.of(context).uri;
    AppConfig? appConfig;
    try {
      appConfig = ref.watch(appConfigProvider);
    } catch (_) {}
    final brandColor = appConfig?.primaryColor ?? kAlnPrimary;
    final customLogoUrl =
        ref.watch(appEcosystemLogoUrlProvider) ?? ref.watch(appLogoUrlProvider);

    final secoes = triforceNavSecoes(
      mostrarComece: !comeceAquiConcluido,
      mostrarCheckin: !checkinMatinalFeito,
      onCheckin: () => abrirCheckinMatinalGlobal(context, ref),
      produtos: ref.watch(infraProductsProvider).valueOrNull ?? const {},
      nomesMarca: ref.watch(ecosystemNamesProvider).asData?.value ?? const {},
    );
    final config = triforceNavConfiguracoes();

    return Drawer(
      backgroundColor: const Color(0xFF0F1118),
      child: SafeArea(
        child: Column(
          children: [
            _buildHeader(brandColor, customLogoUrl, foto, nome, email),
            _buildBusca(),
            Expanded(
              // Column (não ListView) para todos os itens existirem e a
              // rolagem até o item ativo funcionar.
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final secao in secoes) ...[
                      _buildSectionHeader(secao.titulo),
                      if (!_fechada(secao.titulo))
                        for (final no in secao.nos)
                          _renderNo(no, 0, no.cor ?? Colors.white70, uri),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            // Rodapé fixo: Configurações sempre à mão.
            const Divider(color: Colors.white12, height: 1),
            _drawerItem(config, config.cor!, uri),
          ],
        ),
      ),
    );
  }

  // ── Renderizador recursivo ─────────────────────────────────────────────────

  /// [corPai] é a cor herdada de quem não define a sua.
  Widget _renderNo(NavNode no, int depth, Color corPai, Uri uri) {
    final cor = no.cor ?? corPai;
    if (!no.isGrupo) {
      return depth == 0 ? _drawerItem(no, cor, uri) : _subItem(no, cor, uri);
    }

    final aberto = _abertos.contains(no.id);
    final filhos = [
      for (final f in no.filhos) _renderNo(f, depth + 1, cor, uri),
    ];

    if (depth == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _drawerAccordionHeader(no, cor, aberto, no.ativo(uri)),
          if (aberto)
            Padding(
              padding: const EdgeInsets.only(left: 20, top: 2, bottom: 4),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: cor.withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                  ),
                ),
                child: Column(children: filhos),
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _subAccordionHeader(no, cor, aberto),
        if (aberto)
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Column(children: filhos),
          ),
      ],
    );
  }

  // ── Cabeçalho e busca ──────────────────────────────────────────────────────

  Widget _buildHeader(
    Color brandColor,
    String? customLogoUrl,
    String? foto,
    String nome,
    String email,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            brandColor.withValues(alpha: 0.18),
            brandColor.withValues(alpha: 0.10),
            const Color(0xFF0F1118),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: const Border(bottom: BorderSide(color: Colors.white12)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  brandColor,
                  Color.lerp(brandColor, const Color(0xFF6366F1), 0.35) ??
                      brandColor,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.all(8),
            child: (customLogoUrl != null && customLogoUrl.isNotEmpty)
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: BrandLogoImage(
                      customLogoUrl,
                      fit: BoxFit.contain,
                      errorWidget: Image.asset(
                        'assets/icons/trident.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  )
                : foto != null && foto.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(foto, fit: BoxFit.cover),
                      )
                    : Image.asset(
                        'assets/icons/trident.png',
                        fit: BoxFit.contain,
                      ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  email.isNotEmpty ? email : 'TRIFORCE OS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.white54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBusca() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          Navigator.pop(context);
          showTriforceSearchDialog(context);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, size: 16, color: kAlnTextSec),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Buscar tela...',
                  style: TextStyle(fontSize: 12, color: kAlnTextSec),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'Ctrl K',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: kAlnTextSec,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    final fechada = _fechada(title);
    return InkWell(
      onTap: () => _alternarSecao(title),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white38,
                  letterSpacing: 1.1,
                ),
              ),
            ),
            Icon(
              fechada
                  ? Icons.keyboard_arrow_right_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: Colors.white38,
            ),
          ],
        ),
      ),
    );
  }

  // ── Itens ──────────────────────────────────────────────────────────────────

  /// Folha de nível 0.
  Widget _drawerItem(NavNode no, Color cor, Uri uri) {
    final isSelected = no.ativo(uri);
    final badge = no.badge;
    return ListTile(
      key: _chaveSeAtivo(isSelected),
      dense: true,
      visualDensity: const VisualDensity(vertical: -1),
      leading: Icon(no.icon, color: isSelected ? cor : Colors.white60, size: 20),
      title: Text(
        no.label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected ? cor : Colors.white,
          fontSize: 13,
        ),
      ),
      trailing: badge != null
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: cor.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: cor.withValues(alpha: 0.4)),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  color: cor,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          : null,
      selected: isSelected,
      selectedTileColor: cor.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      onTap: () => _abrir(no),
    );
  }

  /// Grupo de nível 0 (acordeão com chevron).
  ///
  /// Fechado: só expande (não fecha o drawer). Aberto: vai para a visão geral
  /// ([NavNode.rota]) ou, sem rota, recolhe.
  Widget _drawerAccordionHeader(
    NavNode no,
    Color cor,
    bool isExpanded,
    bool isActive,
  ) {
    final badge = no.badge;
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -1),
      leading: Icon(no.icon, color: isActive ? cor : Colors.white60, size: 20),
      title: Text(
        no.label,
        style: TextStyle(
          fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
          color: isActive ? cor : Colors.white,
          fontSize: 13,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              // Contagem informativa: neutra, para não competir com badges de ação.
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                badge,
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          if (no.id == 'op-plataformas' &&
              !isExpanded &&
              ref.watch(errorLogsUnreadProvider) > 0) ...[
            const SizedBox(width: 6),
            const UnreadDot(),
          ],
          const SizedBox(width: 4),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _alternarGrupo(no.id),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                isExpanded
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_right_rounded,
                size: 18,
                color: isActive ? cor : Colors.white38,
              ),
            ),
          ),
        ],
      ),
      selected: isActive,
      selectedTileColor: cor.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      onTap: () {
        if (!isExpanded) {
          _alternarGrupo(no.id);
        } else if (no.rota != null) {
          _abrir(no);
        } else {
          _alternarGrupo(no.id);
        }
      },
    );
  }

  /// Grupo de nível ≥ 1 (com logo do ecossistema, quando houver).
  Widget _subAccordionHeader(NavNode no, Color cor, bool isExpanded) {
    final ecosystem = no.ecosystem;
    final logos = ecosystem != null
        ? (ref.watch(ecosystemLogosProvider).asData?.value ?? const {})
        : const <String, String>{};
    final logoUrl = ecosystem != null ? logos[ecosystem] : null;
    // Só infras de IA são renomeáveis (Brand Studio › Marca).
    final customName = ecosystem != null && InfraWorkspaceConfig.all.any((c) => c.brandEcosystem == ecosystem)
        ? ref.watch(ecosystemNamesProvider).asData?.value[ecosystem]
        : null;
    // Grupos "<infra> App" mantêm o sufixo depois do nome personalizado.
    final sufixo = no.sufixo;
    final titulo = customName == null || customName.isEmpty
        ? no.label
        : (sufixo == null ? customName : '$customName $sufixo');
    final fallbackLeading = no.fallbackAsset != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Image.asset(
              no.fallbackAsset!,
              width: 17,
              height: 17,
              fit: BoxFit.contain,
            ),
          )
        : Icon(no.icon, color: cor, size: 17);
    final leading = (logoUrl != null && logoUrl.isNotEmpty)
        ? ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: BrandLogoImage(
              logoUrl,
              width: 17,
              height: 17,
              fit: BoxFit.contain,
              errorWidget: fallbackLeading,
            ),
          )
        : fallbackLeading;
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -1),
      leading: leading,
      title: Text(
        titulo,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cor),
      ),
      trailing: Icon(
        isExpanded
            ? Icons.keyboard_arrow_down_rounded
            : Icons.keyboard_arrow_right_rounded,
        size: 16,
        color: cor,
      ),
      onTap: () => _alternarGrupo(no.id),
    );
  }

  /// Folha de nível ≥ 1.
  Widget _subItem(NavNode no, Color cor, Uri uri) {
    final isSelected = no.ativo(uri);
    return ListTile(
      key: _chaveSeAtivo(isSelected),
      dense: true,
      visualDensity: const VisualDensity(vertical: -1),
      leading: Icon(no.icon, size: 16, color: isSelected ? cor : Colors.white54),
      title: Text(
        no.label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? cor : Colors.white70,
        ),
      ),
      trailing: ((no.rota?.endsWith('/logs-erros') ?? false) &&
                  ref.watch(errorLogsUnreadProvider) > 0) ||
              (no.id == 'op-atendimento' && ref.watch(atendimentoUnreadProvider) > 0)
          ? const UnreadDot()
          : null,
      selected: isSelected,
      selectedTileColor: cor.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      onTap: () => _abrir(no),
    );
  }
}
