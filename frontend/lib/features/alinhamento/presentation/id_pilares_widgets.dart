import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/idforca.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'piramide_screen.dart' show corScore;
import 'registros_widgets.dart' show AlnSubSecao;

const _cRecon = Color(0xFF60A5FA);
const _cPrincipios = Color(0xFFF5C542);
const _cPadroes = Color(0xFF22D3EE);
const _cTracos = Color(0xFFA78BFA);

void invalidarIdPilares(WidgetRef ref, String identityId) {
  ref.invalidate(idPilaresProvider(identityId));
  ref.invalidate(forcaIdsProvider);
  ref.invalidate(padroesHojeProvider);
  ref.invalidate(identidadeProvider(identityId));
  ref.invalidate(yinYangProvider);
}

Future<void> _run(BuildContext context, WidgetRef ref, String identityId, Future<void> Function() fn) async {
  try {
    await fn();
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
  invalidarIdPilares(ref, identityId);
}

/// Estrela de 5 pontas da Força da ID (um eixo por pilar).
class _EstrelaPainter extends CustomPainter {
  final List<int> valores;
  final List<String> rotulos;
  _EstrelaPainter(this.valores, this.rotulos);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 22;
    Offset ponto(int i, double f) {
      final a = -math.pi / 2 + 2 * math.pi * i / 5;
      return c + Offset(math.cos(a), math.sin(a)) * r * f;
    }

    final grade = Paint()
      ..color = kAlnBorder
      ..style = PaintingStyle.stroke;
    for (final f in [0.33, 0.66, 1.0]) {
      final p = Path()..moveTo(ponto(0, f).dx, ponto(0, f).dy);
      for (var i = 1; i < 5; i++) {
        p.lineTo(ponto(i, f).dx, ponto(i, f).dy);
      }
      canvas.drawPath(p..close(), grade);
    }
    for (var i = 0; i < 5; i++) {
      canvas.drawLine(c, ponto(i, 1), grade);
    }
    final area = Path()
      ..moveTo(ponto(0, math.max(0.04, valores[0] / 100)).dx, ponto(0, math.max(0.04, valores[0] / 100)).dy);
    for (var i = 1; i < 5; i++) {
      final p = ponto(i, math.max(0.04, valores[i] / 100));
      area.lineTo(p.dx, p.dy);
    }
    area.close();
    canvas.drawPath(area, Paint()..color = kAlnPrimary.withValues(alpha: 0.35));
    canvas.drawPath(
      area,
      Paint()
        ..color = kAlnPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (var i = 0; i < 5; i++) {
      final tp = TextPainter(
        text: TextSpan(text: rotulos[i], style: const TextStyle(fontSize: 16)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, ponto(i, 1.16) - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _EstrelaPainter old) => old.valores != valores;
}

/// Força da ID: os 5 pilares em estrela, nota geral e alertas.
class ForcaIdPainel extends StatelessWidget {
  final ForcaId f;
  const ForcaIdPainel({super.key, required this.f});

  @override
  Widget build(BuildContext context) {
    final cor = corScore(f.score);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cor.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '👤 FORÇA DA ID · 5 PILARES',
                  style: alnText(11, weight: FontWeight.w900, color: cor, spacing: 1.2),
                ),
              ),
              Text(
                '${f.score}%',
                style: alnText(22, weight: FontWeight.w900, color: cor),
              ),
            ],
          ),
          Text(
            'Crie uma imagem poderosa de si, eleve seus padrões e atinja uma qualidade de vida superior.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, c) {
              final largo = c.maxWidth >= 560;
              final estrela = SizedBox(
                width: 190,
                height: 190,
                child: CustomPaint(
                  painter: _EstrelaPainter([for (final p in f.pilares) p.score], [for (final p in f.pilares) p.emoji]),
                ),
              );
              final lista = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final p in f.pilares)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${p.emoji} ${p.titulo}${p.chave == f.fraco ? '  ← mais fraco' : ''}',
                                  style: alnText(13, weight: FontWeight.w700),
                                ),
                              ),
                              Text(
                                '${p.score}%',
                                style: alnText(12.5, weight: FontWeight.w900, color: corScore(p.score)),
                              ),
                            ],
                          ),
                          Text(p.detalhe, style: alnText(11.5, color: kAlnTextSec)),
                        ],
                      ),
                    ),
                ],
              );
              return largo
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        estrela,
                        const SizedBox(width: 16),
                        Expanded(child: lista),
                      ],
                    )
                  : Column(
                      children: [
                        Center(child: estrela),
                        const SizedBox(height: 8),
                        lista,
                      ],
                    );
            },
          ),
          for (final a in f.alertas.take(4))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(a, style: alnText(12, color: const Color(0xFFE8913A))),
            ),
        ],
      ),
    );
  }
}

/// Painel da Força da ID + pilares 1 a 4 editáveis (o 5º, Execução, é o restante da página do ID).
class PilaresIdSecao extends ConsumerWidget {
  final String identityId;
  const PilaresIdSecao({super.key, required this.identityId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(idPilaresProvider(identityId)).value;
    if (d == null) return const SizedBox.shrink();
    final repo = ref.read(alinhamentoRepositoryProvider);
    Future<void> run(Future<void> Function() fn) => _run(context, ref, identityId, fn);

    Widget chips(List<EscolhaGlobal> lista, String refTipo, {String vazio = ''}) => lista.isEmpty
        ? Text(vazio, style: alnText(12, color: kAlnTextSec))
        : Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in lista)
                FilterChip(
                  selected: e.ligado,
                  label: Text('${e.emoji ?? ''} ${e.titulo}'.trim(), overflow: TextOverflow.ellipsis),
                  labelStyle: alnText(12, weight: FontWeight.w600, color: e.ligado ? Colors.white : kAlnTextSec),
                  selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                  backgroundColor: kAlnSurface,
                  showCheckmark: false,
                  onSelected: (v) => run(() => repo.linkId(identityId, refTipo, e.id, ligado: v)),
                ),
            ],
          );

    Widget itens(List<ItemCrenca> lista, String secao, String hint, {bool comExtra = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final i in lista)
          AlnLinha(
            lead: Text(comExtra ? '⛓️' : '•', style: const TextStyle(fontSize: 13)),
            texto: i.texto,
            subtitulo: comExtra
                ? (i.extra == null ? '⚠️ Qual a nova crença que substitui esta?' : '→ ${i.extra}')
                : null,
            onTap: () async {
              final r = await _editarItem(context, i, comExtra: comExtra);
              if (r == null) return;
              await run(() => r.isEmpty ? repo.removeRegistro('item', i.id) : repo.updateRegistro('item', i.id, r));
            },
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ForcaIdPainel(f: d.forca),
        const SizedBox(height: 32),

        // ── 👀 Desejos de Reconhecimento ──
        AlnSubSecao(
          titulo: 'Desejos de Reconhecimento',
          emoji: '👀',
          cor: _cRecon,
          pergunta:
              'A imagem que você tem de si mesmo e a coerência que você quer que as pessoas ao seu redor percebam.',
          children: [
            Material(
              color: _cRecon.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => abrirAssistente(
                  context,
                  fluxo: 'id_reconhecimento',
                  preset: {'identity': identityId},
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '🪞 AUTOIMAGEM',
                        style: alnText(10.5, weight: FontWeight.w900, color: _cRecon, spacing: 1.1),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        (d.autoimagem ?? '').isEmpty
                            ? 'Como você se vê sendo essa pessoa? (toque para responder no TRI)'
                            : d.autoimagem!,
                        style: alnText(
                          13.5,
                          color: (d.autoimagem ?? '').isEmpty ? kAlnTextSec : Colors.white,
                        ).copyWith(height: 1.45),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Quero que as pessoas me vejam como… e, esta semana, agi assim? (1–5)',
              style: alnText(12, color: kAlnTextSec),
            ),
            for (final r in d.reconhecimento)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () async {
                        final t = await alnEditarTexto(
                          context,
                          titulo: 'Desejo de reconhecimento (vazio para excluir)',
                          texto: r.texto,
                        );
                        if (t == null) return;
                        await run(
                          () => t.trim().isEmpty
                              ? repo.removeRegistro('item', r.id)
                              : repo.updateRegistro('item', r.id, {'texto': t}),
                        );
                      },
                      child: Text(
                        '👀 ${r.texto}${r.media != null ? '  · média ${r.media}' : ''}',
                        style: alnText(13.5, weight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      children: [
                        for (var n = 1; n <= 5; n++)
                          ChoiceChip(
                            selected: r.notaSemana == n,
                            onSelected: (s) => run(() => repo.avaliarReconhecimento(r.id, s ? n : null)),
                            label: Text('$n'),
                            visualDensity: VisualDensity.compact,
                            showCheckmark: false,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _cRecon.withValues(alpha: 0.16),
                foregroundColor: _cRecon,
              ),
              onPressed: () => abrirAssistente(
                context,
                fluxo: 'id_reconhecimento',
                preset: {'identity': identityId},
              ),
              icon: const Icon(Icons.auto_awesome_rounded, size: 16),
              label: const Text('Responder Autoimagem & Reconhecimento no TRI'),
            ),
          ],
        ),
        const SizedBox(height: 32),

        // ── ✨ Princípios Guia ──
        AlnSubSecao(
          titulo: 'Princípios Guia',
          emoji: '✨',
          cor: _cPrincipios,
          pergunta: 'Filosofias, crenças e modelos mentais que te auxiliam na tomada de decisões diárias.',
          children: [
            Text('💗 Valores que este ID encarna', style: alnText(13, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            chips(d.valores, 'valor', vazio: 'Cadastre seus valores em Valores & ID.'),
            const SizedBox(height: 12),
            Text('⚔️ Motivações centrais deste ID', style: alnText(13, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            chips(d.motivacoes, 'motivacao', vazio: 'Cadastre suas motivações centrais em Valores & ID.'),
            const SizedBox(height: 14),
            Text('💪 Crenças fortalecedoras', style: alnText(13, weight: FontWeight.w700)),
            itens(d.crencasFortes, 'crenca_forte', 'Nova crença fortalecedora (ex.: Eu aprendo qualquer coisa)'),
            const SizedBox(height: 10),
            Text('⛓️ Crenças limitantes → nova crença', style: alnText(13, weight: FontWeight.w700)),
            itens(d.crencasLimitantes, 'crenca_limitante', 'Uma crença que te segura', comExtra: true),
            const SizedBox(height: 10),
            Text('🧠 Modelos mentais', style: alnText(13, weight: FontWeight.w700)),
            itens(d.modelosMentais, 'modelo_mental', 'Novo modelo mental (ex.: Kaizen, pensar em 10x)'),
            const SizedBox(height: 6),
            Text(
              'As Motivações de Vida, Filosofias e Princípios adicionais abaixo também fazem parte deste pilar.',
              style: alnText(11.5, color: kAlnTextSec),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _cPrincipios.withValues(alpha: 0.16),
                foregroundColor: _cPrincipios,
              ),
              onPressed: () => abrirAssistente(
                context,
                fluxo: 'id_principios',
                preset: {'identity': identityId},
              ),
              icon: const Icon(Icons.auto_awesome_rounded, size: 16),
              label: const Text('Cadastrar Princípios & Crenças no TRI'),
            ),
          ],
        ),
        const SizedBox(height: 32),

        // ── 💎 Padrões Inquestionáveis ──
        AlnSubSecao(
          titulo: 'Padrões Inquestionáveis',
          emoji: '💎',
          cor: _cPadroes,
          pergunta:
              'Padrão de qualidade que seus pensamentos e ações devem possuir para manter uma qualidade de vida próxima ao ideal.',
          children: [
            for (final p in d.padroes) PadraoLinha(p: p, identityId: identityId, habitos: d.habitos),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _cPadroes.withValues(alpha: 0.16),
                  foregroundColor: _cPadroes,
                ),
                onPressed: () => abrirAssistente(
                  context,
                  fluxo: 'id_padrao',
                  preset: {'identity': identityId},
                ),
                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                label: const Text('Definir Padrão Inquestionável no TRI'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 32),

        // ── 🧬 Traços de Caráter (globais escolhidos) ──
        AlnSubSecao(
          titulo: 'Traços de Caráter',
          emoji: '🧬',
          cor: _cTracos,
          pergunta: 'O conjunto de qualidades intrínsecas que te tornam uma pessoa única.',
          children: [
            Text('Traços globais que este ID encarna', style: alnText(13, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            chips(d.tracos, 'traco', vazio: 'Cadastre seus traços de caráter em Valores & ID.'),
            const SizedBox(height: 6),
            Text(
              'Os traços próprios deste ID ficam na seção "Traços de Caráter" abaixo.',
              style: alnText(11.5, color: kAlnTextSec),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _cTracos.withValues(alpha: 0.16),
                      foregroundColor: _cTracos,
                    ),
                    onPressed: () => abrirAssistente(
                      context,
                      fluxo: 'id_traco',
                      preset: {'identity': identityId},
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: const Text('Cadastrar Traço de Caráter no TRI'),
                  ),
                  TextButton(
                    onPressed: () => context.push('/alinhamento/governantes'),
                    child: const Text('Abrir Valores & ID'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Edita crença/modelo (crença limitante tem a "nova crença"). Retorna os campos, {} para excluir, ou null.
Future<Map<String, dynamic>?> _editarItem(BuildContext context, ItemCrenca i, {required bool comExtra}) {
  final texto = TextEditingController(text: i.texto);
  final extra = TextEditingController(text: i.extra);
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurfaceAlt,
      title: Text(comExtra ? '⛓️ Crença limitante' : 'Editar', style: alnText(17, weight: FontWeight.w800)),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: texto,
              minLines: 1,
              maxLines: 4,
              style: alnText(14),
              decoration: alnInputDecoration(label: comExtra ? 'Crença limitante' : 'Texto'),
            ),
            if (comExtra) ...[
              const SizedBox(height: 10),
              TextField(
                controller: extra,
                minLines: 1,
                maxLines: 4,
                style: alnText(14),
                decoration: alnInputDecoration(label: '→ Nova crença (fortalecedora)'),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, <String, dynamic>{}),
          child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
        ),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
          onPressed: () => Navigator.pop(ctx, <String, dynamic>{
            'texto': texto.text.trim(),
            if (comExtra) 'extra': extra.text.trim(),
          }),
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}

/// Cria/edita um padrão inquestionável.
Future<void> editarPadrao(
  BuildContext context,
  WidgetRef ref,
  String identityId,
  PadraoId? p,
  List<({String id, String titulo})> habitos,
) async {
  final texto = TextEditingController(text: p?.texto);
  var tipo = p?.tipo ?? 'acao';
  String? habitId = p?.habitId;
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('💎 Padrão inquestionável', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: texto,
                autofocus: p == null,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                style: alnText(14),
                decoration: alnInputDecoration(
                  label: 'Padrão',
                  hint: 'Ex: Nunca durmo menos de 7h · Entrego o que prometo',
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                children: [
                  ChoiceChip(
                    selected: tipo == 'acao',
                    onSelected: (_) => setState(() => tipo = 'acao'),
                    label: const Text('⚡ Ação'),
                    showCheckmark: false,
                  ),
                  ChoiceChip(
                    selected: tipo == 'pensamento',
                    onSelected: (_) => setState(() => tipo = 'pensamento'),
                    label: const Text('🧠 Pensamento'),
                    showCheckmark: false,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: habitos.any((h) => h.id == habitId) ? habitId : null,
                isExpanded: true,
                dropdownColor: kAlnSurfaceAlt,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Ligar a um hábito (cumprimento automático)'),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text('— Marcar manualmente', style: alnText(14, color: kAlnTextSec)),
                  ),
                  for (final h in habitos)
                    DropdownMenuItem<String?>(
                      value: h.id,
                      child: Text('🔁 ${h.titulo}', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => habitId = v),
              ),
            ],
          ),
        ),
        actions: [
          if (p != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'excluir'),
              child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, 'salvar'),
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (r == null || !context.mounted) return;
  final repo = ref.read(alinhamentoRepositoryProvider);
  await _run(
    context,
    ref,
    identityId,
    () => r == 'excluir'
        ? repo.removePadrao(p!.id)
        : repo.salvarPadrao({
            'id': ?p?.id,
            'identityId': identityId,
            'texto': texto.text,
            'tipo': tipo,
            'habitId': habitId,
          }),
  );
}

/// Linha de um padrão: cumprimento (14 dias) e marcação de hoje.
class PadraoLinha extends ConsumerWidget {
  final PadraoId p;
  final String? identityId;
  final List<({String id, String titulo})> habitos;
  final bool mostrarId;
  const PadraoLinha({super.key, required this.p, this.identityId, this.habitos = const [], this.mostrarId = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final cor = p.cumprimento == null ? kAlnTextSec : corScore(p.cumprimento);
    Future<void> marcar(bool? v) async {
      try {
        await repo.marcarPadrao(p.id, v);
      } catch (e) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
      ref.invalidate(padroesHojeProvider);
      ref.invalidate(forcaIdsProvider);
      if (identityId != null) ref.invalidate(idPilaresProvider(identityId!));
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: identityId == null ? null : () => editarPadrao(context, ref, identityId!, p, habitos),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('💎 ${p.texto}', style: alnText(13.5, weight: FontWeight.w700)),
                      Text(
                        [
                          if (mostrarId && p.identidade != null) '${p.identidadeIcone ?? '🧬'} ${p.identidade}',
                          p.tipo == 'pensamento' ? '🧠 pensamento' : '⚡ ação',
                          if (p.auto) '🔁 ${p.habitoTitulo ?? 'hábito'}',
                          p.cumprimento == null ? 'sem registros' : '${p.cumprimento}% cumprido (14 dias)',
                          if (p.violacoes > 0) '${p.violacoes} violação(ões)',
                        ].join(' · '),
                        style: alnText(11.5, color: cor),
                      ),
                    ],
                  ),
                ),
                if (p.auto)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(p.hoje == true ? '✅' : '⏳', style: const TextStyle(fontSize: 18)),
                  )
                else ...[
                  IconButton(
                    tooltip: 'Cumpri hoje',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      p.hoje == true ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
                      color: p.hoje == true ? const Color(0xFF10B981) : kAlnTextSec,
                    ),
                    onPressed: () => marcar(p.hoje == true ? null : true),
                  ),
                  IconButton(
                    tooltip: 'Violei hoje',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      p.hoje == false ? Icons.cancel_rounded : Icons.cancel_outlined,
                      color: p.hoje == false ? const Color(0xFFF87171) : kAlnTextSec,
                    ),
                    onPressed: () => marcar(p.hoje == false ? null : false),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tela Hoje: os padrões inquestionáveis de todos os IDs.
class PadroesHojeCard extends ConsumerWidget {
  const PadroesHojeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(padroesHojeProvider).value ?? const [];
    if (lista.isEmpty) return const SizedBox.shrink();
    final cumpridos = lista.where((p) => p.hoje == true).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '💎 PADRÕES INQUESTIONÁVEIS · $cumpridos/${lista.length} hoje',
          style: alnText(11, weight: FontWeight.w900, color: _cPadroes, spacing: 1.2),
        ),
        const SizedBox(height: 8),
        for (final p in lista) PadraoLinha(p: p, mostrarId: true),
      ],
    );
  }
}
