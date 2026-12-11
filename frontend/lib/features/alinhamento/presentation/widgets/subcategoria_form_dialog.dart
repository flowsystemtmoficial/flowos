import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../financeiro/data/categoria_financeira.dart';
import '../../../financeiro/data/financeiro_repository.dart';
import '../../data/alinhamento_repository.dart' show plannerFinanceiroProvider;
import '../alinhamento_theme.dart';
import '../aln_page_widgets.dart' show alnInputDecoration;

Future<bool> showDialogSubcategoriaForm(
  BuildContext context,
  WidgetRef ref, {
  required String categoriaId,
  required String categoriaNome,
  SubcategoriaFinanceira? subcategoria,
}) async {
  final isEdicao = subcategoria != null;
  final nomeCtrl = TextEditingController(text: subcategoria?.nome ?? '');
  final orcMensalCtrl = TextEditingController(
    text: subcategoria != null && subcategoria.orcamentoMensal > 0
        ? (subcategoria.orcamentoMensal % 1 == 0
            ? subcategoria.orcamentoMensal.toInt().toString()
            : subcategoria.orcamentoMensal.toStringAsFixed(2).replaceAll('.', ','))
        : '',
  );
  final orcMaxCtrl = TextEditingController(
    text: subcategoria != null && subcategoria.orcamentoMaximo > 0
        ? (subcategoria.orcamentoMaximo % 1 == 0
            ? subcategoria.orcamentoMaximo.toInt().toString()
            : subcategoria.orcamentoMaximo.toStringAsFixed(2).replaceAll('.', ','))
        : '',
  );

  String tipoSel = subcategoria?.tipo ?? 'variavel';
  int felicidadeSel = subcategoria?.felicidade ?? 8;
  int significadoSel = subcategoria?.significado ?? 8;

  final salvou = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        return AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: kAlnBorder),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          actionsPadding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: kAlnPrimary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.subdirectory_arrow_right_rounded, color: kAlnPrimary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEdicao ? 'Editar Subcategoria' : 'Nova Subcategoria',
                      style: alnText(17, weight: FontWeight.w800),
                    ),
                    Text(
                      'Vinculada a $categoriaNome',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nome da Subcategoria', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: nomeCtrl,
                    style: alnText(14),
                    decoration: alnInputDecoration(hint: 'Ex: iFood, Mercado, Uber, Academia...'),
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 12),

                  // Tipo de Gasto
                  Text('Tipo de Despesa', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _buildTipoChip('fixo', 'Fixo', tipoSel, (v) => setModalState(() => tipoSel = v)),
                      _buildTipoChip('variavel', 'Variável', tipoSel, (v) => setModalState(() => tipoSel = v)),
                      _buildTipoChip('investimento', 'Investimento', tipoSel, (v) => setModalState(() => tipoSel = v)),
                      _buildTipoChip('desejo', 'Desejo / Lazer', tipoSel, (v) => setModalState(() => tipoSel = v)),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Orçamentos
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Meta Mensal', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            TextField(
                              controller: orcMensalCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: alnText(14, weight: FontWeight.w700, color: const Color(0xFF10B981)),
                              decoration: alnInputDecoration(hint: 'Automático ou R\$ 0,00'),
                              onChanged: (val) {
                                final v = double.tryParse(val.trim().replaceAll(',', '.')) ?? 0;
                                if (v > 0) {
                                  final max25 = v * 1.25;
                                  orcMaxCtrl.text = max25 % 1 == 0
                                      ? max25.toInt().toString()
                                      : max25.toStringAsFixed(2).replaceAll('.', ',');
                                } else {
                                  orcMaxCtrl.clear();
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Teto Máximo (+25%)', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            TextField(
                              controller: orcMaxCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: alnText(14, weight: FontWeight.w700, color: const Color(0xFFEF4444)),
                              decoration: alnInputDecoration(hint: 'Auto (+25%)'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Felicidade e Significado
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Felicidade', style: alnText(12, color: kAlnTextSec)),
                                Text('😊 $felicidadeSel/10', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFF59E0B))),
                              ],
                            ),
                            Slider(
                              value: felicidadeSel.toDouble(),
                              min: 1,
                              max: 10,
                              divisions: 9,
                              activeColor: const Color(0xFFF59E0B),
                              onChanged: (v) => setModalState(() => felicidadeSel = v.round()),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Significado', style: alnText(12, color: kAlnTextSec)),
                                Text('🧭 $significadoSel/10', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFF8B5CF6))),
                              ],
                            ),
                            Slider(
                              value: significadoSel.toDouble(),
                              min: 1,
                              max: 10,
                              divisions: 9,
                              activeColor: const Color(0xFF8B5CF6),
                              onChanged: (v) => setModalState(() => significadoSel = v.round()),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: kAlnPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                final nome = nomeCtrl.text.trim();
                if (nome.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Informe o nome da subcategoria.')),
                  );
                  return;
                }

                final orcMensal = double.tryParse(orcMensalCtrl.text.replaceAll(',', '.')) ?? 0.0;
                final orcMax = double.tryParse(orcMaxCtrl.text.replaceAll(',', '.')) ?? 0.0;

                final repo = ref.read(financeiroRepositoryProvider);
                if (isEdicao) {
                  await repo.updateSubcategoria(subcategoria.id, {
                    'nome': nome,
                    'tipo': tipoSel,
                    'felicidade': felicidadeSel,
                    'significado': significadoSel,
                    'orcamentoMensal': orcMensal,
                    'orcamentoMaximo': orcMax,
                  });
                } else {
                  await repo.createSubcategoria({
                    'categoriaId': categoriaId,
                    'nome': nome,
                    'tipo': tipoSel,
                    'felicidade': felicidadeSel,
                    'significado': significadoSel,
                    'orcamentoMensal': orcMensal,
                    'orcamentoMaximo': orcMax,
                  });
                }

                ref.invalidate(plannerFinanceiroProvider);
                ref.invalidate(categoriasFinanceirasProvider);
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: Text(isEdicao ? 'Salvar' : 'Criar Subcategoria', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        );
      },
    ),
  );

  return salvou == true;
}

Widget _buildTipoChip(String valor, String label, String selecionado, ValueChanged<String> onSelect) {
  final isSel = valor == selecionado;
  return InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: () => onSelect(valor),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isSel ? kAlnPrimary.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isSel ? kAlnPrimary : Colors.white12),
      ),
      child: Text(
        label,
        style: alnText(11.5, weight: isSel ? FontWeight.w700 : FontWeight.w500, color: isSel ? kAlnPrimary : Colors.white70),
      ),
    ),
  );
}
