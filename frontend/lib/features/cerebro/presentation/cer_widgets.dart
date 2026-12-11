import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../alinhamento/data/alinhamento_repository.dart';
import '../data/conhecimento.dart';
import 'cerebro_theme.dart';

const cerTxt = TextStyle(color: Colors.white, fontSize: 14);

InputDecoration cerDec(String label, {String? hint}) => InputDecoration(
  labelText: label,
  hintText: hint,
  labelStyle: const TextStyle(color: kCerTextSec),
  hintStyle: TextStyle(color: kCerTextSec.withValues(alpha: 0.6), fontSize: 13),
  filled: true,
  fillColor: kCerSurface,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: kCerBorder),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: kCerBorder),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: kCerPrimary),
  ),
);

Widget cerSecao(String t) => Padding(
  padding: const EdgeInsets.only(top: 20, bottom: 8),
  child: Text(
    t.toUpperCase(),
    style: const TextStyle(color: kCerPrimary, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2),
  ),
);

String emojiHab(String? tipo) => tipo == 'soft' ? '💛' : (tipo == 'hard' ? '🛠️' : '🧠');

/// Abre o tópico (cadastrado ou só pelo nome).
void abrirTopico(BuildContext context, String nome) =>
    context.push(Uri(path: '/cerebro/topico', queryParameters: {'nome': nome}).toString());

/// Tags de tópico tocáveis (levam à página do tópico).
class TopicosTocaveis extends StatelessWidget {
  final List<String> topicos;
  const TopicosTocaveis({super.key, required this.topicos});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final t in topicos)
        ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: const Icon(Icons.tag_rounded, size: 14, color: kCerPrimary),
          label: Text(t, style: const TextStyle(fontSize: 12)),
          onPressed: () => abrirTopico(context, t),
        ),
    ],
  );
}

/// Seleção múltipla das Habilidades Valiosas do Triforce.
class HabilidadesSelector extends StatelessWidget {
  final List<HabRef> opcoes;
  final Set<String> selecionadas;
  final VoidCallback onChanged;
  const HabilidadesSelector({super.key, required this.opcoes, required this.selecionadas, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    if (opcoes.isEmpty) {
      return const Text(
        'Nenhuma habilidade cadastrada no Triforce ainda.',
        style: TextStyle(color: kCerTextSec, fontSize: 13),
      );
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final h in opcoes)
          FilterChip(
            selected: selecionadas.contains(h.id),
            onSelected: (s) {
              s ? selecionadas.add(h.id) : selecionadas.remove(h.id);
              onChanged();
            },
            label: Text('${emojiHab(h.tipo)} ${h.nome}'),
          ),
      ],
    );
  }
}

/// Lista editável de frases.
class FrasesEditor extends StatefulWidget {
  final List<TextEditingController> controllers;
  const FrasesEditor({super.key, required this.controllers});

  @override
  State<FrasesEditor> createState() => _FrasesEditorState();
}

class _FrasesEditorState extends State<FrasesEditor> {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < widget.controllers.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: widget.controllers[i],
                  minLines: 1,
                  maxLines: 4,
                  style: cerTxt,
                  decoration: cerDec('Frase ${i + 1}', hint: '"…"'),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18, color: kCerTextSec),
                onPressed: () => setState(() => widget.controllers.removeAt(i).dispose()),
              ),
            ],
          ),
        ),
      TextButton.icon(
        icon: const Icon(Icons.format_quote_rounded),
        label: const Text('Adicionar frase'),
        onPressed: () => setState(() => widget.controllers.add(TextEditingController())),
      ),
    ],
  );
}

/// Editor de tópicos (tags) com sugestões.
class TopicosEditor extends StatefulWidget {
  final List<String> topicos;
  final List<String> sugestoes;
  const TopicosEditor({super.key, required this.topicos, this.sugestoes = const []});

  @override
  State<TopicosEditor> createState() => _TopicosEditorState();
}

class _TopicosEditorState extends State<TopicosEditor> {
  final _novo = TextEditingController();

  @override
  void dispose() {
    _novo.dispose();
    super.dispose();
  }

  void _add(String t) {
    final v = t.trim();
    if (v.isEmpty || widget.topicos.any((x) => x.toLowerCase() == v.toLowerCase())) return;
    setState(() => widget.topicos.add(v));
    _novo.clear();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: TextField(controller: _novo, style: cerTxt, decoration: cerDec('Novo tópico'), onSubmitted: _add),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_rounded, color: kCerPrimary),
            onPressed: () => _add(_novo.text),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final t in widget.topicos)
            InputChip(label: Text(t), onDeleted: () => setState(() => widget.topicos.remove(t))),
          for (final t in widget.sugestoes.where((t) => !widget.topicos.contains(t)).take(10))
            ActionChip(
              avatar: const Icon(Icons.add_rounded, size: 14),
              label: Text(t, style: const TextStyle(fontSize: 12)),
              onPressed: () => _add(t),
            ),
        ],
      ),
    ],
  );
}

/// Linha de item conectado (livro, curso, pesquisa).
class ItemConectado extends StatelessWidget {
  final String emoji;
  final ItemRef item;
  final String rota;
  const ItemConectado({super.key, required this.emoji, required this.item, required this.rota});

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    leading: Text(emoji, style: const TextStyle(fontSize: 18)),
    title: Text(item.titulo, style: const TextStyle(color: Colors.white)),
    subtitle: item.sub == null ? null : Text(item.sub!, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
    trailing: const Icon(Icons.chevron_right_rounded, color: kCerTextSec),
    onTap: () => context.push(rota),
  );
}

Future<void> abrirVirarTarefaDialog(
  BuildContext context,
  WidgetRef ref, {
  required String tituloInicial,
  String? primeiroPassoInicial,
}) async {
  final tituloCtrl = TextEditingController(text: tituloInicial);
  final passoCtrl = TextEditingController(text: (primeiroPassoInicial ?? '').trim());
  var top3 = false;
  var salvando = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        backgroundColor: kCerSurface,
        title: const Text('⚔️ Virar Tarefa na Zona de Ação', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: tituloCtrl,
                style: cerTxt,
                decoration: cerDec('Título da tarefa'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: passoCtrl,
                minLines: 2,
                maxLines: 4,
                style: cerTxt,
                decoration: cerDec('Primeiro passo / contexto'),
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: top3,
                onChanged: (v) => setS(() => top3 = v),
                title: const Text('Marcar como Top 3 de hoje', style: TextStyle(color: Colors.white, fontSize: 13)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: salvando ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary, foregroundColor: Colors.white),
            onPressed: salvando
                ? null
                : () async {
                    final t = tituloCtrl.text.trim();
                    if (t.isEmpty) return;
                    setS(() => salvando = true);
                    try {
                      await ref.read(alinhamentoRepositoryProvider).addRegistro('tarefa', {
                        'titulo': t,
                        'diaria': false,
                        'top3': top3,
                        'prioridade': 'alta',
                        if (passoCtrl.text.trim().isNotEmpty) 'primeiroPasso': passoCtrl.text.trim(),
                      });
                      ref.invalidate(zonaAcaoProvider);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      if (context.mounted) {
                        showCerSnack(context, '⚔️ Tarefa criada na Zona de Ação!');
                      }
                    } catch (e) {
                      setS(() => salvando = false);
                      if (context.mounted) showCerSnack(context, erroAmigavel(e), erro: true);
                    }
                  },
            icon: const Icon(Icons.add_task_rounded, size: 17),
            label: Text(salvando ? 'Criando...' : 'Criar tarefa'),
          ),
        ],
      ),
    ),
  );
  tituloCtrl.dispose();
  passoCtrl.dispose();
}
