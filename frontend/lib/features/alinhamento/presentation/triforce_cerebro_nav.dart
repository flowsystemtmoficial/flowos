import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../cerebro/data/cerebro_repository.dart' show fontesProvider;
import '../data/alinhamento_repository.dart' show zonaAlinhamentoProvider;
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show AlnRailFlyout, alnCurrentUri, navSaudeBarra;

const triforceCerebroLinks = <({String titulo, String rota, IconData icone})>[
  (
    titulo: 'Zona de Maestria',
    rota: '/cerebro/zona',
    icone: Icons.explore_outlined,
  ),
  (titulo: 'PCLR', rota: '/cerebro/pclr', icone: Icons.route_outlined),
  (titulo: 'Metas anuais', rota: '/cerebro/metas', icone: Icons.flag_outlined),
  (
    titulo: 'Importar',
    rota: '/cerebro/importar',
    icone: Icons.file_upload_outlined,
  ),
  (
    titulo: 'Acadêmico',
    rota: '/cerebro/academico',
    icone: Icons.school_outlined,
  ),
  (titulo: 'Camadas', rota: '/cerebro/camadas', icone: Icons.layers_outlined),
  (
    titulo: 'Mais ferramentas',
    rota: '/cerebro/mais',
    icone: Icons.grid_view_outlined,
  ),
  (
    titulo: 'Visão geral e notas',
    rota: '/alinhamento/cerebro',
    icone: Icons.psychology_outlined,
  ),
  (titulo: 'Cadernos', rota: '/cerebro/cadernos', icone: Icons.draw_outlined),
  (
    titulo: 'Mapas Mentais',
    rota: '/alinhamento/mapas-mentais',
    icone: Icons.account_tree_outlined,
  ),
  (
    titulo: 'Biblioteca de Livros',
    rota: '/cerebro/biblioteca',
    icone: Icons.menu_book_outlined,
  ),
  (
    titulo: 'Habilidades',
    rota: '/alinhamento/habilidades',
    icone: Icons.auto_awesome_outlined,
  ),
  (titulo: 'Cursos', rota: '/cerebro/cursos', icone: Icons.school_outlined),
  (
    titulo: 'Pesquisas',
    rota: '/cerebro/pesquisas',
    icone: Icons.search_rounded,
  ),
  (titulo: 'Estudos', rota: '/cerebro/estudos', icone: Icons.edit_note_rounded),
  (titulo: 'Ideias', rota: '/cerebro/ideias', icone: Icons.lightbulb_outline),
  (
    titulo: 'Hierarquia',
    rota: '/cerebro/hierarquia',
    icone: Icons.schema_outlined,
  ),
  (titulo: 'Conceitos', rota: '/cerebro/conceitos', icone: Icons.hub_outlined),
  (
    titulo: 'Aprendizado',
    rota: '/cerebro/aprendizado',
    icone: Icons.local_library_outlined,
  ),
  (
    titulo: 'Revisão espaçada',
    rota: '/cerebro/revisar',
    icone: Icons.replay_rounded,
  ),
  (
    titulo: 'Frases',
    rota: '/cerebro/frases',
    icone: Icons.format_quote_rounded,
  ),
  (titulo: 'Insights', rota: '/cerebro/insights', icone: Icons.bolt_outlined),
  (titulo: 'Sementes', rota: '/cerebro/sementes', icone: Icons.eco_outlined),
  (titulo: 'Tópicos', rota: '/cerebro/topicos', icone: Icons.tag_rounded),
  (
    titulo: 'E-mails',
    rota: '/cerebro/emails',
    icone: Icons.alternate_email_rounded,
  ),
  (titulo: 'Links', rota: '/cerebro/links', icone: Icons.link_rounded),
  (titulo: 'Fontes', rota: '/cerebro/fontes', icone: Icons.source_outlined),
];

bool _isCerebroLinkActive(String currentPath, String linkRota) {
  if (currentPath == linkRota) return true;
  if (currentPath.startsWith('$linkRota/')) return true;
  return false;
}

void abrirMenuCerebro(BuildContext context) {
  final currentPath = alnCurrentUri(context).path;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kAlnSurface,
    builder: (sheetContext) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height * .75,
        child: ListView(
          children: [
            const ListTile(title: Text('Segundo Cérebro')),
            for (final link in triforceCerebroLinks)
              Builder(
                builder: (context) {
                  final active = _isCerebroLinkActive(currentPath, link.rota);
                  return ListTile(
                    selected: active,
                    selectedTileColor: kAlnPrimary.withValues(alpha: 0.16),
                    leading: Icon(
                      link.icone,
                      color: active ? const Color(0xFFA78BFA) : kAlnTextSec,
                    ),
                    title: Text(
                      link.titulo,
                      style: alnText(
                        13,
                        weight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? Colors.white : kAlnTextSec,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      context.go(link.rota);
                    },
                  );
                },
              ),
          ],
        ),
      ),
    ),
  );
}

class TriforceCerebroNav extends ConsumerStatefulWidget {
  final bool recolhida;
  final bool selecionado;
  const TriforceCerebroNav({
    super.key,
    required this.recolhida,
    required this.selecionado,
  });

  @override
  ConsumerState<TriforceCerebroNav> createState() => _TriforceCerebroNavState();
}

class _TriforceCerebroNavState extends ConsumerState<TriforceCerebroNav> {
  bool? _expandedOverride;
  bool? _bancoDadosExpandedOverride;
  final GlobalKey _activeItemKey = GlobalKey();
  String? _lastFocusedPath;

  static const _bancoDadosRotas = {
    '/cerebro/biblioteca',
    '/cerebro/cursos',
    '/cerebro/fontes',
    '/cerebro/pesquisas',
  };

  void _focarItemAtivo(String currentPath) {
    if (_lastFocusedPath == currentPath) return;
    _lastFocusedPath = currentPath;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _activeItemKey.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.45,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentPath = alnCurrentUri(context).path;
    final zonaModulos =
        ref.watch(zonaAlinhamentoProvider).asData?.value.modulos ?? const [];
    final fontes = ref.watch(fontesProvider).asData?.value.fontes ?? const [];
    final novosYt = fontes.fold<int>(0, (s, f) => s + f.novosVideosYoutube);
    int? saudePara(String rota) {
      for (final m in zonaModulos) {
        if (m.rota == rota) return m.saude;
      }
      return null;
    }

    final hasActiveChild = triforceCerebroLinks.any(
      (link) => _isCerebroLinkActive(currentPath, link.rota),
    );
    final isParentActive =
        widget.selecionado ||
        hasActiveChild ||
        currentPath.startsWith('/cerebro');
    final isExpanded = _expandedOverride ?? isParentActive;
    final isBancoDadosActive = _bancoDadosRotas.any(
      (r) => _isCerebroLinkActive(currentPath, r),
    );
    final isBancoDadosExpanded =
        _bancoDadosExpandedOverride ?? isBancoDadosActive;
    if (isExpanded && hasActiveChild && !widget.recolhida) {
      _focarItemAtivo(currentPath);
    }

    Widget buildLinkItem(({String titulo, String rota, IconData icone}) link) {
      final isSelected = _isCerebroLinkActive(currentPath, link.rota);
      final saude = saudePara(link.rota);
      return Padding(
        key: isSelected ? _activeItemKey : null,
        padding: const EdgeInsets.only(left: 6, right: 6, top: 1, bottom: 1),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => context.go(link.rota),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected
                    ? kAlnPrimary.withValues(alpha: 0.16)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isSelected
                      ? kAlnPrimary.withValues(alpha: 0.45)
                      : Colors.transparent,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    link.icone,
                    size: 13.5,
                    color: isSelected ? const Color(0xFFA78BFA) : kAlnTextSec,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      link.titulo,
                      style: alnText(
                        11,
                        weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected ? Colors.white : kAlnTextSec,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                  if (link.rota == '/cerebro/fontes' && novosYt > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        '▶ $novosYt',
                        style: const TextStyle(
                          color: Color(0xFFFCA5A5),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                  if (saude != null) ...[
                    const SizedBox(width: 6),
                    navSaudeBarra(saude),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (widget.recolhida) {
      return AlnRailFlyout(
        title: 'Segundo Cérebro',
        trigger: IconButton(
          onPressed: () => abrirMenuCerebro(context),
          icon: Icon(
            Icons.psychology_outlined,
            color: isParentActive ? const Color(0xFFA78BFA) : kAlnTextSec,
          ),
        ),
        menu: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final link in triforceCerebroLinks) buildLinkItem(link),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(7),
              onTap: () {
                setState(() {
                  _expandedOverride = !isExpanded;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6.5,
                ),
                decoration: BoxDecoration(
                  color: isParentActive
                      ? kAlnPrimary.withValues(alpha: 0.16)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: isParentActive
                        ? kAlnPrimary.withValues(alpha: 0.45)
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.psychology_outlined,
                      size: 16,
                      color: isParentActive
                          ? const Color(0xFFA78BFA)
                          : kAlnTextSec,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Segundo Cérebro',
                        style: alnText(
                          11.5,
                          weight: isParentActive
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isParentActive ? Colors.white : kAlnTextSec,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.keyboard_arrow_right_rounded,
                      size: 16,
                      color: isParentActive
                          ? const Color(0xFFA78BFA)
                          : kAlnTextSec,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (isExpanded)
          Padding(
            padding: const EdgeInsets.only(left: 18.0, top: 2.0, bottom: 4.0),
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: kAlnPrimary.withValues(alpha: 0.25),
                    width: 1.5,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final link in triforceCerebroLinks)
                    if (!_bancoDadosRotas.contains(link.rota))
                      buildLinkItem(link),
                  Padding(
                    padding: const EdgeInsets.only(
                      left: 6,
                      right: 6,
                      top: 2,
                      bottom: 1,
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => setState(
                          () => _bancoDadosExpandedOverride =
                              !isBancoDadosExpanded,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: isBancoDadosActive
                                ? kAlnPrimary.withValues(alpha: 0.14)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.storage_rounded,
                                size: 13.5,
                                color: isBancoDadosActive
                                    ? const Color(0xFFA78BFA)
                                    : kAlnTextSec,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'Banco de Dados',
                                  style: alnText(
                                    11,
                                    weight: isBancoDadosActive
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isBancoDadosActive
                                        ? Colors.white
                                        : kAlnTextSec,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                              if (!isBancoDadosExpanded && novosYt > 0) ...[
                                Container(
                                  margin: const EdgeInsets.only(right: 4),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFFEF4444,
                                    ).withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    '▶ $novosYt',
                                    style: const TextStyle(
                                      color: Color(0xFFFCA5A5),
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                              Icon(
                                isBancoDadosExpanded
                                    ? Icons.keyboard_arrow_down_rounded
                                    : Icons.keyboard_arrow_right_rounded,
                                size: 15,
                                color: isBancoDadosActive
                                    ? const Color(0xFFA78BFA)
                                    : kAlnTextSec,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (isBancoDadosExpanded)
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final link in triforceCerebroLinks)
                            if (_bancoDadosRotas.contains(link.rota))
                              buildLinkItem(link),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
