import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/significado.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show corScore;

const kCorBemEstar = Color(0xFF10B981);

String _fmtMin(int m) => m >= 60 ? '${m ~/ 60}h${m % 60 > 0 ? (m % 60).toString().padLeft(2, '0') : ''}' : '${m}min';

void invalidarSignificado(WidgetRef ref) {
  ref.invalidate(semanaIdealProvider);
  ref.invalidate(pilarSignificadoProvider);
  ref.invalidate(pilaresProvider);
}

/// 🥰 Bem-estar · Autonomia: desenhe o dia ideal, a semana ideal e a vida ideal — e compare com a semana real.
class SemanaIdealScreen extends ConsumerWidget {
  const SemanaIdealScreen({super.key});

  Future<void> _editarSlot(BuildContext context, WidgetRef ref, SemanaIdeal s, int dow, String bloco) async {
    final atual = s.slot(dow, bloco);
    final atividade = TextEditingController(text: atual?.atividade);
    final minutos = TextEditingController(text: atual?.minutos?.toString() ?? '');
    String? pillarId = atual?.pillarId;
    final blocoInfo = kBlocosIdeal.firstWhere((b) => b.$1 == bloco);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text(
            '${kDiasSemanaIdeal[dow]} · ${blocoInfo.$3} ${blocoInfo.$2}',
            style: alnText(17, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pilar', style: alnText(12, color: kAlnTextSec)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final p in s.pilares)
                      ChoiceChip(
                        selected: pillarId == p.id,
                        onSelected: (sel) => setState(() => pillarId = sel ? p.id : null),
                        label: Text('${p.icone ?? '🏛️'} ${p.titulo}'),
                        showCheckmark: false,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: atividade,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  style: alnText(14),
                  decoration: alnInputDecoration(
                    label: 'Atividade',
                    hint: 'Ex: treino + leitura, trabalho profundo, família',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: minutos,
                  keyboardType: TextInputType.number,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Minutos dedicados ao pilar'),
                ),
              ],
            ),
          ),
          actions: [
            if (atual != null)
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'limpar'),
                child: const Text('Limpar', style: TextStyle(color: Color(0xFFF87171))),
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
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarSlotIdeal({
        'dow': dow,
        'bloco': bloco,
        'pillarId': r == 'limpar' ? null : pillarId,
        'atividade': r == 'limpar' ? null : atividade.text,
        'minutos': r == 'limpar' ? null : int.tryParse(minutos.text.trim()),
      });
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    invalidarSignificado(ref);
  }

  Future<void> _copiar(BuildContext context, WidgetRef ref) async {
    var de = 0;
    final para = <int>{1, 2, 3, 4};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text('Copiar um dia', style: alnText(17, weight: FontWeight.w800)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('De', style: alnText(12, color: kAlnTextSec)),
              Wrap(
                spacing: 4,
                children: [
                  for (var d = 0; d < 7; d++)
                    ChoiceChip(
                      selected: de == d,
                      onSelected: (_) => setState(() => de = d),
                      label: Text(kDiasSemanaIdeal[d]),
                      showCheckmark: false,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text('Para', style: alnText(12, color: kAlnTextSec)),
              Wrap(
                spacing: 4,
                children: [
                  for (var d = 0; d < 7; d++)
                    if (d != de)
                      FilterChip(
                        selected: para.contains(d),
                        onSelected: (s) => setState(() => s ? para.add(d) : para.remove(d)),
                        label: Text(kDiasSemanaIdeal[d]),
                        showCheckmark: false,
                      ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Copiar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await ref.read(alinhamentoRepositoryProvider).copiarDiaIdeal(de, para.where((d) => d != de).toList());
    invalidarSignificado(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🥰 Dia, Semana e Vida Ideal', style: alnText(17, weight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Copiar um dia para outros',
            icon: const Icon(Icons.copy_all_rounded, color: kAlnTextSec),
            onPressed: () => _copiar(context, ref),
          ),
        ],
      ),
      body: ref
          .watch(semanaIdealProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (s) => ListView(
              padding: const EdgeInsets.only(bottom: 60),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const AlnCitacao(
                        'Bem-estar é autonomia: tomar suas próprias decisões, desenhar o dia ideal, a semana ideal e a vida ideal, '
                        'e ter controle das suas ações rumo aos seus sonhos. Cuide de você primeiro para depois cuidar de outras pessoas.',
                      ),
                      const SizedBox(height: 14),
                      _Texto(
                        titulo: '🌄 VIDA IDEAL',
                        texto: s.vidaIdeal,
                        vazio: 'Uma frase-guia: como é a vida que você está desenhando?',
                        onSalvar: (t) async {
                          await ref.read(alinhamentoRepositoryProvider).salvarIdeais(vidaIdeal: t);
                          invalidarSignificado(ref);
                        },
                      ),
                      const SizedBox(height: 10),
                      _Texto(
                        titulo: '☀️ DIA IDEAL',
                        texto: s.diaIdeal,
                        vazio: 'Do acordar ao dormir: horários, hábitos e o que torna o dia ideal.',
                        onSalvar: (t) async {
                          await ref.read(alinhamentoRepositoryProvider).salvarIdeais(diaIdeal: t);
                          invalidarSignificado(ref);
                        },
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => context.push('/alinhamento/visoes'),
                          icon: const Text('🖼️'),
                          label: const Text('Ver no Vision Board'),
                          style: TextButton.styleFrom(foregroundColor: kCorBemEstar),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const AlnSecaoTitulo(titulo: 'Semana ideal', emoji: '🗓️', cor: kCorBemEstar, fontSize: 18),
                      const SizedBox(height: 6),
                      Text(
                        'Toque em um bloco para definir o pilar, a atividade e os minutos.',
                        style: alnText(12.5, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                              children: [
                                const SizedBox(height: 26),
                                for (final b in kBlocosIdeal)
                                  SizedBox(
                                    height: 88,
                                    width: 34,
                                    child: Center(child: Text(b.$3, style: const TextStyle(fontSize: 18))),
                                  ),
                              ],
                            ),
                            for (var d = 0; d < 7; d++)
                              Column(
                                children: [
                                  SizedBox(
                                    height: 26,
                                    child: Text(kDiasSemanaIdeal[d], style: alnText(12, weight: FontWeight.w800)),
                                  ),
                                  for (final b in kBlocosIdeal)
                                    Builder(
                                      builder: (context) {
                                        final slot = s.slot(d, b.$1);
                                        final p = s.pilar(slot?.pillarId);
                                        return Padding(
                                          padding: const EdgeInsets.all(3),
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(10),
                                            onTap: () => _editarSlot(context, ref, s, d, b.$1),
                                            child: Container(
                                              width: 108,
                                              height: 82,
                                              padding: const EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: slot == null
                                                    ? kAlnSurface
                                                    : kCorBemEstar.withValues(alpha: 0.12),
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: slot == null
                                                      ? kAlnBorder
                                                      : kCorBemEstar.withValues(alpha: 0.5),
                                                ),
                                              ),
                                              child: slot == null
                                                  ? const Center(
                                                      child: Icon(Icons.add_rounded, size: 18, color: kAlnTextSec),
                                                    )
                                                  : Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          '${p?.icone ?? '•'} ${p?.titulo ?? ''}',
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: alnText(10.5, weight: FontWeight.w800),
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            slot.atividade ?? '',
                                                            maxLines: 3,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: alnText(10.5, color: kAlnTextSec),
                                                          ),
                                                        ),
                                                        if (slot.minutos != null)
                                                          Text(
                                                            _fmtMin(slot.minutos!),
                                                            style: alnText(10, weight: FontWeight.w700),
                                                          ),
                                                      ],
                                                    ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      const AlnSecaoTitulo(
                        titulo: 'Ideal × real (últimos 7 dias)',
                        emoji: '⚖️',
                        cor: kCorBemEstar,
                        fontSize: 18,
                      ),
                      const SizedBox(height: 10),
                      for (final c in s.comparacao)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${c.icone ?? '🏛️'} ${c.titulo}${c.forca != null ? ' · ${c.forca!.emoji} ${c.forca!.label}' : ''}',
                                      style: alnText(13.5, weight: FontWeight.w700),
                                    ),
                                  ),
                                  Text(
                                    c.idealMin == 0 ? 'sem ideal' : '${_fmtMin(c.realMin)} de ${_fmtMin(c.idealMin)}',
                                    style: alnText(12, weight: FontWeight.w800, color: corScore(c.pct)),
                                  ),
                                ],
                              ),
                              if (c.idealMin > 0) ...[
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: ((c.pct ?? 0) / 100).clamp(0, 1).toDouble(),
                                    minHeight: 6,
                                    backgroundColor: kAlnBorder,
                                    valueColor: AlwaysStoppedAnimation(corScore(c.pct)),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      for (final a in s.alertas)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(a, style: alnText(12.5, color: const Color(0xFFE8913A))),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
    );
  }
}

class _Texto extends StatelessWidget {
  final String titulo;
  final String? texto;
  final String vazio;
  final Future<void> Function(String) onSalvar;
  const _Texto({required this.titulo, required this.texto, required this.vazio, required this.onSalvar});

  @override
  Widget build(BuildContext context) {
    final semTexto = (texto ?? '').trim().isEmpty;
    return Material(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final t = await alnEditarTexto(context, titulo: titulo, texto: texto ?? '');
          if (t != null) await onSalvar(t);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: alnText(11, weight: FontWeight.w900, color: kCorBemEstar, spacing: 1.1),
              ),
              const SizedBox(height: 6),
              Text(
                semTexto ? vazio : texto!,
                style: alnText(14, color: semTexto ? kAlnTextSec : Colors.white).copyWith(height: 1.45),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bloco "Vida Significativa" na página do pilar: a força interna e o que a alimenta.
class PilarSignificadoSecao extends ConsumerWidget {
  final String pillarId;
  const PilarSignificadoSecao({super.key, required this.pillarId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(pilarSignificadoProvider(pillarId)).value;
    if (s == null) return const SizedBox.shrink();
    final f = s.forca;
    if (f == null) {
      return Text(
        'Este pilar ainda não está ligado a uma força interna (Autonomia, Competência ou Pertencimento). Edite o pilar para escolher.',
        style: alnText(12.5, color: const Color(0xFFE8913A)),
      );
    }
    final cor = corScore(s.forcaScore);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '🏛️ VIDA SIGNIFICATIVA · ${f.emoji} ${f.label.toUpperCase()}',
                  style: alnText(11, weight: FontWeight.w900, color: cor, spacing: 1.1),
                ),
              ),
              if (s.forcaScore != null)
                Text(
                  '${s.forcaScore}%',
                  style: alnText(18, weight: FontWeight.w900, color: cor),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(f.explicacao, style: alnText(12.5, color: kAlnTextSec).copyWith(height: 1.4)),
          if (s.forcaSequencia > 0)
            Text(
              '🔥 ${s.forcaSequencia} dia(s) seguidos cultivando esta força',
              style: alnText(12, weight: FontWeight.w700),
            ),
          if (s.recomendacao != null) ...[
            const SizedBox(height: 6),
            Text(
              s.recomendacao!,
              style: alnText(12.5, weight: FontWeight.w700, color: const Color(0xFFE8913A)),
            ),
          ],
          const SizedBox(height: 10),
          if (f == ForcaPilar.autonomia) ...[
            Text(
              s.semanaIdealBlocos == 0
                  ? '🗓️ Semana ideal ainda não desenhada.'
                  : '🗓️ Semana ideal: ${s.semanaIdealBlocos} bloco(s) · ${_fmtMin(s.semanaIdealMin)} por semana neste pilar',
              style: alnText(13, weight: FontWeight.w600),
            ),
            if (s.vidaIdeal != null) Text('🌄 ${s.vidaIdeal}', style: alnText(12.5, color: kAlnTextSec)),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.push('/alinhamento/semana-ideal'),
                icon: const Text('🥰'),
                label: const Text('Desenhar dia, semana e vida ideal'),
              ),
            ),
          ],
          if (f == ForcaPilar.competencia) ...[
            Text('🧠 Habilidades que aumentam sua competência', style: alnText(13, weight: FontWeight.w700)),
            for (final h in s.habilidades.take(6))
              InkWell(
                onTap: () => context.push('/alinhamento/habilidades/${h.id}'),
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text('• ${h.nome} · ${h.status} · ${h.horas.toStringAsFixed(0)}h', style: alnText(12.5)),
                ),
              ),
            if (s.habilidades.isEmpty) Text('Nenhuma habilidade ativa.', style: alnText(12, color: kAlnTextSec)),
            if (s.travadasCapacidade.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '🧱 Travadas por "não me sinto capaz"',
                style: alnText(13, weight: FontWeight.w700, color: const Color(0xFFE8913A)),
              ),
              for (final t in s.travadasCapacidade)
                InkWell(
                  onTap: () => context.push('/alinhamento/tarefas/${t.id}'),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      '• ${t.titulo}${t.habilidade != null ? ' → 🧠 ${t.habilidade}' : ' → escolha uma habilidade'}',
                      style: alnText(12.5),
                    ),
                  ),
                ),
            ],
          ],
          if (f == ForcaPilar.pertencimento) ...[
            if (s.carreiraAlinhada != null)
              Text(
                '💼 Carreira alinhada aos valores: ${s.carreiraAlinhada}/5 (última revisão de ciclo)',
                style: alnText(13, weight: FontWeight.w700),
              ),
            if (s.carreiraAlerta != null) Text(s.carreiraAlerta!, style: alnText(12.5, color: const Color(0xFFE8913A))),
            const SizedBox(height: 6),
            Text('👥 Impacto no ecossistema (90 dias)', style: alnText(13, weight: FontWeight.w700)),
            Text(
              '${s.contribuicoes.length} contribuição(ões)${s.tribos.isNotEmpty ? ' · tribos: ${s.tribos.join(', ')}' : ''} · '
              '${s.projetosImpacto.length} projeto(s) com pessoas impactadas',
              style: alnText(12.5, color: kAlnTextSec),
            ),
            for (final p in s.projetosImpacto.take(4))
              Text(
                '• ${p.icone ?? '📁'} ${p.titulo}${p.paraQuem != null ? ' → ${p.paraQuem}' : ''}',
                style: alnText(12.5),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => context.push('/alinhamento/tribo'),
                child: const Text('Registrar contribuição'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
