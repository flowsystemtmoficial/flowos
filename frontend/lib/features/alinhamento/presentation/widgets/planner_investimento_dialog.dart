import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/zona_hub.dart';
import '../alinhamento_theme.dart';
import '../aln_page_widgets.dart' show alnInputDecoration;
import '../piramide_screen.dart' show invalidarVida;

const kTiposInvestimento = [
  ('📈', 'Renda Fixa / Tesouro', 'renda_fixa'),
  ('🏢', 'Fundos Imobiliários (FIIs)', 'fii'),
  ('📊', 'Ações / Renda Variável', 'acoes'),
  ('🛡️', 'Reserva de Emergência', 'reserva'),
  ('🌐', 'Criptoativos', 'cripto'),
  ('🎯', 'Meta / Outro', 'meta'),
];

const kInstituicoesPadrao = [
  'XP Investimentos',
  'Nubank / NuInvest',
  'BTG Pactual',
  'Inter',
  'Clear',
  'Binance',
  'Banco do Brasil',
  'Itaú',
  'Outra',
];

/// Diálogo modal moderno para adicionar ou editar um aporte de investimento no Planner Financeiro.
Future<void> showDialogInvestimento(
  BuildContext context,
  WidgetRef ref, {
  InvestimentoItem? investimento,
}) async {
  final isEdit = investimento != null;
  final descCtrl = TextEditingController(text: investimento?.descricao ?? '');
  final valorCtrl = TextEditingController(
    text: investimento == null
        ? ''
        : investimento.valor % 1 == 0
            ? investimento.valor.toInt().toString()
            : investimento.valor.toStringAsFixed(2).replaceAll('.', ','),
  );
  final instCtrl = TextEditingController(text: investimento?.instituicao ?? 'XP Investimentos');
  final obsCtrl = TextEditingController(text: investimento?.observacoes ?? '');

  DateTime dataSel = investimento?.data ?? DateTime.now();
  String subcategoriaSel = investimento?.subcategoria ?? 'Meta';
  String tipoSel = investimento?.tipo ?? 'renda_fixa';
  String formaPagamentoSel = investimento?.formaPagamento ?? 'pix';
  String lifestyleSel = investimento?.lifestyleAtual ?? 'estrategico';
  int significadoSel = investimento?.significado ?? 10;
  bool investidoNaContaSel = investimento?.investidoNaConta ?? false;
  bool saiuDaContaSel = investimento?.saiuDaConta ?? false;
  String recorrenciaSel = investimento?.recorrencia ?? 'mensal';

  final plannerAtual = ref.read(plannerFinanceiroProvider).value;
  final subcategoriasDisponiveis = <String>{
    'Meta',
    'Reserva de Emergência',
    'Independência Financeira',
    if (investimento != null && investimento.subcategoria.isNotEmpty) investimento.subcategoria,
  };

  if (plannerAtual != null) {
    for (final c in plannerAtual.categorias) {
      if (c.nome.toLowerCase().contains('invest')) {
        for (final sub in c.subcategorias) {
          subcategoriasDisponiveis.add(sub.nome);
        }
      }
    }
  }

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final df = DateFormat('dd/MM/yyyy', 'pt_BR');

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
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('💎', style: TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEdit ? 'Editar aporte / investimento' : 'Novo aporte de investimento',
                      style: alnText(16.5, weight: FontWeight.w800),
                    ),
                    Text(
                      'Alocação patrimonial, reserva e independência',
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
                  Text('Descrição do aporte', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: descCtrl,
                    style: alnText(14),
                    decoration: alnInputDecoration(hint: 'Ex: Aporte Tesouro IPCA+, HGLG11, Meta Viagem'),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Valor do aporte (R\$)', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            TextField(
                              controller: valorCtrl,
                              style: alnText(14, weight: FontWeight.w800, color: const Color(0xFF8B5CF6)),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: alnInputDecoration(hint: 'Ex: 1000,00'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Data da movimentação', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            InkWell(
                              onTap: () async {
                                final d = await showDatePicker(
                                  context: ctx,
                                  initialDate: dataSel,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (d != null) {
                                  setDialogState(() => dataSel = d);
                                }
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: kAlnBorder),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.calendar_today_rounded, size: 16, color: Color(0xFF8B5CF6)),
                                    const SizedBox(width: 8),
                                    Text(df.format(dataSel), style: alnText(13, weight: FontWeight.w600)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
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
                            Text('Subcategoria', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            DropdownButtonFormField<String>(
                              initialValue: subcategoriasDisponiveis.contains(subcategoriaSel)
                                  ? subcategoriaSel
                                  : subcategoriasDisponiveis.first,
                              dropdownColor: kAlnSurfaceAlt,
                              style: alnText(13),
                              decoration: alnInputDecoration(hint: ''),
                              items: [
                                for (final sub in subcategoriasDisponiveis)
                                  DropdownMenuItem(
                                    value: sub,
                                    child: Text(sub, style: alnText(13)),
                                  ),
                              ],
                              onChanged: (v) {
                                if (v != null) setDialogState(() => subcategoriaSel = v);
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
                            Text('Instituição / Corretora', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            TextField(
                              controller: instCtrl,
                              style: alnText(13),
                              decoration: alnInputDecoration(hint: 'Ex: XP, NuInvest, BTG'),
                            ),
                          ],
                        ),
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
                            Text('Forma de Pagamento', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            DropdownButtonFormField<String>(
                              initialValue: formaPagamentoSel,
                              dropdownColor: kAlnSurfaceAlt,
                              style: alnText(13),
                              decoration: alnInputDecoration(hint: ''),
                              items: const [
                                DropdownMenuItem(value: 'pix', child: Text('PIX')),
                                DropdownMenuItem(value: 'ted', child: Text('TED / Transferência')),
                                DropdownMenuItem(value: 'debito', child: Text('Débito Automático')),
                                DropdownMenuItem(value: 'boleto', child: Text('Boleto')),
                              ],
                              onChanged: (v) {
                                if (v != null) setDialogState(() => formaPagamentoSel = v);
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
                            Text('Recorrência', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            DropdownButtonFormField<String>(
                              initialValue: recorrenciaSel,
                              dropdownColor: kAlnSurfaceAlt,
                              style: alnText(13),
                              decoration: alnInputDecoration(hint: ''),
                              items: const [
                                DropdownMenuItem(value: 'mensal', child: Text('Aporte Mensal')),
                                DropdownMenuItem(value: 'unica', child: Text('Aporte Pontual')),
                              ],
                              onChanged: (v) {
                                if (v != null) setDialogState(() => recorrenciaSel = v);
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Propriedades Estratégicas: Significado (1-10) e Lifestyle Atual
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Significado (1-10)', style: alnText(12, color: kAlnTextSec)),
                                Text('$significadoSel/10', style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF8B5CF6))),
                              ],
                            ),
                            const SizedBox(height: 4),
                            SliderTheme(
                              data: SliderTheme.of(ctx).copyWith(
                                activeTrackColor: const Color(0xFF8B5CF6),
                                thumbColor: const Color(0xFF8B5CF6),
                                overlayColor: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                              ),
                              child: Slider(
                                value: significadoSel.toDouble(),
                                min: 1,
                                max: 10,
                                divisions: 9,
                                onChanged: (v) => setDialogState(() => significadoSel = v.round()),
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
                            Text('Lifestyle Atual', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            DropdownButtonFormField<String>(
                              initialValue: lifestyleSel,
                              dropdownColor: kAlnSurfaceAlt,
                              style: alnText(13),
                              decoration: alnInputDecoration(hint: ''),
                              items: const [
                                DropdownMenuItem(value: 'estrategico', child: Text('Estratégico')),
                                DropdownMenuItem(value: 'liberdade', child: Text('Liberdade Financeira')),
                                DropdownMenuItem(value: 'seguranca', child: Text('Segurança')),
                                DropdownMenuItem(value: 'crescimento', child: Text('Crescimento')),
                              ],
                              onChanged: (v) {
                                if (v != null) setDialogState(() => lifestyleSel = v);
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Status de Efetivação (Saiu da Conta & Investido na Conta)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: Column(
                      children: [
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text('Saiu da Conta Corrente?', style: alnText(13, weight: FontWeight.w700)),
                          subtitle: Text(
                            'O valor já foi debitado do saldo do seu banco',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                          value: saiuDaContaSel,
                          activeColor: const Color(0xFF06B6D4),
                          onChanged: (v) => setDialogState(() => saiuDaContaSel = v ?? false),
                        ),
                        const Divider(height: 12, color: kAlnBorder),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text('Investido na Conta / Corretora?', style: alnText(13, weight: FontWeight.w700)),
                          subtitle: Text(
                            'O aporte foi liquidado na custódia e já está rendendo',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                          value: investidoNaContaSel,
                          activeColor: const Color(0xFF8B5CF6),
                          onChanged: (v) => setDialogState(() => investidoNaContaSel = v ?? false),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  Text('Observações (opcional)', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: obsCtrl,
                    style: alnText(13),
                    maxLines: 2,
                    decoration: alnInputDecoration(hint: 'Anotações, código do ativo, notas...'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancelar', style: alnText(13, color: Colors.white70)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8B5CF6),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                final desc = descCtrl.text.trim();
                final valTxt = valorCtrl.text.trim().replaceAll(',', '.');
                final val = double.tryParse(valTxt) ?? 0.0;
                if (desc.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Informe a descrição do investimento.')),
                  );
                  return;
                }
                if (val <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Informe um valor de aporte maior que zero.')),
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(
                isEdit ? 'Salvar alterações' : 'Registrar Aporte',
                style: alnText(13, weight: FontWeight.w800, color: Colors.white),
              ),
            ),
          ],
        );
      },
    ),
  );

  if (ok != true || !context.mounted) return;

  final valTxt = valorCtrl.text.trim().replaceAll(',', '.');
  final val = double.tryParse(valTxt) ?? 0.0;
  final desc = descCtrl.text.trim();
  final dataIso = '${dataSel.year}-${dataSel.month.toString().padLeft(2, '0')}-${dataSel.day.toString().padLeft(2, '0')}';

  final payload = {
    'descricao': desc,
    'valor': val,
    'data': dataIso,
    'categoria': 'Investimentos',
    'subcategoria': subcategoriaSel,
    'tipo': tipoSel,
    'instituicao': instCtrl.text.trim().isEmpty ? null : instCtrl.text.trim(),
    'formaPagamento': formaPagamentoSel,
    'lifestyleAtual': lifestyleSel,
    'significado': significadoSel,
    'recorrencia': recorrenciaSel,
    'saiuDaConta': saiuDaContaSel,
    'investidoNaConta': investidoNaContaSel,
    'observacoes': obsCtrl.text.trim().isEmpty ? null : obsCtrl.text.trim(),
  };

  try {
    if (isEdit) {
      await ref.read(alinhamentoRepositoryProvider).atualizarInvestimento(investimento.id, payload);
    } else {
      await ref.read(alinhamentoRepositoryProvider).criarInvestimento(payload);
    }

    ref.invalidate(plannerFinanceiroProvider);
    invalidarVida(ref);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEdit
                ? 'Investimento "$desc" atualizado com sucesso.'
                : 'Aporte de R\$ ${val.toStringAsFixed(2)} registrado com sucesso!',
          ),
          backgroundColor: const Color(0xFF8B5CF6),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar investimento: $e'), backgroundColor: const Color(0xFFEF4444)),
      );
    }
  }
}
