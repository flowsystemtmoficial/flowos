import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/grillflow/data/grill_desktop_versions.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'infra_workspace_config.dart';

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

/// Versões do PDV (GrillFlow Desktop) publicadas para cada restaurante do Growth Restaurante.
///
/// O pacote continua sendo gerado no PC com `run.cmd pack -Slug <cliente> -Version x.y.z`;
/// aqui se sobe o resultado (pasta `releases\<cliente>`) para o feed. O app do restaurante
/// oferece a atualização na próxima vez que for aberto.
class InfraGrillVersionsScreen extends ConsumerStatefulWidget {
  const InfraGrillVersionsScreen({super.key});

  @override
  ConsumerState<InfraGrillVersionsScreen> createState() => _InfraGrillVersionsScreenState();
}

class _InfraGrillVersionsScreenState extends ConsumerState<InfraGrillVersionsScreen> {
  String? _uploadingSlug;

  void _refresh() {
    ref.invalidate(desktopFeedsProvider);
    ref.invalidate(grillOperationProvider);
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

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.system_update_alt_rounded, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Versões do PDV', style: alnText(18, weight: FontWeight.w800))),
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
              children: [
                Text(
                  'Gere o pacote no seu PC com  run.cmd pack -Slug <cliente> -Version x.y.z  e suba aqui os arquivos da pasta '
                  'releases\\<cliente> (o .nupkg e os manifestos RELEASES / releases.win.json / assets.win.json; o Setup.exe não). '
                  'O app do restaurante oferece a atualização quando for aberto — a versão nova precisa ser MAIOR que a instalada.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 14),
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
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    );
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

  const _VersionCard({required this.restaurant, required this.feed, required this.busy, required this.disabled, required this.onUpload});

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
          label: Text(busy ? 'Enviando…' : 'Subir versão', style: alnText(12, weight: FontWeight.w600)),
        ),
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
