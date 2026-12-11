import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../financeiro/data/financeiro_repository.dart';
import '../../../financeiro/data/saida.dart';
import '../../data/alinhamento_repository.dart';
import '../alinhamento_theme.dart';
import '../aln_page_widgets.dart' show alnInputDecoration;

/// Diálogo modal para editar uma conta / saída do Planner Financeiro.
Future<bool> showDialogEditarSaida(
  BuildContext context,
  WidgetRef ref, {
  required String saidaId,
  String? descricaoInicial,
  double? valorInicial,
  DateTime? dataInicial,
  String? categoriaInicial,
}) async {
  // Carrega os detalhes completos da saída em segundo plano ou usa os valores iniciais
  Saida? saidaCarregada;
  try {
    final detalhe = await ref.read(financeiroRepositoryProvider).getSaida(saidaId);
    saidaCarregada = detalhe.saida;
  } catch (_) {
    // Se falhar o carregamento prévio, usa os parâmetros iniciais
  }

  if (!context.mounted) return false;

  final s = saidaCarregada;
  final descCtrl = TextEditingController(text: s?.descricao ?? descricaoInicial ?? '');
  final valorDbl = s?.valorMensal ?? valorInicial ?? 0.0;
  final valorCtrl = TextEditingController(
    text: valorDbl == 0
        ? ''
        : valorDbl % 1 == 0
            ? valorDbl.toInt().toString()
            : valorDbl.toStringAsFixed(2).replaceAll('.', ','),
  );
  final obsCtrl = TextEditingController(text: s?.observacoes ?? '');
  final cartaoCtrl = TextEditingController(text: s?.cartaoNome ?? '');

  DateTime vencimentoSel = s?.proximoVencimento ?? s?.dataVencimento ?? dataInicial ?? DateTime.now();
  String categoriaSel = s?.categoria ?? categoriaInicial ?? 'Outros';
  String? subcategoriaSel = s?.subcategoria;
  Recorrencia recorrenciaSel = s?.recorrencia ?? Recorrencia.mensal;
  bool parceladoSel = s?.parcelado ?? false;
  final totalParcelasCtrl = TextEditingController(text: '${s?.totalParcelas ?? 12}');
  final parcelasPagasCtrl = TextEditingController(text: '${s?.parcelasPagasIniciais ?? 0}');
  bool inclusoCartaoSel = s?.inclusoCartao ?? false;
  String formaPagamentoSel = s?.formaPagamento ?? (inclusoCartaoSel ? 'cartao' : 'pix');
  String lifestyleSel = s?.lifestyleAtual ?? 'essencial';
  int significadoSel = s?.significado ?? 8;
  bool saiuDaContaSel = s?.saiuDaConta ?? false;

  final plannerAtual = ref.read(plannerFinanceiroProvider).value;
  final listaCats = plannerAtual?.categorias ?? [];
  final contasAtivas = plannerAtual?.contas.ativas ?? [];
  String? contaSelNome;
  bool descontarSaldoAgora = false;
  final cartaoAtual = s?.cartaoNome?.trim() ?? '';
  if (cartaoAtual.isNotEmpty) {
    for (final c in contasAtivas) {
      if (c.nome.toLowerCase() == cartaoAtual.toLowerCase()) {
        contaSelNome = c.nome;
        break;
      }
    }
  }
  final categoriasDisponiveis = listaCats.isNotEmpty
      ? listaCats.map((c) => c.nome).toList()
      : [
          'Lar',
          'Alimentação',
          'Investimentos',
          'Contas e Assinaturas',
          'Bem-estar',
          'Momentos Significativos',
          'Transportes',
          'Educação',
          'Outros',
        ];

  String normCat(String v) => v
      .trim()
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('à', 'a')
      .replaceAll('ã', 'a')
      .replaceAll('é', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ô', 'o')
      .replaceAll('õ', 'o')
      .replaceAll('ú', 'u');

  bool sameCat(String a, String b) {
    final na = normCat(a);
    final nb = normCat(b);
    if (na == nb || '${na}s' == nb || na == '${nb}s') return true;
    final aEmp = na.startsWith('emprestimo');
    final bEmp = nb.startsWith('emprestimo');
    return aEmp && bEmp;
  }

  final canonicalCat = categoriasDisponiveis
      .where((c) => sameCat(c, categoriaSel))
      .firstOrNull;
  if (canonicalCat != null) {
    categoriaSel = canonicalCat;
  } else {
    categoriasDisponiveis.insert(0, categoriaSel);
  }

  final salvou = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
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
                  color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('💸', style: TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Editar saída', style: alnText(17, weight: FontWeight.w800)),
                    Text('Altere os dados da conta ou despesa', style: alnText(11.5, color: kAlnTextSec)),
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
                  Text('Descrição', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: descCtrl,
                    style: alnText(14),
                    decoration: alnInputDecoration(hint: 'Ex: Aluguel, Mercado, Severo (Empréstimo)...'),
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
                              style: alnText(14, weight: FontWeight.w700, color: const Color(0xFFEF4444)),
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
                            Text('Vencimento', style: alnText(12, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            InkWell(
                              onTap: () async {
                                final d = await showDatePicker(
                                  context: ctx,
                                  initialDate: vencimentoSel,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (d != null) {
                                  setModalState(() => vencimentoSel = d);
                                }
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: kAlnBorder),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.calendar_today_rounded, size: 14, color: kAlnTextSec),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        df.format(vencimentoSel),
                                        style: alnText(13.5, weight: FontWeight.w600),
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
                  const SizedBox(height: 14),

                  // Categoria
                  Text('Categoria', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final cat in categoriasDisponiveis)
                        ChoiceChip(
                          label: Text(cat, style: alnText(11.5)),
                          selected: categoriaSel == cat,
                          selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                          backgroundColor: Colors.white.withValues(alpha: 0.04),
                          side: BorderSide(
                            color: categoriaSel == cat ? const Color(0xFF8B5CF6) : kAlnBorder,
                          ),
                          onSelected: (_) => setModalState(() {
                            categoriaSel = cat;
                            subcategoriaSel = null;
                          }),
                        ),
                    ],
                  ),

                  // Subcategorias dinâmicas
                  Builder(
                    builder: (ctx) {
                      final catAtualObj = listaCats.where((c) => sameCat(c.nome, categoriaSel)).firstOrNull;
                      final subcategoriasDisponiveis = catAtualObj?.subcategorias ?? [];
                      if (subcategoriasDisponiveis.isEmpty) return const SizedBox.shrink();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 10),
                          Text('Subcategoria', style: alnText(12, color: kAlnTextSec)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final sub in subcategoriasDisponiveis)
                                ChoiceChip(
                                  label: Text(sub.nome, style: alnText(11)),
                                  selected: subcategoriaSel == sub.nome,
                                  selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                                  backgroundColor: Colors.white.withValues(alpha: 0.04),
                                  side: BorderSide(
                                    color: subcategoriaSel == sub.nome ? const Color(0xFF8B5CF6) : kAlnBorder,
                                  ),
                                  onSelected: (sel) => setModalState(() => subcategoriaSel = sel ? sub.nome : null),
                                ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),

                  // Recorrência
                  Text('Frequência', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: Text('🔁 Mensal', style: alnText(11.5)),
                        selected: recorrenciaSel == Recorrencia.mensal && !parceladoSel,
                        selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                        backgroundColor: Colors.white.withValues(alpha: 0.04),
                        side: BorderSide(
                          color: recorrenciaSel == Recorrencia.mensal && !parceladoSel
                              ? const Color(0xFF8B5CF6)
                              : kAlnBorder,
                        ),
                        onSelected: (_) => setModalState(() {
                          recorrenciaSel = Recorrencia.mensal;
                          parceladoSel = false;
                        }),
                      ),
                      ChoiceChip(
                        label: Text('1️⃣ Única', style: alnText(11.5)),
                        selected: recorrenciaSel == Recorrencia.unica && !parceladoSel,
                        selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                        backgroundColor: Colors.white.withValues(alpha: 0.04),
                        side: BorderSide(
                          color: recorrenciaSel == Recorrencia.unica && !parceladoSel
                              ? const Color(0xFF8B5CF6)
                              : kAlnBorder,
                        ),
                        onSelected: (_) => setModalState(() {
                          recorrenciaSel = Recorrencia.unica;
                          parceladoSel = false;
                        }),
                      ),
                      ChoiceChip(
                        label: Text('📦 Parcelado', style: alnText(11.5)),
                        selected: parceladoSel,
                        selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                        backgroundColor: Colors.white.withValues(alpha: 0.04),
                        side: BorderSide(
                          color: parceladoSel ? const Color(0xFF8B5CF6) : kAlnBorder,
                        ),
                        onSelected: (_) => setModalState(() => parceladoSel = true),
                      ),
                      ChoiceChip(
                        label: Text('📅 Anual', style: alnText(11.5)),
                        selected: recorrenciaSel == Recorrencia.anual && !parceladoSel,
                        selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                        backgroundColor: Colors.white.withValues(alpha: 0.04),
                        side: BorderSide(
                          color: recorrenciaSel == Recorrencia.anual && !parceladoSel
                              ? const Color(0xFF8B5CF6)
                              : kAlnBorder,
                        ),
                        onSelected: (_) => setModalState(() {
                          recorrenciaSel = Recorrencia.anual;
                          parceladoSel = false;
                        }),
                      ),
                    ],
                  ),

                  // Campos de Parcelamento (se ativado)
                  if (parceladoSel) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Total de parcelas', style: alnText(11.5, color: kAlnTextSec)),
                              const SizedBox(height: 4),
                              TextField(
                                controller: totalParcelasCtrl,
                                keyboardType: TextInputType.number,
                                style: alnText(13),
                                decoration: alnInputDecoration(hint: '12'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Parcelas já pagas', style: alnText(11.5, color: kAlnTextSec)),
                              const SizedBox(height: 4),
                              TextField(
                                controller: parcelasPagasCtrl,
                                keyboardType: TextInputType.number,
                                style: alnText(13),
                                decoration: alnInputDecoration(hint: '0'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 14),

                  // Cartão de crédito
                  Row(
                    children: [
                      Checkbox(
                        value: inclusoCartaoSel,
                        activeColor: const Color(0xFF8B5CF6),
                        onChanged: (v) => setModalState(() => inclusoCartaoSel = v ?? false),
                      ),
                      Expanded(
                        child: Text(
                          'Cobrado na fatura do cartão de crédito',
                          style: alnText(12.5),
                        ),
                      ),
                    ],
                  ),
                  if (inclusoCartaoSel) ...[
                    const SizedBox(height: 4),
                    TextField(
                      controller: cartaoCtrl,
                      style: alnText(13),
                      decoration: alnInputDecoration(hint: 'Nome do cartão (ex: Nubank, Inter, Itaú)'),
                    ),
                  ],

                  const SizedBox(height: 12),

                  const SizedBox(height: 14),

                  // Forma de pagamento
                  Text('Forma de Pagamento', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final fp in ['pix', 'cartao', 'boleto', 'ted', 'debito_automatico', 'dinheiro'])
                        ChoiceChip(
                          label: Text(
                            fp == 'pix'
                                ? 'Pix'
                                : fp == 'cartao'
                                    ? 'Cartão'
                                    : fp == 'boleto'
                                        ? 'Boleto'
                                        : fp == 'ted'
                                            ? 'TED / Transf.'
                                            : fp == 'debito_automatico'
                                                ? 'Débito Automático'
                                                : 'Dinheiro',
                            style: alnText(11.5),
                          ),
                          selected: formaPagamentoSel == fp,
                          selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                          backgroundColor: Colors.white.withValues(alpha: 0.04),
                          side: BorderSide(
                            color: formaPagamentoSel == fp ? const Color(0xFF8B5CF6) : kAlnBorder,
                          ),
                      onSelected: (_) => setModalState(() {
                        formaPagamentoSel = fp;
                        if (fp == 'cartao') {
                          inclusoCartaoSel = true;
                        } else if (fp == 'dinheiro') {
                          for (final c in contasAtivas) {
                            if ((c.tipoConta ?? '').toLowerCase() == 'carteira' ||
                                c.nome.toLowerCase().contains('carteira')) {
                              contaSelNome = c.nome;
                              saiuDaContaSel = true;
                              break;
                            }
                          }
                        }
                      }),
                    ),
                  ],
                ),

                if (contasAtivas.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Banco / Conta / Carteira', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final conta in contasAtivas)
                        ChoiceChip(
                          label: Text(conta.nome, style: alnText(11.5)),
                          selected: contaSelNome == conta.nome,
                          selectedColor: const Color(0xFF10B981).withValues(alpha: 0.28),
                          backgroundColor: Colors.white.withValues(alpha: 0.04),
                          side: BorderSide(
                            color: contaSelNome == conta.nome ? const Color(0xFF10B981) : kAlnBorder,
                          ),
                          onSelected: (_) => setModalState(() {
                            if (contaSelNome == conta.nome) {
                              contaSelNome = null;
                              saiuDaContaSel = false;
                              descontarSaldoAgora = false;
                            } else {
                              contaSelNome = conta.nome;
                              saiuDaContaSel = true;
                              if ((s?.pagoEsteMes ?? false) && cartaoAtual.isEmpty) {
                                descontarSaldoAgora = true;
                              }
                            }
                          }),
                        ),
                    ],
                  ),
                  if (contaSelNome != null) ...[
                    const SizedBox(height: 6),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      activeColor: const Color(0xFF10B981),
                      title: Text(
                        'Descontar do saldo de "$contaSelNome" agora',
                        style: alnText(12, weight: FontWeight.w600, color: const Color(0xFF10B981)),
                      ),
                      value: descontarSaldoAgora,
                      onChanged: (v) => setModalState(() => descontarSaldoAgora = v ?? false),
                    ),
                  ],
                ],

                  const SizedBox(height: 14),

                  // Estilo de Vida
                  Text('Estilo de Vida / Importância', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final ls in ['essencial', 'conforto', 'estrategico', 'opcional', 'superfluo'])
                        ChoiceChip(
                          label: Text(
                            ls == 'essencial'
                                ? '🛡️ Essencial'
                                : ls == 'conforto'
                                    ? '🛋️ Conforto'
                                    : ls == 'estrategico'
                                        ? '🎯 Estratégico'
                                        : ls == 'opcional'
                                            ? '🎈 Opcional'
                                            : '💎 Supérfluo',
                            style: alnText(11.5),
                          ),
                          selected: lifestyleSel == ls,
                          selectedColor: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                          backgroundColor: Colors.white.withValues(alpha: 0.04),
                          side: BorderSide(
                            color: lifestyleSel == ls ? const Color(0xFF8B5CF6) : kAlnBorder,
                          ),
                          onSelected: (_) => setModalState(() => lifestyleSel = ls),
                        ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Significado e Valor Pessoal (1 a 10)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Significado Pessoal: $significadoSel/10', style: alnText(12, color: kAlnTextSec)),
                      Text(
                        significadoSel >= 8 ? '⭐ Alto Valor' : (significadoSel >= 5 ? '⚖️ Moderado' : '📉 Baixo Valor'),
                        style: alnText(11, color: const Color(0xFFFBBF24), weight: FontWeight.w700),
                      ),
                    ],
                  ),
                  Slider(
                    value: significadoSel.toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    label: '$significadoSel',
                    activeColor: const Color(0xFF8B5CF6),
                    inactiveColor: Colors.white12,
                    onChanged: (v) => setModalState(() => significadoSel = v.round()),
                  ),

                  // Status de Débito Bancário
                  Row(
                    children: [
                      Checkbox(
                        value: saiuDaContaSel,
                        activeColor: const Color(0xFF10B981),
                        onChanged: (v) => setModalState(() => saiuDaContaSel = v ?? false),
                      ),
                      Expanded(
                        child: Text(
                          '💸 Saiu da Conta (já debitado/liquidado no banco)',
                          style: alnText(12.5),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Observações
                  Text('Observações', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: obsCtrl,
                    maxLines: 2,
                    style: alnText(13),
                    decoration: alnInputDecoration(
                      hint: 'Ex: 5% de juros ao mês, chave Pix, contrato...',
                    ),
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
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                final desc = descCtrl.text.trim();
                final valStr = valorCtrl.text.replaceAll('.', '').replaceAll(',', '.').trim();
                final val = double.tryParse(valStr);

                if (desc.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Informe a descrição da conta.')),
                  );
                  return;
                }
                if (val == null || val <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Informe um valor válido.')),
                  );
                  return;
                }

                final catObj = listaCats.where((c) => sameCat(c.nome, categoriaSel)).firstOrNull;
                final subObj = catObj?.subcategorias.where((s) => s.nome == subcategoriaSel).firstOrNull;

                final payload = <String, dynamic>{
                  'descricao': desc,
                  'categoria': categoriaSel,
                  'categoriaId': catObj?.id ?? s?.categoriaId,
                  'subcategoria': subcategoriaSel,
                  'subcategoriaId': subObj?.id ?? s?.subcategoriaId,
                  'tipoValor': 'fixo',
                  'valorMensal': val,
                  'valorStatus': 'confirmado',
                  'parcelado': parceladoSel,
                  'totalParcelas': parceladoSel ? int.tryParse(totalParcelasCtrl.text) ?? 12 : null,
                  'parcelasPagasIniciais':
                      parceladoSel ? int.tryParse(parcelasPagasCtrl.text) ?? 0 : 0,
                  'recorrencia': recorrenciaSel.api,
                  'frequencia': 1,
                  'dataVencimento': toApiDate(vencimentoSel),
                  'inclusoCartao': inclusoCartaoSel,
                  'cartaoNome': inclusoCartaoSel ? cartaoCtrl.text.trim() : contaSelNome,
                  'formaPagamento': formaPagamentoSel,
                  'lifestyleAtual': lifestyleSel,
                  'significado': significadoSel,
                  'saiuDaConta': saiuDaContaSel || contaSelNome != null,
                  'observacoes': obsCtrl.text.trim(),
                };

                try {
                  await ref.read(financeiroRepositoryProvider).updateSaida(saidaId, payload);
                  if (descontarSaldoAgora && contaSelNome != null) {
                    final contaObj = contasAtivas.where((c) => c.nome == contaSelNome).firstOrNull;
                    if (contaObj != null) {
                      await ref
                          .read(alinhamentoRepositoryProvider)
                          .ajustarSaldoConta(contaObj.id, contaObj.saldoDaConta - val);
                    }
                  }
                  ref.invalidate(plannerFinanceiroProvider);
                  ref.invalidate(saidasProvider);
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Erro ao salvar: $e'), backgroundColor: Colors.redAccent),
                    );
                  }
                }
              },
              child: Text('Salvar alterações', style: alnText(13, weight: FontWeight.w800)),
            ),
          ],
        );
      },
    ),
  );

  if (salvou == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Saída "${descCtrl.text.trim()}" atualizada.'),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
    return true;
  }
  return false;
}
