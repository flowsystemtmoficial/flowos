import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/zona_hub.dart';
import '../alinhamento_theme.dart';
import '../aln_page_widgets.dart' show alnInputDecoration;
import '../piramide_screen.dart' show brl, invalidarVida;

const kCategoriasEntrada = [
  ('💼', 'Salário / Pró-labore'),
  ('⚡', 'Freelance / Serviços'),
  ('🏷️', 'Vendas'),
  ('📈', 'Investimentos'),
  ('🎁', 'Benefícios'),
  ('💰', 'Outros'),
];

String emojiDeCategoriaEntrada(String cat) {
  for (final (emoji, nome) in kCategoriasEntrada) {
    if (nome.toLowerCase() == cat.toLowerCase()) return emoji;
  }
  final c = cat.toLowerCase();
  if (c.contains('salário') || c.contains('pro-labore') || c.contains('pró-labore')) return '💼';
  if (c.contains('freelance') || c.contains('serviço')) return '⚡';
  if (c.contains('venda')) return '🏷️';
  if (c.contains('invest')) return '📈';
  if (c.contains('benef')) return '🎁';
  return '💰';
}

/// Diálogo para adicionar ou editar uma entrada financeira do mês.
Future<void> showDialogEntrada(
  BuildContext context,
  WidgetRef ref, {
  EntradaItem? entrada,
}) async {
  final isEdit = entrada != null;
  final descCtrl = TextEditingController(text: entrada?.descricao ?? '');
  final valorCtrl = TextEditingController(
    text: entrada == null
        ? ''
        : entrada.valor % 1 == 0
            ? entrada.valor.toInt().toString()
            : entrada.valor.toStringAsFixed(2).replaceAll('.', ','),
  );
  final obsCtrl = TextEditingController(text: entrada?.observacoes ?? '');

  DateTime dataSel = entrada?.data ?? DateTime.now();
  String categoriaSel = entrada?.categoria ?? 'Salário / Pró-labore';
  final subcatCtrl = TextEditingController(text: entrada?.subcategoria ?? '');
  bool recebidoSel = entrada?.recebido ?? true;
  bool entrouNaContaSel = entrada?.entrouNaConta ?? (entrada?.recebido ?? true);
  String formaPagamentoSel = entrada?.formaPagamento ?? 'pix';
  String lifestyleSel = entrada?.lifestyleAtual ?? 'estrategico';
  int significadoSel = entrada?.significado ?? 8;
  String recorrenciaSel = entrada?.recorrencia ?? 'unica';

  List<ContaBancariaItem> contasAtivas = const [];
  try {
    final planner = ref.read(plannerFinanceiroProvider).valueOrNull ??
        await ref.read(plannerFinanceiroProvider.future);
    contasAtivas = planner?.contas.itens.where((c) => c.ativa).toList() ?? const [];
  } catch (_) {}

  String? contaIdSel = entrada?.contaId;
  String? contaNomeSel = entrada?.contaNome;
  if (contaIdSel != null && !contasAtivas.any((c) => c.id == contaIdSel)) {
    contaIdSel = null;
  }
  if (contaIdSel == null && contaNomeSel != null && contaNomeSel.isNotEmpty) {
    for (final c in contasAtivas) {
      if (c.nome.toLowerCase() == contaNomeSel.toLowerCase()) {
        contaIdSel = c.id;
        break;
      }
    }
  }

  if (!context.mounted) return;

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
                  color: const Color(0xFF10B981).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('💵', style: TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isEdit ? 'Editar entrada' : 'Nova entrada do mês',
                  style: alnText(17, weight: FontWeight.w800),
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
                  Text('Descrição', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: descCtrl,
                    style: alnText(14),
                    decoration: alnInputDecoration(
                      hint: 'Ex: Salário, Projeto X, Freelance, Dividendos',
                    ),
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Valor (R\$)', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            TextField(
                              controller: valorCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: alnText(14, weight: FontWeight.w700, color: const Color(0xFF10B981)),
                              decoration: alnInputDecoration(hint: '0,00'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Data', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            InkWell(
                              onTap: () async {
                                final d = await showDatePicker(
                                  context: ctx,
                                  initialDate: dataSel,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                  builder: (context, child) => Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: const ColorScheme.dark(
                                        primary: Color(0xFF10B981),
                                        surface: kAlnSurface,
                                      ),
                                    ),
                                    child: child!,
                                  ),
                                );
                                if (d != null) {
                                  setDialogState(() => dataSel = d);
                                }
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                                decoration: BoxDecoration(
                                  color: kAlnSurface,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: kAlnBorder),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(df.format(dataSel), style: alnText(13)),
                                    const Icon(Icons.calendar_today_rounded, size: 14, color: kAlnTextSec),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text('Categoria', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (emoji, nome) in kCategoriasEntrada)
                        InkWell(
                          onTap: () => setDialogState(() => categoriaSel = nome),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                            decoration: BoxDecoration(
                              color: categoriaSel == nome
                                  ? const Color(0xFF10B981).withValues(alpha: 0.2)
                                  : kAlnSurface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: categoriaSel == nome ? const Color(0xFF10B981) : kAlnBorder,
                              ),
                            ),
                            child: Text(
                              '$emoji $nome',
                              style: alnText(
                                11.5,
                                weight: categoriaSel == nome ? FontWeight.w700 : FontWeight.w500,
                                color: categoriaSel == nome ? const Color(0xFF10B981) : kAlnTextSec,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Recorrência', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                ChoiceChip(
                                  label: const Text('Única'),
                                  selected: recorrenciaSel == 'unica',
                                  onSelected: (_) => setDialogState(() => recorrenciaSel = 'unica'),
                                  selectedColor: const Color(0xFF10B981).withValues(alpha: 0.25),
                                  labelStyle: alnText(11.5, color: Colors.white),
                                ),
                                const SizedBox(width: 6),
                                ChoiceChip(
                                  label: const Text('Mensal'),
                                  selected: recorrenciaSel == 'mensal',
                                  onSelected: (_) => setDialogState(() => recorrenciaSel = 'mensal'),
                                  selectedColor: const Color(0xFF10B981).withValues(alpha: 0.25),
                                  labelStyle: alnText(11.5, color: Colors.white),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Status', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () => setDialogState(() => recebidoSel = !recebidoSel),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: recebidoSel
                                      ? const Color(0xFF10B981).withValues(alpha: 0.15)
                                      : const Color(0xFFF59E0B).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: recebidoSel ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      recebidoSel ? Icons.check_circle_rounded : Icons.schedule_rounded,
                                      size: 14,
                                      color: recebidoSel ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      recebidoSel ? 'Recebido' : 'Previsto',
                                      style: alnText(
                                        11.5,
                                        weight: FontWeight.w700,
                                        color: recebidoSel ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                                      ),
                                    ),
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
                            Text('Subcategoria (opcional)', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            TextField(
                              controller: subcatCtrl,
                              style: alnText(13),
                              decoration: alnInputDecoration(hint: 'Ex: Fixo, Bônus, Comissão'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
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
                                DropdownMenuItem(value: 'debito', child: Text('Depósito / Débito')),
                                DropdownMenuItem(value: 'dinheiro', child: Text('Dinheiro Físico')),
                              ],
                              onChanged: (v) {
                                if (v != null) setDialogState(() => formaPagamentoSel = v);
                              },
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
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Significado (1-10)', style: alnText(12, color: kAlnTextSec)),
                                Text('$significadoSel/10', style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF10B981))),
                              ],
                            ),
                            SliderTheme(
                              data: SliderTheme.of(ctx).copyWith(
                                activeTrackColor: const Color(0xFF10B981),
                                thumbColor: const Color(0xFF10B981),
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
                                DropdownMenuItem(value: 'essencial', child: Text('Essencial')),
                                DropdownMenuItem(value: 'conforto', child: Text('Conforto')),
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
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text('Entrou na Conta Bancária?', style: alnText(12.5, weight: FontWeight.w700)),
                    subtitle: Text('Valor já creditado no saldo do banco', style: alnText(11, color: kAlnTextSec)),
                    value: entrouNaContaSel,
                    activeColor: const Color(0xFF06B6D4),
                    onChanged: (v) => setDialogState(() => entrouNaContaSel = v ?? false),
                  ),
                  if (contasAtivas.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('Conta / Carteira de Destino', style: alnText(12, color: kAlnTextSec)),
                    const SizedBox(height: 4),
                    DropdownButtonFormField<String?>(
                      initialValue: contaIdSel,
                      dropdownColor: kAlnSurfaceAlt,
                      style: alnText(13),
                      decoration: alnInputDecoration(hint: 'Selecione a conta de destino'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Nenhuma / Não vinculada'),
                        ),
                        for (final c in contasAtivas)
                          DropdownMenuItem<String?>(
                            value: c.id,
                            child: Text('${c.nome} (${brl(c.saldoDaConta)})', overflow: TextOverflow.ellipsis),
                          ),
                      ],
                      onChanged: (v) {
                        setDialogState(() {
                          contaIdSel = v;
                          contaNomeSel = v == null
                              ? null
                              : contasAtivas.where((c) => c.id == v).map((c) => c.nome).firstOrNull;
                        });
                      },
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text('Observações (opcional)', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: obsCtrl,
                    style: alnText(13),
                    decoration: alnInputDecoration(hint: 'Ex: Parcela 1/3, TED banco X...'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                final d = descCtrl.text.trim();
                final vStr = valorCtrl.text.trim().replaceAll('.', '').replaceAll(',', '.');
                final v = double.tryParse(vStr);
                if (d.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Informe a descrição da entrada.')),
                  );
                  return;
                }
                if (v == null || v <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Informe um valor válido maior que zero.')),
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(
                isEdit ? 'Salvar alterações' : 'Adicionar entrada',
                style: alnText(13, weight: FontWeight.w700, color: Colors.black),
              ),
            ),
          ],
        );
      },
    ),
  );

  if (ok != true) return;

  final desc = descCtrl.text.trim();
  final valStr = valorCtrl.text.trim().replaceAll('.', '').replaceAll(',', '.');
  final valor = double.parse(valStr);
  final obs = obsCtrl.text.trim();
  final subcat = subcatCtrl.text.trim();

  try {
    if (isEdit) {
      await ref.read(alinhamentoRepositoryProvider).atualizarEntrada(entrada.id, {
        'descricao': desc,
        'valor': valor,
        'categoria': categoriaSel,
        'subcategoria': subcat.isEmpty ? null : subcat,
        'formaPagamento': formaPagamentoSel,
        'lifestyleAtual': lifestyleSel,
        'significado': significadoSel,
        'data': '${dataSel.year}-${dataSel.month.toString().padLeft(2, '0')}-${dataSel.day.toString().padLeft(2, '0')}',
        'recebido': recebidoSel,
        'entrouNaConta': entrouNaContaSel,
        'contaId': contaIdSel,
        'contaNome': contaNomeSel,
        'recorrencia': recorrenciaSel,
        'observacoes': obs.isEmpty ? null : obs,
      });
    } else {
      await ref.read(alinhamentoRepositoryProvider).criarEntrada(
        descricao: desc,
        valor: valor,
        categoria: categoriaSel,
        subcategoria: subcat.isEmpty ? null : subcat,
        data: dataSel,
        recebido: recebidoSel,
        entrouNaConta: entrouNaContaSel,
        formaPagamento: formaPagamentoSel,
        lifestyleAtual: lifestyleSel,
        significado: significadoSel,
        contaId: contaIdSel,
        contaNome: contaNomeSel,
        recorrencia: recorrenciaSel,
        observacoes: obs.isEmpty ? null : obs,
      );
    }

    ref.invalidate(plannerFinanceiroProvider);
    invalidarVida(ref);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEdit ? 'Entrada "$desc" atualizada com sucesso!' : 'Entrada "$desc" adicionada ao mês!',
          ),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
      );
    }
  }
}

/// Diálogo de confirmação para exclusão de entrada.
Future<void> confirmarExcluirEntrada(
  BuildContext context,
  WidgetRef ref,
  EntradaItem entrada,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurfaceAlt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: kAlnBorder),
      ),
      title: Text('Excluir entrada', style: alnText(16, weight: FontWeight.w800)),
      content: Text(
        'Deseja realmente remover a entrada "${entrada.descricao}" (${brl(entrada.valor)})?',
        style: alnText(13, color: kAlnTextSec),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text('Excluir', style: alnText(13, weight: FontWeight.w700)),
        ),
      ],
    ),
  );

  if (ok != true) return;

  try {
    await ref.read(alinhamentoRepositoryProvider).removerEntrada(entrada.id);
    ref.invalidate(plannerFinanceiroProvider);
    invalidarVida(ref);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Entrada "${entrada.descricao}" removida.'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao excluir: $e'), backgroundColor: Colors.red),
      );
    }
  }
}

/// Alterna o status recebido com 1 toque.
Future<void> alternarStatusRecebido(
  BuildContext context,
  WidgetRef ref,
  EntradaItem entrada,
) async {
  final novoStatus = !entrada.recebido;
  try {
    await ref.read(alinhamentoRepositoryProvider).atualizarEntrada(
      entrada.id,
      {'recebido': novoStatus, 'entrouNaConta': novoStatus},
    );
    ref.invalidate(plannerFinanceiroProvider);
    invalidarVida(ref);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            novoStatus
                ? 'Entrada "${entrada.descricao}" marcada como recebida!'
                : 'Entrada "${entrada.descricao}" marcada como prevista.',
          ),
          backgroundColor: novoStatus ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao atualizar status: $e'), backgroundColor: Colors.red),
      );
    }
  }
}

/// Alterna se o valor entrou fisicamente na conta bancária com 1 toque.
Future<void> alternarEntrouNaConta(
  BuildContext context,
  WidgetRef ref,
  EntradaItem entrada,
) async {
  try {
    await ref.read(alinhamentoRepositoryProvider).toggleEntrouNaConta(entrada.id);
    ref.invalidate(plannerFinanceiroProvider);
    invalidarVida(ref);

    if (context.mounted) {
      final novo = !entrada.entrouNaConta;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            novo
                ? 'Entrada "${entrada.descricao}" confirmada na conta corrente!'
                : 'Entrada "${entrada.descricao}" desmarcada da conta.',
          ),
          backgroundColor: novo ? const Color(0xFF06B6D4) : const Color(0xFFF59E0B),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao atualizar status na conta: $e'), backgroundColor: Colors.red),
      );
    }
  }
}
