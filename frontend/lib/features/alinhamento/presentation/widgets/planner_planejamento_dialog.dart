import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/zona_hub.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show brl, invalidarVida;

/// Diálogo completo para criar ou editar um item de Planejamento Financeiro / Desejos & Metas (Notion DB)
class PlannerPlanejamentoDialog extends ConsumerStatefulWidget {
  final PlanejamentoItem? item;

  const PlannerPlanejamentoDialog({
    super.key,
    this.item,
  });

  static Future<void> show(BuildContext context, {PlanejamentoItem? item}) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PlannerPlanejamentoDialog(item: item),
    );
  }

  @override
  ConsumerState<PlannerPlanejamentoDialog> createState() => _PlannerPlanejamentoDialogState();
}

class _PlannerPlanejamentoDialogState extends ConsumerState<PlannerPlanejamentoDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _desejoCtrl;
  late TextEditingController _valorCtrl;
  late TextEditingController _economiasCtrl;
  late TextEditingController _investimentoCtrl;
  late TextEditingController _parcelasCtrl;
  late TextEditingController _janelaCtrl;
  late TextEditingController _objetivoCtrl;
  late TextEditingController _opcoesCtrl;
  late TextEditingController _observacoesCtrl;
  late TextEditingController _urlCtrl;
  late TextEditingController _linkCtrl;

  late String _tipo;
  late String _prioridade;
  DateTime? _expectativa;
  late int _significado;
  bool _salvando = false;

  static const _tipos = [
    'compra',
    'viagem',
    'reforma',
    'eletronico',
    'veiculo',
    'curso',
    'equipamento',
    'meta',
    'outro',
  ];

  static const _prioridades = [
    ('baixa', 'Baixa', Color(0xFF10B981)),
    ('media', 'Média', Color(0xFFF59E0B)),
    ('alta', 'Alta', Color(0xFFEF4444)),
    ('urgente', 'Urgente', Color(0xFFDC2626)),
  ];

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _desejoCtrl = TextEditingController(text: it?.desejoPrincipal ?? '');
    _valorCtrl = TextEditingController(text: it != null && it.valor > 0 ? it.valor.toStringAsFixed(2) : '');
    _economiasCtrl = TextEditingController(text: it != null && it.totalEconomizado > 0 ? it.totalEconomizado.toStringAsFixed(2) : '');
    _investimentoCtrl = TextEditingController(text: it != null && it.investimento > 0 ? it.investimento.toStringAsFixed(2) : '');
    _parcelasCtrl = TextEditingController(text: '${it?.totalParcelas ?? 1}');
    _janelaCtrl = TextEditingController(text: it?.janelaOportunidade ?? '');
    _objetivoCtrl = TextEditingController(text: it?.objetivo ?? '');
    _opcoesCtrl = TextEditingController(text: it?.opcoes ?? '');
    _observacoesCtrl = TextEditingController(text: it?.observacoes ?? '');
    _urlCtrl = TextEditingController(text: it?.url ?? '');
    _linkCtrl = TextEditingController(text: it?.link ?? '');

    _tipo = it?.tipo ?? 'compra';
    _prioridade = it?.prioridade ?? 'media';
    _expectativa = it?.expectativa;
    _significado = it?.significado ?? 8;
  }

  @override
  void dispose() {
    _desejoCtrl.dispose();
    _valorCtrl.dispose();
    _economiasCtrl.dispose();
    _investimentoCtrl.dispose();
    _parcelasCtrl.dispose();
    _janelaCtrl.dispose();
    _objetivoCtrl.dispose();
    _opcoesCtrl.dispose();
    _observacoesCtrl.dispose();
    _urlCtrl.dispose();
    _linkCtrl.dispose();
    super.dispose();
  }

  double _parseMoeda(String text) {
    if (text.trim().isEmpty) return 0.0;
    final limpo = text.replaceAll('R\$', '').replaceAll(' ', '').replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(limpo) ?? 0.0;
  }

  int _mesesAteExpectativa(DateTime? exp) {
    if (exp == null) return 0;
    final now = DateTime.now();
    final diff = (exp.year - now.year) * 12 + (exp.month - now.month);
    return diff > 0 ? diff : 0;
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);

    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      final valor = _parseMoeda(_valorCtrl.text);
      final economias = _parseMoeda(_economiasCtrl.text);
      final investimento = _parseMoeda(_investimentoCtrl.text);
      final parcelas = int.tryParse(_parcelasCtrl.text) ?? 1;

      final payload = {
        if (widget.item != null) 'id': widget.item!.id,
        'desejoPrincipal': _desejoCtrl.text.trim(),
        'tipo': _tipo,
        'prioridade': _prioridade,
        'valor': valor,
        'totalEconomizado': economias,
        'investimento': investimento,
        'totalParcelas': parcelas,
        'significado': _significado,
        if (_expectativa != null) 'expectativa': DateFormat('yyyy-MM-dd').format(_expectativa!),
        if (_janelaCtrl.text.trim().isNotEmpty) 'janelaOportunidade': _janelaCtrl.text.trim(),
        if (_objetivoCtrl.text.trim().isNotEmpty) 'objetivo': _objetivoCtrl.text.trim(),
        if (_opcoesCtrl.text.trim().isNotEmpty) 'opcoes': _opcoesCtrl.text.trim(),
        if (_observacoesCtrl.text.trim().isNotEmpty) 'observacoes': _observacoesCtrl.text.trim(),
        if (_urlCtrl.text.trim().isNotEmpty) 'url': _urlCtrl.text.trim(),
        if (_linkCtrl.text.trim().isNotEmpty) 'link': _linkCtrl.text.trim(),
        'concluido': widget.item?.concluido ?? false,
      };

      await repo.savePlanejamento(payload);
      ref.invalidate(plannerFinanceiroProvider);
      invalidarVida(ref);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.item != null ? 'Planejamento atualizado!' : 'Planejamento criado com sucesso!'),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar planejamento: $e'), backgroundColor: const Color(0xFFEF4444)),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final valorTotal = _parseMoeda(_valorCtrl.text);
    final economias = _parseMoeda(_economiasCtrl.text);
    final investimento = _parseMoeda(_investimentoCtrl.text);
    final totalGuardado = economias + investimento;
    final falta = valorTotal > totalGuardado ? valorTotal - totalGuardado : 0.0;
    final progresso = valorTotal > 0 ? ((totalGuardado / valorTotal) * 100).clamp(0, 100) : 0.0;
    final parcelas = int.tryParse(_parcelasCtrl.text) ?? 1;
    final valorParcela = parcelas > 0 ? valorTotal / parcelas : valorTotal;
    final mesesRestantes = _mesesAteExpectativa(_expectativa);
    final reservaMensal = mesesRestantes > 0 ? falta / mesesRestantes : falta;

    return Dialog(
      backgroundColor: const Color(0xFF18181B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        width: 640,
        constraints: const BoxConstraints(maxHeight: 780),
        padding: const EdgeInsets.all(22),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cabeçalho do Dialog
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
                    ),
                    child: const Icon(Icons.track_changes_rounded, color: Color(0xFF8B5CF6), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.item != null ? 'Editar Planejamento' : 'Novo Planejamento Financeiro',
                          style: alnText(17, weight: FontWeight.w800, color: Colors.white),
                        ),
                        Text(
                          '21 Propriedades Notion DB • Desejos, Metas & Aquisições',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Color(0xFF9CA3AF), size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFF27272A)),
              const SizedBox(height: 14),

              // Corpo scrollável do formulário
              Expanded(
                child: ListView(
                  children: [
                    // Preview dinâmico de Inteligência Financeira
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF27272A).withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '🎯 Progresso: ${progresso.toStringAsFixed(1)}%',
                                style: alnText(13, weight: FontWeight.w700, color: const Color(0xFF34D399)),
                              ),
                              Text(
                                'Falta: ${brl(falta)}',
                                style: alnText(12, weight: FontWeight.w600, color: const Color(0xFFF87171)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (progresso / 100).clamp(0, 1),
                              minHeight: 6,
                              backgroundColor: const Color(0xFF3F3F46),
                              valueColor: const AlwaysStoppedAnimation(Color(0xFF34D399)),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _chipInfo('⏳ Meses restantes: $mesesRestantes', const Color(0xFF3B82F6)),
                              _chipInfo('🔒 Reserva mensal: ${brl(reservaMensal)}/mês', const Color(0xFFFBBF24)),
                              if (parcelas > 1)
                                _chipInfo('💳 $parcelas x ${brl(valorParcela)}', const Color(0xFFA855F7)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Desejo Principal (Nome do Bem/Meta)
                    Text('Desejo Principal *', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _desejoCtrl,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: _inputDecoration('Ex: MacBook Pro M3, Viagem para o Japão, Reforma Sala...'),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome do plano' : null,
                    ),
                    const SizedBox(height: 14),

                    // Tipo e Prioridade em Linha
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Tipo', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                initialValue: _tipo,
                                dropdownColor: const Color(0xFF27272A),
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: _inputDecoration(''),
                                items: _tipos.map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase()))).toList(),
                                onChanged: (v) => setState(() => _tipo = v ?? 'compra'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Prioridade (Termômetro)', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                initialValue: _prioridade,
                                dropdownColor: const Color(0xFF27272A),
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: _inputDecoration(''),
                                items: _prioridades
                                    .map((p) => DropdownMenuItem(
                                          value: p.$1,
                                          child: Row(
                                            children: [
                                              Container(width: 10, height: 10, decoration: BoxDecoration(color: p.$3, shape: BoxShape.circle)),
                                              const SizedBox(width: 8),
                                              Text(p.$2),
                                            ],
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (v) => setState(() => _prioridade = v ?? 'media'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Valores Financeiros (Valor Total, Economias, Investimento)
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Valor Total *', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _valorCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: _inputDecoration('0.00'),
                                onChanged: (_) => setState(() {}),
                                validator: (v) => _parseMoeda(v ?? '') <= 0 ? 'Informe o valor total' : null,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Economias Guardadas', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _economiasCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: _inputDecoration('0.00'),
                                onChanged: (_) => setState(() {}),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Investimento Alocado', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _investimentoCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: _inputDecoration('0.00'),
                                onChanged: (_) => setState(() {}),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Expectativa (Data Alvo) e Parcelamento
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Expectativa (Prazo Alvo)', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () async {
                                  final agora = DateTime.now();
                                  final d = await showDatePicker(
                                    context: context,
                                    initialDate: _expectativa ?? agora.add(const Duration(days: 90)),
                                    firstDate: DateTime(agora.year - 1),
                                    lastDate: DateTime(agora.year + 10),
                                  );
                                  if (d != null) {
                                    setState(() => _expectativa = d);
                                  }
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF27272A),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        _expectativa != null ? DateFormat('dd/MM/yyyy').format(_expectativa!) : 'Selecionar data...',
                                        style: alnText(13, color: _expectativa != null ? Colors.white : const Color(0xFF9CA3AF)),
                                      ),
                                      const Icon(Icons.calendar_month_outlined, size: 16, color: Color(0xFF9CA3AF)),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Total de Parcelas', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _parcelasCtrl,
                                keyboardType: TextInputType.number,
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: _inputDecoration('1'),
                                onChanged: (_) => setState(() {}),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Significado (Nota 1 a 10)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Significado Pessoal (1 a 10)', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                        Text('⭐ $_significado/10', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFFBBF24))),
                      ],
                    ),
                    Slider(
                      value: _significado.toDouble(),
                      min: 1,
                      max: 10,
                      divisions: 9,
                      activeColor: const Color(0xFFFBBF24),
                      inactiveColor: const Color(0xFF3F3F46),
                      onChanged: (v) => setState(() => _significado = v.toInt()),
                    ),
                    const SizedBox(height: 10),

                    // Janela de Oportunidade e Objetivo Conectado
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Janela de Oportunidade', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _janelaCtrl,
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: _inputDecoration('Ex: Black Friday, Liquidação'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Objetivo Macro', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _objetivoCtrl,
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: _inputDecoration('Ex: Conforto Familiar, Estudo'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // URL e Link de arquivo
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('URL da Loja / Produto', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _urlCtrl,
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: _inputDecoration('https://loja.com/produto...'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Link Secundário / Orçamento', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _linkCtrl,
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: _inputDecoration('Documento, cotação...'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Opções Consideradas (Multi-linhas)
                    Text('Opções e Modelos Considerados', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _opcoesCtrl,
                      maxLines: 2,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: _inputDecoration('Ex: Opção A: Marca X por R\$ 5.000 | Opção B: Marca Y por R\$ 6.200'),
                    ),
                    const SizedBox(height: 14),

                    // Observações
                    Text('Observações & Detalhes', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFE4E4E7))),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _observacoesCtrl,
                      maxLines: 2,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: _inputDecoration('Pesquisas, cotações, datas de lançamento...'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFF27272A)),
              const SizedBox(height: 14),

              // Botões de Ação
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _salvando ? null : () => Navigator.of(context).pop(),
                    child: Text('Cancelar', style: alnText(13, color: const Color(0xFF9CA3AF))),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF8B5CF6),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: _salvando ? null : _salvar,
                    icon: _salvando
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check_rounded, size: 16),
                    label: Text(
                      _salvando ? 'Salvando...' : (widget.item != null ? 'Atualizar' : 'Salvar Planejamento'),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chipInfo(String texto, Color cor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Text(texto, style: alnText(11, color: cor, weight: FontWeight.w600)),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF71717A), fontSize: 12),
      filled: true,
      fillColor: const Color(0xFF27272A),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF8B5CF6))),
    );
  }
}
