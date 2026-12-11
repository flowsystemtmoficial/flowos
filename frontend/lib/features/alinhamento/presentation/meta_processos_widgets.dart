import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import '../data/visao.dart' show toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'coerencia_widgets.dart';
import 'registros_widgets.dart' show AlnSubSecao, kCorHabilidades, kCorTarefas;

const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);

Color corRitmo(String? status) {
  if (status == null) return kAlnTextSec;
  if (status.startsWith('🟢')) return _verde;
  if (status.startsWith('🐢')) return kAlnGold;
  return _vermelho;
}

/// Ritmo real x necessário, previsão de conclusão e diagnóstico do processo.
class RitmoCard extends StatelessWidget {
  final Meta meta;
  const RitmoCard({super.key, required this.meta});

  @override
  Widget build(BuildContext context) {
    final m = meta;
    final c = m.calc!;
    final un = m.unidade ?? '';
    final cor = corRitmo(c.statusRitmo);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Ritmo & previsão', style: alnText(14, weight: FontWeight.w800)),
              const Spacer(),
              if (c.statusRitmo != null) AlnPill(label: c.statusRitmo!, color: cor),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 22,
            runSpacing: 10,
            children: [
              _kpi('Ritmo real', c.ritmoDiario == null ? '—' : '${numeroCurto(c.ritmoDiario!)} $un/dia'.trim()),
              _kpi('Necessário', c.metaDiaria == null ? '—' : '${numeroCurto(c.metaDiaria!)} $un/dia'.trim()),
              _kpi('Previsão', c.dataPrevista == null ? '—' : dataLonga(c.dataPrevista!)),
              if (c.atrasoPrevistoDias != null)
                _kpi(
                  'vs. data alvo',
                  c.atrasoPrevistoDias! > 0
                      ? '${c.atrasoPrevistoDias} dia(s) depois'
                      : (c.atrasoPrevistoDias! == 0 ? 'no dia' : '${-c.atrasoPrevistoDias!} dia(s) antes'),
                  cor: c.atrasoPrevistoDias! > 0 ? _vermelho : _verde,
                ),
              _kpi(
                'Processos',
                c.aderenciaProcessos == null ? c.statusProcessos : '${c.aderenciaProcessos}% de aderência',
                cor: c.aderenciaProcessos == null ? kAlnTextSec : coerenciaColor(c.aderenciaProcessos!),
              ),
            ],
          ),
          if (c.diagnostico != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: cor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('🩺', style: TextStyle(fontSize: 14)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(c.diagnostico!, style: alnText(12.5, color: const Color(0xFFE5E7EB))),
                  ),
                ],
              ),
            ),
          ],
          if (m.alvo == null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Defina um alvo numérico (ex.: 300 páginas) para medir ritmo e prever a conclusão.',
                style: alnText(11.5, color: kAlnTextSec),
              ),
            ),
        ],
      ),
    );
  }

  Widget _kpi(String label, String valor, {Color? cor}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        valor,
        style: alnText(14.5, weight: FontWeight.w800, color: cor ?? Colors.white),
      ),
      Text(label, style: alnText(11, color: kAlnTextSec)),
    ],
  );
}

/// Processos vitais da meta: hábitos (com aderência e check de hoje) e habilidades.
class ProcessosVitaisSecao extends ConsumerWidget {
  final MetaDetalhe d;
  final VoidCallback recarregar;
  const ProcessosVitaisSecao({super.key, required this.d, required this.recarregar});

  Future<void> _run(BuildContext context, Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    recarregar();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final m = d.meta;
    return AlnSubSecao(
      titulo: 'Processos Vitais',
      emoji: '⚙️',
      cor: kAlnPrimary,
      pergunta: 'Os hábitos e habilidades que, executados com constância, produzem este resultado.',
      children: [
        for (final h in d.habitos)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: h.feitaHoje,
                    side: const BorderSide(color: kAlnTextSec, width: 1.5),
                    activeColor: kCorTarefas,
                    onChanged: (v) => _run(context, () => repo.marcarHoje(h.id, v == true)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      await context.push('/alinhamento/habitos/${h.id}');
                      recarregar();
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${h.vital ? '⚔️ ' : '🔁 '}${h.titulo}', style: alnText(14, weight: FontWeight.w600)),
                        Text(
                          [
                            h.agendaLabel,
                            if (h.sequencia > 0) '🔥 ${h.sequencia}',
                            if (h.habito?.programadoHoje == false && !h.feitaHoje) 'fora da agenda hoje',
                          ].join(' · '),
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                ),
                if (h.habito?.qualidadePct != null)
                  AlnPill(label: '${h.habito!.qualidadePct}%', color: coerenciaColor(h.habito!.qualidadePct!)),
                IconButton(
                  tooltip: 'Desconectar da meta',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.link_off_rounded, size: 16, color: kAlnTextSec),
                  onPressed: () => _run(context, () => repo.updateRegistro('tarefa', h.id, {'goalId': null})),
                ),
              ],
            ),
          ),
        for (final s in d.habilidades)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                const Text('🧠', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      await context.push('/alinhamento/habilidades/${s.id}');
                      recarregar();
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.nome, style: alnText(14, weight: FontWeight.w600)),
                        Text(
                          '${s.status.label} · ${s.stats?.statusConsumo ?? ''}',
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                ),
                if (s.stats?.progressoConsumo != null)
                  AlnPill(label: '${s.stats!.progressoConsumo}% consumido', color: kCorHabilidades),
                IconButton(
                  tooltip: 'Desconectar da meta',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.link_off_rounded, size: 16, color: kAlnTextSec),
                  onPressed: () => _run(context, () => repo.updateRegistro('habilidade', s.id, {'goalId': null})),
                ),
              ],
            ),
          ),
        if (d.habitos.isEmpty && d.habilidades.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Sem processos, o resultado depende de sorte. Qual hábito diário move esta meta?',
              style: alnText(12.5, color: kAlnGold),
            ),
          ),
        Wrap(
          spacing: 4,
          children: [
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: kAlnTextSec, padding: EdgeInsets.zero),
              icon: const Icon(Icons.add_link_rounded, size: 18),
              label: Text('Conectar processo', style: alnText(13.5, color: kAlnTextSec)),
              onPressed: () => _conectar(context, ref, m),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: kAlnTextSec, padding: const EdgeInsets.only(left: 8)),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text('Novo hábito para esta meta', style: alnText(13.5, color: kAlnTextSec)),
              onPressed: () async {
                await abrirAssistente(context, fluxo: 'habito', preset: {'meta': m.id});
                recarregar();
              },
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _conectar(BuildContext context, WidgetRef ref, Meta m) async {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final habitos = (await ref.read(habitosProvider.future)).habitos.where((h) => h.goalId != m.id && h.ativo).toList();
    final habs = (await ref.read(habilidadesProvider.future)).habilidades.where((h) => h.goalId != m.id).toList();
    if (!context.mounted) return;
    final escolha = await showModalBottomSheet<(String, String)>(
      context: context,
      backgroundColor: kAlnSurfaceAlt,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Qual processo move esta meta?', style: alnText(16, weight: FontWeight.w800)),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      if (habitos.isNotEmpty)
                        Text(
                          'HÁBITOS',
                          style: alnText(10.5, weight: FontWeight.w800, color: kAlnPrimary),
                        ),
                      for (final h in habitos)
                        ListTile(
                          leading: Text(h.vital ? '⚔️' : '🔁', style: const TextStyle(fontSize: 18)),
                          title: Text(h.titulo, style: alnText(14, weight: FontWeight.w600)),
                          subtitle: Text(
                            [h.agendaLabel, if (h.goalId != null) 'serve a outra meta (será movido)'].join(' · '),
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                          onTap: () => Navigator.pop(ctx, ('tarefa', h.id)),
                        ),
                      if (habs.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'HABILIDADES',
                          style: alnText(10.5, weight: FontWeight.w800, color: kCorHabilidades),
                        ),
                      ],
                      for (final s in habs)
                        ListTile(
                          leading: const Text('🧠', style: TextStyle(fontSize: 18)),
                          title: Text(s.nome, style: alnText(14, weight: FontWeight.w600)),
                          subtitle: Text(
                            [s.status.label, if (s.goalId != null) 'capacita outra meta (será movida)'].join(' · '),
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                          onTap: () => Navigator.pop(ctx, ('habilidade', s.id)),
                        ),
                      if (habitos.isEmpty && habs.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            'Nenhum hábito ou habilidade disponível. Use "Novo hábito para esta meta".',
                            style: alnText(13, color: kAlnTextSec),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (escolha == null || !context.mounted) return;
    await _run(context, () => repo.updateRegistro(escolha.$1, escolha.$2, {'goalId': m.id}));
  }
}

/// Fechamento do ciclo: meta atingida → conquista (o que funcionou, dificuldade, marco) + revisão.
Future<void> registrarFechamento(BuildContext context, WidgetRef ref, Meta m) async {
  final funcionou = TextEditingController();
  final revisao = TextEditingController(text: m.revisao);
  var marco = m.ciclo == CicloMeta.anual || m.calc?.sonhoTitulo != null;
  DificuldadeConquista? dificuldade = DificuldadeConquista.media;

  final salvar = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('🏆 Meta atingida!', style: alnText(18, weight: FontWeight.w900)),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '"${m.titulo}" vira uma Conquista da Jornada. Registre o aprendizado enquanto está fresco.',
                  style: alnText(13, color: kAlnTextSec),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: funcionou,
                  minLines: 3,
                  maxLines: 6,
                  style: alnText(14),
                  decoration: alnInputDecoration(
                    label: 'O que funcionou?',
                    hint: 'Quais processos, decisões ou pessoas fizeram isso acontecer?',
                  ),
                ),
                const SizedBox(height: 12),
                Text('Dificuldade', style: alnText(12.5, weight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final x in DificuldadeConquista.values)
                      ChoiceChip(
                        selected: dificuldade == x,
                        onSelected: (_) => setState(() => dificuldade = x),
                        label: Text('${x.emoji} ${x.label}'),
                        labelStyle: alnText(12, color: dificuldade == x ? Colors.white : kAlnTextSec),
                        selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                        backgroundColor: kAlnSurface,
                        showCheckmark: false,
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: kAlnPrimary,
                  value: marco,
                  title: Text('🚩 Registrar como marco', style: alnText(13.5, weight: FontWeight.w600)),
                  subtitle: Text(
                    'Grandes viradas da jornada (vale mais XP).',
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                  onChanged: (v) => setState(() => marco = v),
                ),
                TextField(
                  controller: revisao,
                  minLines: 2,
                  maxLines: 6,
                  style: alnText(14),
                  decoration: alnInputDecoration(
                    label: 'Revisão de performance',
                    hint: 'O que travou e o que você faria diferente no próximo ciclo?',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Depois')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Registrar conquista'),
          ),
        ],
      ),
    ),
  );
  if (salvar != true) return;
  final repo = ref.read(alinhamentoRepositoryProvider);
  try {
    await repo.addRegistro('conquista', {
      'titulo': m.titulo,
      'tipo': marco ? 'marco' : 'conquista',
      'data': toApiDate(m.atingidaEm ?? DateTime.now()),
      'oQueFuncionou': funcionou.text.trim(),
      'dificuldade': dificuldade?.api,
      'goalId': m.id,
    }, identityId: m.identityId);
    if (revisao.text.trim() != (m.revisao ?? '')) {
      await repo.updateRegistro('meta', m.id, {'revisao': revisao.text.trim()});
    }
    ref.invalidate(conquistasProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Conquista registrada. 🏆')));
    }
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
}
