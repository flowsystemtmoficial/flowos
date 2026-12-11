import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../financeiro/data/financeiro_repository.dart';
import '../../../financeiro/data/saida.dart';
import '../../../financeiro/presentation/financeiro_theme.dart';
import '../../../financeiro/presentation/widgets/pagamento_sheet.dart';
import '../../data/alinhamento_repository.dart' show plannerFinanceiroProvider;
import '../alinhamento_theme.dart' hide dataLonga, statusColor;
import 'planner_saida_dialog.dart' show showDialogEditarSaida;

/// Abre o modal de detalhes completos da saída.
Future<void> showDialogDetalhesSaida(
  BuildContext context,
  WidgetRef ref, {
  required String saidaId,
}) async {
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.75),
    builder: (ctx) => PlannerSaidaDetalhesDialog(saidaId: saidaId),
  );
}

/// Diálogo modal moderno e completo para visualização de detalhes, pagamentos, parcelas e ações de uma saída.
class PlannerSaidaDetalhesDialog extends ConsumerWidget {
  final String saidaId;

  const PlannerSaidaDetalhesDialog({
    super.key,
    required this.saidaId,
  });

  void _refresh(WidgetRef ref) {
    ref.invalidate(saidaDetalheProvider(saidaId));
    ref.invalidate(saidasProvider);
    ref.invalidate(plannerFinanceiroProvider);
  }

  Future<void> _editar(BuildContext context, WidgetRef ref, Saida s) async {
    final ok = await showDialogEditarSaida(
      context,
      ref,
      saidaId: s.id,
      descricaoInicial: s.descricao,
      valorInicial: s.valorMensal,
      dataInicial: s.dataVencimento,
      categoriaInicial: s.categoria,
    );
    if (ok) _refresh(ref);
  }

  Future<void> _excluir(BuildContext context, WidgetRef ref, Saida s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: kAlnBorder),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
            ),
            const SizedBox(width: 10),
            Text('Excluir saída?', style: alnText(17, weight: FontWeight.w800)),
          ],
        ),
        content: Text(
          'Deseja excluir "${s.descricao}"?\n\nTodo o histórico de pagamentos dessa conta será removido. Essa ação não pode ser desfeita.',
          style: alnText(13, color: kAlnTextSec),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: alnText(13, color: Colors.white70)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Excluir', style: alnText(13, weight: FontWeight.w800, color: Colors.white)),
          ),
        ],
      ),
    );

    if (ok != true || !context.mounted) return;

    try {
      await ref.read(financeiroRepositoryProvider).removeSaida(s.id);
      _refresh(ref);
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saída "${s.descricao}" excluída com sucesso.'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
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
        backgroundColor: kAlnSurfaceAlt,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: kAlnBorder),
        ),
        title: Text('Estornar pagamento?', style: alnText(17, weight: FontWeight.w800)),
        content: Text(
          'O pagamento de ${brl(p.valor)} (competência ${dataLonga(p.competencia)}) será removido e o vencimento retornará para esta data.',
          style: alnText(13, color: kAlnTextSec),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: alnText(13, color: Colors.white70)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Estornar', style: alnText(13, weight: FontWeight.w800, color: Colors.white)),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await ref.read(financeiroRepositoryProvider).estornarPagamento(p.id);
      _refresh(ref);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _abrirBoleto(BuildContext context, WidgetRef ref, Saida s) async {
    try {
      final url = await ref.read(financeiroRepositoryProvider).arquivoUrl(s.boletoStorageId!);
      if (url != null) await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(saidaDetalheProvider(saidaId));

    return Dialog(
      backgroundColor: kAlnSurface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: kAlnBorder),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 600,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: async.when(
          loading: () => const SizedBox(
            height: 280,
            child: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 40),
                const SizedBox(height: 12),
                Text('Erro ao carregar saída', style: alnText(16, weight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(e.toString().replaceFirst('Exception: ', ''),
                    textAlign: TextAlign.center, style: alnText(12, color: kAlnTextSec)),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text('Fechar', style: alnText(13, color: Colors.white70)),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                      onPressed: () => _refresh(ref),
                      child: Text('Tentar novamente', style: alnText(13, weight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          data: (d) {
            final s = d.saida;
            final sc = statusColor(s.status);
            final catColor = categoriaColor(s.categoria);

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Cabeçalho do Modal ─────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: catColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: catColor.withValues(alpha: 0.3)),
                        ),
                        child: Icon(categoriaIcon(s.categoria), color: catColor, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.descricao,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: alnText(16, weight: FontWeight.w800),
                            ),
                            Text(
                              s.categoria,
                              style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Editar',
                        icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.white70),
                        splashRadius: 18,
                        onPressed: () => _editar(context, ref, s),
                      ),
                      IconButton(
                        tooltip: 'Excluir',
                        icon: const Icon(Icons.delete_outline_rounded, size: 19, color: Color(0xFFEF4444)),
                        splashRadius: 18,
                        onPressed: () => _excluir(context, ref, s),
                      ),
                      IconButton(
                        tooltip: 'Fechar',
                        icon: const Icon(Icons.close_rounded, size: 20, color: Colors.white54),
                        splashRadius: 18,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                const Divider(color: kAlnBorder, height: 1),

                // ── Conteúdo com Scroll ────────────────────────────────────────
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Card de Destaque / Valor / Status
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                sc.withValues(alpha: 0.18),
                                kAlnSurfaceAlt,
                                kAlnSurfaceAlt,
                              ],
                            ),
                            border: Border.all(color: sc.withValues(alpha: 0.3)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.parcelado
                                    ? 'VALOR DA PARCELA'
                                    : (s.recorrencia == Recorrencia.unica ? 'VALOR TOTAL' : 'VALOR MENSAL'),
                                style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        brl(s.valorMensal),
                                        style: alnText(30, weight: FontWeight.w900, spacing: -0.8),
                                      ),
                                    ),
                                  ),
                                  if (s.valorEstimado) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text('Estimado', style: alnText(10, color: Colors.white70)),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  FinStatusPill(label: s.status.label, color: sc, icon: statusIcon(s.status)),
                                  Text(vencimentoLabel(s), style: alnText(12, color: Colors.white70, weight: FontWeight.w600)),
                                ],
                              ),
                              if (!s.quitado) ...[
                                const SizedBox(height: 16),
                                SizedBox(
                                  width: double.infinity,
                                  height: 44,
                                  child: FilledButton.icon(
                                    onPressed: () => _pagar(context, ref, s),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: s.pagoEsteMes ? kAlnSurface : kAlnPrimary,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        side: BorderSide(
                                          color: s.pagoEsteMes ? kAlnBorder : Colors.transparent,
                                        ),
                                      ),
                                    ),
                                    icon: Icon(
                                      s.pagoEsteMes ? Icons.history_rounded : Icons.check_circle_outline_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      s.pagoEsteMes ? 'Antecipar próximo pagamento' : 'Registrar pagamento',
                                      style: alnText(13, weight: FontWeight.w800),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        // ── Parcelamento (se houver) ───────────────────────────
                        if (s.parcelado) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: kAlnSurfaceAlt,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: kAlnBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text('PARCELAMENTO',
                                        style: alnText(10,
                                            weight: FontWeight.w800, color: const Color(0xFFA78BFA), spacing: 1.2)),
                                    const Spacer(),
                                    if (s.progresso != null)
                                      FinStatusPill(
                                        label: s.progresso!.label,
                                        color: progressoColor(s.progresso!),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${s.parcelasPagas} de ${s.totalParcelas} parcelas pagas',
                                            style: alnText(15, weight: FontWeight.w800),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            s.quitado
                                                ? 'Parcelamento concluído 🎉'
                                                : '${s.parcelasRestantes} restante(s)${s.parcelasPagasIniciais > 0 ? ' · ${s.parcelasPagasIniciais} paga(s) antes do app' : ''}',
                                            style: alnText(11.5, color: kAlnTextSec),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '${(s.parcelasPagasPct ?? 0).toStringAsFixed(0)}%',
                                      style: alnText(16, weight: FontWeight.w900, color: const Color(0xFFA78BFA)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: ((s.parcelasPagasPct ?? 0) / 100).clamp(0.0, 1.0),
                                    minHeight: 8,
                                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                                    valueColor: const AlwaysStoppedAnimation(Color(0xFFA78BFA)),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Total', style: alnText(10.5, color: kAlnTextSec)),
                                          Text(brl(s.valorTotal ?? 0), style: alnText(13, weight: FontWeight.w700)),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('A pagar', style: alnText(10.5, color: kAlnTextSec)),
                                          Text(brl(s.totalAPagar),
                                              style: alnText(13, weight: FontWeight.w700, color: const Color(0xFFFBBF24))),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Pago', style: alnText(10.5, color: kAlnTextSec)),
                                          Text(brl(s.totalPago),
                                              style: alnText(13, weight: FontWeight.w700, color: const Color(0xFF10B981))),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],

                        // ── Detalhes da Conta ──────────────────────────────────
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: kAlnSurfaceAlt,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: kAlnBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('DETALHES DA CONTA',
                                  style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
                              const SizedBox(height: 10),
                              _linhaDetalhe('Recorrência',
                                  s.parcelado ? 'Parcelado · ${s.recorrencia.label}' : s.recorrencia.label),
                              _linhaDetalhe('Frequência',
                                  s.recorrencia == Recorrencia.unica ? 'Única' : 'A cada ${s.frequencia} ${s.recorrencia.unidadePlural(s.frequencia)}'),
                              _linhaDetalhe('Data de vencimento', dataLonga(s.dataVencimento)),
                              if (s.ultimoPagamento != null)
                                _linhaDetalhe('Último pagamento', dataLonga(s.ultimoPagamento!)),
                              if (s.proximoVencimento != null)
                                _linhaDetalhe('Próximo pagamento', dataLonga(s.proximoVencimento!)),
                              _linhaDetalhe(
                                'Incluso no cartão?',
                                s.inclusoCartao ? 'Sim${s.cartaoNome != null ? ' · ${s.cartaoNome}' : ''}' : 'Não',
                              ),
                              if (s.custoAnual != null)
                                _linhaDetalhe('Custo anual estimado', brl(s.custoAnual!)),
                            ],
                          ),
                        ),

                        // ── Boleto (se houver) ─────────────────────────────────
                        if (s.temBoleto) ...[
                          const SizedBox(height: 14),
                          InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _abrirBoleto(context, ref, s),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF60A5FA).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFF60A5FA).withValues(alpha: 0.3)),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF60A5FA).withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFF60A5FA), size: 20),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Boleto anexado', style: alnText(13, weight: FontWeight.w700)),
                                        Text(s.boletoNome ?? 'Clique para abrir o arquivo',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: alnText(11, color: kAlnTextSec)),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.open_in_new_rounded, size: 16, color: Colors.white54),
                                ],
                              ),
                            ),
                          ),
                        ],

                        // ── Observações (se houver) ────────────────────────────
                        if (s.observacoes != null && s.observacoes!.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: kAlnSurfaceAlt,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: kAlnBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('OBSERVAÇÕES',
                                    style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
                                const SizedBox(height: 6),
                                Text(s.observacoes!, style: alnText(12.5, color: Colors.white70)),
                              ],
                            ),
                          ),
                        ],

                        // ── Histórico de Pagamentos ────────────────────────────
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: kAlnSurfaceAlt,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: kAlnBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text('PAGAMENTOS',
                                      style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
                                  const Spacer(),
                                  if (d.pagamentos.isNotEmpty)
                                    Text(
                                      brl(d.pagamentos.fold<double>(0, (a, p) => a + p.valor)),
                                      style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF10B981)),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (d.pagamentos.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  child: Text('Nenhum pagamento registrado ainda.',
                                      style: alnText(12, color: kAlnTextSec)),
                                )
                              else
                                for (var i = 0; i < d.pagamentos.length; i++) ...[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 32,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Center(
                                            child: d.pagamentos[i].parcelaNumero != null
                                                ? Text('${d.pagamentos[i].parcelaNumero}',
                                                    style: alnText(11,
                                                        weight: FontWeight.w800, color: const Color(0xFF10B981)))
                                                : const Icon(Icons.check_rounded, size: 16, color: Color(0xFF10B981)),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Competência ${DateFormat('MM/yyyy').format(d.pagamentos[i].competencia)}',
                                                style: alnText(12.5, weight: FontWeight.w700),
                                              ),
                                              Text(
                                                'Pago em ${dataLonga(d.pagamentos[i].pagoEm)}${d.pagamentos[i].observacao != null ? ' · ${d.pagamentos[i].observacao}' : ''}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: alnText(11, color: kAlnTextSec),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(brl(d.pagamentos[i].valor), style: alnText(13, weight: FontWeight.w800)),
                                        if (i == 0) ...[
                                          const SizedBox(width: 4),
                                          IconButton(
                                            tooltip: 'Estornar',
                                            icon: const Icon(Icons.undo_rounded, size: 17, color: Colors.white54),
                                            splashRadius: 16,
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                            onPressed: () => _estornar(context, ref, d.pagamentos[i]),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (i < d.pagamentos.length - 1)
                                    const Divider(color: Colors.white10, height: 8),
                                ],
                            ],
                          ),
                        ),

                        // ── Histórico de Eventos ───────────────────────────────
                        if (d.historico.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: kAlnSurfaceAlt,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: kAlnBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('HISTÓRICO DE ALTERAÇÕES',
                                    style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
                                const SizedBox(height: 10),
                                for (var i = 0; i < d.historico.length; i++) ...[
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        margin: const EdgeInsets.only(top: 4, right: 10),
                                        decoration: const BoxDecoration(
                                          color: kAlnPrimary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(d.historico[i].titulo, style: alnText(12, weight: FontWeight.w600)),
                                            if (d.historico[i].detalhe != null && d.historico[i].detalhe!.isNotEmpty)
                                              Text(d.historico[i].detalhe!, style: alnText(11, color: kAlnTextSec)),
                                            Text(
                                              DateFormat("dd/MM/yyyy 'às' HH:mm").format(d.historico[i].criadoEm),
                                              style: alnText(10.5, color: kAlnTextSec),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (i < d.historico.length - 1) const SizedBox(height: 10),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _linhaDetalhe(String label, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(label, style: alnText(12, color: kAlnTextSec)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(valor, textAlign: TextAlign.right, style: alnText(12, weight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
