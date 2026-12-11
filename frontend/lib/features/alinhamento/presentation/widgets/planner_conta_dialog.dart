import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/zona_hub.dart';
import '../piramide_screen.dart' show invalidarVida;

/// Diálogo para criar ou editar uma Conta Bancária (Notion DB)
class PlannerContaDialog extends ConsumerStatefulWidget {
  final ContaBancariaItem? item;

  const PlannerContaDialog({
    super.key,
    this.item,
  });

  static Future<void> show(BuildContext context, {ContaBancariaItem? item}) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PlannerContaDialog(item: item),
    );
  }

  @override
  ConsumerState<PlannerContaDialog> createState() => _PlannerContaDialogState();
}

class _PlannerContaDialogState extends ConsumerState<PlannerContaDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nomeCtrl;
  late TextEditingController _saldoCtrl;
  late TextEditingController _creditoCtrl;
  late TextEditingController _investidoCtrl;
  late TextEditingController _instituicaoCtrl;
  late TextEditingController _observacoesCtrl;

  late bool _ativa;
  late String _tipoConta;
  late String _cor;
  late String _icone;
  bool _salvando = false;

  static const _tiposConta = [
    ('corrente', 'Conta Corrente', Icons.account_balance),
    ('investimento', 'Investimentos / Corretora', Icons.trending_up),
    ('poupanca', 'Poupança / Reserva', Icons.savings),
    ('carteira', 'Carteira / Dinheiro Físico', Icons.account_balance_wallet),
    ('cartao', 'Cartão de Crédito', Icons.credit_card),
    ('digital', 'Conta Digital / Fintech', Icons.phonelink_ring),
  ];

  static const _cores = [
    ('#8B5CF6', 'Roxo (Nubank)', Color(0xFF8B5CF6)),
    ('#F97316', 'Laranja (Inter/Itaú)', Color(0xFFF97316)),
    ('#06B6D4', 'Ciano (Digital)', Color(0xFF06B6D4)),
    ('#10B981', 'Verde (Sicoob/Sicredi)', Color(0xFF10B981)),
    ('#3B82F6', 'Azul (Bradesco/Caixa)', Color(0xFF3B82F6)),
    ('#EF4444', 'Vermelho (Santander)', Color(0xFFEF4444)),
    ('#FACC15', 'Dourado / XP', Color(0xFFFACC15)),
    ('#E2E8F0', 'Branco / Neutro', Color(0xFFE2E8F0)),
  ];

  static const _icones = [
    ('account_balance', Icons.account_balance, 'Banco'),
    ('credit_card', Icons.credit_card, 'Cartão'),
    ('savings', Icons.savings, 'Poupança'),
    ('trending_up', Icons.trending_up, 'Investimentos'),
    ('account_balance_wallet', Icons.account_balance_wallet, 'Carteira'),
    ('payments', Icons.payments, 'Pagamentos'),
    ('currency_exchange', Icons.currency_exchange, 'Câmbio / Cripto'),
  ];

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _nomeCtrl = TextEditingController(text: it?.nome ?? '');
    _saldoCtrl = TextEditingController(
      text: it != null && it.saldoDaConta != 0 ? it.saldoDaConta.toStringAsFixed(2) : '',
    );
    _creditoCtrl = TextEditingController(
      text: it != null && it.creditoDisponivel > 0 ? it.creditoDisponivel.toStringAsFixed(2) : '',
    );
    _investidoCtrl = TextEditingController(
      text: it != null && it.investidoNaConta > 0 ? it.investidoNaConta.toStringAsFixed(2) : '',
    );
    _instituicaoCtrl = TextEditingController(text: it?.instituicao ?? '');
    _observacoesCtrl = TextEditingController(text: it?.observacoes ?? '');

    _ativa = it?.ativa ?? true;
    _tipoConta = it?.tipoConta ?? 'corrente';
    _cor = it?.cor ?? '#8B5CF6';
    _icone = it?.icone ?? 'account_balance';
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _saldoCtrl.dispose();
    _creditoCtrl.dispose();
    _investidoCtrl.dispose();
    _instituicaoCtrl.dispose();
    _observacoesCtrl.dispose();
    super.dispose();
  }

  double _parseMoeda(String val) {
    var limpo = val.replaceAll('R\$', '').replaceAll(' ', '').trim();
    if (limpo.isEmpty) return 0.0;
    if (limpo.contains(',')) {
      limpo = limpo.replaceAll('.', '').replaceAll(',', '.');
    }
    return double.tryParse(limpo) ?? 0.0;
  }

  Color _corDeHex(String hex) {
    try {
      final h = hex.replaceAll('#', '');
      return Color(int.parse('FF$h', radix: 16));
    } catch (_) {
      return const Color(0xFF8B5CF6);
    }
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);

    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      final dados = <String, dynamic>{
        if (widget.item != null) 'id': widget.item!.id,
        'nome': _nomeCtrl.text.trim(),
        'ativa': _ativa,
        'saldoAtual': _parseMoeda(_saldoCtrl.text),
        'creditoDisponivel': _parseMoeda(_creditoCtrl.text),
        'investidoNaConta': _parseMoeda(_investidoCtrl.text),
        'tipoConta': _tipoConta,
        'cor': _cor,
        'icone': _icone,
        if (_instituicaoCtrl.text.trim().isNotEmpty) 'instituicao': _instituicaoCtrl.text.trim(),
        if (_observacoesCtrl.text.trim().isNotEmpty) 'observacoes': _observacoesCtrl.text.trim(),
      };

      await repo.saveConta(dados);
      ref.invalidate(plannerFinanceiroProvider);
      invalidarVida(ref);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.item == null ? 'Conta bancária cadastrada com sucesso!' : 'Conta atualizada com sucesso!',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar conta: $e', style: const TextStyle(color: Colors.white)),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdit = widget.item != null;
    final primaryColor = _corDeHex(_cor);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 580),
        decoration: BoxDecoration(
          color: const Color(0xFF0F1117),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: primaryColor.withValues(alpha: 0.4), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: primaryColor.withValues(alpha: 0.15),
              blurRadius: 30,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: primaryColor.withValues(alpha: 0.3)),
                      ),
                      child: Icon(
                        _icones.firstWhere((i) => i.$1 == _icone, orElse: () => _icones.first).$2,
                        color: primaryColor,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEdit ? 'Editar Conta Bancária' : 'Nova Conta Bancária',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Propriedades do Notion DB · Saldo, Crédito e Investimentos',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white54, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),

              // Form fields
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Nome da conta + Switch Ativa
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _nomeCtrl,
                              autofocus: !isEdit,
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                              decoration: _inputDeco(
                                label: 'Aa Nome da Conta *',
                                hint: 'Ex: Nubank, Banco Inter, Itaú, XP',
                                icon: Icons.title,
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome da conta' : null,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: _ativa
                                  ? const Color(0xFF10B981).withValues(alpha: 0.12)
                                  : Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _ativa
                                    ? const Color(0xFF10B981).withValues(alpha: 0.3)
                                    : Colors.white.withValues(alpha: 0.1),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '☑ Ativa?',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: _ativa ? const Color(0xFF10B981) : Colors.white54,
                                  ),
                                ),
                                Switch.adaptive(
                                  value: _ativa,
                                  onChanged: (v) => setState(() => _ativa = v),
                                  activeThumbColor: const Color(0xFF10B981),
                                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Valores principais (Saldos & Limites)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.account_balance_wallet, size: 16, color: primaryColor),
                                const SizedBox(width: 8),
                                const Text(
                                  'Saldos, Crédito & Investimento',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white70,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            // Saldo da Conta
                            TextFormField(
                              controller: _saldoCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                              decoration: _inputDeco(
                                label: '💵 Saldo da Conta (Atual Disponível)',
                                hint: '0,00',
                                icon: Icons.account_balance,
                                prefixText: 'R\$ ',
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Crédito Disponível & Investido na Conta
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _creditoCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    style: const TextStyle(color: Colors.white, fontSize: 13),
                                    decoration: _inputDeco(
                                      label: '💳 Crédito Disponível',
                                      hint: '0,00',
                                      icon: Icons.credit_card,
                                      prefixText: 'R\$ ',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _investidoCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    style: const TextStyle(color: Colors.white, fontSize: 13),
                                    decoration: _inputDeco(
                                      label: '💵 Investido na Conta',
                                      hint: '0,00',
                                      icon: Icons.lock,
                                      prefixText: 'R\$ ',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '💡 Dica: Entradas, Saídas e Investimentos do mês são calculados automaticamente com base nos seus lançamentos.',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white.withValues(alpha: 0.5),
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Tipo de Conta & Instituição
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _tipoConta,
                              dropdownColor: const Color(0xFF1B1E2B),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: _inputDeco(
                                label: 'Tipo de Conta',
                                hint: 'Selecione',
                                icon: Icons.category,
                              ),
                              items: _tiposConta.map((t) {
                                return DropdownMenuItem(
                                  value: t.$1,
                                  child: Row(
                                    children: [
                                      Icon(t.$3, size: 16, color: primaryColor),
                                      const SizedBox(width: 8),
                                      Text(t.$2),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _tipoConta = v);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _instituicaoCtrl,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: _inputDeco(
                                label: 'Instituição (Opcional)',
                                hint: 'Ex: Nubank S.A., Banco Inter',
                                icon: Icons.business,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Seleção de Cor & Ícone
                      Text(
                        'Cor de Identificação',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white.withValues(alpha: 0.8)),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _cores.map((c) {
                          final sel = _cor.toLowerCase() == c.$1.toLowerCase();
                          return InkWell(
                            onTap: () => setState(() => _cor = c.$1),
                            borderRadius: BorderRadius.circular(20),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: sel ? c.$3.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: sel ? c.$3 : Colors.white.withValues(alpha: 0.1),
                                  width: sel ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: c.$3,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    c.$2.split(' ')[0],
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                                      color: sel ? Colors.white : Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),

                      // Ícone da Conta
                      Text(
                        'Ícone',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white.withValues(alpha: 0.8)),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _icones.map((ic) {
                          final sel = _icone == ic.$1;
                          return InkWell(
                            onTap: () => setState(() => _icone = ic.$1),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: sel ? primaryColor.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: sel ? primaryColor : Colors.white.withValues(alpha: 0.1),
                                  width: sel ? 1.5 : 1,
                                ),
                              ),
                              child: Icon(ic.$2, size: 20, color: sel ? primaryColor : Colors.white70),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),

                      // Observações
                      TextFormField(
                        controller: _observacoesCtrl,
                        maxLines: 2,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: _inputDeco(
                          label: 'Observações / Anotações',
                          hint: 'Detalhes adicionais, agência, chave PIX...',
                          icon: Icons.notes,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Actions Footer
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _salvando ? null : () => Navigator.of(context).pop(),
                      child: Text('Cancelar', style: TextStyle(color: Colors.white.withValues(alpha: 0.6))),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: _salvando ? null : _salvar,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 4,
                      ),
                      icon: _salvando
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.check, size: 18),
                      label: Text(
                        _salvando ? 'Salvando...' : (isEdit ? 'Salvar Alterações' : 'Criar Conta'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDeco({
    required String label,
    required String hint,
    required IconData icon,
    String? prefixText,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13),
      hintText: hint,
      hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.25), fontSize: 13),
      prefixText: prefixText,
      prefixStyle: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold),
      prefixIcon: Icon(icon, size: 18, color: Colors.white38),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.04),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 1.5),
      ),
    );
  }
}
