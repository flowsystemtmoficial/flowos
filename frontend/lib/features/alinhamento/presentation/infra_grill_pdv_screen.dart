import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/grillflow/data/grill_desktop_versions.dart';
import 'package:flow_os/features/grillflow/data/grill_pdv_telemetry.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'alinhamento_theme.dart';
import 'app_perfil_card.dart';
import 'aln_page_widgets.dart';
import 'infra_workspace_config.dart';
import 'pdv/pdv_sections.dart';

const _kGreen = Color(0xFF10B981);
const _kRed = Color(0xFFEF4444);
const _kAmber = Color(0xFFF59E0B);
const _kGray = Color(0xFF94A3B8);

String _dateTime(DateTime? d) {
  if (d == null) return '—';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

String _mb(int bytes) => bytes <= 0 ? '—' : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

/// Growth Restaurante PDV: tela estratégica, em página única, do PDV (GrillFlow Desktop).
/// Saúde, versões em uso, erros e logs (telemetria dos PCs), distribuição de versões, adoção por
/// restaurante e changelog. As seções de telemetria degradam sozinhas se o servidor ainda não responder.
///
/// Na seção de distribuição, "Gerar nova versão" dispara a GitHub Action que compila o PDV e, se pedido, já publica o feed:
/// os PCs baixam em segundo plano e usam a versão nova na próxima abertura do app. Também dá para
/// subir à mão os arquivos de `releases\<cliente>` (gerados com `run.cmd pack`).
class InfraGrillPdvScreen extends ConsumerStatefulWidget {
  const InfraGrillPdvScreen({super.key});

  @override
  ConsumerState<InfraGrillPdvScreen> createState() => _InfraGrillPdvScreenState();
}

class _InfraGrillPdvScreenState extends ConsumerState<InfraGrillPdvScreen> {
  String? _uploadingSlug;
  String? _startingSlug;
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(desktopFeedsProvider);
    ref.invalidate(grillOperationProvider);
    ref.invalidate(desktopBuildsProvider);
    ref.invalidate(pdvOverviewProvider);
  }

  /// Enquanto há build rodando, consulta o GitHub a cada 15 s; ao terminar, recarrega as versões.
  void _onBuildsChanged(AsyncValue<DesktopBuildsInfo>? prev, AsyncValue<DesktopBuildsInfo> next) {
    final wasActive = prev?.valueOrNull?.hasActive ?? false;
    final nowActive = next.valueOrNull?.hasActive ?? false;
    if (nowActive && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 15), (_) => ref.invalidate(desktopBuildsProvider));
    } else if (!nowActive && _poll != null) {
      _poll!.cancel();
      _poll = null;
    }
    if (wasActive && !nowActive) {
      ref.invalidate(desktopFeedsProvider);
    } else {
      // Publicação concluída mais nova que a versão exibida (ex.: a tela foi aberta depois do build).
      final feeds = ref.read(desktopFeedsProvider).valueOrNull;
      final stale = feeds != null &&
          (next.valueOrNull?.runs ?? const <DesktopBuild>[]).any((b) =>
              b.publish && b.state == 'sucesso' && compareDesktopVersions(b.version, feeds[b.slug]?.version ?? '0.0.0') > 0);
      if (stale) ref.invalidate(desktopFeedsProvider);
    }
  }

  Future<void> _startBuild(GrillRestaurant r, DesktopFeed? feed, DesktopBuildsInfo builds) async {
    if (_startingSlug != null) return;
    final suggested = suggestNextDesktopVersion(
      published: feed?.version,
      recentBuilds: builds.runs.where((b) => b.slug == r.slug).map((b) => b.version),
    );
    final req = await showDialog<_BuildRequest>(
      context: context,
      builder: (_) => _BuildDialog(restaurant: r, current: feed?.version, suggested: suggested),
    );
    if (req == null || !mounted) return;

    setState(() => _startingSlug = r.slug);
    final messenger = ScaffoldMessenger.of(context);
    String? error;
    try {
      await ref.read(desktopReleasesApiProvider).startBuild(r.slug, req.version, publish: req.publish);
    } catch (e) {
      error = '$e'.replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _startingSlug = null);
    messenger.showSnackBar(SnackBar(
      backgroundColor: error == null ? null : _kRed,
      content: Text(error ??
          'Build da v${req.version} de ${r.displayName} iniciado${req.publish ? ' (publica sozinho ao terminar)' : ' (só gera os arquivos)'}. '
              'Acompanhe em "Builds recentes".'),
    ));
    if (error == null) {
      // O GitHub leva alguns segundos para listar a execução nova.
      await Future<void>.delayed(const Duration(seconds: 4));
      if (mounted) ref.invalidate(desktopBuildsProvider);
    }
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _upload(GrillRestaurant r, DesktopFeed? feed) async {
    if (_uploadingSlug != null) return;
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Escolha os arquivos de releases\\${r.slug}',
    );
    if (picked.isEmpty || !mounted) return;

    final byName = {for (final f in picked) f.name: f};
    final sizes = {for (final f in picked) f.name: await f.length()};
    if (!mounted) return;
    final plan = planDesktopUpload(slug: r.slug, fileNames: byName.keys.toList(), currentVersion: feed?.version);
    final go = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmDialog(restaurant: r, plan: plan, current: feed?.version, sizes: sizes),
    );
    if (go != true || !mounted) return;

    setState(() => _uploadingSlug = r.slug);
    final messenger = ScaffoldMessenger.of(context);
    final progress = ValueNotifier<String>('Preparando…');
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ProgressDialog(progress: progress),
    );
    String? error;
    try {
      final api = ref.read(desktopReleasesApiProvider);
      for (var i = 0; i < plan.order.length; i++) {
        final name = plan.order[i];
        progress.value = 'Enviando ${i + 1}/${plan.order.length}: $name (${_mb(sizes[name] ?? 0)})';
        await _withRetry(() async => api.uploadFile(r.slug, name, await byName[name]!.readAsBytes()));
      }
    } catch (e) {
      error = '$e'.replaceFirst('Exception: ', '');
    }
    if (mounted) Navigator.of(context, rootNavigator: true).pop();
    progress.dispose();
    if (mounted) setState(() => _uploadingSlug = null);
    _refresh();
    messenger.showSnackBar(SnackBar(
      backgroundColor: error == null ? null : _kRed,
      content: Text(error == null
          ? 'Versão ${plan.version} publicada para ${r.displayName}. Os PCs atualizam na próxima abertura do app.'
          : 'Falha ao publicar: $error. O feed pode ter ficado incompleto — envie de novo.'),
    ));
  }

  /// 3 tentativas: o upload de ~77 MB falha com facilidade em rede fraca.
  Future<void> _withRetry(Future<void> Function() action) async {
    for (var attempt = 1;; attempt++) {
      try {
        return await action();
      } catch (_) {
        if (attempt >= 3) rethrow;
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = InfraWorkspaceScope.of(context);
    final ops = ref.watch(grillOperationProvider);
    final feeds = ref.watch(desktopFeedsProvider);
    final buildsAsync = ref.watch(desktopBuildsProvider);
    ref.listen<AsyncValue<DesktopBuildsInfo>>(desktopBuildsProvider, _onBuildsChanged);
    final builds = buildsAsync.valueOrNull ?? const DesktopBuildsInfo();
    final overviewAsync = ref.watch(pdvOverviewProvider);
    final overview = overviewAsync.valueOrNull ?? const PdvOverview();

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.point_of_sale_rounded, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} PDV', style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [
          IconButton(tooltip: 'Atualizar', onPressed: _refresh, icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec)),
        ],
      ),
      body: ops.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Message('Não foi possível carregar os restaurantes.\n$e'),
        data: (op) => feeds.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => _Message('$e'.replaceFirst('Exception: ', '')),
          data: (map) => RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: () {
                final rows = buildPdvRows(restaurants: op.restaurants, feeds: map, overview: overview);
                final names = {for (final r in op.restaurants) r.slug: r.displayName};
                final latest = latestPdvVersion(map.values);
                final health = pdvHealth(rows: rows, overview: overview, builds: builds.runs);
                final updated = rows.where((r) => r.adoption == PdvAdoption.updated).length;
                final withVersion = rows.where((r) => r.adoption != PdvAdoption.noFeed).length;
                final telemetryDown = overviewAsync.hasError && !overviewAsync.hasValue;
                return <Widget>[
                  AppPerfilCard(infra: cfg.key, app: 'pdv'),
                  const SizedBox(height: 14),
                  PdvHealthStrip(health: health, kpis: [
                    PdvKpi('Versão atual', latest == null ? '—' : 'v$latest', hint: 'Maior versão publicada entre os restaurantes'),
                    PdvKpi('Restaurantes', '${op.restaurants.length}', hint: 'Organizações GrillFlow'),
                    PdvKpi('Atualizados', withVersion == 0 ? '—' : '$updated/$withVersion',
                        color: withVersion > 0 && updated == withVersion ? kPdvGreen : kPdvAmber,
                        hint: 'Restaurantes cujos PCs estão na versão publicada'),
                    PdvKpi('PCs online 24 h', '${overview.online24h}/${overview.devices.length}', hint: 'Abriram o PDV nas últimas 24 h'),
                    PdvKpi('Erros 24 h', '${overview.errors24h}', color: overview.errors24h > 0 ? kPdvRed : kPdvGreen),
                    PdvKpi('Builds com falha', '${builds.runs.where((b) => b.state == 'falhou').length}',
                        color: builds.runs.any((b) => b.state == 'falhou') ? kPdvRed : Colors.white,
                        hint: 'Entre os builds recentes'),
                    PdvKpi('Feeds quebrados', '${rows.where((r) => r.feed?.broken ?? false).length}',
                        color: rows.any((r) => r.feed?.broken ?? false) ? kPdvRed : Colors.white),
                  ]),
                  if (telemetryDown) ...[
                    const SizedBox(height: 14),
                    PdvCard(
                      title: 'Telemetria indisponível',
                      icon: Icons.cloud_off_rounded,
                      child: Text(
                        'Não foi possível carregar PCs e erros do PDV: ${'${overviewAsync.error}'.replaceFirst('Exception: ', '')}. '
                        'As demais seções seguem funcionando.',
                        style: alnText(12.5, color: kPdvAmber),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  PdvResponsiveRow(children: [
                    PdvAdoptionCard(overview: overview, rows: rows),
                    PdvErrorsChartCard(overview: overview),
                  ]),
                  const SizedBox(height: 14),
                  PdvTopErrorsCard(overview: overview),
                  const SizedBox(height: 14),
                  PdvLogsCard(overview: overview, restaurantNames: names),
                  const SizedBox(height: 14),
                  PdvRestaurantsCard(rows: rows),
                  const SizedBox(height: 14),
                  PdvChangelogCard(
                    entries: buildChangelog(map),
                    restaurantNames: names,
                    onOpenTasks: () => context.go(cfg.screenPath(InfraScreen.tarefas)),
                  ),
                  const SizedBox(height: 22),
                  Text('Versões e distribuição', style: alnText(15, weight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                    '"Gerar nova versão" compila o PDV na nuvem (GitHub Action). Com "publicar" ligado, ela já envia a versão e os PCs do '
                    'restaurante baixam em segundo plano e passam a usá-la na próxima abertura do app. A versão nova precisa ser MAIOR que a instalada. '
                    'Também dá para subir à mão os arquivos da pasta releases\\<cliente> (gerados com run.cmd pack).',
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 14),
                  ..._distribution(op, map, builds, buildsAsync),
                ];
              }(),
            ),
          ),
        ),
      ),
    );
  }

  /// Seção "Versões e distribuição": builds recentes e um cartão por restaurante (gerar, subir, instalador).
  List<Widget> _distribution(
      GrillOperation op, Map<String, DesktopFeed> map, DesktopBuildsInfo builds, AsyncValue<DesktopBuildsInfo> buildsAsync) {
    return [
                _BuildsPanel(
                  async: buildsAsync,
                  restaurants: {for (final r in op.restaurants) r.slug: r.displayName},
                  onOpen: _open,
                ),
                if (op.restaurants.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: Text('Nenhum restaurante cadastrado no GrillFlow ainda.', style: alnText(13, color: kAlnTextSec))),
                  ),
                for (final r in op.restaurants) ...[
                  _VersionCard(
                    restaurant: r,
                    feed: map[r.slug],
                    busy: _uploadingSlug == r.slug,
                    disabled: _uploadingSlug != null,
                    onUpload: () => _upload(r, map[r.slug]),
                    canBuild: builds.configured,
                    building: builds.isBuilding(r.slug),
                    starting: _startingSlug == r.slug,
                    onBuild: () => _startBuild(r, map[r.slug], builds),
                    onDownload: map[r.slug]?.installer == null
                        ? null
                        : () => launchUrl(ref.read(desktopReleasesApiProvider).installerUri(map[r.slug]!.installer!),
                            mode: LaunchMode.externalApplication),
                  ),
                  const SizedBox(height: 10),
                ],
    ];
  }
}

class _Message extends StatelessWidget {
  final String text;
  const _Message(this.text);

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(padding: const EdgeInsets.all(24), child: Text(text, style: alnText(13, color: Colors.redAccent))),
      );
}

class _VersionCard extends StatelessWidget {
  final GrillRestaurant restaurant;
  final DesktopFeed? feed;
  final bool busy;
  final bool disabled;
  final VoidCallback onUpload;
  final bool canBuild;
  final bool building;
  final bool starting;
  final VoidCallback onBuild;
  final VoidCallback? onDownload;

  const _VersionCard({
    required this.restaurant,
    required this.feed,
    required this.busy,
    required this.disabled,
    required this.onUpload,
    required this.canBuild,
    required this.building,
    required this.starting,
    required this.onBuild,
    required this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    final f = feed;
    final (label, color) = f == null || f.version == null
        ? ('Sem versão', _kGray)
        : f.broken
            ? ('Feed incompleto', _kRed)
            : ('v${f.version}', _kGreen);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(12), border: Border.all(color: kAlnBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(r.displayName, style: alnText(15, weight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
            child: Text(label, style: alnText(11.5, weight: FontWeight.w800, color: color)),
          ),
        ]),
        const SizedBox(height: 2),
        Text(r.slug, style: alnText(11.5, color: kAlnTextSec)),
        const SizedBox(height: 10),
        if (f == null || f.version == null)
          Text('Nada publicado: este restaurante ainda não recebe atualização automática.', style: alnText(12.5, color: kAlnTextSec))
        else
          Wrap(spacing: 18, runSpacing: 6, children: [
            _Stat('Publicada', _dateTime(f.publishedAt)),
            _Stat('Tamanho', _mb(f.bytes)),
            if (f.history.length > 1) _Stat('Anteriores', f.history.skip(1).map((h) => h.version).join(', ')),
          ]),
        if (f != null && f.broken)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(children: [
              const Icon(Icons.warning_amber_rounded, size: 15, color: _kAmber),
              const SizedBox(width: 6),
              Expanded(
                child: Text('O manifesto aponta para um pacote que não está no servidor (upload interrompido). '
                    'Envie a versão de novo, senão a atualização falha.', style: alnText(12, color: _kAmber)),
              ),
            ]),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Tooltip(
            message: canBuild
                ? 'Compila o PDV na nuvem (GitHub Action)'
                : 'O servidor não tem o token do GitHub (GITHUB_ACTIONS_TOKEN) para disparar builds',
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF6B00), visualDensity: VisualDensity.compact),
              onPressed: (!canBuild || building || starting || disabled) ? null : onBuild,
              icon: (building || starting)
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.rocket_launch_rounded, size: 16),
              label: Text(
                building ? 'Build em andamento…' : (starting ? 'Iniciando…' : 'Gerar nova versão'),
                style: alnText(12, weight: FontWeight.w700),
              ),
            ),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: kAlnBorder),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: disabled ? null : onUpload,
            icon: busy
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.upload_rounded, size: 16, color: Color(0xFFFF6B00)),
            label: Text(busy ? 'Enviando…' : 'Subir arquivos', style: alnText(12, weight: FontWeight.w600)),
          ),
          if (f?.installer case final inst?)
            Tooltip(
              message: '${inst.name} · ${_mb(inst.bytes)} · enviado em ${_dateTime(inst.publishedAt)}\n'
                  'Para instalar num PC novo. Quem já tem o PDV atualiza sozinho.',
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: kAlnBorder),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: onDownload,
                icon: const Icon(Icons.download_rounded, size: 16, color: _kGreen),
                label: Text('Baixar instalador v${inst.version}', style: alnText(12, weight: FontWeight.w600)),
              ),
            ),
        ]),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat(this.label, this.value);

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: alnText(13.5, weight: FontWeight.w700)),
        Text(label, style: alnText(11, color: kAlnTextSec)),
      ]);
}

class _ConfirmDialog extends StatelessWidget {
  final GrillRestaurant restaurant;
  final DesktopUploadPlan plan;
  final String? current;
  final Map<String, int> sizes;

  const _ConfirmDialog({required this.restaurant, required this.plan, required this.current, required this.sizes});

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text(plan.ok ? 'Publicar versão ${plan.version}?' : 'Arquivos inválidos', style: alnText(17, weight: FontWeight.w800)),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (plan.ok)
              Text('${r.displayName} (${r.slug}): ${current == null ? 'primeira versão publicada' : 'de $current para ${plan.version}'}.',
                  style: alnText(13)),
            for (final e in plan.errors) _Line(Icons.error_outline_rounded, _kRed, e),
            for (final w in plan.warnings) _Line(Icons.warning_amber_rounded, _kAmber, w),
            if (plan.ok) ...[
              const SizedBox(height: 10),
              Text('Arquivos, na ordem de envio:', style: alnText(12, color: kAlnTextSec)),
              for (final n in plan.order) Text('• $n  (${_mb(sizes[n] ?? 0)})', style: alnText(12)),
              const SizedBox(height: 10),
              Text('Os restaurantes com o app instalado atualizam na próxima vez que o abrirem.', style: alnText(12, color: kAlnTextSec)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(plan.ok ? 'Cancelar' : 'Fechar')),
        if (plan.ok)
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(plan.warnings.isEmpty ? 'Publicar' : 'Publicar mesmo assim'),
          ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _Line(this.icon, this.color, this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: alnText(12.5, color: color))),
        ]),
      );
}

class _ProgressDialog extends StatelessWidget {
  final ValueNotifier<String> progress;
  const _ProgressDialog({required this.progress});

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: kAlnSurface,
          content: ValueListenableBuilder<String>(
            valueListenable: progress,
            builder: (_, text, _) => Column(mainAxisSize: MainAxisSize.min, children: [
              const LinearProgressIndicator(),
              const SizedBox(height: 14),
              Text(text, style: alnText(13)),
              const SizedBox(height: 6),
              Text('Não feche esta tela até terminar.', style: alnText(11.5, color: kAlnTextSec)),
            ]),
          ),
        ),
      );
}

class _BuildRequest {
  final String version;
  final bool publish;
  const _BuildRequest(this.version, this.publish);
}

/// Pede a versão e se a Action já deve publicar. Publicar manda a versão para os PCs do cliente
/// sem passar por teste do Setup, por isso fica desligado até a pessoa ligar.
class _BuildDialog extends StatefulWidget {
  final GrillRestaurant restaurant;
  final String? current;
  final String suggested;
  const _BuildDialog({required this.restaurant, required this.current, required this.suggested});

  @override
  State<_BuildDialog> createState() => _BuildDialogState();
}

class _BuildDialogState extends State<_BuildDialog> {
  late final TextEditingController _version = TextEditingController(text: widget.suggested);
  bool _publish = false;

  @override
  void dispose() {
    _version.dispose();
    super.dispose();
  }

  String? get _error {
    final v = _version.text.trim();
    if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(v)) return 'Use o formato x.y.z (ex.: ${widget.suggested}).';
    final cur = widget.current;
    if (_publish && cur != null && compareDesktopVersions(v, cur) <= 0) {
      return 'Para publicar, a versão precisa ser maior que a publicada ($cur).';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final err = _error;
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text('Gerar nova versão do PDV', style: alnText(17, weight: FontWeight.w800)),
      content: SizedBox(
        width: 440,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${widget.restaurant.displayName} (${widget.restaurant.slug}) · publicada hoje: ${widget.current ?? 'nenhuma'}',
              style: alnText(12.5, color: kAlnTextSec)),
          const SizedBox(height: 14),
          TextField(
            controller: _version,
            onChanged: (_) => setState(() {}),
            style: alnText(14),
            decoration: InputDecoration(labelText: 'Versão', isDense: true, errorText: err),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _publish,
            onChanged: (v) => setState(() => _publish = v),
            title: Text('Publicar para os PCs do cliente ao terminar', style: alnText(13, weight: FontWeight.w600)),
            subtitle: Text(
              _publish
                  ? 'Os PCs com o PDV instalado baixam a versão em segundo plano e passam a usá-la na próxima abertura do app. Não há teste do Setup antes.'
                  : 'Só compila e deixa o Setup e os arquivos de atualização no GitHub (Actions), para você testar antes de publicar.',
              style: alnText(11.5, color: _publish ? _kAmber : kAlnTextSec),
            ),
          ),
          const SizedBox(height: 4),
          Text('O build leva alguns minutos. Acompanhe em "Builds recentes".', style: alnText(11.5, color: kAlnTextSec)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: err == null ? () => Navigator.pop(context, _BuildRequest(_version.text.trim(), _publish)) : null,
          child: Text(_publish ? 'Gerar e publicar' : 'Gerar'),
        ),
      ],
    );
  }
}

/// Últimos builds disparados pelo painel, com o andamento e o link para o GitHub.
class _BuildsPanel extends StatelessWidget {
  final AsyncValue<DesktopBuildsInfo> async;
  final Map<String, String> restaurants;
  final Future<void> Function(String url) onOpen;
  const _BuildsPanel({required this.async, required this.restaurants, required this.onOpen});

  static (String, Color) _state(String s) => switch (s) {
        'na_fila' => ('Na fila', _kGray),
        'rodando' => ('Compilando…', _kAmber),
        'sucesso' => ('Concluído', _kGreen),
        'cancelado' => ('Cancelado', _kGray),
        _ => ('Falhou', _kRed),
      };

  @override
  Widget build(BuildContext context) {
    final info = async.valueOrNull;
    Widget box(List<Widget> children) => Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(12), border: Border.all(color: kAlnBorder)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        );

    if (async.hasError && info == null) {
      return box([Text('Não foi possível consultar os builds: ${'${async.error}'.replaceFirst('Exception: ', '')}', style: alnText(12, color: _kAmber))]);
    }
    if (info == null) return const SizedBox.shrink();
    if (!info.configured) {
      return box([
        Text('Gerar versão pelo painel desligado: falta o token do GitHub no servidor (GITHUB_ACTIONS_TOKEN no .env da VPS).',
            style: alnText(12, color: _kAmber)),
      ]);
    }
    if (info.runs.isEmpty) return const SizedBox.shrink();

    return box([
      Text('Builds recentes', style: alnText(13, weight: FontWeight.w800)),
      const SizedBox(height: 8),
      for (final b in info.runs.take(6))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(
              child: Text(
                '${restaurants[b.slug] ?? b.slug} · v${b.version} · ${b.publish ? 'publica ao terminar' : 'só gera arquivos'} · ${_dateTime(b.createdAt)}',
                style: alnText(12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: _state(b.state).$2.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
              child: Text(_state(b.state).$1, style: alnText(11, weight: FontWeight.w800, color: _state(b.state).$2)),
            ),
            if (b.url != null)
              IconButton(
                tooltip: 'Abrir no GitHub',
                visualDensity: VisualDensity.compact,
                iconSize: 16,
                onPressed: () => onOpen(b.url!),
                icon: const Icon(Icons.open_in_new_rounded, color: kAlnTextSec),
              ),
          ]),
        ),
    ]);
  }
}
