import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import '../data/pilar.dart';
import '../data/visao.dart' show toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'rotina_widgets.dart';
import 'coerencia_widgets.dart';
import 'execucao_widgets.dart';
import 'registros_widgets.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Abertura do app: quem estou sendo hoje e quais batalhas vitais vencer.
/// Batalhas por identidade + faixa dos pilares (a antiga tela Hoje, agora dentro da Zona de Ação).
class HojePorIdentidade extends ConsumerWidget {
  const HojePorIdentidade({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(hojeProvider)
      .when(
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        ),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(hojeProvider), compact: true),
        data: (d) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FaixaPilares(hoje: d),
            const SizedBox(height: 18),
            if (d.identidades.isEmpty)
              const _SemIds()
            else
              for (final idt in d.identidades) ...[_BlocoId(idt: idt), const SizedBox(height: 20)],
            if (d.semId.isNotEmpty) _BlocoSemId(tarefas: d.semId),
          ],
        ),
      );
}

/// Bloco de um ID: identidade, coerência e as batalhas do dia.
class _BlocoId extends ConsumerWidget {
  final HojeIdentidade idt;
  const _BlocoId({required this.idt});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = coerenciaColor(idt.coerencia);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            await context.push('/alinhamento/ids/${idt.id}');
            ref.invalidate(hojeProvider);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Text(idt.icone ?? '🧬', style: const TextStyle(fontSize: 26)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(idt.titulo, style: alnText(17, weight: FontWeight.w800)),
                      Text('Nível ${idt.nivel} · ${idt.statusAvatar}', style: alnText(11.5, color: kAlnTextSec)),
                    ],
                  ),
                ),
                AlnPill(label: '${idt.coerencia}%', color: cor, icon: Icons.track_changes),
                const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
              ],
            ),
          ),
        ),
        if (idt.alerta != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 2),
            child: Text('⚠️ ${idt.alerta}', style: alnText(12, color: cor)),
          ),
        const SizedBox(height: 6),
        const Divider(color: kAlnBorder, height: 1),
        const SizedBox(height: 4),
        if (idt.tarefas.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Nenhuma batalha para hoje. Qual ação vital prova quem você é?',
              style: alnText(13, color: kAlnTextSec),
            ),
          ),
        for (final t in idt.tarefas) _LinhaTarefa(tarefa: t),
        TextButton.icon(
          icon: const Text('🤖'),
          label: const Text('Nova batalha vital para hoje'),
          onPressed: () => abrirAssistente(
            context,
            fluxo: 'tarefa',
            preset: {'identidade': idt.id, 'quando': toApiDate(DateTime.now())},
          ),
        ),
      ],
    );
  }
}

class _LinhaTarefa extends ConsumerWidget {
  final Tarefa tarefa;
  const _LinhaTarefa({required this.tarefa});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = tarefa;
    final cor = t.vital ? kCorBatalhas : kCorTarefas;
    final sub = [
      tarefaSubtitulo(t, DateTime.now()),
      if (t.visaoTitulo != null) '✨ ${t.visaoTitulo}',
    ].whereType<String>().join(' · ');
    return AlnLinha(
      lead: SizedBox(
        width: 24,
        height: 24,
        child: Checkbox(
          value: t.feitaHoje,
          side: const BorderSide(color: kAlnTextSec, width: 1.5),
          activeColor: cor,
          onChanged: (v) async {
            if (!t.diaria) {
              // Tarefa única: conclui e, se vital, pergunta pela vitória.
              await concluirTarefa(
                context,
                ref,
                id: t.id,
                feito: v == true,
                vital: t.vital,
                titulo: t.titulo,
                projectId: t.projectId,
                visionId: t.visionId,
                identityId: t.identityId,
              );
              return;
            }
            try {
              final rec = await ref.read(alinhamentoRepositoryProvider).marcarHoje(t.id, v == true);
              if (context.mounted) alnRecompensa(context, rec);
            } catch (e) {
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
            }
            ref.invalidate(hojeProvider);
          },
        ),
      ),
      texto: '${t.vital ? '⚔️ ' : ''}${t.titulo}',
      riscado: t.feitaHoje,
      subtitulo: sub.isEmpty ? null : sub,
      trailing: Padding(
        padding: const EdgeInsets.only(top: 2, left: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (t.atrasada) ...[const AlnPill(label: 'Atrasada', color: Color(0xFFF87171)), const SizedBox(width: 4)],
            if (t.diaria && t.feitaHoje && t.miniHoje) const AlnPill(label: '½ mini', color: Color(0xFF10B981)),
            if (t.diaria && !t.feitaHoje && (t.versaoMini ?? 0) > 0) ...[
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () async {
                  try {
                    final rec = await ref.read(alinhamentoRepositoryProvider).marcarHoje(t.id, true, mini: true);
                    if (context.mounted) alnRecompensa(context, rec);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                    }
                  }
                  ref.invalidate(hojeProvider);
                },
                child: Text('½ mini ${t.versaoMini}min', style: alnText(11.5, weight: FontWeight.w700)),
              ),
              const SizedBox(width: 4),
            ],
            if (!t.feitaHoje && t.xpPrevisto > 0)
              Tooltip(
                message: [
                  'XP ao vencer hoje',
                  if (t.visionId != null) 'inclui +50% por servir a uma visão',
                  if (t.diaria && t.vital && t.sequencia + 1 >= 3) 'inclui bônus de sequência',
                ].join(' · '),
                child: Text(
                  '+${t.xpPrevisto} XP',
                  style: alnText(11.5, weight: FontWeight.w800, color: kAlnGold),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Execução de visões ainda sem ID (não conta XP em nenhuma identidade).
class _BlocoSemId extends StatelessWidget {
  final List<Tarefa> tarefas;
  const _BlocoSemId({required this.tarefas});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Sem ID Pessoal',
        style: alnText(15, weight: FontWeight.w800, color: kAlnGold),
      ),
      const SizedBox(height: 2),
      Text(
        'Conecte estas tarefas (ou a visão delas) a um ID para que contem XP e coerência.',
        style: alnText(12, color: kAlnTextSec),
      ),
      const SizedBox(height: 6),
      for (final t in tarefas) _LinhaTarefa(tarefa: t),
    ],
  );
}

class _SemIds extends StatelessWidget {
  const _SemIds();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kAlnBorder),
    ),
    child: Column(
      children: [
        const Icon(Icons.fingerprint_rounded, color: kAlnPrimary, size: 36),
        const SizedBox(height: 10),
        Text(
          'Comece criando seu ID Pessoal — a identidade que você está construindo. '
          'As batalhas vitais dele aparecem aqui todo dia.',
          textAlign: TextAlign.center,
          style: alnText(13.5, color: kAlnTextSec),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
          onPressed: () => abrirAssistente(context, fluxo: 'id'),
          child: const Text('Criar ID Pessoal (guiado)'),
        ),
      ],
    ),
  );
}

/// Equilíbrio no dia: cada pilar com os hábitos de hoje e o tempo da semana contra o alvo.
class _FaixaPilares extends ConsumerWidget {
  final HojeDados hoje;
  const _FaixaPilares({required this.hoje});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dados = ref.watch(pilaresProvider).valueOrNull;
    if (dados == null || dados.pilares.isEmpty) return const SizedBox.shrink();
    final tarefas = [for (final i in hoje.identidades) ...i.tarefas, ...hoje.semId];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Pilares hoje', style: alnText(14, weight: FontWeight.w800)),
            const Spacer(),
            if (dados.vida != null)
              Text(
                'Equilíbrio da vida ${dados.vida!.indice}%',
                style: alnText(12, weight: FontWeight.w700, color: coerenciaColor(dados.vida!.indice)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: dados.pilares.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) => _PilarHoje(
              resumo: dados.pilares[i],
              tarefas: tarefas.where((t) => t.pillarId == dados.pilares[i].pilar.id).toList(),
            ),
          ),
        ),
      ],
    );
  }
}

class _PilarHoje extends ConsumerWidget {
  final PilarResumo resumo;
  final List<Tarefa> tarefas;
  const _PilarHoje({required this.resumo, required this.tarefas});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = resumo.pilar;
    final s = resumo.stats;
    final cor = coerenciaColor(s.equilibrioIndice);
    final feitos = tarefas.where((t) => t.feitaHoje).length;
    final alvoFrac = s.metaSemanalMin == null || s.metaSemanalMin == 0
        ? null
        : (s.minutosSemana / s.metaSemanalMin!).clamp(0.0, 1.0);
    return Material(
      color: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cor.withValues(alpha: 0.4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          await context.push('/alinhamento/pilares/${p.id}');
          ref.invalidate(pilaresProvider);
          ref.invalidate(hojeProvider);
        },
        child: Container(
          width: 168,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(p.icone ?? '🏛️', style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      p.titulo,
                      overflow: TextOverflow.ellipsis,
                      style: alnText(12.5, weight: FontWeight.w700),
                    ),
                  ),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                tarefas.isEmpty ? 'Nada hoje' : '$feitos/${tarefas.length} hoje',
                style: alnText(
                  12,
                  weight: FontWeight.w700,
                  color: tarefas.isNotEmpty && feitos == tarefas.length ? const Color(0xFF10B981) : Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              if (alvoFrac != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: alvoFrac,
                    minHeight: 4,
                    backgroundColor: kAlnBorder,
                    valueColor: AlwaysStoppedAnimation(cor),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${duracaoMin(s.minutosSemana)} de ${duracaoMin(s.metaSemanalMin!)} na semana',
                  style: alnText(10, color: kAlnTextSec),
                ),
              ] else
                Text('${duracaoMin(s.minutosSemana)} na semana', style: alnText(10, color: kAlnTextSec)),
            ],
          ),
        ),
      ),
    );
  }
}
