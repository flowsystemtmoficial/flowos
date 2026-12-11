import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/cardapio.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

const kCorCardapio = Color(0xFF84CC16);
const _laranja = Color(0xFFE8913A);

String _n(double? v) => v == null ? '—' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1));

/// "450 kcal · P 30 g · C 40 g · G 12 g"
String resumoMacros(Map<String, double?> n) =>
    '${_n(n['kcal'])} kcal · P ${_n(n['proteina'])} g · C ${_n(n['carbs'])} g · G ${_n(n['gordTotais'])} g';

void invalidarCardapio(WidgetRef ref) {
  ref.invalidate(alimentosProvider);
  ref.invalidate(refeicoesProvider);
}

Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() fn) async {
  try {
    await fn();
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
  invalidarCardapio(ref);
}

/// Tabela nutricional completa.
class TabelaNutricional extends StatelessWidget {
  final Map<String, double?> n;
  final String? titulo;
  const TabelaNutricional({super.key, required this.n, this.titulo});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: kAlnBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (titulo != null) ...[Text(titulo!, style: alnText(13, weight: FontWeight.w800)), const SizedBox(height: 6)],
        for (final (k, rotulo, unidade) in kNutrientes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    rotulo,
                    style: alnText(12.5, color: ['saturadas', 'trans'].contains(k) ? kAlnTextSec : Colors.white),
                  ),
                ),
                Text('${_n(n[k])} $unidade', style: alnText(12.5, weight: FontWeight.w700)),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Itens & Cardápio: itens, lista de compras e refeições & receitas.
class CardapioScreen extends ConsumerStatefulWidget {
  const CardapioScreen({super.key});

  @override
  ConsumerState<CardapioScreen> createState() => _CardapioScreenState();
}

class _CardapioScreenState extends ConsumerState<CardapioScreen> {
  String? _categoria;

  @override
  Widget build(BuildContext context) {
    final itens = ref.watch(alimentosProvider);
    final refeicoes = ref.watch(refeicoesProvider);
    final emFalta = itens.valueOrNull?.emFalta ?? 0;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: kAlnBackground,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          title: Text('🍽️ Itens & Cardápio', style: alnText(18, weight: FontWeight.w800)),
          actions: [
            IconButton(
              tooltip: 'Novo item',
              icon: const Icon(Icons.add_shopping_cart_rounded, color: Colors.white),
              onPressed: () async {
                await context.push('/alinhamento/cardapio/item/novo');
                invalidarCardapio(ref);
              },
            ),
            IconButton(
              tooltip: 'Nova refeição / receita',
              icon: const Icon(Icons.restaurant_menu_rounded, color: Colors.white),
              onPressed: () async {
                await context.push('/alinhamento/cardapio/refeicao/nova');
                invalidarCardapio(ref);
              },
            ),
          ],
          bottom: TabBar(
            indicatorColor: kCorCardapio,
            labelColor: Colors.white,
            unselectedLabelColor: kAlnTextSec,
            tabs: [
              const Tab(text: 'Itens'),
              Tab(text: '🛒 Compras${emFalta > 0 ? ' ($emFalta)' : ''}'),
              const Tab(text: 'Refeições & Receitas'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // ── Itens ──
            itens.when(
              loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
              error: (e, _) => Center(
                child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
              ),
              data: (d) {
                final lista = d.itens.where((i) => _categoria == null || i.categoria == _categoria).toList();
                return AlnCentro(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ChoiceChip(
                            selected: _categoria == null,
                            onSelected: (_) => setState(() => _categoria = null),
                            label: const Text('Todos'),
                            showCheckmark: false,
                          ),
                          for (final (api, label, emoji) in kCategoriasItem)
                            if (d.itens.any((i) => i.categoria == api))
                              ChoiceChip(
                                selected: _categoria == api,
                                onSelected: (s) => setState(() => _categoria = s ? api : null),
                                label: Text('$emoji $label'),
                                showCheckmark: false,
                              ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (lista.isEmpty)
                        Text(
                          'Nenhum item ainda. Cadastre os alimentos da sua dieta.',
                          style: alnText(13.5, color: kAlnTextSec),
                        ),
                      for (final i in lista)
                        Card(
                          color: kAlnSurface,
                          margin: const EdgeInsets.only(bottom: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: i.emFalta ? _laranja.withValues(alpha: 0.6) : kAlnBorder),
                          ),
                          child: ListTile(
                            leading: Text(i.emoji, style: const TextStyle(fontSize: 24)),
                            title: Text(i.nome, style: alnText(14, weight: FontWeight.w700)),
                            subtitle: Text(
                              '${i.porcao != null ? '${i.porcao} · ' : ''}${resumoMacros(i.nutrientes)}'
                              '${i.dieta.isNotEmpty ? '\n${i.dieta.map((x) => rotuloDieta(x)).join(' · ')}' : ''}',
                              style: alnText(11.5, color: kAlnTextSec),
                            ),
                            isThreeLine: i.dieta.isNotEmpty,
                            trailing: IconButton(
                              tooltip: i.emFalta ? 'Em falta (na lista de compras)' : 'Marcar em falta',
                              icon: Icon(
                                i.emFalta ? Icons.remove_shopping_cart_rounded : Icons.shopping_cart_outlined,
                                color: i.emFalta ? _laranja : kAlnTextSec,
                              ),
                              onPressed: () => _run(
                                context,
                                ref,
                                () => ref.read(alinhamentoRepositoryProvider).marcarFalta(i.id, emFalta: !i.emFalta),
                              ),
                            ),
                            onTap: () async {
                              await context.push('/alinhamento/cardapio/item/${i.id}');
                              invalidarCardapio(ref);
                            },
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),

            // ── Lista de compras ──
            itens.when(
              loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
              error: (e, _) => Center(
                child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
              ),
              data: (d) {
                final falta = d.itens.where((i) => i.emFalta).toList();
                return AlnCentro(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                    children: [
                      Text(
                        falta.isEmpty ? '✅ Nada em falta.' : 'Marque conforme comprar — o item sai da lista.',
                        style: alnText(12.5, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 10),
                      for (final (api, label, emoji) in kCategoriasItem)
                        if (falta.any((i) => (i.categoria ?? 'outro') == api)) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 4),
                            child: Text(
                              '$emoji $label',
                              style: alnText(13, weight: FontWeight.w800, color: kCorCardapio),
                            ),
                          ),
                          for (final i in falta.where((i) => (i.categoria ?? 'outro') == api))
                            CheckboxListTile(
                              value: false,
                              activeColor: kCorCardapio,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text('${i.emoji} ${i.nome}', style: alnText(14)),
                              subtitle: Text(
                                i.qtdComprar == null ? 'Defina a quantidade no ✏️' : 'Comprar: ${i.qtdComprar}',
                                style: alnText(12, color: kAlnTextSec),
                              ),
                              onChanged: (_) => _run(
                                context,
                                ref,
                                () => ref.read(alinhamentoRepositoryProvider).marcarFalta(i.id, emFalta: false),
                              ),
                              secondary: IconButton(
                                tooltip: 'Quantidade a comprar',
                                icon: const Icon(Icons.edit_rounded, size: 18, color: kAlnTextSec),
                                onPressed: () async {
                                  final q = await alnEditarTexto(
                                    context,
                                    titulo: 'Qtd a comprar · ${i.nome}',
                                    texto: i.qtdComprar ?? '',
                                  );
                                  if (q == null || !context.mounted) return;
                                  await _run(
                                    context,
                                    ref,
                                    () => ref
                                        .read(alinhamentoRepositoryProvider)
                                        .marcarFalta(i.id, emFalta: true, qtdComprar: q),
                                  );
                                },
                              ),
                            ),
                        ],
                      const SizedBox(height: 14),
                      if (d.itens.any((i) => !i.emFalta)) ...[
                        Text('Adicionar à lista', style: alnText(13, weight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final i in d.itens.where((i) => !i.emFalta))
                              ActionChip(
                                label: Text('${i.emoji} ${i.nome}'),
                                onPressed: () => _run(
                                  context,
                                  ref,
                                  () => ref.read(alinhamentoRepositoryProvider).marcarFalta(i.id, emFalta: true),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),

            // ── Refeições & Receitas ──
            refeicoes.when(
              loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
              error: (e, _) => Center(
                child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
              ),
              data: (rs) => AlnCentro(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                  children: [
                    if (rs.isEmpty)
                      Text(
                        'Monte refeições e receitas com os seus itens: os macros são somados automaticamente.',
                        style: alnText(13.5, color: kAlnTextSec),
                      ),
                    for (final (api, label, emoji) in kTiposRefeicao)
                      if (rs.any((r) => r.tipo == api)) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 6),
                          child: Text(
                            '$emoji $label',
                            style: alnText(13.5, weight: FontWeight.w800, color: kCorCardapio),
                          ),
                        ),
                        for (final r in rs.where((r) => r.tipo == api))
                          Card(
                            color: kAlnSurface,
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: kAlnBorder),
                            ),
                            child: ListTile(
                              leading: Text(r.icone ?? emoji, style: const TextStyle(fontSize: 24)),
                              title: Text(r.nome, style: alnText(14, weight: FontWeight.w700)),
                              subtitle: Text(
                                '${resumoMacros(r.porPorcao ?? r.totais)}${r.porPorcao != null ? ' (por porção)' : ''}'
                                ' · ${r.itens.length} item(ns)${r.tempoMin != null ? ' · ⏱ ${r.tempoMin} min' : ''}'
                                '\n${r.statusMacros}${r.saudavel == true ? ' · ✅ Saudável' : ''}'
                                '${r.vezes > 0 ? ' · 🍽️ ${r.vezes}× · ${_n(r.frequenciaSemanal)}×/sem' : ''}'
                                '${r.emFalta.isNotEmpty ? '\n🛒 Em falta: ${r.emFalta.join(', ')}' : ''}',
                                style: alnText(11.5, color: kAlnTextSec),
                              ),
                              isThreeLine: true,
                              onTap: () async {
                                await context.push('/alinhamento/cardapio/refeicao/${r.id}');
                                invalidarCardapio(ref);
                              },
                            ),
                          ),
                      ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String rotuloDieta(String api) {
  for (final (a, l) in kDietas) {
    if (a == api) return l;
  }
  return api;
}

// ── Item ─────────────────────────────────────────────────────────────────────

class AlimentoFormScreen extends ConsumerWidget {
  final String? id;
  const AlimentoFormScreen({super.key, this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == null) return const _AlimentoForm(a: null);
    return ref
        .watch(alimentosProvider)
        .when(
          loading: () => const Scaffold(
            backgroundColor: kAlnBackground,
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: Center(
              child: Text(e.toString(), style: alnText(14, color: kAlnTextSec)),
            ),
          ),
          data: (d) => _AlimentoForm(a: d.itens.where((i) => i.id == id).firstOrNull),
        );
  }
}

class _AlimentoForm extends ConsumerStatefulWidget {
  final Alimento? a;
  const _AlimentoForm({required this.a});

  @override
  ConsumerState<_AlimentoForm> createState() => _AlimentoFormState();
}

class _AlimentoFormState extends ConsumerState<_AlimentoForm> {
  Alimento? get a => widget.a;
  late final _nome = TextEditingController(text: a?.nome);
  late final _icone = TextEditingController(text: a?.icone);
  late final _qtd = TextEditingController(text: a?.qtdComprar);
  late final _porcao = TextEditingController(text: a?.porcao ?? '100 g');
  late final _beneficios = TextEditingController(text: a?.beneficios);
  late final Map<String, TextEditingController> _nut = {
    for (final (k, _, _) in kNutrientes)
      k: TextEditingController(text: a?.nutrientes[k] == null ? '' : _n(a!.nutrientes[k])),
  };
  late bool _emFalta = a?.emFalta ?? false;
  late String? _categoria = a?.categoria;
  late final Set<String> _dieta = {...?a?.dieta};
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_nome, _icone, _qtd, _porcao, _beneficios, ..._nut.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_nome.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dê um nome ao item.')));
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarAlimento({
        'id': ?a?.id,
        'nome': _nome.text.trim(),
        'icone': _icone.text.trim(),
        'emFalta': _emFalta,
        'dieta': _dieta.toList(),
        'categoria': _categoria,
        'qtdComprar': _qtd.text.trim(),
        'porcao': _porcao.text.trim(),
        'beneficios': _beneficios.text.trim(),
        for (final e in _nut.entries) e.key: e.value.text.trim(),
      });
      invalidarCardapio(ref);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Widget _titulo(String t) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      t,
      style: alnText(13.5, weight: FontWeight.w800, color: kCorCardapio),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(a == null ? 'Novo item' : 'Editar item', style: alnText(17, weight: FontWeight.w800)),
        actions: [
          if (a != null)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: () async {
                await ref.read(alinhamentoRepositoryProvider).excluirAlimento(a!.id);
                invalidarCardapio(ref);
                if (context.mounted) context.pop();
              },
            ),
        ],
      ),
      body: AlnCentro(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            Row(
              children: [
                SizedBox(
                  width: 64,
                  child: TextField(
                    controller: _icone,
                    textAlign: TextAlign.center,
                    style: alnText(20),
                    decoration: alnInputDecoration(hint: '🍎'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _nome,
                    textCapitalization: TextCapitalization.sentences,
                    style: alnText(15),
                    decoration: alnInputDecoration(label: 'Item', hint: 'Ex: Peito de frango'),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: _laranja,
              value: _emFalta,
              title: Text('🛒 Em falta?', style: alnText(14, weight: FontWeight.w600)),
              subtitle: Text('Vai para a lista de compras.', style: alnText(12, color: kAlnTextSec)),
              onChanged: (v) => setState(() => _emFalta = v),
            ),
            TextField(
              controller: _qtd,
              style: alnText(14),
              decoration: alnInputDecoration(label: 'Qtd a comprar', hint: 'Ex: 1 kg, 2 pacotes'),
            ),
            _titulo('Categoria'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (api, label, emoji) in kCategoriasItem)
                  ChoiceChip(
                    selected: _categoria == api,
                    onSelected: (s) => setState(() => _categoria = s ? api : null),
                    label: Text('$emoji $label'),
                    showCheckmark: false,
                  ),
              ],
            ),
            _titulo('Dieta'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (api, label) in kDietas)
                  FilterChip(
                    selected: _dieta.contains(api),
                    onSelected: (s) => setState(() => s ? _dieta.add(api) : _dieta.remove(api)),
                    label: Text(label),
                  ),
              ],
            ),
            _titulo('Tabela nutricional'),
            TextField(
              controller: _porcao,
              style: alnText(14),
              decoration: alnInputDecoration(label: 'Porção de referência', hint: '100 g, 1 unidade, 1 scoop…'),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, c) {
                final w = (c.maxWidth - 8) / 2;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (k, rotulo, unidade) in kNutrientes)
                      SizedBox(
                        width: w,
                        child: TextField(
                          controller: _nut[k],
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: alnText(14),
                          decoration: alnInputDecoration(label: '$rotulo ($unidade)'),
                        ),
                      ),
                  ],
                );
              },
            ),
            _titulo('Benefícios'),
            TextField(
              controller: _beneficios,
              minLines: 2,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              style: alnText(14),
              decoration: alnInputDecoration(hint: 'Ex: Rico em proteína magra, ajuda na recuperação muscular'),
            ),
            if (a != null && a!.refeicoes.isNotEmpty) ...[
              _titulo('Refeições & Receitas'),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final r in a!.refeicoes)
                    ActionChip(
                      label: Text('${r.icone ?? '🍽️'} ${r.nome}'),
                      onPressed: () => context.push('/alinhamento/cardapio/refeicao/${r.id}'),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kCorCardapio, minimumSize: const Size.fromHeight(48)),
              onPressed: _salvando ? null : _salvar,
              child: Text(_salvando ? 'Salvando…' : 'Salvar item'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Refeição / Receita ───────────────────────────────────────────────────────

class RefeicaoFormScreen extends ConsumerWidget {
  final String? id;
  const RefeicaoFormScreen({super.key, this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alimentos = ref.watch(alimentosProvider);
    final refeicoes = ref.watch(refeicoesProvider);
    if (alimentos.isLoading || (id != null && refeicoes.isLoading)) {
      return const Scaffold(
        backgroundColor: kAlnBackground,
        body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
      );
    }
    final r = id == null ? null : (refeicoes.valueOrNull ?? const <Refeicao>[]).where((x) => x.id == id).firstOrNull;
    return _RefeicaoForm(r: r, alimentos: alimentos.valueOrNull?.itens ?? const []);
  }
}

class _RefeicaoForm extends ConsumerStatefulWidget {
  final Refeicao? r;
  final List<Alimento> alimentos;
  const _RefeicaoForm({required this.r, required this.alimentos});

  @override
  ConsumerState<_RefeicaoForm> createState() => _RefeicaoFormState();
}

class _RefeicaoFormState extends ConsumerState<_RefeicaoForm> {
  Refeicao? get r => widget.r;
  late final _nome = TextEditingController(text: r?.nome);
  late final _icone = TextEditingController(text: r?.icone);
  late final _preparo = TextEditingController(text: r?.preparo);
  late final _tempo = TextEditingController(text: r?.tempoMin?.toString() ?? '');
  late int _rende = r?.porcoesRende ?? 1;
  late String _tipo = r?.tipo ?? 'almoco';
  late final _beneficios = TextEditingController(text: r?.beneficios);
  late bool? _saudavel = r?.saudavel;
  late final Set<String> _dieta = {...?r?.dieta};
  late final Map<String, double> _itens = {for (final i in r?.itens ?? const <ItemRefeicao>[]) i.alimentoId: i.porcoes};
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_nome, _icone, _preparo, _tempo, _beneficios]) {
      c.dispose();
    }
    super.dispose();
  }

  Alimento? _alimento(String id) => widget.alimentos.where((a) => a.id == id).firstOrNull;

  Map<String, double?> get _totais {
    final t = {for (final (k, _, _) in kNutrientes) k: 0.0};
    for (final e in _itens.entries) {
      final a = _alimento(e.key);
      if (a == null) continue;
      for (final k in t.keys) {
        t[k] = t[k]! + (a.nutrientes[k] ?? 0) * e.value;
      }
    }
    return t;
  }

  Future<void> _adicionar() async {
    final escolhido = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kAlnSurfaceAlt,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final a in widget.alimentos.where((a) => !_itens.containsKey(a.id)))
                ListTile(
                  leading: Text(a.emoji, style: const TextStyle(fontSize: 20)),
                  title: Text(a.nome, style: alnText(14)),
                  subtitle: Text(
                    '${a.porcao ?? ''} · ${resumoMacros(a.nutrientes)}',
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                  onTap: () => Navigator.pop(ctx, a.id),
                ),
              ListTile(
                leading: const Icon(Icons.add_rounded, color: kCorCardapio),
                title: Text('Cadastrar novo item', style: alnText(14, color: kCorCardapio)),
                onTap: () => Navigator.pop(ctx, '__novo__'),
              ),
            ],
          ),
        ),
      ),
    );
    if (escolhido == null || !mounted) return;
    if (escolhido == '__novo__') {
      await context.push('/alinhamento/cardapio/item/novo');
      ref.invalidate(alimentosProvider);
      return;
    }
    setState(() => _itens[escolhido] = 1);
  }

  Future<void> _salvar() async {
    if (_nome.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dê um nome à refeição/receita.')));
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarRefeicao({
        'id': ?r?.id,
        'nome': _nome.text.trim(),
        'icone': _icone.text.trim(),
        'tipo': _tipo,
        'preparo': _preparo.text.trim(),
        'tempoMin': int.tryParse(_tempo.text.trim()),
        'porcoesRende': _rende,
        'dieta': _dieta.toList(),
        'saudavel': _saudavel,
        'beneficios': _beneficios.text.trim(),
        'itens': [
          for (final e in _itens.entries) {'alimentoId': e.key, 'porcoes': e.value},
        ],
      });
      invalidarCardapio(ref);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _totais;
    final porPorcao = _rende > 1 ? {for (final e in t.entries) e.key: (e.value ?? 0) / _rende} : null;
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(r == null ? 'Nova refeição / receita' : 'Editar', style: alnText(17, weight: FontWeight.w800)),
        actions: [
          if (r != null) ...[
            IconButton(
              tooltip: 'Ingredientes na lista de compras',
              icon: const Icon(Icons.add_shopping_cart_rounded, color: Colors.white),
              onPressed: () async {
                await _run(context, ref, () => ref.read(alinhamentoRepositoryProvider).comprarRefeicao(r!.id));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('🛒 Ingredientes na lista de compras. Desmarque o que já tem.')),
                  );
                }
              },
            ),
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: () async {
                await ref.read(alinhamentoRepositoryProvider).excluirRefeicao(r!.id);
                invalidarCardapio(ref);
                if (context.mounted) context.pop();
              },
            ),
          ],
        ],
      ),
      body: AlnCentro(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            Row(
              children: [
                SizedBox(
                  width: 64,
                  child: TextField(
                    controller: _icone,
                    textAlign: TextAlign.center,
                    style: alnText(20),
                    decoration: alnInputDecoration(hint: '🍽️'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _nome,
                    textCapitalization: TextCapitalization.sentences,
                    style: alnText(15),
                    decoration: alnInputDecoration(label: 'Refeição / receita', hint: 'Ex: Omelete proteico'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (api, label, emoji) in kTiposRefeicao)
                  ChoiceChip(
                    selected: _tipo == api,
                    onSelected: (_) => setState(() => _tipo = api),
                    label: Text('$emoji $label'),
                    showCheckmark: false,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tempo,
                    keyboardType: TextInputType.number,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: '⏱ Tempo de preparo (min)'),
                  ),
                ),
                const SizedBox(width: 10),
                Text('Rende', style: alnText(13)),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline_rounded, color: kAlnTextSec),
                  onPressed: _rende > 1 ? () => setState(() => _rende--) : null,
                ),
                Text('$_rende', style: alnText(15, weight: FontWeight.w800)),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline_rounded, color: kCorCardapio),
                  onPressed: () => setState(() => _rende++),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Itens',
              style: alnText(14, weight: FontWeight.w800, color: kCorCardapio),
            ),
            const SizedBox(height: 6),
            for (final e in _itens.entries)
              Builder(
                builder: (context) {
                  final a = _alimento(e.key);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
                    decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(10)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${a?.emoji ?? '🍽️'} ${a?.nome ?? 'Item'}${a?.emFalta == true ? ' · 🛒 em falta' : ''}',
                                style: alnText(13.5),
                              ),
                              Text(
                                '${_n(e.value)} × ${a?.porcao ?? 'porção'} · ${_n((a?.nutrientes['kcal'] ?? 0) * e.value)} kcal',
                                style: alnText(11.5, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.remove_rounded, size: 18, color: kAlnTextSec),
                          onPressed: () => setState(() {
                            final v = e.value - 0.5;
                            v <= 0 ? _itens.remove(e.key) : _itens[e.key] = v;
                          }),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_rounded, size: 18, color: kCorCardapio),
                          onPressed: () => setState(() => _itens[e.key] = e.value + 0.5),
                        ),
                      ],
                    ),
                  );
                },
              ),
            TextButton.icon(
              icon: const Icon(Icons.add_rounded),
              label: const Text('Adicionar item'),
              onPressed: _adicionar,
            ),
            const SizedBox(height: 10),
            _MacrosResumo(t: t),
            const SizedBox(height: 8),
            TabelaNutricional(n: t, titulo: 'Totais da ${_tipo == 'receita' ? 'receita' : 'refeição'}'),
            if (porPorcao != null) ...[
              const SizedBox(height: 8),
              TabelaNutricional(n: porPorcao, titulo: 'Por porção (rende $_rende)'),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _preparo,
              minLines: 3,
              maxLines: 12,
              textCapitalization: TextCapitalization.sentences,
              style: alnText(14),
              decoration: alnInputDecoration(label: '👩‍🍳 Modo de preparo'),
            ),
            const SizedBox(height: 16),
            Text(
              'Dieta',
              style: alnText(14, weight: FontWeight.w800, color: kCorCardapio),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (api, label) in kDietas)
                  FilterChip(
                    selected: _dieta.contains(api),
                    onSelected: (s) => setState(() => s ? _dieta.add(api) : _dieta.remove(api)),
                    label: Text(label),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Saudável?',
              style: alnText(14, weight: FontWeight.w800, color: kCorCardapio),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  selected: _saudavel == true,
                  onSelected: (s) => setState(() => _saudavel = s ? true : null),
                  label: const Text('✅ Sim'),
                  showCheckmark: false,
                ),
                ChoiceChip(
                  selected: _saudavel == false,
                  onSelected: (s) => setState(() => _saudavel = s ? false : null),
                  label: const Text('🍔 Não (livre)'),
                  showCheckmark: false,
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _beneficios,
              minLines: 2,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              style: alnText(14),
              decoration: alnInputDecoration(
                label: '💚 Benefícios',
                hint: 'Ex: Saciedade, recuperação muscular, energia estável',
              ),
            ),
            if (r != null) ...[const SizedBox(height: 18), _DiasRefeicao(r: r!)],
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kCorCardapio, minimumSize: const Size.fromHeight(48)),
              onPressed: _salvando ? null : _salvar,
              child: Text(_salvando ? 'Salvando…' : 'Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Distribuição calórica dos macros + status (calculado na hora, enquanto você monta).
class _MacrosResumo extends StatelessWidget {
  final Map<String, double?> t;
  const _MacrosResumo({required this.t});

  @override
  Widget build(BuildContext context) {
    final c = (t['carbs'] ?? 0) * 4;
    final p = (t['proteina'] ?? 0) * 4;
    final g = (t['gordTotais'] ?? 0) * 9;
    final total = c + p + g;
    if (total <= 0) return const SizedBox.shrink();
    int pct(double v) => (v * 100 / total).round();
    Widget barra(double v, Color cor) => Expanded(
      flex: (v * 1000 / total).round().clamp(1, 1000),
      child: Container(height: 10, color: cor),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kcal ${_n(t['kcal'])} · Carbs ${pct(c)}% · Proteína ${pct(p)}% · Gorduras ${pct(g)}%',
          style: alnText(12.5, weight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Row(
            children: [
              barra(c, const Color(0xFFFBBF24)),
              barra(p, const Color(0xFFF87171)),
              barra(g, const Color(0xFF60A5FA)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Dias (conexão): marcar "comi hoje", datas, frequência e status dos macros.
class _DiasRefeicao extends ConsumerWidget {
  final Refeicao r;
  const _DiasRefeicao({required this.r});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hoje = DateTime.now();
    final comiHoje = r.datas.any((d) => d.year == hoje.year && d.month == hoje.month && d.day == hoje.day);
    String dm(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('📅 Dias (conexão)', style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Status dos macros: ${r.statusMacros}', style: alnText(12.5, weight: FontWeight.w700)),
          Text(
            r.vezes == 0
                ? 'Ainda não registrada em nenhum dia.'
                : 'Comida ${r.vezes}× · ${_n(r.frequenciaSemanal)}×/semana · ${_n(r.frequenciaMensal)}×/mês · '
                      'última vez ${r.diasDesde == 0 ? 'hoje' : 'há ${r.diasDesde} dia(s)'}',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            icon: Icon(comiHoje ? Icons.check_circle_rounded : Icons.restaurant_rounded, size: 18),
            label: Text(comiHoje ? 'Comi hoje ✓ (desfazer)' : 'Comi hoje'),
            onPressed: () => _run(
              context,
              ref,
              () => ref.read(alinhamentoRepositoryProvider).marcarRefeicaoDia(r.id, marcado: !comiHoje),
            ),
          ),
          if (r.datas.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Datas', style: alnText(12.5, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final d in r.datas.take(30))
                  ActionChip(
                    label: Text(dm(d)),
                    onPressed: () => context.push(
                      '/alinhamento/dias/${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
