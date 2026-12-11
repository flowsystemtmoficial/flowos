import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../financeiro/data/categoria_financeira.dart';
import '../../../financeiro/data/financeiro_repository.dart';
import '../../data/alinhamento_repository.dart' show plannerFinanceiroProvider;
import '../alinhamento_theme.dart';
import '../aln_page_widgets.dart' show alnInputDecoration;

const _kIconesDisponiveis = [
  'home',
  'restaurant',
  'trending_up',
  'receipt_long',
  'spa',
  'celebration',
  'directions_car',
  'school',
  'shopping_bag',
  'flight',
  'pets',
  'local_hospital',
  'sports_soccer',
  'fitness_center',
  'category',
];

const _kCoresDisponiveis = [
  '#3B82F6', // Azul
  '#10B981', // Verde
  '#8B5CF6', // Roxo
  '#F59E0B', // Âmbar
  '#EC4899', // Rosa
  '#EF4444', // Vermelho
  '#06B6D4', // Ciano
  '#6366F1', // Índigo
];

IconData _iconeParaIconData(String icone) {
  switch (icone) {
    case 'home':
      return Icons.home_rounded;
    case 'restaurant':
      return Icons.restaurant_rounded;
    case 'trending_up':
      return Icons.trending_up_rounded;
    case 'receipt_long':
      return Icons.receipt_long_rounded;
    case 'spa':
      return Icons.spa_rounded;
    case 'celebration':
      return Icons.celebration_rounded;
    case 'directions_car':
      return Icons.directions_car_rounded;
    case 'school':
      return Icons.school_rounded;
    case 'shopping_bag':
      return Icons.shopping_bag_rounded;
    case 'flight':
      return Icons.flight_rounded;
    case 'pets':
      return Icons.pets_rounded;
    case 'local_hospital':
      return Icons.local_hospital_rounded;
    case 'sports_soccer':
      return Icons.sports_soccer_rounded;
    case 'fitness_center':
      return Icons.fitness_center_rounded;
    default:
      return Icons.category_rounded;
  }
}

Color _hexParaColor(String hex) {
  final clean = hex.replaceAll('#', '');
  final val = int.tryParse('FF$clean', radix: 16) ?? 0xFF8B5CF6;
  return Color(val);
}

Future<bool> showDialogCategoriaForm(
  BuildContext context,
  WidgetRef ref, {
  CategoriaFinanceira? categoria,
}) async {
  final isEdicao = categoria != null;
  final nomeCtrl = TextEditingController(text: categoria?.nome ?? '');
  final orcMensalCtrl = TextEditingController(
    text: categoria != null && categoria.orcamentoMensal > 0
        ? (categoria.orcamentoMensal % 1 == 0
            ? categoria.orcamentoMensal.toInt().toString()
            : categoria.orcamentoMensal.toStringAsFixed(2).replaceAll('.', ','))
        : '',
  );
  final orcMaxCtrl = TextEditingController(
    text: categoria != null && categoria.orcamentoMaximo > 0
        ? (categoria.orcamentoMaximo % 1 == 0
            ? categoria.orcamentoMaximo.toInt().toString()
            : categoria.orcamentoMaximo.toStringAsFixed(2).replaceAll('.', ','))
        : '',
  );

  String tipoSel = categoria?.tipo ?? 'variavel';
  int felicidadeSel = categoria?.felicidade ?? 8;
  int significadoSel = categoria?.significado ?? 8;
  String iconeSel = categoria?.icone ?? 'category';
  String corSel = categoria?.cor ?? '#8B5CF6';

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
                  color: _hexParaColor(corSel).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_iconeParaIconData(iconeSel), color: _hexParaColor(corSel), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEdicao ? 'Editar Categoria' : 'Nova Categoria',
                      style: alnText(17, weight: FontWeight.w800),
                    ),
                    Text(
                      'Defina limites, autoconhecimento e tipo de gasto',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nome da Categoria', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: nomeCtrl,
                    style: alnText(14),
                    decoration: alnInputDecoration(hint: 'Ex: Lar, Alimentação, Bem-estar...'),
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
                      _buildTipoChip('fixo', 'Fixo (Essencial)', tipoSel, (v) => setModalState(() => tipoSel = v)),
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
                            Text('Orçamento Mensal (Meta)', style: alnText(12, color: kAlnTextSec)),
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
                            Text('Orçamento Máximo (+25%)', style: alnText(12, color: kAlnTextSec)),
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

                  // Felicidade e Significado (Autoconhecimento)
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
                  const SizedBox(height: 12),

                  // Ícone
                  Text('Ícone', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _kIconesDisponiveis.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (ctx, i) {
                        final ic = _kIconesDisponiveis[i];
                        final isSel = ic == iconeSel;
                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => setModalState(() => iconeSel = ic),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: isSel ? _hexParaColor(corSel).withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: isSel ? _hexParaColor(corSel) : Colors.white12),
                            ),
                            child: Icon(_iconeParaIconData(ic), size: 18, color: isSel ? _hexParaColor(corSel) : Colors.white70),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Cor
                  Text('Cor Temática', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _kCoresDisponiveis.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (ctx, i) {
                        final c = _kCoresDisponiveis[i];
                        final isSel = c == corSel;
                        return InkWell(
                          borderRadius: BorderRadius.circular(17),
                          onTap: () => setModalState(() => corSel = c),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: _hexParaColor(c),
                              shape: BoxShape.circle,
                              border: Border.all(color: isSel ? Colors.white : Colors.transparent, width: 2.5),
                            ),
                          ),
                        );
                      },
                    ),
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
                backgroundColor: _hexParaColor(corSel),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                final nome = nomeCtrl.text.trim();
                if (nome.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Informe o nome da categoria.')),
                  );
                  return;
                }

                final orcMensal = double.tryParse(orcMensalCtrl.text.replaceAll(',', '.')) ?? 0.0;
                final orcMax = double.tryParse(orcMaxCtrl.text.replaceAll(',', '.')) ?? 0.0;

                final repo = ref.read(financeiroRepositoryProvider);
                if (isEdicao) {
                  await repo.updateCategoria(categoria.id, {
                    'nome': nome,
                    'tipo': tipoSel,
                    'icone': iconeSel,
                    'cor': corSel,
                    'felicidade': felicidadeSel,
                    'significado': significadoSel,
                    'orcamentoMensal': orcMensal,
                    'orcamentoMaximo': orcMax,
                  });
                } else {
                  await repo.createCategoria({
                    'nome': nome,
                    'tipo': tipoSel,
                    'icone': iconeSel,
                    'cor': corSel,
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
              child: Text(isEdicao ? 'Salvar' : 'Criar Categoria', style: const TextStyle(fontWeight: FontWeight.w700)),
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
