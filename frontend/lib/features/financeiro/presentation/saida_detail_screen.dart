import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../alinhamento/presentation/aln_page_widgets.dart' show AlnScaffold, AlnBottomNav;
import '../../alinhamento/presentation/alinhamento_theme.dart' hide dataLonga, statusColor;
import '../data/financeiro_repository.dart';
import '../data/saida.dart';
import 'financeiro_theme.dart';
import 'widgets/pagamento_sheet.dart';

class SaidaDetailScreen extends ConsumerWidget {
  final String saidaId;
  const SaidaDetailScreen({super.key, required this.saidaId});

  void _refresh(WidgetRef ref) {
    ref.invalidate(saidaDetalheProvider(saidaId));
    ref.invalidate(saidasProvider);
  }

  Future<void> _editar(BuildContext context, WidgetRef ref) async {
    final saved = await context.push<bool>('/financeiro/saidas/$saidaId/editar');
    if (saved == true) _refresh(ref);
  }

  Future<void> _excluir(BuildContext context, WidgetRef ref, Saida s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kFinSurfaceAlt,
        title: Text('Excluir saída?', style: finText(18, weight: FontWeight.w800)),
        content: Text(
          '"${s.descricao}" e todo o histórico de pagamentos serão removidos. Essa ação não pode ser desfeita.',
          style: finText(13, color: kFinTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Excluir', style: finText(14, weight: FontWeight.w800, color: kFinAtrasado)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(financeiroRepositoryProvider).removeSaida(s.id);
      ref.invalidate(saidasProvider);
      if (context.mounted) finPopOrHome(context);
    } catch (e) {
      if (context.mounted) _erro(context, e);
    }
  }

  Future<void> _pagar(BuildContext context, WidgetRef ref, Saida s) async {
    final ok = await showPagamentoSheet(context, s);
    if (ok) _refresh(ref);
  }

  Future<void> _estornar(BuildContext context, WidgetRef ref, Pagamento p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kFinSurfaceAlt,
        title: Text('Estornar pagamento?', style: finText(18, weight: FontWeight.w800)),
        content: Text(
          'O pagamento de ${brl(p.valor)} (competência ${dataLonga(p.competencia)}) será removido e o vencimento volta para essa data.',
          style: finText(13, color: kFinTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Estornar', style: finText(14, weight: FontWeight.w800, color: kFinAtrasado)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(financeiroRepositoryProvider).estornarPagamento(p.id);
      _refresh(ref);
    } catch (e) {
      if (context.mounted) _erro(context, e);
    }
  }

  Future<void> _abrirBoleto(BuildContext context, WidgetRef ref, Saida s) async {
    try {
      final url = await ref.read(financeiroRepositoryProvider).arquivoUrl(s.boletoStorageId!);
      if (url != null) await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) _erro(context, e);
    }
  }

  void _erro(BuildContext context, Object e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.redAccent),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(saidaDetalheProvider(saidaId));
    final width = MediaQuery.of(context).size.width;
    final hPad = width >= 900 ? (width - 760) / 2 : 20.0;

    return AlnScaffold(
      navIndex: AlnBottomNav.financeiro,
      backgroundColor: kAlnBackground,
      appBar: finAppBar(
        context,
        'Detalhes da saída',
        actions: async.hasValue
            ? [
                IconButton(
                  tooltip: 'Editar',
                  onPressed: () => _editar(context, ref),
                  icon: const Icon(Icons.edit_rounded, color: Colors.white),
                ),
                IconButton(
                  tooltip: 'Excluir',
                  onPressed: () => _excluir(context, ref, async.value!.saida),
                  icon: const Icon(Icons.delete_outline_rounded, color: kFinAtrasado),
                ),
                const SizedBox(width: 6),
              ]
            : null,
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(e.toString().replaceFirst('Exception: ', ''),
                textAlign: TextAlign.center, style: finText(13, color: kFinTextSec)),
          ),
        ),
        data: (d) {
          final s = d.saida;
          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () => ref.refresh(saidaDetalheProvider(saidaId).future),
            child: ListView(
              padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 60),
              children: [
                _Hero(saida: s, onPagar: () => _pagar(context, ref, s)),
                const SizedBox(height: 14),
                if (s.parcelado) ...[
                  _ParcelamentoCard(saida: s),
                  const SizedBox(height: 14),
                ],
                _DetalhesCard(saida: s),
                const SizedBox(height: 14),
                if (s.temBoleto) ...[
                  _BoletoCard(saida: s, onOpen: () => _abrirBoleto(context, ref, s)),
                  const SizedBox(height: 14),
                ],
                if (s.observacoes != null && s.observacoes!.isNotEmpty) ...[
                  FinGlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FinEyebrow('Observações'),
                        const SizedBox(height: 10),
                        Text(s.observacoes!, style: finText(13.5, color: Colors.white70)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                _PagamentosCard(
                  pagamentos: d.pagamentos,
                  onEstornar: (p) => _estornar(context, ref, p),
                ),
                const SizedBox(height: 14),
                _HistoricoCard(eventos: d.historico),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final Saida saida;
  final VoidCallback onPagar;
  const _Hero({required this.saida, required this.onPagar});

  @override
  Widget build(BuildContext context) {
    final s = saida;
    final sc = statusColor(s.status);
    final catColor = categoriaColor(s.categoria);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [sc.withValues(alpha: 0.2), kFinSurface.withValues(alpha: 0.92), kFinSurface.withValues(alpha: 0.92)],
        ),
        border: Border.all(color: sc.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: catColor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(16)),
                child: Icon(categoriaIcon(s.categoria), color: catColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.descricao, style: finText(19, weight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(s.categoria, style: finText(12.5, color: kFinTextSec)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(s.parcelado ? 'VALOR DA PARCELA' : 'VALOR MENSAL',
              style: finText(9.5, weight: FontWeight.w800, color: kFinTextSec, spacing: 1.4)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(brl(s.valorMensal), style: finText(32, weight: FontWeight.w900, spacing: -1)),
                ),
              ),
              if (s.valorEstimado) ...[
                const SizedBox(width: 8),
                const Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: FinStatusPill(label: 'Estimado', color: Colors.white70, icon: Icons.tune_rounded),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FinStatusPill(label: s.status.label, color: sc, icon: statusIcon(s.status)),
              Text(vencimentoLabel(s), style: finText(12.5, weight: FontWeight.w600, color: Colors.white70)),
            ],
          ),
          if (!s.quitado) ...[
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: onPagar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: s.pagoEsteMes ? Colors.white.withValues(alpha: 0.08) : kFinPrimary,
                  foregroundColor: s.pagoEsteMes ? Colors.white : Colors.black,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.check_rounded),
                label: Text(
                  s.pagoEsteMes ? 'Antecipar próximo pagamento' : 'Registrar pagamento',
                  style: finText(14.5, weight: FontWeight.w800, color: s.pagoEsteMes ? Colors.white : Colors.black),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ParcelamentoCard extends StatelessWidget {
  final Saida saida;
  const _ParcelamentoCard({required this.saida});

  @override
  Widget build(BuildContext context) {
    final s = saida;
    final pct = (s.parcelasPagasPct ?? 0) / 100;
    final progresso = s.progresso ?? ProgressoParcelamento.emAndamento;
    final cor = progressoColor(progresso);

    return FinGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const FinEyebrow('Parcelamento', color: kFinQuitado),
              const Spacer(),
              FinStatusPill(label: progresso.label, color: cor),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: pct.clamp(0.0, 1.0),
                      strokeWidth: 9,
                      strokeCap: StrokeCap.round,
                      backgroundColor: Colors.white.withValues(alpha: 0.07),
                      valueColor: AlwaysStoppedAnimation(cor),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${(s.parcelasPagasPct ?? 0).toStringAsFixed(0)}%',
                              style: finText(20, weight: FontWeight.w900)),
                          Text('pagas', style: finText(10, color: kFinTextSec)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${s.parcelasPagas} de ${s.totalParcelas}', style: finText(22, weight: FontWeight.w900)),
                    Text('parcelas pagas', style: finText(12, color: kFinTextSec)),
                    const SizedBox(height: 8),
                    Text(
                      s.quitado
                          ? 'Parcelamento concluído 🎉'
                          : '${s.parcelasRestantes} restante(s)'
                              '${s.parcelasPagasIniciais > 0 ? ' · ${s.parcelasPagasIniciais} paga(s) antes do app' : ''}',
                      style: finText(12, weight: FontWeight.w600, color: cor),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _Stat(label: 'Valor total', value: brl(s.valorTotal ?? 0))),
              Expanded(child: _Stat(label: 'Total a pagar', value: brl(s.totalAPagar), color: cor)),
              Expanded(child: _Stat(label: 'Pago no app', value: brl(s.totalPago))),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetalhesCard extends StatelessWidget {
  final Saida saida;
  const _DetalhesCard({required this.saida});

  @override
  Widget build(BuildContext context) {
    final s = saida;
    final itens = <(IconData, String, String)>[
      (Icons.tune_rounded, 'Tipo de valor', s.valorVariavel ? 'Variável' : 'Fixo'),
      (Icons.verified_outlined, 'Status do valor', s.valorEstimado ? 'Estimado' : 'Confirmado'),
      (Icons.repeat_rounded, 'Recorrência', s.parcelado ? 'Parcelado · ${s.recorrencia.label}' : s.recorrencia.label),
      (
        Icons.timelapse_rounded,
        'Frequência',
        s.recorrencia == Recorrencia.unica
            ? '—'
            : 'A cada ${s.frequencia} ${s.recorrencia.unidadePlural(s.frequencia)}'
      ),
      (Icons.event_rounded, 'Data de vencimento', dataLonga(s.dataVencimento)),
      (Icons.history_rounded, 'Último pagamento', s.ultimoPagamento == null ? 'Nenhum' : dataLonga(s.ultimoPagamento!)),
      (Icons.next_plan_rounded, 'Próximo pagamento', s.proximoVencimento == null ? '—' : dataLonga(s.proximoVencimento!)),
      (Icons.task_alt_rounded, 'Pago este mês?', s.pagoEsteMes ? 'Sim' : 'Não'),
      (
        Icons.credit_card_rounded,
        'Incluso no cartão?',
        s.inclusoCartao ? 'Sim${s.cartaoNome != null && s.cartaoNome!.isNotEmpty ? ' · ${s.cartaoNome}' : ''}' : 'Não'
      ),
      if (s.custoAnual != null) (Icons.calendar_view_month_rounded, 'Custo anual estimado', brl(s.custoAnual!)),
      if (!s.parcelado) (Icons.account_balance_wallet_rounded, 'A pagar neste ciclo', brl(s.totalAPagar)),
    ];

    return FinGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FinEyebrow('Detalhes'),
          const SizedBox(height: 8),
          for (var i = 0; i < itens.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Icon(itens[i].$1, size: 17, color: kFinTextSec),
                  const SizedBox(width: 12),
                  Text(itens[i].$2, style: finText(13, color: kFinTextSec)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(itens[i].$3,
                        textAlign: TextAlign.right, style: finText(13.5, weight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
            if (i < itens.length - 1) Divider(height: 1, color: Colors.white.withValues(alpha: 0.05)),
          ],
        ],
      ),
    );
  }
}

class _BoletoCard extends StatelessWidget {
  final Saida saida;
  final VoidCallback onOpen;
  const _BoletoCard({required this.saida, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final isPdf = (saida.boletoNome ?? saida.boletoStorageId ?? '').toLowerCase().endsWith('pdf');
    return FinGlassCard(
      onTap: onOpen,
      borderColor: kFinPendente.withValues(alpha: 0.3),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: kFinPendente.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(isPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded, color: kFinPendente),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FinEyebrow('Boleto', color: kFinPendente),
                const SizedBox(height: 4),
                Text(saida.boletoNome ?? 'Boleto anexado',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: finText(13.5, weight: FontWeight.w600)),
              ],
            ),
          ),
          const Icon(Icons.open_in_new_rounded, color: Colors.white54, size: 20),
        ],
      ),
    );
  }
}

class _PagamentosCard extends StatelessWidget {
  final List<Pagamento> pagamentos;
  final ValueChanged<Pagamento> onEstornar;
  const _PagamentosCard({required this.pagamentos, required this.onEstornar});

  @override
  Widget build(BuildContext context) {
    final total = pagamentos.fold<double>(0, (a, p) => a + p.valor);
    return FinGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const FinEyebrow('Pagamentos'),
              const Spacer(),
              if (pagamentos.isNotEmpty) Text(brl(total), style: finText(12.5, weight: FontWeight.w700, color: kFinPago)),
            ],
          ),
          const SizedBox(height: 10),
          if (pagamentos.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('Nenhum pagamento registrado ainda.', style: finText(12.5, color: kFinTextSec)),
            ),
          for (var i = 0; i < pagamentos.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: kFinPago.withValues(alpha: 0.12), shape: BoxShape.circle),
                    child: Center(
                      child: pagamentos[i].parcelaNumero != null
                          ? Text('${pagamentos[i].parcelaNumero}', style: finText(12, weight: FontWeight.w800, color: kFinPago))
                          : const Icon(Icons.check_rounded, size: 18, color: kFinPago),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Competência ${DateFormat('MM/yyyy').format(pagamentos[i].competencia)}',
                            style: finText(13.5, weight: FontWeight.w700)),
                        Text(
                          'Pago em ${dataLonga(pagamentos[i].pagoEm)}'
                          '${pagamentos[i].observacao != null ? ' · ${pagamentos[i].observacao}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: finText(11.5, color: kFinTextSec),
                        ),
                      ],
                    ),
                  ),
                  Text(brl(pagamentos[i].valor), style: finText(13.5, weight: FontWeight.w800)),
                  if (i == 0)
                    IconButton(
                      tooltip: 'Estornar',
                      onPressed: () => onEstornar(pagamentos[i]),
                      icon: const Icon(Icons.undo_rounded, size: 18, color: Colors.white54),
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoricoCard extends StatelessWidget {
  final List<EventoHistorico> eventos;
  const _HistoricoCard({required this.eventos});

  (IconData, Color) _visual(String tipo) => switch (tipo) {
        'criada' => (Icons.add_circle_rounded, kFinPrimary),
        'pagamento' => (Icons.check_circle_rounded, kFinPago),
        'estorno' => (Icons.undo_rounded, kFinAtrasado),
        'boleto' => (Icons.attach_file_rounded, kFinPendente),
        _ => (Icons.edit_rounded, kFinVenceHoje),
      };

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat("dd/MM/yyyy 'às' HH:mm", 'pt_BR');
    return FinGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FinEyebrow('Histórico'),
          const SizedBox(height: 14),
          if (eventos.isEmpty) Text('Sem eventos.', style: finText(12.5, color: kFinTextSec)),
          for (var i = 0; i < eventos.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 28,
                    child: Column(
                      children: [
                        Icon(_visual(eventos[i].tipo).$1, size: 18, color: _visual(eventos[i].tipo).$2),
                        if (i < eventos.length - 1)
                          Expanded(
                            child: Container(
                              width: 2,
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              color: Colors.white.withValues(alpha: 0.08),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(eventos[i].titulo, style: finText(13.5, weight: FontWeight.w700))),
                              if (eventos[i].valor != null)
                                Text(brl(eventos[i].valor!), style: finText(12.5, weight: FontWeight.w700, color: Colors.white70)),
                            ],
                          ),
                          if (eventos[i].detalhe != null && eventos[i].detalhe!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(eventos[i].detalhe!, style: finText(12, color: kFinTextSec)),
                          ],
                          const SizedBox(height: 2),
                          Text(fmt.format(eventos[i].criadoEm), style: finText(11, color: Colors.white38)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _Stat({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: finText(11, color: kFinTextSec)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: finText(14.5, weight: FontWeight.w800, color: color ?? Colors.white)),
        ),
      ],
    );
  }
}
