import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../alinhamento/data/alinhamento_repository.dart' show plannerFinanceiroProvider;
import '../../../alinhamento/data/zona_hub.dart' show ContaBancariaItem;
import '../../data/financeiro_repository.dart';
import '../../data/saida.dart';
import '../financeiro_theme.dart';

const _kFormasPagamento = ['PIX', 'Dinheiro', 'Débito', 'Crédito', 'Boleto', 'Transferência'];

/// Abre a folha de "Registrar pagamento". Retorna true quando o pagamento foi salvo.
Future<bool> showPagamentoSheet(BuildContext context, Saida saida) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PagamentoSheet(saida: saida),
  );
  return result == true;
}

class _PagamentoSheet extends ConsumerStatefulWidget {
  final Saida saida;
  const _PagamentoSheet({required this.saida});

  @override
  ConsumerState<_PagamentoSheet> createState() => _PagamentoSheetState();
}

class _PagamentoSheetState extends ConsumerState<_PagamentoSheet> {
  late final TextEditingController _valorCtrl;
  final _obsCtrl = TextEditingController();
  DateTime _pagoEm = DateTime.now();
  String _formaPagamento = 'PIX';
  String? _contaIdSelecionada;
  String? _contaNomeSelecionada;
  bool _contaInicializada = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _valorCtrl = TextEditingController(text: widget.saida.valorMensal.toStringAsFixed(2).replaceAll('.', ','));
    if (widget.saida.formaPagamento.isNotEmpty) {
      final fp = widget.saida.formaPagamento;
      if (_kFormasPagamento.contains(fp)) _formaPagamento = fp;
    }
  }

  @override
  void dispose() {
    _valorCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _pagoEm,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      locale: const Locale('pt', 'BR'),
    );
    if (picked != null) setState(() => _pagoEm = picked);
  }

  void _initContaPadrao(List<ContaBancariaItem> contas) {
    if (_contaInicializada || contas.isEmpty) return;
    _contaInicializada = true;
    if (_formaPagamento == 'Dinheiro') {
      for (final c in contas) {
        if ((c.tipoConta ?? '').toLowerCase() == 'carteira' || c.nome.toLowerCase().contains('carteira')) {
          _contaIdSelecionada = c.id;
          _contaNomeSelecionada = c.nome;
          return;
        }
      }
    }
  }

  Future<void> _salvar() async {
    final valor = double.tryParse(_valorCtrl.text.replaceAll('.', '').replaceAll(',', '.'));
    if (valor == null || valor <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe um valor válido.'), backgroundColor: Colors.redAccent),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(financeiroRepositoryProvider).registrarPagamento(
            widget.saida.id,
            valor: valor,
            pagoEm: _pagoEm,
            observacao: _obsCtrl.text,
            contaId: _contaIdSelecionada,
            contaNome: _contaNomeSelecionada,
            formaPagamento: _formaPagamento,
          );
      ref.invalidate(plannerFinanceiroProvider);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.redAccent),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.saida;
    final contas = ref.watch(plannerFinanceiroProvider).valueOrNull?.contas.ativas ?? const <ContaBancariaItem>[];
    _initContaPadrao(contas);

    final parcelaLabel = s.parcelado && s.totalParcelas != null
        ? 'Parcela ${(s.parcelasPagas ?? 0) + 1} de ${s.totalParcelas}'
        : s.recorrencia.descrever(s.frequencia);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: kFinSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: kFinPrimary.withValues(alpha: 0.4), width: 1.5)),
        ),
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                const SizedBox(height: 18),
                const FinEyebrow('Registrar pagamento'),
                const SizedBox(height: 6),
                Text(s.descricao, style: finText(20, weight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  '$parcelaLabel${s.proximoVencimento != null ? ' · vencimento ${dataLonga(s.proximoVencimento!)}' : ''}',
                  style: finText(12.5, color: kFinTextSec),
                ),
                if (s.valorVariavel) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: kFinVenceHoje.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kFinVenceHoje.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.tune_rounded, size: 16, color: kFinVenceHoje),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Valor variável: confirme o valor real desta conta. Ele vira a estimativa do próximo ciclo.',
                            style: finText(11.5, color: kFinVenceHoje),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: _valorCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  style: finText(22, weight: FontWeight.w800),
                  decoration: const InputDecoration(labelText: 'Valor pago', prefixText: 'R\$ '),
                ),
                const SizedBox(height: 14),
                Text('Forma de pagamento', style: finText(12, weight: FontWeight.w700, color: kFinTextSec)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final fp in _kFormasPagamento)
                      ChoiceChip(
                        label: Text(fp),
                        selected: _formaPagamento == fp,
                        showCheckmark: false,
                        selectedColor: kFinPrimary,
                        labelStyle: finText(
                          12,
                          weight: FontWeight.w700,
                          color: _formaPagamento == fp ? Colors.black : Colors.white70,
                        ),
                        backgroundColor: kFinSurfaceAlt,
                        side: BorderSide(color: _formaPagamento == fp ? kFinPrimary : Colors.white12),
                        onSelected: (_) {
                          setState(() {
                            _formaPagamento = fp;
                            if (fp == 'Dinheiro') {
                              for (final c in contas) {
                                if ((c.tipoConta ?? '').toLowerCase() == 'carteira' ||
                                    c.nome.toLowerCase().contains('carteira')) {
                                  _contaIdSelecionada = c.id;
                                  _contaNomeSelecionada = c.nome;
                                  break;
                                }
                              }
                            }
                          });
                        },
                      ),
                  ],
                ),
                if (contas.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Debitar da conta / carteira', style: finText(12, weight: FontWeight.w700, color: kFinTextSec)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in contas)
                        ChoiceChip(
                          label: Text('${c.nome} (${brl(c.saldoDaConta)})'),
                          selected: _contaIdSelecionada == c.id,
                          showCheckmark: false,
                          selectedColor: const Color(0xFF8B5CF6),
                          labelStyle: finText(
                            12,
                            weight: FontWeight.w700,
                            color: _contaIdSelecionada == c.id ? Colors.white : Colors.white70,
                          ),
                          backgroundColor: kFinSurfaceAlt,
                          side: BorderSide(
                            color: _contaIdSelecionada == c.id ? const Color(0xFF8B5CF6) : Colors.white12,
                          ),
                          onSelected: (_) => setState(() {
                            if (_contaIdSelecionada == c.id) {
                              _contaIdSelecionada = null;
                              _contaNomeSelecionada = null;
                            } else {
                              _contaIdSelecionada = c.id;
                              _contaNomeSelecionada = c.nome;
                            }
                          }),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Data do pagamento',
                      suffixIcon: Icon(Icons.calendar_month_rounded),
                    ),
                    child: Text(dataLonga(_pagoEm), style: finText(15)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _obsCtrl,
                  style: finText(14),
                  decoration: const InputDecoration(labelText: 'Observação (opcional)'),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _salvar,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kFinPrimary,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: _saving
                        ? const SizedBox(
                            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                        : const Icon(Icons.check_rounded),
                    label: Text('Confirmar pagamento', style: finText(15, weight: FontWeight.w800, color: Colors.black)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
