import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../data/infra_competitors.dart';
import 'alinhamento_theme.dart';
import 'imob_ai_io_dialogs.dart';
import 'infra_image_clipboard.dart';

/// Ficha editável de um concorrente. Cada alteração é devolvida em [onChanged] e salva na hora.
class CompetitorDetail extends StatelessWidget {
  final Competitor competitor;
  final String Function(String id) imageUrl;
  final bool busy;

  /// Nomes (em minúsculas) já usados por outros concorrentes.
  final Set<String> otherNames;
  final void Function(Competitor Function(Competitor) change) onChanged;
  final VoidCallback onAddImages, onDelete;

  const CompetitorDetail({
    super.key,
    required this.competitor,
    required this.imageUrl,
    required this.busy,
    required this.otherNames,
    required this.onChanged,
    required this.onAddImages,
    required this.onDelete,
  });

  static Future<bool> _confirm(BuildContext context, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: kAlnSurface,
          content: Text(message, style: alnText(14)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB91C1C)),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remover'),
            ),
          ],
        ),
      ) ??
      false;

  static Future<void> _open(String url) async {
    final uri = Uri.tryParse(url.contains('://') ? url : 'https://$url');
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _editGeneral(BuildContext context) async {
    final c = competitor;
    final r = await showImobFieldsDialog(context, title: 'Editar ${c.nome}', fields: [
      ('Nome', c.nome, false),
      ('Site', c.site, false),
      ('Tipo', c.tipo, false),
      ('Força', c.forca, true),
      ('Fraqueza', c.fraqueza, true),
      ('Brecha para nós', c.brecha, true),
      ('O que copiar', c.copiar, true),
    ]);
    if (r == null || !context.mounted) return;
    if (r[0].isEmpty || otherNames.contains(r[0].toLowerCase())) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Informe um nome que ainda não esteja em uso.')));
      return;
    }
    onChanged((v) => v.copyWith(
        nome: r[0], site: r[1], tipo: r[2], forca: r[3], fraqueza: r[4], brecha: r[5], copiar: r[6]));
  }

  Future<void> _editChannels(BuildContext context) async {
    final c = competitor;
    final r = await showImobFieldsDialog(context, title: 'Canais e marketing', fields: [
      ('Instagram', c.instagram, false),
      ('Anúncios ativos', c.anuncios, true),
      ('Promessa / posicionamento', c.promessa, true),
      ('Como captam clientes', c.captacao, true),
    ]);
    if (r == null) return;
    onChanged((v) => v.copyWith(instagram: r[0], anuncios: r[1], promessa: r[2], captacao: r[3]));
  }

  Future<void> _editPlan(BuildContext context, [int? index]) async {
    final p = index == null ? const CompetitorPlan() : competitor.planos[index];
    final r = await showImobFieldsDialog(context, title: index == null ? 'Novo plano' : 'Editar plano', fields: [
      ('Plano', p.nome, false),
      ('Preço (ex.: R\$ 99/mês)', p.preco, false),
      ('Setup', p.setup, false),
      ('Contrato', p.contrato, false),
      ('O que inclui', p.inclui, true),
    ]);
    if (r == null || (r[0].isEmpty && r[1].isEmpty)) return;
    final plan = CompetitorPlan(nome: r[0], preco: r[1], setup: r[2], contrato: r[3], inclui: r[4]);
    onChanged((v) {
      final list = [...v.planos];
      index != null && index < list.length ? list[index] = plan : list.add(plan);
      return v.copyWith(planos: list);
    });
  }

  Future<void> _editComplaint(BuildContext context, [int? index]) async {
    final item = index == null ? const CompetitorComplaint() : competitor.reclamacoes[index];
    final r = await showImobFieldsDialog(context, title: index == null ? 'Nova reclamação' : 'Editar reclamação', fields: [
      ('O que o cliente reclama', item.texto, true),
      ('Fonte', item.fonte, false),
      ('Link', item.url, false),
    ]);
    if (r == null || r[0].isEmpty) return;
    final complaint = CompetitorComplaint(texto: r[0], fonte: r[1], url: r[2]);
    onChanged((v) {
      final list = [...v.reclamacoes];
      index != null && index < list.length ? list[index] = complaint : list.add(complaint);
      return v.copyWith(reclamacoes: list);
    });
  }

  Widget _section(String title, {required List<Widget> actions, required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(title, style: alnText(15, weight: FontWeight.w800)),
              Row(mainAxisSize: MainAxisSize.min, children: actions),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ]),
      );

  Widget _field(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label.toUpperCase(), style: alnText(9.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
          const SizedBox(height: 3),
          SelectableText(value.isEmpty ? '—' : value, style: alnText(13.5).copyWith(height: 1.45)),
        ]),
      );

  Widget _itemActions(VoidCallback onEdit, VoidCallback onRemove) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(tooltip: 'Editar', iconSize: 17, onPressed: busy ? null : onEdit, icon: const Icon(Icons.edit_outlined)),
        IconButton(
            tooltip: 'Remover', iconSize: 17, onPressed: busy ? null : onRemove, icon: const Icon(Icons.delete_outline)),
      ]);

  Widget _addButton(String label, VoidCallback onPressed) =>
      TextButton.icon(onPressed: busy ? null : onPressed, icon: const Icon(Icons.add_rounded, size: 18), label: Text(label));

  Widget _editButton(VoidCallback onPressed) => TextButton.icon(
      onPressed: busy ? null : onPressed, icon: const Icon(Icons.edit_outlined, size: 16), label: const Text('Editar'));

  @override
  Widget build(BuildContext context) {
    final c = competitor;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CheckboxListTile(
        value: c.mapeado,
        onChanged: busy ? null : (v) => onChanged((x) => x.copyWith(mapeado: v ?? false)),
        title: Text('Concorrente Mapeado', style: alnText(13.5, weight: FontWeight.w700)),
        activeColor: const Color(0xFF34D399),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
        dense: true,
      ),
      _section(
        'Prints do site',
        actions: [_addButton('Adicionar imagens', onAddImages)],
        child: c.images.isEmpty
            ? Text(
                kImageClipboardSupported
                    ? 'Cole um print com Ctrl+V ou envie os arquivos.'
                    : 'Envie os prints do site para guardar como referência.',
                style: alnText(13, color: kAlnTextSec),
              )
            : Wrap(spacing: 10, runSpacing: 10, children: [
                for (final image in c.images) _thumbnail(context, image),
              ]),
      ),
      _section(
        'Geral',
        actions: [
          if (c.site.isNotEmpty)
            TextButton.icon(
              onPressed: () => _open(c.site),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Abrir site'),
            ),
          _editButton(() => _editGeneral(context)),
        ],
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _field('Site', c.site),
          _field('Tipo', c.tipo),
          _field('Força', c.forca),
          _field('Fraqueza', c.fraqueza),
          _field('Brecha para nós', c.brecha),
          _field('O que copiar', c.copiar),
        ]),
      ),
      _section(
        'Planos e preços',
        actions: [_addButton('Plano', () => _editPlan(context))],
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (c.planos.isEmpty) Text('Nenhum plano anotado.', style: alnText(13, color: kAlnTextSec)),
          for (final (i, p) in c.planos.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text([p.nome, p.preco].where((e) => e.isNotEmpty).join(' · '),
                  style: alnText(14, weight: FontWeight.w700)),
              subtitle: Text(
                [
                  if (p.setup.isNotEmpty) 'Setup: ${p.setup}',
                  if (p.contrato.isNotEmpty) 'Contrato: ${p.contrato}',
                  if (p.inclui.isNotEmpty) p.inclui,
                ].join('\n'),
                style: alnText(12.5, color: kAlnTextSec),
              ),
              trailing: _itemActions(
                () => _editPlan(context, i),
                () async {
                  if (!await _confirm(context, 'Remover o plano "${p.nome.isEmpty ? p.preco : p.nome}"?')) return;
                  onChanged((v) => v.copyWith(planos: [for (final e in v.planos) if (e.nome != p.nome || e.preco != p.preco) e]));
                },
              ),
            ),
        ]),
      ),
      _section(
        'Canais e marketing',
        actions: [_editButton(() => _editChannels(context))],
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _field('Instagram', c.instagram),
          _field('Anúncios ativos', c.anuncios),
          _field('Promessa / posicionamento', c.promessa),
          _field('Como captam clientes', c.captacao),
        ]),
      ),
      _section(
        'Reclamações de clientes',
        actions: [_addButton('Reclamação', () => _editComplaint(context))],
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (c.reclamacoes.isEmpty) Text('Nenhuma reclamação anotada.', style: alnText(13, color: kAlnTextSec)),
          for (final (i, r) in c.reclamacoes.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(r.texto, style: alnText(13.5)),
              subtitle: r.fonte.isEmpty && r.url.isEmpty
                  ? null
                  : InkWell(
                      onTap: r.url.isEmpty ? null : () => _open(r.url),
                      child: Text(r.fonte.isEmpty ? r.url : r.fonte,
                          style: alnText(12, color: r.url.isEmpty ? kAlnTextSec : kImobAiColor)),
                    ),
              trailing: _itemActions(
                () => _editComplaint(context, i),
                () async {
                  if (!await _confirm(context, 'Remover esta reclamação?')) return;
                  onChanged((v) => v.copyWith(reclamacoes: [for (final e in v.reclamacoes) if (e.texto != r.texto) e]));
                },
              ),
            ),
        ]),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
          onPressed: busy
              ? null
              : () async {
                  if (await _confirm(context, 'Remover ${c.nome} e tudo que foi anotado sobre ele?')) onDelete();
                },
          icon: const Icon(Icons.delete_outline, size: 18),
          label: const Text('Remover concorrente'),
        ),
      ),
    ]);
  }

  Widget _thumbnail(BuildContext context, CompetitorImage image) => SizedBox(
        width: 220,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () => _view(context, image),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                imageUrl(image.id),
                height: 140,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, _, _) => const SizedBox(height: 140, child: Icon(Icons.broken_image_outlined)),
              ),
            ),
          ),
          if (image.legenda.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(image.legenda, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
            ),
        ]),
      );

  Future<void> _copy(BuildContext context, CompetitorImage image) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final response = await http.get(Uri.parse(imageUrl(image.id)));
      if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');
      // A área de transferência do navegador só aceita PNG.
      final codec = await ui.instantiateImageCodec(response.bodyBytes);
      final frame = await codec.getNextFrame();
      final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      await copyPngToClipboard(png!.buffer.asUint8List());
      messenger.showSnackBar(const SnackBar(content: Text('Imagem copiada.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Não foi possível copiar: $e. Use "Abrir".')));
    }
  }

  Future<void> _view(BuildContext context, CompetitorImage image) => showDialog<void>(
        context: context,
        builder: (dialog) => Dialog(
          backgroundColor: kAlnBackground,
          insetPadding: const EdgeInsets.all(16),
          clipBehavior: Clip.antiAlias,
          // Messenger próprio: os avisos aparecem por cima da imagem, não atrás do diálogo.
          child: ScaffoldMessenger(
              child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Column(children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Builder(builder: (inner) => Wrap(spacing: 4, alignment: WrapAlignment.end, children: [
                if (kImageClipboardSupported)
                  TextButton.icon(
                    onPressed: () => _copy(inner, image),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Copiar imagem'),
                  ),
                TextButton.icon(
                  onPressed: () => _open(imageUrl(image.id)),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Abrir'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final r = await showImobFieldsDialog(dialog,
                        title: 'Legenda', fields: [('O que copiar daqui', image.legenda, true)]);
                    if (r == null || !dialog.mounted) return;
                    Navigator.pop(dialog);
                    onChanged((v) => v.copyWith(images: [
                          for (final e in v.images) e.id == image.id ? CompetitorImage(id: e.id, legenda: r[0]) : e,
                        ]));
                  },
                  icon: const Icon(Icons.notes_rounded, size: 16),
                  label: const Text('Legenda'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    if (!await _confirm(dialog, 'Remover este print?') || !dialog.mounted) return;
                    Navigator.pop(dialog);
                    onChanged((v) => v.copyWith(images: [for (final e in v.images) if (e.id != image.id) e]));
                  },
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Remover'),
                ),
                IconButton(
                    tooltip: 'Fechar', onPressed: () => Navigator.pop(dialog), icon: const Icon(Icons.close_rounded)),
              ])),
            ),
            Expanded(child: InteractiveViewer(maxScale: 6, child: Center(child: Image.network(imageUrl(image.id))))),
            if (image.legenda.isNotEmpty)
              Padding(padding: const EdgeInsets.all(12), child: SelectableText(image.legenda, style: alnText(13))),
          ]),
          )),
        ),
      );
}
