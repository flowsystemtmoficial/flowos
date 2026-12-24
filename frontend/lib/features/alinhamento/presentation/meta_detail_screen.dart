import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import '../data/visao.dart' show toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'coerencia_widgets.dart';
import 'meta_processos_widgets.dart';
import 'registros_widgets.dart';
import '../../cerebro/presentation/pclr_screen.dart' show EstudosDaMetaSecao;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);

/// Página da meta: progresso, prazo e meta diária, ciclo maior/menores, planos de ação e revisão.
class MetaDetailScreen extends ConsumerWidget {
  final String metaId;
  const MetaDetailScreen({super.key, required this.metaId});

  void _recarregar(WidgetRef ref) {
    ref.invalidate(metaProvider(metaId));
    ref.invalidate(metasProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final det = ref.watch(metaProvider(metaId));
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (det.valueOrNull != null)
            IconButton(
              tooltip: det.valueOrNull!.meta.foco ? 'Tirar do foco' : 'Colocar em foco (máx. 3)',
              icon: Icon(det.valueOrNull!.meta.foco ? Icons.star_rounded : Icons.star_outline_rounded, color: kAlnGold),
              onPressed: () async {
                try {
                  await ref.read(alinhamentoRepositoryProvider).updateRegistro('meta', metaId, {
                    'foco': !det.valueOrNull!.meta.foco,
                  });
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
                _recarregar(ref);
                ref.invalidate(hojeProvider);
              },
            ),
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_rounded),
            onPressed: () async {
              await context.push('/alinhamento/metas/$metaId/editar');
              _recarregar(ref);
            },
          ),
          IconButton(
            tooltip: 'Excluir',
            icon: const Icon(Icons.delete_outline_rounded, color: _vermelho),
            onPressed: () => _excluir(context, ref),
          ),
        ],
      ),
      body: det.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(metaProvider(metaId))),
        data: (d) => _Pagina(d: d, recarregar: () => _recarregar(ref)),
      ),
    );
  }

  Future<void> _excluir(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Excluir meta?', style: alnText(17, weight: FontWeight.w800)),
        content: Text(
          'Os ciclos menores e os planos de ação continuam existindo, apenas sem esta meta.',
          style: alnText(14, color: kAlnTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir', style: TextStyle(color: _vermelho)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(alinhamentoRepositoryProvider).removeRegistro('meta', metaId);
    ref.invalidate(metasProvider);
    if (context.mounted) context.pop();
  }
}

class _Pagina extends ConsumerWidget {
  final MetaDetalhe d;
  final VoidCallback recarregar;
  const _Pagina({required this.d, required this.recarregar});

  Future<void> _atualizar(BuildContext context, WidgetRef ref, Map<String, dynamic> dados) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).updateRegistro('meta', d.meta.id, dados);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      recarregar();
      return;
    }
    recarregar();
    // Fechamento do ciclo: acabou de atingir a meta → registrar a conquista.
    if (d.meta.atingida) return;
    final novo = await ref.read(metaProvider(d.meta.id).future);
    if (novo.meta.atingida && !(novo.meta.calc?.conquistaRegistrada ?? true) && context.mounted) {
      await registrarFechamento(context, ref, novo.meta);
      recarregar();
    }
  }

  Future<void> _registrarProgresso(BuildContext context, WidgetRef ref) async {
    final m = d.meta;
    final ctrl = TextEditingController();
    final valor = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Registrar progresso', style: alnText(17, weight: FontWeight.w800)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          style: alnText(15),
          decoration: alnInputDecoration(
            label: 'Quanto avançou (${m.unidade ?? 'unidades'})',
            hint: 'Ex: 12 (use negativo para corrigir)',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text.trim().replaceAll(',', '.'))),
            child: const Text('Somar'),
          ),
        ],
      ),
    );
    if (valor == null || !context.mounted) return;
    await _atualizar(context, ref, {'atual': (m.atual + valor).clamp(0, double.infinity)});
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = d.meta;
    final c = m.calc!;
    final cor = c.atingida ? _verde : coerenciaColor(c.progresso);
    final atrasada = !c.atingida && (c.diasRestantes ?? 0) < 0;
    final escopo = EscopoRegistro(
      goalId: m.id,
      identityId: m.identityId,
      visionId: m.visionId,
      pillarId: m.pillarId,
      onChanged: recarregar,
    );

    return ListView(
      padding: const EdgeInsets.only(bottom: 60),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [if (m.ciclo != null) 'META ${m.ciclo!.label.toUpperCase()}' else 'META', '${c.ano}'].join(' · '),
                style: alnText(10.5, weight: FontWeight.w800, color: kAlnPrimary, spacing: 1.3),
              ),
              const SizedBox(height: 4),
              Text(m.titulo, style: alnText(26, weight: FontWeight.w800, spacing: -0.5)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  AlnPill(label: c.status, color: cor),
                  if (m.prioridade != null)
                    AlnPill(label: '${m.prioridade!.emoji} Prioridade ${m.prioridade!.label}', color: kAlnTextSec),
                  AlnPill(label: c.deadline, color: atrasada ? _vermelho : kAlnTextSec),
                ],
              ),
              const SizedBox(height: 18),

              // ── Progresso ──
              Container(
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
                        Expanded(
                          child: Text(
                            m.alvo == null
                                ? 'Progresso'
                                : '${numeroCurto(c.valorTotal)} de ${numeroCurto(m.alvo!)} ${m.unidade ?? ''}'.trim(),
                            style: alnText(14, weight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          '${c.progresso}%',
                          style: alnText(24, weight: FontWeight.w900, color: cor),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: c.progresso / 100,
                        minHeight: 12,
                        backgroundColor: kAlnBorder,
                        valueColor: AlwaysStoppedAnimation(cor),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 18,
                      runSpacing: 10,
                      children: [
                        _kpi(
                          'Meta diária',
                          c.metaDiaria == null ? '—' : '${numeroCurto(c.metaDiaria!)} ${m.unidade ?? ''}/dia'.trim(),
                        ),
                        _kpi('Dias restantes', c.diasRestantes == null ? '—' : '${c.diasRestantes}'),
                        _kpi('Data alvo', m.dataAlvo == null ? '—' : dataLonga(m.dataAlvo!)),
                        _kpi('Conquista', m.atingidaEm == null ? '—' : dataLonga(m.atingidaEm!)),
                        if (m.alvo != null && c.falta != null)
                          _kpi('Falta', '${numeroCurto(c.falta!)} ${m.unidade ?? ''}'.trim()),
                      ],
                    ),
                    const Divider(color: kAlnBorder, height: 24),
                    Row(
                      children: [
                        if (m.alvo != null)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                            onPressed: c.atingida ? null : () => _registrarProgresso(context, ref),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Registrar progresso'),
                          ),
                        const Spacer(),
                        Text('Feito', style: alnText(13.5, weight: FontWeight.w700)),
                        Checkbox(
                          value: m.atingidaEm != null,
                          activeColor: _verde,
                          onChanged: (v) =>
                              _atualizar(context, ref, {'atingidaEm': v == true ? toApiDate(DateTime.now()) : null}),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (c.atingida && !c.conquistaRegistrada) ...[
                Material(
                  color: kAlnGold.withValues(alpha: 0.1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: kAlnGold.withValues(alpha: 0.4)),
                  ),
                  child: ListTile(
                    leading: const Text('🏆', style: TextStyle(fontSize: 22)),
                    title: Text('Meta atingida! Feche o ciclo', style: alnText(14, weight: FontWeight.w800)),
                    subtitle: Text('Registre a conquista e o que funcionou.', style: alnText(12, color: kAlnTextSec)),
                    trailing: const Icon(Icons.chevron_right_rounded, color: kAlnGold),
                    onTap: () async {
                      await registrarFechamento(context, ref, m);
                      recarregar();
                    },
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (!c.atingida) ...[RitmoCard(meta: m), const SizedBox(height: 14)],

              // ── Conexões ──
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (c.sonhoTitulo != null)
                    _conexao(context, '🚀', 'Grande sonho', c.sonhoTitulo!, '/alinhamento/visoes/${m.visionId}'),
                  if (c.pilarTitulo != null)
                    _conexao(
                      context,
                      c.pilarIcone ?? '🏛️',
                      'Pilar',
                      c.pilarTitulo!,
                      '/alinhamento/pilares/${m.pillarId}',
                    ),
                  if (c.identidadeTitulo != null)
                    _conexao(
                      context,
                      c.identidadeIcone ?? '🧬',
                      'ID Pessoal',
                      c.identidadeTitulo!,
                      '/alinhamento/ids/${m.identityId}',
                    ),
                  if (c.sonhoTitulo == null && c.pilarTitulo == null && c.identidadeTitulo == null)
                    Text(
                      'Sem conexões: edite a meta para ligá-la a um grande sonho, pilar ou ID.',
                      style: alnText(12, color: kAlnGold),
                    ),
                ],
              ),
              const SizedBox(height: 28),

              // ── Processos vitais ──
              ProcessosVitaisSecao(d: d, recarregar: recarregar),
              const SizedBox(height: 28),

              // ── O que estudar para atingir (Segundo Cérebro · PCLR) ──
              Text('📚 O que estudar para atingir', style: alnText(15, weight: FontWeight.w700)),
              const SizedBox(height: 8),
              EstudosDaMetaSecao(metaId: d.meta.id, corTexto: Colors.white, corSec: kAlnTextSec),
              const SizedBox(height: 28),

              // ── Ciclos ──
              _Ciclos(d: d, recarregar: recarregar),
              const SizedBox(height: 28),

              // ── Planos de ação ──
              TarefasSecao(
                escopo: escopo,
                tarefas: d.planos,
                filtroVital: null,
                novaVital: false,
                titulo: 'Planos de Ação',
                emoji: '🗺️',
                cor: kCorTarefas,
                pergunta: 'Os passos concretos que levam esta meta até o fim.',
                hint: 'Novo passo do plano',
              ),
              const SizedBox(height: 28),

              // ── Revisão de performance ──
              _Revisao(texto: m.revisao, onSalvar: (t) => _atualizar(context, ref, {'revisao': t})),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kpi(String label, String valor) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(valor, style: alnText(15, weight: FontWeight.w800)),
      Text(label, style: alnText(11, color: kAlnTextSec)),
    ],
  );

  Widget _conexao(BuildContext context, String icone, String rotulo, String valor, String rota) => ActionChip(
    avatar: Text(icone),
    label: Text('$rotulo: $valor', overflow: TextOverflow.ellipsis),
    labelStyle: alnText(12, weight: FontWeight.w600),
    backgroundColor: kAlnSurface,
    side: const BorderSide(color: kAlnBorder),
    onPressed: () => context.push(rota),
  );
}

/// Ciclo maior (onde esta meta se encaixa) e ciclos menores (em que ela se divide).
class _Ciclos extends ConsumerWidget {
  final MetaDetalhe d;
  final VoidCallback recarregar;
  const _Ciclos({required this.d, required this.recarregar});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = d.meta;
    final c = m.calc!;
    Widget linha(Meta x) {
      final p = x.progressoAtual;
      final cor = x.atingida ? _verde : coerenciaColor(p);
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () async {
          await context.push('/alinhamento/metas/${x.id}');
          recarregar();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(x.atingida ? '✅' : '🎯', style: const TextStyle(fontSize: 13)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${x.ciclo != null ? '[${x.ciclo!.label}] ' : ''}${x.titulo}',
                      style: alnText(13.5, color: x.atingida ? kAlnTextSec : Colors.white),
                    ),
                  ),
                  if (x.alvo != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        '${numeroCurto(x.calc?.valorTotal ?? x.atual)}/${numeroCurto(x.alvo!)}',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                    ),
                  Text(
                    '$p%',
                    style: alnText(12, weight: FontWeight.w800, color: cor),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: p / 100,
                  minHeight: 4,
                  backgroundColor: kAlnBorder,
                  valueColor: AlwaysStoppedAnimation(cor),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (d.cicloMaior != null) ...[
          AlnSubSecao(
            titulo: 'Ciclo maior',
            emoji: '⬆️',
            cor: kAlnPrimary,
            pergunta:
                'A meta maior que esta ajuda a construir — progresso do ciclo maior: '
                '${c.progressoCicloMaior ?? d.cicloMaior!.progressoAtual}%.',
            children: [linha(d.cicloMaior!)],
          ),
          const SizedBox(height: 28),
        ],
        AlnSubSecao(
          titulo: 'Ciclos menores',
          emoji: '⬇️',
          cor: kCorMetas,
          pergunta: m.ciclo?.menor == null
              ? 'Divida a meta em etapas menores.'
              : 'Divida em metas ${m.ciclo!.menor!.label.toLowerCase()}s — o progresso delas sobe para esta.',
          children: [
            if (d.ciclosMenores.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  [
                    if (m.alvo != null) 'Soma: ${numeroCurto(c.somaCiclosMenores)} ${m.unidade ?? ''}'.trim(),
                    if (c.mediaCiclosMenores != null) 'Média: ${c.mediaCiclosMenores}%',
                    '${d.ciclosMenores.where((x) => x.atingida).length}/${d.ciclosMenores.length} atingidas',
                  ].join(' · '),
                  style: alnText(12, weight: FontWeight.w700, color: kCorMetas),
                ),
              ),
            for (final x in d.ciclosMenores) linha(x),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: kAlnTextSec, padding: EdgeInsets.zero),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text('Nova meta de ciclo menor', style: alnText(13.5, color: kAlnTextSec)),
              onPressed: () async {
                final ciclo = m.ciclo?.menor;
                await context.push('/alinhamento/metas/nova?pai=${m.id}${ciclo != null ? '&ciclo=${ciclo.api}' : ''}');
                recarregar();
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _Revisao extends StatelessWidget {
  final String? texto;
  final ValueChanged<String> onSalvar;
  const _Revisao({required this.texto, required this.onSalvar});

  @override
  Widget build(BuildContext context) {
    final vazio = (texto ?? '').trim().isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AlnSecaoTitulo(titulo: 'Revisão de Performance', emoji: '📊', cor: kAlnGold, fontSize: 18),
        const SizedBox(height: 10),
        Material(
          color: kAlnGold.withValues(alpha: 0.07),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: kAlnGold.withValues(alpha: 0.3)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              final ctrl = TextEditingController(text: texto);
              final t = await showDialog<String>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: kAlnSurfaceAlt,
                  title: Text('Revisão de performance', style: alnText(17, weight: FontWeight.w800)),
                  content: SizedBox(
                    width: 520,
                    child: TextField(
                      controller: ctrl,
                      autofocus: true,
                      minLines: 5,
                      maxLines: 12,
                      textCapitalization: TextCapitalization.sentences,
                      style: alnText(14),
                      decoration: alnInputDecoration(
                        hint: 'O que funcionou, o que travou e o que muda no próximo ciclo?',
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                      onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                      child: const Text('Salvar'),
                    ),
                  ],
                ),
              );
              if (t != null) onSalvar(t);
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      vazio ? 'O que funcionou, o que travou e o que muda no próximo ciclo?' : texto!,
                      style: alnText(
                        14.5,
                        color: vazio ? const Color(0xFF6B7280) : Colors.white,
                      ).copyWith(height: 1.5, fontStyle: vazio ? FontStyle.italic : null),
                    ),
                  ),
                  const Icon(Icons.edit_rounded, size: 15, color: kAlnTextSec),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
