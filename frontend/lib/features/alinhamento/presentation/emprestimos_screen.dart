import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../financeiro/data/financeiro_repository.dart';
import '../../financeiro/data/saida.dart';
import '../../financeiro/presentation/financeiro_theme.dart';
import '../../financeiro/presentation/widgets/pagamento_sheet.dart';
import '../data/alinhamento_repository.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart' hide dataLonga, statusColor;
import 'widgets/planner_mes_seletor_barra.dart';
import 'widgets/planner_saida_detalhes_dialog.dart' show showDialogDetalhesSaida;
import 'widgets/planner_saida_dialog.dart' show showDialogEditarSaida;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kEmpLaranja = Color(0xFFF59E0B);
const _kEmpRosa = Color(0xFFF43F5E);
const _kEmpMenta = Color(0xFF10B981);
const _kEmpRoxo = Color(0xFF8B5CF6);
const _kEmpCiano = Color(0xFF06B6D4);

typedef _FiadoInfo = ({double pct, double saldoAtual, double saldoInicial});

enum _FiltroEmp {
  ativos('Ativos'),
  consignado('Consignado (Folha)'),
  fiado('Fiado (%)'),
  atrasados('Em atraso'),
  pagosMes('Pagos no mês'),
  quitados('Quitados'),
  todos('Todos');

  final String label;
  const _FiltroEmp(this.label);
}

/// Tela dedicada para gerenciar Empréstimos e Financiamentos.
class EmprestimosScreen extends ConsumerStatefulWidget {
  const EmprestimosScreen({super.key});

  @override
  ConsumerState<EmprestimosScreen> createState() => _EmprestimosScreenState();
}

class _EmprestimosScreenState extends ConsumerState<EmprestimosScreen> {
  _FiltroEmp _filtro = _FiltroEmp.ativos;
  bool _incluirParcelamentos = false;
  String _busca = '';
  final TextEditingController _buscaCtrl = TextEditingController();

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref.invalidate(saidasProvider);
    ref.invalidate(plannerFinanceiroProvider);
  }

  bool _ehEmprestimo(Saida s) {
    final cat = s.categoria.toLowerCase();
    final desc = s.descricao.toLowerCase();
    final sub = (s.subcategoria ?? '').toLowerCase();
    return cat.contains('empréstim') ||
        cat.contains('emprestim') ||
        cat.contains('financiamento') ||
        sub.contains('empréstim') ||
        sub.contains('emprestim') ||
        desc.contains('empréstim') ||
        desc.contains('emprestim') ||
        desc.contains('financiamento');
  }

  bool _ehConsignado(Saida s) {
    final fp = s.formaPagamento.toLowerCase();
    final sub = (s.subcategoria ?? '').toLowerCase();
    final obs = (s.observacoes ?? '').toLowerCase();
    final desc = s.descricao.toLowerCase();
    return fp.contains('folha') ||
        fp.contains('consignado') ||
        sub.contains('consignado') ||
        sub.contains('folha') ||
        obs.contains('consignado') ||
        obs.contains('desconto em folha') ||
        desc.contains('consignado');
  }

  _FiadoInfo? _parseFiado(Saida s) {
    final obs = s.observacoes ?? '';
    final m = RegExp(r'\[FIADO_ROTATIVO\|PCT:([\d.]+)\|SALDO:([\d.]+)\|INICIAL:([\d.]+)\]').firstMatch(obs);
    if (m == null) return null;
    final pct = double.tryParse(m.group(1)!) ?? 5.0;
    final saldoAtual = double.tryParse(m.group(2)!) ?? 0.0;
    final saldoInicial = double.tryParse(m.group(3)!) ?? saldoAtual;
    return (pct: pct, saldoAtual: saldoAtual, saldoInicial: saldoInicial);
  }

  String _atualizarTagFiado(String obs, double pct, double novoSaldo, double saldoInicial) {
    final novaTag =
        '[FIADO_ROTATIVO|PCT:${pct.toStringAsFixed(2)}|SALDO:${novoSaldo.toStringAsFixed(2)}|INICIAL:${saldoInicial.toStringAsFixed(2)}]';
    final re = RegExp(r'\[FIADO_ROTATIVO\|[^\]]+\]');
    if (re.hasMatch(obs)) return obs.replaceFirst(re, novaTag);
    return obs.trim().isEmpty ? novaTag : '$novaTag ${obs.trim()}';
  }

  bool _matchFiltro(Saida s, _FiltroEmp f) => switch (f) {
        _FiltroEmp.ativos => !s.quitado,
        _FiltroEmp.consignado => _ehConsignado(s),
        _FiltroEmp.fiado => _parseFiado(s) != null,
        _FiltroEmp.atrasados => !s.quitado && s.status == StatusPagamento.atrasado,
        _FiltroEmp.pagosMes => s.pagoEsteMes,
        _FiltroEmp.quitados => s.quitado,
        _FiltroEmp.todos => true,
      };

  Future<void> _abrirNovoEmprestimo() async {
    final descCtrl = TextEditingController();
    final valorCtrl = TextEditingController();
    final totalParcelasCtrl = TextEditingController(text: '12');
    final pagasCtrl = TextEditingController(text: '0');
    final saldoFiadoCtrl = TextEditingController();
    final pctFiadoCtrl = TextEditingController(text: '5');
    final obsCtrl = TextEditingController();
    bool parcelado = true;
    bool ehFiado = false;
    bool descontoFolha = false;
    bool pagoMes = false;
    bool salvando = false;
    DateTime vencimento = DateTime.now();

    final salvo = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final vParcela = double.tryParse(valorCtrl.text.trim().replaceAll(',', '.')) ?? 0;
          final totParc = int.tryParse(totalParcelasCtrl.text.trim()) ?? 0;
          final pagas = int.tryParse(pagasCtrl.text.trim()) ?? 0;
          final restamParc = (totParc - pagas).clamp(0, totParc);
          final saldoRestante = parcelado ? vParcela * restamParc : vParcela;

          final saldoFiado = double.tryParse(saldoFiadoCtrl.text.trim().replaceAll(',', '.')) ?? 0;
          final pctFiado = double.tryParse(pctFiadoCtrl.text.trim().replaceAll(',', '.')) ?? 5.0;
          final minimoFiado = saldoFiado * (pctFiado / 100);

          return AlertDialog(
            backgroundColor: kFinSurfaceAlt,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: _kEmpLaranja.withValues(alpha: 0.35)),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _kEmpLaranja.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _kEmpLaranja.withValues(alpha: 0.35)),
                  ),
                  child: const Icon(Icons.handshake_rounded, color: _kEmpLaranja, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Novo Empréstimo', style: finText(16, weight: FontWeight.w800)),
                      Text('Empréstimos & Financiamentos', style: finText(11.5, color: kFinTextSec)),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: descCtrl,
                      autofocus: true,
                      style: finText(14),
                      decoration: InputDecoration(
                        labelText: 'Credor / Descrição *',
                        hintText: 'Ex: Severo (Empréstimo), Banco Inter, Financiamento',
                        prefixIcon: const Icon(Icons.account_balance_rounded, color: _kEmpLaranja),
                        filled: true,
                        fillColor: kFinSurface,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: _kEmpRoxo,
                      title: Text('Fiado / Saldo Rotativo (%)', style: finText(13.5, weight: FontWeight.w700)),
                      subtitle: Text(
                        'Paga mínimo % por mês; o que pagar a mais abate do saldo',
                        style: finText(11, color: kFinTextSec),
                      ),
                      value: ehFiado,
                      onChanged: salvando
                          ? null
                          : (v) => setModalState(() {
                                ehFiado = v;
                                if (v) parcelado = false;
                              }),
                    ),
                    const SizedBox(height: 8),
                    if (ehFiado) ...[
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: saldoFiadoCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: finText(16, weight: FontWeight.w800),
                              onChanged: (_) => setModalState(() {}),
                              decoration: InputDecoration(
                                labelText: 'Saldo Devedor Total (R\$) *',
                                hintText: 'Ex: 5210,00',
                                prefixIcon: const Icon(Icons.attach_money_rounded, color: _kEmpRoxo),
                                filled: true,
                                fillColor: kFinSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: pctFiadoCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: finText(15, weight: FontWeight.w800),
                              onChanged: (_) => setModalState(() {}),
                              decoration: InputDecoration(
                                labelText: 'Mín. %/mês',
                                hintText: '5',
                                filled: true,
                                fillColor: kFinSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (saldoFiado > 0) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: _kEmpRoxo.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _kEmpRoxo.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            'Mínimo mensal (${pctFiado.toStringAsFixed(1)}%): ${brl(minimoFiado)} · Acima disso abate direto dos ${brl(saldoFiado)}',
                            style: finText(12, weight: FontWeight.w700, color: _kEmpRoxo),
                          ),
                        ),
                      ],
                    ] else ...[
                      TextField(
                        controller: valorCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: finText(16, weight: FontWeight.w800),
                        onChanged: (_) => setModalState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Valor da Parcela / Mês (R\$) *',
                          hintText: '0,00',
                          prefixIcon: const Icon(Icons.attach_money_rounded, color: _kEmpLaranja),
                          filled: true,
                          fillColor: kFinSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: _kEmpLaranja,
                        title: Text('Empréstimo parcelado', style: finText(13.5, weight: FontWeight.w600)),
                        value: parcelado,
                        onChanged: salvando ? null : (v) => setModalState(() => parcelado = v),
                      ),
                    ],
                    if (parcelado) ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: totalParcelasCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setModalState(() {}),
                              style: finText(14, weight: FontWeight.w700),
                              decoration: InputDecoration(
                                labelText: 'Total de parcelas',
                                filled: true,
                                fillColor: kFinSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: pagasCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setModalState(() {}),
                              style: finText(14, weight: FontWeight.w700),
                              decoration: InputDecoration(
                                labelText: 'Já pagas',
                                filled: true,
                                fillColor: kFinSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (vParcela > 0 && totParc > 0) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: _kEmpLaranja.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _kEmpLaranja.withValues(alpha: 0.25)),
                          ),
                          child: Text(
                            'Saldo restante estimado: ${brl(saldoRestante)} ($restamParc de $totParc parcelas)',
                            style: finText(12, weight: FontWeight.w700, color: _kEmpLaranja),
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: vencimento,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) {
                          setModalState(() => vencimento = picked);
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        decoration: BoxDecoration(
                          color: kFinSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.event_rounded, size: 18, color: _kEmpCiano),
                            const SizedBox(width: 10),
                            Text('Próximo vencimento:', style: finText(13, color: kFinTextSec)),
                            const Spacer(),
                            Text(
                              '${vencimento.day.toString().padLeft(2, '0')}/${vencimento.month.toString().padLeft(2, '0')}/${vencimento.year}',
                              style: finText(13.5, weight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: _kEmpCiano,
                      title: Text('Desconto em folha (Consignado)', style: finText(13.5, weight: FontWeight.w600)),
                      subtitle: Text(
                        'Parcela descontada direto no salário / folha',
                        style: finText(11, color: kFinTextSec),
                      ),
                      value: descontoFolha,
                      onChanged: salvando ? null : (v) => setModalState(() => descontoFolha = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: _kEmpMenta,
                      title: Text('Parcela deste mês já paga', style: finText(13.5, weight: FontWeight.w600)),
                      value: pagoMes,
                      onChanged: salvando ? null : (v) => setModalState(() => pagoMes = v),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: obsCtrl,
                      maxLines: 2,
                      style: finText(13),
                      decoration: InputDecoration(
                        labelText: 'Observações / Juros / Contato (opcional)',
                        filled: true,
                        fillColor: kFinSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: salvando ? null : () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _kEmpLaranja,
                  foregroundColor: const Color(0xFF1A1002),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                onPressed: salvando
                    ? null
                    : () async {
                        final desc = descCtrl.text.trim();
                        final valor = ehFiado
                            ? minimoFiado
                            : (double.tryParse(valorCtrl.text.trim().replaceAll(',', '.')) ?? 0);
                        if (desc.isEmpty || (ehFiado ? saldoFiado <= 0 : valor <= 0)) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Informe a descrição e um valor maior que zero.'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                          return;
                        }
                        setModalState(() => salvando = true);
                        try {
                          final dataIso =
                              '${vencimento.year}-${vencimento.month.toString().padLeft(2, '0')}-${vencimento.day.toString().padLeft(2, '0')}';
                          final obsTexto = obsCtrl.text.trim();
                          String obsFinal = descontoFolha
                              ? (obsTexto.isEmpty ? 'Consignado (Desconto em folha)' : '[Consignado · Folha] $obsTexto')
                              : obsTexto;
                          if (ehFiado) {
                            obsFinal = _atualizarTagFiado(obsFinal, pctFiado, saldoFiado, saldoFiado);
                          }
                          await ref.read(financeiroRepositoryProvider).createSaida({
                            'descricao': desc,
                            'categoria': 'Empréstimos & Financiamentos',
                            if (ehFiado)
                              'subcategoria': 'Fiado / Saldo Rotativo (%)'
                            else if (descontoFolha)
                              'subcategoria': 'Consignado (Folha)',
                            if (descontoFolha) 'formaPagamento': 'Desconto em folha',
                            'tipoValor': ehFiado ? 'variavel' : 'fixo',
                            'valorMensal': valor,
                            'valorStatus': 'confirmado',
                            'parcelado': ehFiado ? false : parcelado,
                            'totalParcelas': (!ehFiado && parcelado) ? (int.tryParse(totalParcelasCtrl.text.trim()) ?? 12) : null,
                            'parcelasPagasIniciais': (!ehFiado && parcelado) ? (int.tryParse(pagasCtrl.text.trim()) ?? 0) : 0,
                            'recorrencia': 'mensal',
                            'frequencia': 1,
                            'dataVencimento': dataIso,
                            'inclusoCartao': false,
                            'observacoes': obsFinal,
                            'pagoEsteMes': pagoMes,
                          });
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (e) {
                          setModalState(() => salvando = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Erro ao salvar empréstimo: $e'), backgroundColor: Colors.redAccent),
                            );
                          }
                        }
                      },
                icon: salvando
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check_rounded, size: 18),
                label: Text(salvando ? 'Salvando...' : 'Salvar Empréstimo', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );

    descCtrl.dispose();
    valorCtrl.dispose();
    totalParcelasCtrl.dispose();
    pagasCtrl.dispose();
    saldoFiadoCtrl.dispose();
    pctFiadoCtrl.dispose();
    obsCtrl.dispose();

    if (salvo == true) {
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🤝 Empréstimo cadastrado com sucesso!'),
            backgroundColor: _kEmpMenta,
          ),
        );
      }
    }
  }

  Future<void> _pagarFiado(Saida s, _FiadoInfo info) async {
    final minimoMes = info.saldoAtual * (info.pct / 100);
    final ctrl = TextEditingController(text: minimoMes.toStringAsFixed(2).replaceAll('.', ','));
    bool salvando = false;

    final pago = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final vPago = double.tryParse(ctrl.text.trim().replaceAll(',', '.')) ?? 0.0;
          final amortizacao = (vPago - minimoMes).clamp(0.0, info.saldoAtual);
          final novoSaldo = (info.saldoAtual - amortizacao).clamp(0.0, info.saldoAtual);
          final novoMinimo = novoSaldo * (info.pct / 100);

          return AlertDialog(
            backgroundColor: kFinSurfaceAlt,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: _kEmpRoxo.withValues(alpha: 0.4)),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _kEmpRoxo.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.percent_rounded, color: _kEmpRoxo, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pagar / Amortizar · ${s.descricao}', style: finText(15.5, weight: FontWeight.w800)),
                      Text(
                        'Saldo: ${brl(info.saldoAtual)} · Mín. ${info.pct.toStringAsFixed(1)}%: ${brl(minimoMes)}',
                        style: finText(11.5, color: kFinTextSec),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 390,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        label: Text('Mínimo (${brl(minimoMes)})'),
                        onPressed: () => setModalState(() => ctrl.text = minimoMes.toStringAsFixed(2).replaceAll('.', ',')),
                      ),
                      for (final extra in [100.0, 250.0, 500.0])
                        ActionChip(
                          label: Text('+R\$ ${extra.toStringAsFixed(0)}'),
                          onPressed: () => setModalState(
                            () => ctrl.text = (minimoMes + extra).toStringAsFixed(2).replaceAll('.', ','),
                          ),
                        ),
                      ActionChip(
                        label: const Text('Quitar Tudo'),
                        onPressed: () => setModalState(
                          () => ctrl.text = (info.saldoAtual + minimoMes).toStringAsFixed(2).replaceAll('.', ','),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctrl,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setModalState(() {}),
                    style: finText(19, weight: FontWeight.w900, color: _kEmpMenta),
                    decoration: InputDecoration(
                      labelText: 'Valor pago agora (R\$)',
                      filled: true,
                      fillColor: kFinSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (amortizacao > 0 ? _kEmpMenta : _kEmpLaranja).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: (amortizacao > 0 ? _kEmpMenta : _kEmpLaranja).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          amortizacao > 0
                              ? '✅ Abate ${brl(amortizacao)} do saldo devedor!'
                              : 'ℹ️ Cobre apenas o mínimo (${info.pct.toStringAsFixed(1)}%), sem abater saldo.',
                          style: finText(
                            12,
                            weight: FontWeight.w800,
                            color: amortizacao > 0 ? _kEmpMenta : _kEmpLaranja,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          novoSaldo <= 0
                              ? '🏆 Dívida 100% quitada!'
                              : 'Novo saldo: ${brl(novoSaldo)} · Próximo mínimo (${info.pct.toStringAsFixed(1)}%): ${brl(novoMinimo)}',
                          style: finText(11.5, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: salvando ? null : () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _kEmpMenta, foregroundColor: const Color(0xFF041812)),
                onPressed: salvando || vPago <= 0
                    ? null
                    : () async {
                        setModalState(() => salvando = true);
                        try {
                          final repo = ref.read(financeiroRepositoryProvider);
                          await repo.registrarPagamento(
                            s.id,
                            valor: vPago,
                            pagoEm: DateTime.now(),
                            observacao: amortizacao > 0
                                ? 'Mínimo ${brl(minimoMes)} + amortização ${brl(amortizacao)} (novo saldo: ${brl(novoSaldo)})'
                                : 'Pagamento mínimo (${info.pct.toStringAsFixed(1)}%)',
                          );
                          final novaObs = _atualizarTagFiado(s.observacoes ?? '', info.pct, novoSaldo, info.saldoInicial);
                          await repo.updateSaida(s.id, {
                            'valorMensal': novoSaldo <= 0 ? 0.01 : novoMinimo,
                            'recorrencia': novoSaldo <= 0 ? 'unica' : 'mensal',
                            'observacoes': novaObs,
                          });
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (e) {
                          setModalState(() => salvando = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Erro ao registrar pagamento: $e'), backgroundColor: Colors.redAccent),
                            );
                          }
                        }
                      },
                icon: const Icon(Icons.check_rounded, size: 17),
                label: Text(salvando ? 'Salvando...' : 'Confirmar Pagamento', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );

    ctrl.dispose();
    if (pago == true) {
      _refreshAll();
    }
  }

  Future<void> _pagar(Saida s) async {
    final fiado = _parseFiado(s);
    if (fiado != null) {
      await _pagarFiado(s, fiado);
      return;
    }
    final ok = await showPagamentoSheet(context, s);
    if (ok) {
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Parcela de "${s.descricao}" registrada.'), backgroundColor: _kEmpMenta),
        );
      }
    }
  }

  Future<void> _editar(Saida s) async {
    await showDialogEditarSaida(
      context,
      ref,
      saidaId: s.id,
      descricaoInicial: s.descricao,
      valorInicial: s.valorMensal,
      dataInicial: s.dataVencimento,
      categoriaInicial: s.categoria,
    );
    _refreshAll();
  }

  Future<void> _excluir(Saida s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kFinSurfaceAlt,
        title: Text('Excluir empréstimo?', style: finText(17, weight: FontWeight.w800)),
        content: Text(
          '"${s.descricao}" e todo o histórico de parcelas serão removidos.',
          style: finText(13, color: kFinTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _kEmpRosa, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(financeiroRepositoryProvider).removeSaida(s.id);
    _refreshAll();
  }

  @override
  Widget build(BuildContext context) {
    final asyncSaidas = ref.watch(saidasProvider);
    final isWide = MediaQuery.of(context).size.width >= 900;

    return AlnScaffold(
      navIndex: AlnBottomNav.financeiro,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _kEmpLaranja.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kEmpLaranja.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.handshake_rounded, color: _kEmpLaranja, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Empréstimos & Financiamentos',
                style: alnText(18, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _kEmpLaranja,
                foregroundColor: const Color(0xFF1A1002),
              ),
              onPressed: _abrirNovoEmprestimo,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo Empréstimo', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: _kEmpLaranja,
        onRefresh: () async {
          ref.invalidate(saidasProvider);
          ref.invalidate(plannerFinanceiroProvider);
          await ref.read(saidasProvider.future);
        },
        child: asyncSaidas.when(
          loading: () => const Center(child: CircularProgressIndicator(color: _kEmpLaranja)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(saidasProvider)),
          data: (payload) => _buildBody(payload, isWide),
        ),
      ),
    );
  }

  Widget _buildBody(SaidasPayload payload, bool isWide) {
    final base = payload.saidas.where((s) {
      if (_ehEmprestimo(s)) return true;
      return _incluirParcelamentos && s.parcelado;
    }).toList();

    final ativos = base.where((s) => !s.quitado).toList();
    final saldoDevedorTotal = ativos.fold<double>(
      0,
      (acc, s) {
        final f = _parseFiado(s);
        if (f != null) return acc + f.saldoAtual;
        return acc + (s.totalAPagar > 0 ? s.totalAPagar : s.valorMensal);
      },
    );
    final compromissoMensal = ativos.fold<double>(0, (acc, s) => acc + s.valorMensal);
    final totalPago = base.fold<double>(0, (acc, s) => acc + s.totalPago);
    final totalGeral = saldoDevedorTotal + totalPago;
    final progressoQuitacao = totalGeral > 0 ? (totalPago / totalGeral).clamp(0.0, 1.0) : 0.0;
    final atrasadosCount = ativos.where((s) => s.status == StatusPagamento.atrasado).length;

    final filtrados = base.where((s) {
      if (_busca.isNotEmpty) {
        final q = _busca.toLowerCase();
        if (!s.descricao.toLowerCase().contains(q) && !s.categoria.toLowerCase().contains(q)) {
          return false;
        }
      }
      return _matchFiltro(s, _filtro);
    }).toList();

    final counts = {
      for (final f in _FiltroEmp.values) f: base.where((s) => _matchFiltro(s, f)).length,
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 96),
      children: [
        const PlannerMesSeletorBarra(),
        const SizedBox(height: 16),
        _buildHero(
          saldoDevedorTotal: saldoDevedorTotal,
          compromissoMensal: compromissoMensal,
          totalPago: totalPago,
          progresso: progressoQuitacao,
          ativosCount: ativos.length,
          atrasadosCount: atrasadosCount,
          isWide: isWide,
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _buscaCtrl,
                onChanged: (v) => setState(() => _busca = v.trim()),
                style: finText(14),
                decoration: InputDecoration(
                  hintText: 'Pesquisar credor ou empréstimo...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _busca.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _buscaCtrl.clear();
                            setState(() => _busca = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: kFinSurface.withValues(alpha: 0.85),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilterChip(
              label: const Text('Incluir parcelamentos'),
              selected: _incluirParcelamentos,
              selectedColor: _kEmpRoxo.withValues(alpha: 0.25),
              checkmarkColor: _kEmpRoxo,
              onSelected: (v) => setState(() => _incluirParcelamentos = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in _FiltroEmp.values) ...[
                ChoiceChip(
                  label: Text('${f.label} (${counts[f] ?? 0})'),
                  selected: _filtro == f,
                  onSelected: (_) => setState(() => _filtro = f),
                  showCheckmark: false,
                  selectedColor: _kEmpLaranja,
                  labelStyle: finText(
                    12.5,
                    weight: FontWeight.w700,
                    color: _filtro == f ? const Color(0xFF1A1002) : Colors.white70,
                  ),
                  backgroundColor: kFinSurface.withValues(alpha: 0.85),
                  side: BorderSide(color: _filtro == f ? _kEmpLaranja : Colors.white12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (filtrados.isEmpty)
          _buildEmptyState()
        else
          for (final s in filtrados) ...[
            _buildEmprestimoCard(s),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildHero({
    required double saldoDevedorTotal,
    required double compromissoMensal,
    required double totalPago,
    required double progresso,
    required int ativosCount,
    required int atrasadosCount,
    required bool isWide,
  }) {
    final pct = (progresso * 100).clamp(0.0, 100.0);
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _kEmpLaranja.withValues(alpha: 0.2),
                kFinSurface.withValues(alpha: 0.95),
              ],
            ),
            border: Border.all(color: _kEmpLaranja.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: FinEyebrow('Saldo devedor total em aberto')),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _kEmpMenta.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _kEmpMenta.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      '${pct.toStringAsFixed(0)}% amortizado',
                      style: finText(11.5, weight: FontWeight.w800, color: _kEmpMenta),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(brl(saldoDevedorTotal), style: finText(32, weight: FontWeight.w900, spacing: -0.8)),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progresso,
                  minHeight: 9,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  valueColor: const AlwaysStoppedAnimation(_kEmpMenta),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('Total já pago: ${brl(totalPago)}', style: finText(12, weight: FontWeight.w700, color: _kEmpMenta)),
                  const Spacer(),
                  Text('Parcela mensal: ${brl(compromissoMensal)}', style: finText(12, weight: FontWeight.w700, color: _kEmpLaranja)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _kpiBox('Parcelas no Mês', brl(compromissoMensal), '$ativosCount contrato(s) ativo(s)', _kEmpLaranja, Icons.payments_rounded, isWide),
            _kpiBox('Total Amortizado', brl(totalPago), 'Acumulado pago', _kEmpMenta, Icons.check_circle_outline_rounded, isWide),
            _kpiBox('Em Atraso', '$atrasadosCount', atrasadosCount == 0 ? 'Tudo em dia' : 'Requer atenção', atrasadosCount == 0 ? _kEmpCiano : _kEmpRosa, Icons.warning_amber_rounded, isWide),
          ],
        ),
      ],
    );
  }

  Widget _kpiBox(String label, String val, String sub, Color cor, IconData icon, bool isWide) {
    return Container(
      width: isWide ? 245 : 170,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kFinSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cor, size: 17),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: finText(12, color: kFinTextSec), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 8),
          Text(val, style: finText(19, weight: FontWeight.w900, color: cor)),
          const SizedBox(height: 2),
          Text(sub, style: finText(11, color: kFinTextSec)),
        ],
      ),
    );
  }

  Widget _buildEmprestimoCard(Saida s) {
    final sc = statusColor(s.status);
    final fiado = _parseFiado(s);
    final podePagar = !s.quitado && (!s.pagoEsteMes || fiado != null);
    final pct = fiado != null
        ? (fiado.saldoInicial > 0 ? (1 - (fiado.saldoAtual / fiado.saldoInicial)).clamp(0.0, 1.0) : 0.0)
        : (s.parcelado && s.totalParcelas != null ? ((s.parcelasPagasPct ?? 0) / 100).clamp(0.0, 1.0) : null);

    return FinGlassCard(
      onTap: () => showDialogDetalhesSaida(context, ref, saidaId: s.id),
      padding: const EdgeInsets.all(16),
      borderColor: s.status == StatusPagamento.atrasado ? _kEmpRosa.withValues(alpha: 0.45) : _kEmpLaranja.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _kEmpLaranja.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.handshake_rounded, color: _kEmpLaranja, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.descricao, style: finText(15.5, weight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(
                      '${s.categoria} · ${vencimentoLabel(s).split(' · ').first}',
                      style: finText(11.5, color: kFinTextSec),
                    ),
                    if (_ehConsignado(s)) ...[
                      const SizedBox(height: 6),
                      const FinStatusPill(
                        label: 'Consignado · Desconto em folha',
                        color: _kEmpCiano,
                        icon: Icons.badge_rounded,
                      ),
                    ],
                    if (fiado != null) ...[
                      const SizedBox(height: 6),
                      FinStatusPill(
                        label: 'Fiado · Mín. ${fiado.pct.toStringAsFixed(1)}%/mês',
                        color: _kEmpRoxo,
                        icon: Icons.percent_rounded,
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${brl(s.valorMensal)}/mês', style: finText(15.5, weight: FontWeight.w900, color: _kEmpLaranja)),
                  const SizedBox(height: 4),
                  FinStatusPill(label: s.status.label, color: sc, icon: statusIcon(s.status)),
                ],
              ),
            ],
          ),
          if (pct != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 7,
                backgroundColor: Colors.white.withValues(alpha: 0.07),
                valueColor: AlwaysStoppedAnimation(s.quitado ? _kEmpMenta : _kEmpLaranja),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  fiado != null
                      ? 'Inicial: ${brl(fiado.saldoInicial)} · Amortizado: ${(pct * 100).toStringAsFixed(0)}%'
                      : '${s.parcelasPagas}/${s.totalParcelas} parcelas (${(s.parcelasPagasPct ?? 0).toStringAsFixed(0)}%)',
                  style: finText(11.5, color: kFinTextSec),
                ),
                const Spacer(),
                Text(
                  fiado != null
                      ? (fiado.saldoAtual <= 0 ? 'Quitado' : 'Saldo: ${brl(fiado.saldoAtual)}')
                      : (s.quitado ? 'Quitado' : 'Restam ${brl(s.totalAPagar)}'),
                  style: finText(12, weight: FontWeight.w800, color: s.quitado ? _kEmpMenta : Colors.white),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (podePagar)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _kEmpMenta.withValues(alpha: 0.16),
                    foregroundColor: _kEmpMenta,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: () => _pagar(s),
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: Text(
                    fiado != null ? 'Pagar / Amortizar' : 'Pagar Parcela',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                ),
              const Spacer(),
              IconButton(
                tooltip: 'Editar empréstimo',
                icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.white60),
                onPressed: () => _editar(s),
              ),
              IconButton(
                tooltip: 'Excluir empréstimo',
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.white38),
                onPressed: () => _excluir(s),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: kFinSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          const Icon(Icons.handshake_rounded, size: 44, color: _kEmpLaranja),
          const SizedBox(height: 12),
          Text('Nenhum empréstimo neste filtro', style: finText(16, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Cadastre seus empréstimos ou financiamentos para acompanhar parcelas, saldo devedor e quitação.',
            textAlign: TextAlign.center,
            style: finText(12.5, color: kFinTextSec),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _kEmpLaranja, foregroundColor: const Color(0xFF1A1002)),
            onPressed: _abrirNovoEmprestimo,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Novo Empréstimo', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
