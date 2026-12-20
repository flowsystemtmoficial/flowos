import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/alinhamento/data/infra_site_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'infra_workspace_config.dart';

/// Infraestrutura › Recursos › Site: editor do site público da infra (Growth Restaurante).
/// Salva rascunho, publica e abre o site. O site em `pagina/` lê só o conteúdo publicado.
class InfraSiteScreen extends ConsumerStatefulWidget {
  const InfraSiteScreen({super.key});

  @override
  ConsumerState<InfraSiteScreen> createState() => _InfraSiteScreenState();
}

class _InfraSiteScreenState extends ConsumerState<InfraSiteScreen> {
  Map<String, dynamic>? _content;
  Map<String, dynamic>? _published;
  DateTime? _publishedAt;
  bool _dirty = false;
  bool _busy = false;
  Object? _error;
  int _rev = 0; // muda a key dos campos quando o conteúdo é recarregado

  String get _infraKey => InfraWorkspaceScope.read(context).key;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _apply(InfraSiteState s) {
    _content = s.draft;
    _published = s.published;
    _publishedAt = s.publishedAt;
    _rev++;
  }

  Future<void> _load() async {
    try {
      final s = await ref.read(infraSiteApiProvider).load(_infraKey);
      if (!mounted) return;
      setState(() {
        _apply(s);
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _toast(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _run(Future<InfraSiteState> Function() op, String ok) async {
    setState(() => _busy = true);
    try {
      final s = await op();
      if (!mounted) return;
      setState(() {
        _published = s.published;
        _publishedAt = s.publishedAt;
        _dirty = false;
      });
      _toast(ok);
    } catch (e) {
      if (mounted) _toast('Não foi possível concluir: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() => _run(() => ref.read(infraSiteApiProvider).saveDraft(_infraKey, _content!), 'Rascunho salvo.');

  Future<void> _publish() => _run(() async {
        final api = ref.read(infraSiteApiProvider);
        await api.saveDraft(_infraKey, _content!);
        return api.publish(_infraKey);
      }, 'Site publicado.');

  void _edit(VoidCallback fn) => setState(() {
        fn();
        _dirty = true;
      });

  Map<String, dynamic> _obj(String k) => (_content![k] ??= <String, dynamic>{}) as Map<String, dynamic>;
  List<Map<String, dynamic>> _list(String k) {
    final raw = _content![k];
    final out = <Map<String, dynamic>>[
      if (raw is List) for (final e in raw) if (e is Map) Map<String, dynamic>.from(e),
    ];
    _content![k] = out;
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final cfg = InfraWorkspaceScope.of(context);
    final c = _content;
    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.language_rounded, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Site', style: alnText(18, weight: FontWeight.w800))),
        ]),
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    '$_error'.contains('429')
                        ? 'O servidor está com muitas requisições no momento.\nAguarde alguns segundos e tente de novo.'
                        : 'Não foi possível carregar o site.\n$_error',
                    textAlign: TextAlign.center,
                    style: alnText(13, color: Colors.redAccent),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() => _error = null);
                      _load();
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Tentar novamente'),
                  ),
                ]),
              ),
            )
          : c == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    _header(cfg),
                    const SizedBox(height: 12),
                    _section('Tema', Icons.palette_outlined, [
                      _field('Cor de destaque (hex)', _obj('theme'), 'accent', hint: '#FF6B00'),
                    ]),
                    _section('Hero', Icons.rocket_launch_rounded, [
                      _field('Chamada superior', _obj('hero'), 'eyebrow'),
                      _field('Título', _obj('hero'), 'title', lines: 2),
                      _field('Subtítulo', _obj('hero'), 'subtitle', lines: 3),
                      _field('Texto do botão', _obj('hero'), 'ctaLabel'),
                      _field('Link do botão', _obj('hero'), 'ctaUrl', hint: '#camadas ou https://…'),
                    ]),
                    _listSection('Métricas', Icons.speed_rounded, 'metrics', const {'value': 'Valor', 'label': 'Legenda'}),
                    _listSection('As 5 camadas', Icons.layers_rounded, 'layers', const {'title': 'Nome', 'text': 'Descrição'}, fixed: true),
                    _listSection('Aplicações e módulos', Icons.apps_rounded, 'modules', const {'title': 'Nome', 'text': 'Descrição'}),
                    _listSection('Depoimentos', Icons.format_quote_rounded, 'testimonials', const {'name': 'Nome', 'role': 'Cargo / restaurante', 'quote': 'Depoimento'}),
                    _listSection('Perguntas frequentes', Icons.help_outline_rounded, 'faq', const {'q': 'Pergunta', 'a': 'Resposta'}),
                    _section('Contato', Icons.chat_rounded, [
                      _field('WhatsApp (só números, com DDI)', _obj('contact'), 'whatsapp', hint: '5585999999999'),
                      _field('E-mail', _obj('contact'), 'email'),
                    ]),
                  ],
                ),
      bottomNavigationBar: c == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy || !_dirty ? null : _save,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Salvar rascunho'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: cfg.accent),
                      onPressed: _busy ? null : _publish,
                      icon: _busy
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.public_rounded),
                      label: const Text('Publicar'),
                    ),
                  ),
                ]),
              ),
            ),
    );
  }

  Widget _header(InfraWorkspaceConfig cfg) {
    final live = _published != null;
    final status = live
        ? (_dirty ? 'Publicado · com alterações não publicadas' : 'Publicado')
        : 'Ainda não publicado';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: kAlnBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(live ? Icons.check_circle_rounded : Icons.edit_note_rounded, color: live ? Colors.greenAccent : kAlnGold, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(status, style: alnText(13.5, weight: FontWeight.w700))),
        ]),
        const SizedBox(height: 6),
        SelectableText(kGrowthRestauranteSiteUrl, style: alnText(12.5, color: kAlnTextSec)),
        if (_publishedAt != null)
          Text('Última publicação: ${_publishedAt!.day.toString().padLeft(2, '0')}/${_publishedAt!.month.toString().padLeft(2, '0')}/${_publishedAt!.year}',
              style: alnText(11.5, color: kAlnTextSec)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          TextButton.icon(
            onPressed: () => launchUrl(Uri.parse(kGrowthRestauranteSiteUrl), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: const Text('Abrir site'),
          ),
          TextButton.icon(
            onPressed: () => launchUrl(Uri.parse('$kGrowthRestauranteSiteUrl/?preview=1'), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.visibility_outlined, size: 16),
            label: const Text('Ver rascunho'),
          ),
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(const ClipboardData(text: kGrowthRestauranteSiteUrl));
              _toast('Link copiado.');
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copiar link'),
          ),
        ]),
      ]),
    );
  }

  Widget _section(String title, IconData icon, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: kAlnBorder)),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            leading: Icon(icon, color: kAlnTextSec, size: 20),
            title: Text(title, style: alnText(14, weight: FontWeight.w700)),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: children,
          ),
        ),
      );

  Widget _field(String label, Map<String, dynamic> target, String key, {int lines = 1, String? hint}) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: TextFormField(
          key: ValueKey('$_rev-$label-${identityHashCode(target)}'),
          initialValue: '${target[key] ?? ''}',
          minLines: 1,
          maxLines: lines + 2,
          style: alnText(13.5),
          decoration: InputDecoration(labelText: label, hintText: hint, isDense: true, border: const OutlineInputBorder()),
          onChanged: (v) => _edit(() => target[key] = v),
        ),
      );

  /// Lista editável de itens com os campos de [fields] (chave → rótulo). `fixed`: sem adicionar/remover.
  Widget _listSection(String title, IconData icon, String key, Map<String, String> fields, {bool fixed = false}) {
    final items = _list(key);
    return _section('$title (${items.length})', icon, [
      for (var i = 0; i < items.length; i++)
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
          decoration: BoxDecoration(color: kAlnSurfaceAlt, borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            if (!fixed)
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Remover',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _edit(() {
                    items.removeAt(i);
                    _rev++;
                  }),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: kAlnTextSec),
                ),
              ),
            for (final f in fields.entries) _field(f.value, items[i], f.key, lines: f.key == 'text' || f.key == 'a' || f.key == 'quote' ? 3 : 1),
          ]),
        ),
      if (!fixed)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _edit(() => items.add({for (final k in fields.keys) k: ''})),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Adicionar'),
          ),
        ),
    ]);
  }
}
