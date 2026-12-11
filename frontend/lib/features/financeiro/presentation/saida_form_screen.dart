import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/flow_background.dart';
import '../data/financeiro_repository.dart';
import '../data/saida.dart';
import 'financeiro_theme.dart';

/// Cadastro e edição de uma saída. Com [saidaId] abre em modo edição.
class SaidaFormScreen extends ConsumerStatefulWidget {
  final String? saidaId;
  const SaidaFormScreen({super.key, this.saidaId});

  @override
  ConsumerState<SaidaFormScreen> createState() => _SaidaFormScreenState();
}

class _SaidaFormScreenState extends ConsumerState<SaidaFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descricaoCtrl = TextEditingController();
  final _categoriaCtrl = TextEditingController();
  final _subcategoriaCtrl = TextEditingController();
  final _valorCtrl = TextEditingController();
  final _totalParcelasCtrl = TextEditingController(text: '12');
  final _parcelasPagasCtrl = TextEditingController(text: '0');
  final _cartaoCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();

  bool _valorVariavel = false;
  bool _valorEstimado = false;
  bool _parcelado = false;
  Recorrencia _recorrencia = Recorrencia.mensal;
  int _frequencia = 1;
  DateTime _vencimento = DateTime.now();
  bool _pagoEsteMes = false;
  bool _inclusoCartao = false;
  String? _boletoStorageId;
  String? _boletoNome;

  bool _loaded = false;
  bool _saving = false;
  bool _uploading = false;

  bool get _isEdit => widget.saidaId != null;

  @override
  void initState() {
    super.initState();
    if (!_isEdit) _loaded = true;
    for (final c in [_valorCtrl, _totalParcelasCtrl, _parcelasPagasCtrl]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [
      _descricaoCtrl,
      _categoriaCtrl,
      _subcategoriaCtrl,
      _valorCtrl,
      _totalParcelasCtrl,
      _parcelasPagasCtrl,
      _cartaoCtrl,
      _obsCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(Saida s) {
    _descricaoCtrl.text = s.descricao;
    _categoriaCtrl.text = s.categoria;
    _subcategoriaCtrl.text = s.subcategoria ?? '';
    _valorCtrl.text = s.valorMensal.toStringAsFixed(2).replaceAll('.', ',');
    _valorVariavel = s.valorVariavel;
    _valorEstimado = s.valorEstimado;
    _parcelado = s.parcelado;
    _totalParcelasCtrl.text = '${s.totalParcelas ?? 12}';
    _parcelasPagasCtrl.text = '${s.parcelasPagasIniciais}';
    _recorrencia = s.recorrencia;
    _frequencia = s.frequencia;
    _vencimento = s.dataVencimento;
    _inclusoCartao = s.inclusoCartao;
    _cartaoCtrl.text = s.cartaoNome ?? '';
    _boletoStorageId = s.boletoStorageId;
    _boletoNome = s.boletoNome;
    _obsCtrl.text = s.observacoes ?? '';
    _loaded = true;
  }

  double? get _valor => double.tryParse(_valorCtrl.text.replaceAll('.', '').replaceAll(',', '.'));
  int get _totalParcelas => int.tryParse(_totalParcelasCtrl.text) ?? 0;
  int get _parcelasPagas => int.tryParse(_parcelasPagasCtrl.text) ?? 0;

  Future<void> _pickVencimento() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _vencimento,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (picked != null) setState(() => _vencimento = picked);
  }

  Future<void> _pickBoleto() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (picked == null) return;
    setState(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      final storageId = await ref.read(financeiroRepositoryProvider).uploadArquivo(bytes, picked.name);
      if (mounted) {
        setState(() {
          _boletoStorageId = storageId;
          _boletoNome = picked.name;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao enviar o boleto: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final data = <String, dynamic>{
      'descricao': _descricaoCtrl.text.trim(),
      'categoria': _categoriaCtrl.text.trim().isEmpty ? 'Outros' : _categoriaCtrl.text.trim(),
      'subcategoria': _subcategoriaCtrl.text.trim().isEmpty ? null : _subcategoriaCtrl.text.trim(),
      'tipoValor': _valorVariavel ? 'variavel' : 'fixo',
      'valorMensal': _valor,
      'valorStatus': _valorEstimado ? 'estimado' : 'confirmado',
      'parcelado': _parcelado,
      'totalParcelas': _parcelado ? _totalParcelas : null,
      'parcelasPagasIniciais': _parcelado ? _parcelasPagas : 0,
      'recorrencia': _recorrencia.api,
      'frequencia': _frequencia,
      'dataVencimento': toApiDate(_vencimento),
      'inclusoCartao': _inclusoCartao,
      'cartaoNome': _inclusoCartao ? _cartaoCtrl.text.trim() : null,
      'boletoStorageId': _boletoStorageId,
      'boletoNome': _boletoNome,
      'observacoes': _obsCtrl.text.trim(),
      if (!_isEdit) 'pagoEsteMes': _pagoEsteMes,
    };

    try {
      final repo = ref.read(financeiroRepositoryProvider);
      if (_isEdit) {
        await repo.updateSaida(widget.saidaId!, data);
        ref.invalidate(saidaDetalheProvider(widget.saidaId!));
      } else {
        await repo.createSaida(data);
      }
      ref.invalidate(saidasProvider);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.redAccent),
      );
    }
  }

  /// Prévia do próximo pagamento (item 10), espelhando a regra do backend.
  DateTime? get _proximoPreview {
    if (!_pagoEsteMes || _isEdit) return _vencimento;
    if (_recorrencia == Recorrencia.unica && !_parcelado) return null;
    if (_parcelado && _parcelasPagas + 1 >= _totalParcelas) return null;
    final f = _frequencia;
    return switch (_parcelado && _recorrencia == Recorrencia.unica ? Recorrencia.mensal : _recorrencia) {
      Recorrencia.diaria => _vencimento.add(Duration(days: f)),
      Recorrencia.semanal => _vencimento.add(Duration(days: 7 * f)),
      Recorrencia.anual => _addMonths(_vencimento, 12 * f),
      _ => _addMonths(_vencimento, f),
    };
  }

  DateTime _addMonths(DateTime d, int months) {
    final total = d.year * 12 + (d.month - 1) + months;
    final y = total ~/ 12;
    final m = total % 12 + 1;
    final lastDay = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, d.day > lastDay ? lastDay : d.day);
  }

  @override
  Widget build(BuildContext context) {
    if (_isEdit && !_loaded) {
      final async = ref.watch(saidaDetalheProvider(widget.saidaId!));
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: finAppBar(context, 'Editar saída'),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator(color: kFinPrimary)),
          error: (e, _) => Center(child: Text('$e', style: finText(13, color: kFinTextSec))),
          data: (d) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_loaded) setState(() => _fill(d.saida));
            });
            return const Center(child: CircularProgressIndicator(color: kFinPrimary));
          },
        ),
      );
    }

    final width = MediaQuery.of(context).size.width;
    final hPad = width >= 900 ? (width - 720) / 2 : 20.0;

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: false,
      appBar: finAppBar(context, _isEdit ? 'Editar saída' : 'Nova saída'),
      body: FlowBackground(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 120),
            children: [
              _Section(
                eyebrow: 'Identificação',
                icon: Icons.edit_note_rounded,
                children: [
                  TextFormField(
                    controller: _descricaoCtrl,
                    style: finText(15),
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Descrição', hintText: 'Ex: Aluguel, Energia, Notebook...'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe a descrição' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _categoriaCtrl,
                    style: finText(15),
                    decoration: const InputDecoration(labelText: 'Categoria', prefixIcon: Icon(Icons.category_rounded)),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in kCategoriasSugeridas)
                        _MiniChip(
                          label: c,
                          icon: categoriaIcon(c),
                          color: categoriaColor(c),
                          selected: _categoriaCtrl.text == c,
                          onTap: () => setState(() => _categoriaCtrl.text = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _subcategoriaCtrl,
                    style: finText(15),
                    decoration: const InputDecoration(
                      labelText: 'Subcategoria (opcional)',
                      hintText: 'Ex: Mercado, iFood, Uber, Academia...',
                      prefixIcon: Icon(Icons.subdirectory_arrow_right_rounded),
                    ),
                  ),
                ],
              ),
              _Section(
                eyebrow: 'Valor',
                icon: Icons.payments_rounded,
                children: [
                  _Segmented<bool>(
                    value: _valorVariavel,
                    options: const {false: 'Valor fixo', true: 'Valor variável'},
                    onChanged: (v) => setState(() {
                      _valorVariavel = v;
                      _valorEstimado = v;
                    }),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _valorCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    style: finText(20, weight: FontWeight.w800),
                    decoration: InputDecoration(
                      labelText: _parcelado ? 'Valor da parcela' : 'Valor mensal',
                      prefixText: 'R\$ ',
                      helperText: _valorVariavel ? 'Use a média ou o valor da última conta' : null,
                    ),
                    validator: (_) => (_valor == null || _valor! <= 0) ? 'Informe um valor maior que zero' : null,
                  ),
                  const SizedBox(height: 14),
                  Text('Status do valor', style: finText(12, color: kFinTextSec)),
                  const SizedBox(height: 8),
                  _Segmented<bool>(
                    value: _valorEstimado,
                    options: const {false: 'Confirmado', true: 'Estimado'},
                    onChanged: (v) => setState(() => _valorEstimado = v),
                  ),
                ],
              ),
              _Section(
                eyebrow: 'Recorrência',
                icon: Icons.repeat_rounded,
                children: [
                  _SwitchRow(
                    title: 'Compra parcelada',
                    subtitle: 'Financiamentos, compras em parcelas, empréstimos',
                    value: _parcelado,
                    onChanged: (v) => setState(() {
                      _parcelado = v;
                      if (v && _recorrencia == Recorrencia.unica) _recorrencia = Recorrencia.mensal;
                    }),
                  ),
                  if (_parcelado) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _totalParcelasCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            style: finText(15, weight: FontWeight.w700),
                            decoration: const InputDecoration(labelText: 'Total de parcelas'),
                            validator: (_) => _parcelado && _totalParcelas < 1 ? 'Mínimo 1' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _parcelasPagasCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            style: finText(15, weight: FontWeight.w700),
                            decoration: InputDecoration(
                              labelText: _isEdit ? 'Pagas antes do app' : 'Já pagas (antes deste mês)',
                            ),
                            validator: (_) => _parcelado && !_isEdit && _parcelasPagas >= _totalParcelas
                                ? 'Deve ser menor que o total'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _ParcelamentoPreview(
                      valor: _valor ?? 0,
                      total: _totalParcelas,
                      pagas: _parcelasPagas + (_pagoEsteMes && !_isEdit ? 1 : 0),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(_parcelado ? 'Periodicidade das parcelas' : 'Tipo de recorrência',
                      style: finText(12, color: kFinTextSec)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final r in Recorrencia.values)
                        if (!(_parcelado && r == Recorrencia.unica))
                          ChoiceChip(
                            label: Text(r.label),
                            selected: _recorrencia == r,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => _recorrencia = r),
                            labelStyle: finText(12.5,
                                weight: FontWeight.w700, color: _recorrencia == r ? Colors.black : Colors.white70),
                            selectedColor: kFinPrimary,
                            backgroundColor: kFinSurfaceAlt,
                            side: BorderSide(color: _recorrencia == r ? kFinPrimary : Colors.white12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                          ),
                    ],
                  ),
                  if (_recorrencia != Recorrencia.unica) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Frequência', style: finText(12, color: kFinTextSec)),
                              const SizedBox(height: 2),
                              Text(
                                'A cada $_frequencia ${_recorrencia.unidadePlural(_frequencia)} · ${_recorrencia.descrever(_frequencia)}',
                                style: finText(14, weight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                        _Stepper(
                          value: _frequencia,
                          onChanged: (v) => setState(() => _frequencia = v),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              _Section(
                eyebrow: 'Vencimento',
                icon: Icons.event_rounded,
                children: [
                  InkWell(
                    onTap: _pickVencimento,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: _parcelado ? 'Vencimento da parcela deste mês' : 'Data de vencimento',
                        suffixIcon: const Icon(Icons.calendar_month_rounded),
                      ),
                      child: Text(dataLonga(_vencimento), style: finText(15, weight: FontWeight.w700)),
                    ),
                  ),
                  if (!_isEdit) ...[
                    const SizedBox(height: 12),
                    _SwitchRow(
                      title: _parcelado ? 'A parcela deste mês já foi paga?' : 'Já foi pago este mês?',
                      subtitle: 'Registra o pagamento no histórico e avança o próximo vencimento',
                      value: _pagoEsteMes,
                      onChanged: (v) => setState(() => _pagoEsteMes = v),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _InfoRow(
                    icon: Icons.next_plan_rounded,
                    label: 'Próximo pagamento',
                    value: _proximoPreview == null ? 'Nenhum — quitado' : dataLonga(_proximoPreview!),
                  ),
                ],
              ),
              _Section(
                eyebrow: 'Forma de pagamento',
                icon: Icons.credit_card_rounded,
                children: [
                  _SwitchRow(
                    title: 'Incluso no cartão de crédito?',
                    subtitle: 'Cobrança cai na fatura do cartão',
                    value: _inclusoCartao,
                    onChanged: (v) => setState(() => _inclusoCartao = v),
                  ),
                  if (_inclusoCartao) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _cartaoCtrl,
                      style: finText(15),
                      decoration: const InputDecoration(labelText: 'Qual cartão? (opcional)', hintText: 'Ex: Nubank, Inter...'),
                    ),
                  ],
                ],
              ),
              _Section(
                eyebrow: 'Boleto',
                icon: Icons.receipt_long_rounded,
                children: [
                  if (_boletoStorageId != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: kFinPendente.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: kFinPendente.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.picture_as_pdf_rounded, color: kFinPendente),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(_boletoNome ?? 'Boleto anexado',
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: finText(13, weight: FontWeight.w600)),
                          ),
                          IconButton(
                            tooltip: 'Remover',
                            onPressed: () => setState(() {
                              _boletoStorageId = null;
                              _boletoNome = null;
                            }),
                            icon: const Icon(Icons.close_rounded, color: Colors.white54),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _uploading ? null : _pickBoleto,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white24),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: _uploading
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.upload_file_rounded),
                    label: Text(_boletoStorageId == null ? 'Anexar boleto (PDF ou imagem)' : 'Substituir boleto'),
                  ),
                ],
              ),
              _Section(
                eyebrow: 'Observações',
                icon: Icons.notes_rounded,
                children: [
                  TextFormField(
                    controller: _obsCtrl,
                    maxLines: 3,
                    style: finText(14),
                    decoration: const InputDecoration(hintText: 'Código de barras, contrato, contato...'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: _saving || _uploading ? null : _salvar,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kFinPrimary,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  icon: _saving
                      ? const SizedBox(
                          width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                      : const Icon(Icons.check_rounded),
                  label: Text(_isEdit ? 'Salvar alterações' : 'Cadastrar saída',
                      style: finText(15, weight: FontWeight.w800, color: Colors.black)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Componentes do formulário ────────────────────────────────────────────────

class _Section extends StatelessWidget {
  final String eyebrow;
  final IconData icon;
  final List<Widget> children;
  const _Section({required this.eyebrow, required this.icon, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: FinGlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: kFinPrimary),
                const SizedBox(width: 8),
                FinEyebrow(eyebrow),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _Segmented<T> extends StatelessWidget {
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  const _Segmented({required this.value, required this.options, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          for (final e in options.entries)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(e.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: value == e.key ? kFinPrimary : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    e.value,
                    style: finText(13, weight: FontWeight.w800, color: value == e.key ? Colors.black : Colors.white60),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({required this.title, required this.subtitle, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: finText(14, weight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(subtitle, style: finText(11.5, color: kFinTextSec)),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.black,
            activeTrackColor: kFinPrimary,
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _Stepper({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(14)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove_rounded, size: 18),
          ),
          Text('$value', style: finText(16, weight: FontWeight.w800)),
          IconButton(
            onPressed: value < 99 ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _MiniChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? color : Colors.white10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
            Text(label, style: finText(11.5, weight: FontWeight.w600, color: selected ? Colors.white : Colors.white70)),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kFinPrimary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: kFinPrimary),
          const SizedBox(width: 10),
          Text(label, style: finText(12.5, color: kFinTextSec)),
          const Spacer(),
          Text(value, style: finText(13, weight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _ParcelamentoPreview extends StatelessWidget {
  final double valor;
  final int total;
  final int pagas;
  const _ParcelamentoPreview({required this.valor, required this.total, required this.pagas});

  @override
  Widget build(BuildContext context) {
    final pagasClamped = pagas.clamp(0, total < 0 ? 0 : total);
    final pct = total <= 0 ? 0.0 : pagasClamped / total;
    final restante = (total - pagasClamped) * valor;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kFinQuitado.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _PreviewStat(label: 'Valor total', value: brl(total * valor))),
              Expanded(child: _PreviewStat(label: 'Total a pagar', value: brl(restante))),
              Expanded(child: _PreviewStat(label: 'Pagas', value: '${(pct * 100).toStringAsFixed(0)}%')),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.07),
              valueColor: const AlwaysStoppedAnimation(kFinQuitado),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewStat extends StatelessWidget {
  final String label;
  final String value;
  const _PreviewStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: finText(10.5, color: kFinTextSec)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: finText(14, weight: FontWeight.w800)),
        ),
      ],
    );
  }
}
