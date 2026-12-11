import 'package:flutter/material.dart';
import '../data/business_commercial.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show alnInputDecoration;

String _money(double value) =>
    'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';
double? _amount(String text) {
  var value = text.trim().replaceAll('R\$', '').replaceAll(' ', '');
  if (value.isEmpty) return 0;
  if (value.contains(',')) {
    value = value.replaceAll('.', '').replaceAll(',', '.');
  }
  return double.tryParse(value);
}

class BizCommercialDraft {
  final Map<String, TextEditingController> fields;
  BizCommercialDraft(BizCommercial? value)
    : fields = {
        'setup': TextEditingController(
          text: (value?.setup ?? 0).toStringAsFixed(2).replaceAll('.', ','),
        ),
        'monthly': TextEditingController(
          text: (value?.monthly ?? 0).toStringAsFixed(2).replaceAll('.', ','),
        ),
        'fee_percent': TextEditingController(
          text: (value?.feePercent ?? 0)
              .toStringAsFixed(2)
              .replaceAll('.', ','),
        ),
        for (final key in bizGrowthFields.keys)
          key: TextEditingController(text: value?.growth[key]),
      };
  Map<String, dynamic> toJson() => {
    'version': 1,
    for (final key in ['setup', 'monthly', 'fee_percent'])
      key: _amount(fields[key]!.text) ?? 0,
    for (final key in bizGrowthFields.keys) key: fields[key]!.text.trim(),
  };
  void dispose() {
    for (final field in fields.values) {
      field.dispose();
    }
  }
}

class BizCommercialSection extends StatelessWidget {
  final BizCommercial? value;
  final BizCommercialDraft? draft;
  const BizCommercialSection({super.key, this.value, this.draft});
  Widget _price(String key, String label, List<int> presets) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextFormField(
        controller: draft!.fields[key],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: alnText(13),
        decoration: alnInputDecoration(label: label),
        validator: (text) {
          final amount = _amount(text ?? '');
          if (amount == null ||
              !amount.isFinite ||
              amount < 0 ||
              amount > (key == 'fee_percent' ? 100 : 1e9)) {
            return 'Informe um valor válido.';
          }
          if ((amount * 100 - (amount * 100).round()).abs() > .00001) {
            return 'Use até duas casas decimais.';
          }
          return null;
        },
      ),
      if (presets.isNotEmpty)
        Wrap(
          spacing: 6,
          children: [
            for (final preset in presets)
              ActionChip(
                label: Text(_money(preset.toDouble())),
                onPressed: () => draft!.fields[key]!.text = preset.toString(),
              ),
          ],
        ),
      const SizedBox(height: 12),
    ],
  );
  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: Text(
      'Oferta de crescimento · Estrutura comercial',
      style: alnText(15, weight: FontWeight.w800),
    ),
    subtitle: Text(
      value != null && value!.pricingModel.isNotEmpty
          ? 'Modelo: ${value!.pricingModelLabel} (${value!.pricingModelTag})'
          : 'Setup + recorrência + participação no resultado',
      style: alnText(12, color: value != null && value!.pricingModel.isNotEmpty ? const Color(0xFF38BDF8) : kAlnTextSec),
    ),
    children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Implantar a infraestrutura, operar a evolução e medir o crescimento do negócio: aquisição, vendas, retenção e eficiência.',
              style: alnText(13, color: kAlnTextSec),
            ),
            const SizedBox(height: 12),
            if (draft != null) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF38BDF8),
                    side: const BorderSide(color: Color(0xFF0284C7)),
                  ),
                  onPressed: () {
                    draft!.fields['setup']!.text = '30000,00';
                    draft!.fields['monthly']!.text = '3500,00';
                    draft!.fields['growth_goal']!.text =
                        'Base Econômica Front Office: Problema de R\$ 50.000/mês (R\$ 600.000/ano). 50% de captura provável (R\$ 300.000). Setup Premium: 10% (R\$ 30.000) para alavancar a máquina + Recorrência de R\$ 3.500/mês para saúde financeira.';
                  },
                  icon: const Icon(Icons.calculate_outlined, size: 16),
                  label: const Text('Preencher com Base Econômica (Setup 30k + Mensal 3.5k)'),
                ),
              ),
              _price('setup', 'Setup · implantação (R\$)', [
                20000,
                30000,
                40000,
              ]),
              _price('monthly', 'Recorrência mensal (R\$)', [2000, 3000, 4000]),
              _price('fee_percent', 'Fee sobre resultado (%)', []),
              for (final entry in bizGrowthFields.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    controller: draft!.fields[entry.key],
                    maxLines: 3,
                    maxLength: 4000,
                    style: alnText(13),
                    decoration: alnInputDecoration(
                      label: entry.value,
                    ).copyWith(counterText: ''),
                    validator: (text) =>
                        (_amount(draft!.fields['fee_percent']!.text) ?? 0) >
                                0 &&
                            !['growth_goal', 'scope'].contains(entry.key) &&
                            (text ?? '').trim().isEmpty
                        ? 'Defina este campo para o fee sobre resultado.'
                        : null,
                  ),
                ),
            ] else ...[
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  Text('Setup: ${_money(value!.setup)}', style: alnText(14)),
                  Text('Mensal: ${_money(value!.monthly)}', style: alnText(14)),
                  Text(
                    'Fee: ${value!.feePercent.toStringAsFixed(2).replaceAll('.', ',')}%',
                    style: alnText(14),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Proposta fixa de 12 meses: ${_money(value!.firstYearFixed)} · exclui fee e custos não contratados.',
                style: alnText(12, color: kAlnTextSec),
              ),
              const SizedBox(height: 12),
              for (final entry in bizGrowthFields.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.value,
                        style: alnText(12, weight: FontWeight.w700),
                      ),
                      Text(
                        value!.growth[entry.key]!.isEmpty
                            ? 'A definir'
                            : value!.growth[entry.key]!,
                        style: alnText(13, color: kAlnTextSec),
                      ),
                    ],
                  ),
                ),
            ],
            Text(
              'Fee = percentual × resultado elegível apurado conforme a base acordada. Valores de proposta não são receita recebida; o cadastro não gera cobrança automática.',
              style: alnText(12, color: kAlnTextSec),
            ),
          ],
        ),
      ),
    ],
  );
}
