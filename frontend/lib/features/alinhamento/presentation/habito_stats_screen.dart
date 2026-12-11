import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'coerencia_widgets.dart';
import 'rotina_widgets.dart';

/// Tela de estatísticas detalhadas e loop de um hábito específico.
class HabitoStatsScreen extends ConsumerWidget {
  final String habitId;

  const HabitoStatsScreen({super.key, required this.habitId});

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    ref.invalidate(habitosProvider);
    ref.invalidate(hojeProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dados = ref.watch(habitosProvider);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.acao),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: Text('Estatísticas do Hábito', style: alnText(19, weight: FontWeight.w800, spacing: -0.3)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: kAlnBorder),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: Text('Editar', style: alnText(13, weight: FontWeight.w700)),
              onPressed: () async {
                await context.push('/alinhamento/habitos/$habitId');
                ref.invalidate(habitosProvider);
              },
            ),
          ),
        ],
      ),
      body: dados.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Erro ao carregar estatísticas: $e', style: alnText(13.5, color: kAlnTextSec), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                  onPressed: () => ref.invalidate(habitosProvider),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
        ),
        data: (d) {
          final h = d.habitos.where((item) => item.id == habitId).firstOrNull;
          if (h == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Hábito não encontrado.', style: alnText(15, color: kAlnTextSec)),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                    onPressed: () => context.pop(),
                    child: const Text('Voltar'),
                  ),
                ],
              ),
            );
          }

          final s = h.habito;
          final repo = ref.read(alinhamentoRepositoryProvider);
          final qualidade = s?.qualidadePct ?? 0;
          final qColor = s?.qualidadePct != null ? coerenciaColor(qualidade) : kAlnTextSec;
          final accentColor = h.mauHabito
              ? const Color(0xFFEF4444)
              : h.feitaHoje
              ? const Color(0xFF10B981)
              : kAlnPrimary;

          final hoje = DateTime.now();
          final hojeD = DateTime(hoje.year, hoje.month, hoje.day);
          String dia(DateTime? dt) {
            if (dt == null) return '—';
            final diff = dt.difference(hojeD).inDays;
            if (diff == 0) return 'Hoje';
            if (diff == 1) return 'Amanhã';
            if (diff == -1) return 'Ontem';
            return dataLonga(dt).substring(0, 5);
          }

          final semanaFeitos = s?.feitosSemana ?? s?.feitosNaSemanaAtual ?? 0;
          final semanaAlvo = (s != null && s.esperadosSemana > 0)
              ? s.esperadosSemana
              : (h.frequenciaSemanal ?? (h.diasFixos.isNotEmpty ? h.diasFixos.length : 7));

          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => ref.invalidate(habitosProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. HERO HEADER
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                accentColor.withValues(alpha: 0.16),
                                kAlnSurface,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: accentColor.withValues(alpha: 0.35)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: accentColor.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: accentColor.withValues(alpha: 0.4)),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      h.mauHabito
                                          ? '🛡️'
                                          : h.vital
                                          ? '⚔️'
                                          : '⚡',
                                      style: const TextStyle(fontSize: 22),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          h.titulo,
                                          style: alnText(21, weight: FontWeight.w800, spacing: -0.3),
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              [
                                                h.agendaLabel,
                                                if (h.bloco != null) '${h.bloco!.emoji} ${h.bloco!.label}',
                                                if (h.horario != null) '🕒 ${h.horario}',
                                              ].join(' · '),
                                              style: alnText(12.5, color: kAlnTextSec),
                                            ),
                                            AlnPill(
                                              label: !h.ativo
                                                  ? 'Inativo'
                                                  : h.feitaHoje
                                                  ? (h.miniHoje ? '½ Mini hoje' : '✓ Feito hoje')
                                                  : (s?.programadoHoje == true ? 'Programado hoje' : 'Em dia'),
                                              color: !h.ativo ? kAlnTextSec : accentColor,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Switch(
                                        value: h.ativo,
                                        activeThumbColor: kAlnPrimary,
                                        onChanged: (v) => _run(
                                          context,
                                          ref,
                                          () => repo.updateRegistro('tarefa', h.id, {'ativo': v}),
                                        ),
                                      ),
                                      Text(
                                        h.ativo ? 'Ativo' : 'Pausado',
                                        style: alnText(11, color: kAlnTextSec),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              if (h.ativo && s != null && (s.programadoHoje || h.feitaHoje)) ...[
                                const SizedBox(height: 16),
                                const Divider(color: kAlnBorder, height: 1),
                                const SizedBox(height: 14),
                                if (h.feitaHoje)
                                  Row(
                                    children: [
                                      AlnPill(
                                        label: h.mauHabito
                                            ? '🛡️ Dia limpo hoje (resistido)'
                                            : h.miniHoje
                                            ? '½ Versão mini concluída hoje'
                                            : '✓ Concluído hoje',
                                        color: const Color(0xFF10B981),
                                      ),
                                      const SizedBox(width: 8),
                                      TextButton(
                                        onPressed: () => _run(context, ref, () => repo.marcarHoje(h.id, false)),
                                        child: const Text('Desfazer'),
                                      ),
                                    ],
                                  )
                                else
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 8,
                                    children: [
                                      FilledButton.icon(
                                        style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                                        icon: const Icon(Icons.check_rounded, size: 18),
                                        label: Text(
                                          h.valorIdealHabito > 0
                                              ? 'Registrar Completo · ${h.habitoPorTempo ? duracaoMin(h.minutos) : Tarefa.fmtQtdHabito(h.valorIdealHabito, h.unidadeHabito)}'
                                              : 'Registrar Completo',
                                        ),
                                        onPressed: () => _run(context, ref, () async {
                                          final rec = await repo.marcarHoje(h.id, true);
                                          if (context.mounted) alnRecompensa(context, rec);
                                        }),
                                      ),
                                      if ((h.valorMiniHabito ?? 0) > 0)
                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: Colors.white,
                                            side: const BorderSide(color: kAlnBorder),
                                          ),
                                          onPressed: () => _run(context, ref, () async {
                                            final rec = await repo.marcarHoje(h.id, true, mini: true);
                                            if (context.mounted) alnRecompensa(context, rec);
                                          }),
                                          child: Text(
                                            '½ Mini · ${h.habitoPorTempo ? duracaoMin(h.versaoMini!) : Tarefa.fmtQtdHabito(h.valorMiniHabito!, h.unidadeHabito)}',
                                          ),
                                        ),
                                    ],
                                  ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 2. 4 KPI CARDS
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final w = constraints.maxWidth;
                            final cols = w >= 760 ? 4 : 2;
                            const gap = 12.0;
                            final cardW = (w - gap * (cols - 1)) / cols;
                            return Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children: [
                                _KpiCard(
                                  width: cardW,
                                  icon: Icons.local_fire_department_rounded,
                                  color: kAlnGold,
                                  label: h.mauHabito ? 'Dias Limpos' : 'Sequência Atual',
                                  value: '${h.sequencia} ${h.sequencia == 1 ? 'dia' : 'dias'}',
                                  subtitle: h.sequencia > 0 ? 'Ritmo ativo' : 'Comece hoje',
                                ),
                                _KpiCard(
                                  width: cardW,
                                  icon: Icons.verified_rounded,
                                  color: qColor,
                                  label: 'Qualidade',
                                  value: s?.qualidadePct != null ? '$qualidade%' : '—',
                                  subtitle: s?.statusTempo.isNotEmpty == true ? s!.statusTempo : 'Sem histórico',
                                  progress: s?.qualidadePct != null ? (qualidade / 100).clamp(0.0, 1.0) : null,
                                ),
                                _KpiCard(
                                  width: cardW,
                                  icon: Icons.calendar_view_week_rounded,
                                  color: const Color(0xFF22D3EE),
                                  label: 'Semana Atual',
                                  value: '$semanaFeitos / $semanaAlvo',
                                  subtitle: semanaAlvo > 0
                                      ? '${((semanaFeitos / semanaAlvo) * 100).clamp(0, 100).round()}% da meta semanal'
                                      : 'Frequência livre',
                                  progress: semanaAlvo > 0 ? (semanaFeitos / semanaAlvo).clamp(0.0, 1.0) : null,
                                ),
                                _KpiCard(
                                  width: cardW,
                                  icon: Icons.check_circle_outline_rounded,
                                  color: const Color(0xFF10B981),
                                  label: 'Check-ins Totais',
                                  value: '${s?.execucoesTotal ?? 0}×',
                                  subtitle: '${s?.minis ?? 0} em versão mini',
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),

                        // 3. RITMO & EXECUÇÃO + CONEXÕES (LADO A LADO EM DESKTOP)
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final wide = constraints.maxWidth >= 760;
                            final left = _SectionCard(
                              title: '⏱️ Ritmo, Dose e Prática',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 20,
                                    runSpacing: 12,
                                    children: [
                                      _StatItem(
                                        label: 'Meta Ideal',
                                        value: h.valorIdealHabito > 0
                                            ? (h.habitoPorTempo
                                                  ? duracaoMin(h.minutos)
                                                  : Tarefa.fmtQtdHabito(h.valorIdealHabito, h.unidadeHabito))
                                            : '—',
                                      ),
                                      _StatItem(
                                        label: 'Versão Mini',
                                        value: (h.valorMiniHabito ?? 0) > 0
                                            ? (h.habitoPorTempo
                                                  ? duracaoMin(h.versaoMini!)
                                                  : Tarefa.fmtQtdHabito(h.valorMiniHabito!, h.unidadeHabito))
                                            : '—',
                                      ),
                                      if (h.habitoPorTempo && s != null) ...[
                                        _StatItem(label: 'Prática Acumulada', value: duracaoMin(s.praticaMin)),
                                        _StatItem(
                                          label: 'Média por Sessão',
                                          value: s.mediaMin == null ? '—' : duracaoMin(s.mediaMin!),
                                        ),
                                      ],
                                      _StatItem(label: 'Último Registro', value: dia(s?.ultimaVez)),
                                      _StatItem(label: 'Próxima Execução', value: h.ativo ? dia(s?.proxima) : 'Pausado'),
                                    ],
                                  ),
                                  if (s?.qualidadePct != null) ...[
                                    const SizedBox(height: 16),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('Consistência de Qualidade', style: alnText(12, color: kAlnTextSec)),
                                        Text('$qualidade%', style: alnText(12, weight: FontWeight.w800, color: qColor)),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: (qualidade / 100).clamp(0.0, 1.0),
                                        minHeight: 7,
                                        backgroundColor: kAlnSurfaceAlt,
                                        valueColor: AlwaysStoppedAnimation<Color>(qColor),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );

                            final right = _SectionCard(
                              title: '🧬 Conexões de Alinhamento',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      if (h.pilaresInfo.isNotEmpty)
                                        for (final p in h.pilaresInfo)
                                          AlnPill(label: '${p.icone ?? '🏛️'} ${p.titulo}', color: const Color(0xFF22D3EE))
                                      else if (h.pilarTitulo != null)
                                        AlnPill(
                                          label: '${h.pilarIcone ?? '🏛️'} ${h.pilarTitulo}',
                                          color: const Color(0xFF22D3EE),
                                        ),
                                      if (h.identidadeTitulo != null)
                                        AlnPill(
                                          label: '${h.identidadeIcone ?? '🧬'} ${h.identidadeTitulo}',
                                          color: kAlnPrimary,
                                        ),
                                      if (h.livroInfo != null)
                                        AlnPill(label: '📚 ${h.livroInfo!.titulo}', color: kAlnGold),
                                      AlnPill(label: '+${h.xpPrevisto} XP por execução', color: const Color(0xFF10B981)),
                                    ],
                                  ),
                                  if (h.pilaresInfo.isEmpty &&
                                      h.pilarTitulo == null &&
                                      h.identidadeTitulo == null &&
                                      h.livroInfo == null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Conecte este hábito a um Pilar ou Identidade na tela de edição para fortalecer seu propósito.',
                                      style: alnText(12.5, color: kAlnTextSec),
                                    ),
                                  ],
                                ],
                              ),
                            );

                            if (!wide) {
                              return Column(
                                children: [
                                  left,
                                  const SizedBox(height: 16),
                                  right,
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 3, child: left),
                                const SizedBox(width: 16),
                                Expanded(flex: 2, child: right),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),

                        // 4. LOOP DO HÁBITO (GATILHO -> DESEJO -> RECOMPENSA)
                        _SectionCard(
                          title: h.mauHabito ? '🛡️ Estratégia Anti-Hábito' : '🔁 Loop do Hábito & Anatomia',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (h.mauHabito) ...[
                                _LoopRow(
                                  icon: '⚠️',
                                  label: 'Gatilho de Recaída',
                                  value: h.gatilhoRecaida,
                                  fallback: 'Não definido',
                                ),
                                _LoopRow(
                                  icon: '🚧',
                                  label: 'Como Evitar',
                                  value: h.comoEvitar,
                                  fallback: 'Não definido',
                                ),
                                _LoopRow(
                                  icon: '🔄',
                                  label: 'Substituição Saudável',
                                  value: h.substituicao,
                                  fallback: 'Não definida',
                                ),
                                _LoopRow(
                                  icon: '⚖️',
                                  label: 'Consequência',
                                  value: h.consequencia,
                                  fallback: 'Não definida',
                                ),
                              ] else ...[
                                _LoopRow(
                                  icon: '🔔',
                                  label: 'Gatilho (Deixa)',
                                  value: h.gatilho,
                                  fallback: 'Defina "Depois de ___, eu vou ___" para ativar no piloto automático.',
                                ),
                                _LoopRow(
                                  icon: '🔥',
                                  label: 'Desejo (Motivação)',
                                  value: (h.desejo ?? h.motivacao)?.toString(),
                                  fallback: 'Qual benefício emocional ou prático torna esse hábito atraente?',
                                ),
                                _LoopRow(
                                  icon: '🎁',
                                  label: 'Recompensa',
                                  value: h.recompensa,
                                  fallback: 'O que te satisfaz imediatamente após concluir?',
                                ),
                              ],
                              if (h.simplicidade.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    for (final entry in h.simplicidade.entries)
                                      AlnPill(label: '${entry.key}: ${entry.value}/5', color: kAlnTextSec),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final double width;
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String subtitle;
  final double? progress;

  const _KpiCard({
    required this.width,
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.subtitle,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: alnText(12, color: kAlnTextSec, weight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(value, style: alnText(22, weight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: alnText(11.5, color: kAlnTextSec),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (progress != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  backgroundColor: kAlnSurfaceAlt,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: alnText(15.5, weight: FontWeight.w800)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;

  const _StatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: alnText(11, color: kAlnTextSec)),
        const SizedBox(height: 2),
        Text(value, style: alnText(14, weight: FontWeight.w700)),
      ],
    );
  }
}

class _LoopRow extends StatelessWidget {
  final String icon;
  final String label;
  final String? value;
  final String fallback;

  const _LoopRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.fallback,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(icon, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: alnText(12, weight: FontWeight.w700, color: Colors.white)),
                const SizedBox(height: 2),
                Text(
                  hasValue ? value!.trim() : fallback,
                  style: alnText(12.5, color: hasValue ? kAlnTextSec : kAlnTextSec.withValues(alpha: 0.7)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

