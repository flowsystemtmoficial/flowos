import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/config/imob_infra_mode.dart';
import '../../cerebro/data/cerebro_repository.dart' show fontesProvider;
import '../data/alinhamento_repository.dart';
import '../data/spotify_repository.dart';
import '../data/triforce_build_watcher.dart';
import '../data/triforce_push.dart';
import '../../../core/utils/web_utils.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show alnCurrentUri, alnNavFechadaProvider;
import 'spotify_player_dialog.dart';
import 'triforce_cerebro_nav.dart';
import 'triforce_search_dialog.dart';

class TriforceAccountActions extends ConsumerWidget {
  final bool compacto;
  const TriforceAccountActions({super.key, this.compacto = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfil = ref.watch(perfilProvider).asData?.value;
    final email = perfil?['email'] as String? ?? '';
    final nome = perfil?['nome'] as String? ?? email.split('@').first;
    final foto = perfil?['fotoUrl'] as String?;
    final lembretesAsync = ref.watch(lembretesProvider);
    final lembretes =
        lembretesAsync.asData?.value ??
        const <Map<String, dynamic>>[];
    ref.watch(triforcePushProvider);
    final spotifyConnected = ref.watch(spotifyStatusProvider).asData?.value.connected == true;
    final buildNotices = ref.watch(buildWatcherProvider).notices;
    final totalNotif = lembretes.length + buildNotices.length;
    // Número no ícone do PWA (só depois de carregar, para não apagar o que o push pôs).
    if (lembretesAsync.hasValue) setAppBadge(totalNotif);

    // Toast quando um build termina (o som/notificação do navegador vêm do vigia).
    ref.listen(buildWatcherProvider, (_, next) {
      if (next.pendingToast == null) return;
      final n = ref.read(buildWatcherProvider.notifier).takeToast();
      if (n == null || !context.mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          backgroundColor: n.ok ? const Color(0xFF10B981) : const Color(0xFFEF4444),
          duration: const Duration(seconds: 8),
          content: Text(n.titulo, style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
          action: SnackBarAction(
            label: 'ABRIR',
            textColor: Colors.white,
            onPressed: () => context.go(n.route),
          ),
        ),
      );
    });

    final soInfra = isImobInfraOnlyOf(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!soInfra) IconButton(
          tooltip: 'Spotify Connect',
          visualDensity: VisualDensity.compact,
          icon: Icon(
            Icons.graphic_eq_rounded,
            size: 19,
            color: spotifyConnected ? const Color(0xFF1DB954) : Colors.white54,
          ),
          onPressed: () => abrirSpotifyPlayer(context),
        ),
        if (!soInfra) IconButton(
          tooltip: 'Notificações',
          visualDensity: VisualDensity.compact,
          icon: Badge(
            isLabelVisible: totalNotif > 0,
            backgroundColor: const Color(0xFFEF4444),
            label: Text('$totalNotif'),
            child: const Icon(Icons.notifications_outlined, size: 19, color: Colors.white70),
          ),
          onPressed: () => _abrirCentralNotificacoes(context),
        ),
        const SizedBox(width: 4),
        PopupMenuButton<String>(
          tooltip: 'Minha conta',
          offset: const Offset(0, 8),
          elevation: 12,
          constraints: const BoxConstraints(minWidth: 240, maxWidth: 320),
          color: kAlnSurface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: kAlnBorder),
          ),
          onSelected: (value) {
            if (value == 'config') {
              context.push('/alinhamento/configuracoes');
            } else if (value == 'logout') {
              ref.read(authStateProvider.notifier).logout();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem<String>(
              enabled: false,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: kAlnPrimary,
                    foregroundImage: foto == null ? null : NetworkImage(foto),
                    child: Text(
                      nome.isEmpty ? 'T' : nome[0].toUpperCase(),
                      style: alnText(12, weight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          nome.isEmpty ? 'Minha conta' : nome,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: alnText(13, weight: FontWeight.w700, color: Colors.white),
                        ),
                        if (email.isNotEmpty)
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: alnText(11, color: kAlnTextSec),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const PopupMenuDivider(height: 1),
            if (!soInfra) PopupMenuItem<String>(
              value: 'config',
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.tune_rounded, size: 17, color: kAlnPrimary),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Minha conta e configurações',
                      overflow: TextOverflow.ellipsis,
                      style: alnText(12.5, weight: FontWeight.w500, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            if (!soInfra) const PopupMenuDivider(height: 1),
            PopupMenuItem<String>(
              value: 'logout',
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.logout_rounded, size: 17, color: Color(0xFFF87171)),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Sair',
                      overflow: TextOverflow.ellipsis,
                      style: alnText(
                        12.5,
                        weight: FontWeight.w600,
                        color: const Color(0xFFF87171),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: kAlnPrimary,
                  foregroundImage: foto == null ? null : NetworkImage(foto),
                  child: Text(
                    nome.isEmpty ? 'T' : nome[0].toUpperCase(),
                    style: alnText(10.5, weight: FontWeight.w800),
                  ),
                ),
                if (!compacto) ...[
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Text(
                      nome.isEmpty ? 'Minha conta' : nome,
                      overflow: TextOverflow.ellipsis,
                      style: alnText(11.5, weight: FontWeight.w500, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: Colors.white70),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class TriforceHeader extends ConsumerWidget {
  const TriforceHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = alnCurrentUri(context).path;
    final destino = triforceCerebroLinks
        .where((e) => e.rota == path)
        .firstOrNull;
    final width = MediaQuery.sizeOf(context).width;
    final compacto = width < 600;
    final isDesktop = width >= 800;
    final navFechada = isDesktop && ref.watch(alnNavFechadaProvider);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            showTriforceSearchDialog(context),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            showTriforceSearchDialog(context),
      },
      child: Container(
        height: 44,
        padding: EdgeInsets.symmetric(horizontal: compacto ? 12 : 18),
        decoration: BoxDecoration(
          color: kAlnSurface.withValues(alpha: .96),
          border: const Border(bottom: BorderSide(color: kAlnBorder)),
        ),
        child: Row(
          children: [
            if (navFechada)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: IconButton(
                  icon: const Icon(Icons.menu_rounded, size: 20, color: Colors.white),
                  tooltip: 'Abrir menu',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => ref.read(alnNavFechadaProvider.notifier).abrir(),
                ),
              ),
            if (!isDesktop)
              Builder(
                builder: (ctx) {
                  if (Scaffold.maybeOf(ctx)?.hasDrawer == true) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: IconButton(
                        icon: const Icon(Icons.menu, size: 20, color: Colors.white),
                        tooltip: 'Menu',
                        onPressed: () => Scaffold.of(ctx).openDrawer(),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            Expanded(
              child: Text(
                isImobInfraOnlyOf(context)
                    ? 'ImobGrowth'
                    : destino == null
                        ? 'Triforce'
                        : 'Aprender / ${destino.titulo}',
                overflow: TextOverflow.ellipsis,
                style: alnText(12, color: kAlnTextSec),
              ),
            ),
            TriforceAccountActions(compacto: compacto),
          ],
        ),
      ),
    );
  }
}

class TriforceAppBar extends StatelessWidget implements PreferredSizeWidget {
  final PreferredSizeWidget? toolbar;
  const TriforceAppBar({super.key, this.toolbar});

  @override
  Size get preferredSize =>
      Size.fromHeight(48 + (toolbar?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    return Material(
      color: kAlnBackground,
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TriforceHeader(),
            if (toolbar != null)
              SizedBox(
                height: toolbar!.preferredSize.height,
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: toolbar!,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

void _abrirCentralNotificacoes(BuildContext context) {
  final isWide = MediaQuery.sizeOf(context).width >= 680;
  if (isWide) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540, maxHeight: 620),
          child: _CentralNotificacoesSheet(parentContext: context),
        ),
      ),
    );
  } else {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.82),
        child: _CentralNotificacoesSheet(parentContext: context, bottomSheet: true),
      ),
    );
  }
}

class _CentralNotificacoesSheet extends ConsumerStatefulWidget {
  final BuildContext parentContext;
  final bool bottomSheet;
  const _CentralNotificacoesSheet({required this.parentContext, this.bottomSheet = false});

  @override
  ConsumerState<_CentralNotificacoesSheet> createState() => _CentralNotificacoesSheetState();
}

class _CentralNotificacoesSheetState extends ConsumerState<_CentralNotificacoesSheet> {
  String _filtro = 'todas';
  bool _marcando = false;

  Future<void> _marcarVistas(List<String> chaves) async {
    if (chaves.isEmpty || _marcando) return;
    final buildKeys = chaves.where((c) => c.startsWith('build:')).toList();
    if (buildKeys.isNotEmpty) ref.read(buildWatcherProvider.notifier).dismiss(buildKeys);
    chaves = chaves.where((c) => !c.startsWith('build:')).toList();
    if (chaves.isEmpty) return;
    setState(() => _marcando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).marcarLembreteVisto(chaves: chaves);
      ref.invalidate(lembretesProvider);
      if (chaves.any((c) => c.startsWith('yt:'))) {
        ref.invalidate(fontesProvider);
      }
    } finally {
      if (mounted) setState(() => _marcando = false);
    }
  }

  Color _corTipo(String tipo, [bool ok = true]) => switch (tipo) {
    'build' => ok ? const Color(0xFF10B981) : const Color(0xFFEF4444),
    'youtube' => const Color(0xFFEF4444),
    'sequencia' => const Color(0xFFF59E0B),
    'capsula' => const Color(0xFF38BDF8),
    _ => kAlnPrimary,
  };

  String _tagTipo(String tipo) => switch (tipo) {
    'build' => 'Build',
    'youtube' => 'YouTube',
    'sequencia' => 'Hábito',
    'dia' => 'Hoje',
    'semana' => 'Semana',
    'mes' => 'Mês',
    'trimestre' => 'Trimestre',
    'ano' => 'Ano',
    'capsula' => 'Cápsula',
    'mapeamento' => 'Mapeamento',
    _ => 'Lembrete',
  };

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(lembretesProvider);
    final items = [
      for (final n in ref.watch(buildWatcherProvider).notices) n.toItem(),
      ...(async.asData?.value ?? const <Map<String, dynamic>>[]),
    ];
    final ytCount = items.where((x) => x['tipo'] == 'youtube').length;
    final rotinaCount = items.length - ytCount;

    final filtrados = switch (_filtro) {
      'youtube' => items.where((x) => x['tipo'] == 'youtube').toList(),
      'rotina' => items.where((x) => x['tipo'] != 'youtube').toList(),
      _ => items,
    };

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF10121A),
        borderRadius: widget.bottomSheet
            ? const BorderRadius.vertical(top: Radius.circular(22))
            : BorderRadius.circular(20),
        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(color: kAlnPrimary.withValues(alpha: 0.16), blurRadius: 32, offset: const Offset(0, 12)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 14),
            decoration: BoxDecoration(
              borderRadius: widget.bottomSheet
                  ? const BorderRadius.vertical(top: Radius.circular(21))
                  : const BorderRadius.vertical(top: Radius.circular(19)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  kAlnPrimary.withValues(alpha: 0.2),
                  const Color(0xFF131622),
                  const Color(0xFFEF4444).withValues(alpha: 0.08),
                ],
              ),
              border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: kAlnPrimary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.45)),
                      ),
                      child: const Icon(Icons.notifications_active_rounded, color: Color(0xFFC4B5FD), size: 19),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Central de Notificações', style: alnText(15.5, weight: FontWeight.w800, color: Colors.white)),
                          const SizedBox(height: 2),
                          Text(
                            items.isEmpty ? 'Tudo em dia' : '${items.length} pendente${items.length > 1 ? 's' : ''} · clique para abrir',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                    if (filtrados.isNotEmpty)
                      TextButton.icon(
                        onPressed: _marcando
                            ? null
                            : () => _marcarVistas([
                                for (final x in filtrados)
                                  if ('${x['chave'] ?? ''}'.isNotEmpty) '${x['chave']}',
                              ]),
                        icon: const Icon(Icons.done_all_rounded, size: 16, color: Color(0xFFC4B5FD)),
                        label: Text('Marcar todas', style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFFC4B5FD))),
                      ),
                    IconButton(
                      tooltip: 'Atualizar',
                      onPressed: () => ref.invalidate(lembretesProvider),
                      icon: async.isRefreshing
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: kAlnPrimary))
                          : const Icon(Icons.refresh_rounded, color: Colors.white70, size: 19),
                    ),
                    IconButton(
                      tooltip: 'Fechar',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                    ),
                  ],
                ),
                const _AvisosNesteComputador(),
                if (items.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _NotifChip(
                          label: 'Todas (${items.length})',
                          selected: _filtro == 'todas',
                          color: kAlnPrimary,
                          onTap: () => setState(() => _filtro = 'todas'),
                        ),
                        if (ytCount > 0) ...[
                          const SizedBox(width: 8),
                          _NotifChip(
                            label: '▶ YouTube ($ytCount)',
                            selected: _filtro == 'youtube',
                            color: const Color(0xFFEF4444),
                            onTap: () => setState(() => _filtro = 'youtube'),
                          ),
                        ],
                        if (rotinaCount > 0) ...[
                          const SizedBox(width: 8),
                          _NotifChip(
                            label: 'Rotina & Metas ($rotinaCount)',
                            selected: _filtro == 'rotina',
                            color: const Color(0xFF38BDF8),
                            onTap: () => setState(() => _filtro = 'rotina'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Flexible(
            child: filtrados.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.greenAccent.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.35)),
                          ),
                          child: const Icon(Icons.done_all_rounded, color: Colors.greenAccent, size: 26),
                        ),
                        const SizedBox(height: 12),
                        Text('Nenhuma notificação pendente', style: alnText(14.5, weight: FontWeight.w700, color: Colors.white)),
                        const SizedBox(height: 4),
                        Text(
                          'Novos vídeos do YouTube e lembretes da sua rotina aparecerão aqui.',
                          textAlign: TextAlign.center,
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    shrinkWrap: true,
                    itemCount: filtrados.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final l = filtrados[i];
                      final tipo = '${l['tipo'] ?? ''}';
                      final cor = _corTipo(tipo, l['ok'] != false);
                      final emoji = '${l['emoji'] ?? '🔔'}';
                      final titulo = '${l['titulo'] ?? l['mensagem'] ?? 'Lembrete'}';
                      final texto = '${l['texto'] ?? ''}';
                      final rota = '${l['rota'] ?? ''}';
                      final chave = '${l['chave'] ?? ''}';
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: rota.isEmpty
                              ? null
                              : () {
                                  Navigator.of(context).pop();
                                  widget.parentContext.go(rota);
                                },
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF161925),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: cor.withValues(alpha: 0.28)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: cor.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: cor.withValues(alpha: 0.4)),
                                  ),
                                  child: Center(child: Text(emoji, style: const TextStyle(fontSize: 17))),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: cor.withValues(alpha: 0.18),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          _tagTipo(tipo),
                                          style: alnText(9.5, weight: FontWeight.w800, color: Colors.white),
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        titulo,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
                                      ),
                                      if (texto.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          texto,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: alnText(12, color: Colors.white70),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (chave.isNotEmpty)
                                  IconButton(
                                    tooltip: 'Marcar como vista',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: _marcando ? null : () => _marcarVistas([chave]),
                                    icon: const Icon(Icons.check_circle_outline_rounded, size: 18, color: Colors.white60),
                                  ),
                                if (rota.isNotEmpty) ...[
                                  const SizedBox(width: 2),
                                  const Padding(
                                    padding: EdgeInsets.only(top: 10),
                                    child: Icon(Icons.arrow_forward_ios_rounded, size: 13, color: kAlnTextSec),
                                  ),
                                ],
                              ],
                            ),
                          ),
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

class _NotifChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  const _NotifChip({required this.label, required this.selected, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.22) : Colors.black.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? color : Colors.white.withValues(alpha: 0.1)),
        ),
        child: Text(
          label,
          style: alnText(11.5, weight: FontWeight.w700, color: selected ? Colors.white : kAlnTextSec),
        ),
      ),
    );
  }
}

/// Liga ou desliga os avisos (Web Push) neste navegador.
class _AvisosNesteComputador extends ConsumerStatefulWidget {
  const _AvisosNesteComputador();

  @override
  ConsumerState<_AvisosNesteComputador> createState() => _AvisosNesteComputadorState();
}

class _AvisosNesteComputadorState extends ConsumerState<_AvisosNesteComputador> {
  String _status = 'unsupported';
  String? _erro;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final status = await webPushStatus();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _alternar() async {
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    final repo = ref.read(alinhamentoRepositoryProvider);
    String? erro;
    if (_status == 'on') {
      await desativarAvisos(repo);
    } else {
      erro = await ativarAvisos(repo);
    }
    if (!mounted) return;
    await _carregar();
    if (mounted) {
      setState(() {
        _ocupado = false;
        _erro = erro;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_status == 'unsupported') return const SizedBox.shrink();
    final ligado = _status == 'on';
    final aviso = _erro ??
        (_status == 'denied' ? 'Notificações bloqueadas nas configurações do site.' : null);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_status != 'denied')
            TextButton.icon(
              onPressed: _ocupado ? null : _alternar,
              icon: Icon(
                ligado ? Icons.notifications_off_outlined : Icons.add_alert_rounded,
                size: 16,
                color: const Color(0xFFC4B5FD),
              ),
              label: Text(
                ligado ? 'Desativar avisos neste computador' : 'Ativar avisos neste computador',
                style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFFC4B5FD)),
              ),
            ),
          if (aviso != null) Text(aviso, style: alnText(11, color: const Color(0xFFF87171))),
        ],
      ),
    );
  }
}
