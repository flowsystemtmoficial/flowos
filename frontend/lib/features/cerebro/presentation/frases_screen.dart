import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/acervo.dart';
import '../data/cerebro_repository.dart';
import 'cer_widgets.dart';
import 'cerebro_theme.dart';
import 'cursos_screen.dart' show CerBottomNav;

const _ouro = Color(0xFFFBBF24);

void invalidarAcervo(WidgetRef ref) {
  ref.invalidate(frasesProvider);
  ref.invalidate(insightsProvider);
  ref.invalidate(sementesProvider);
  ref.invalidate(sementeProvider);
}

/// Banco de frases: frase do dia, número, dia do ano, mostrar, categoria e conexões.
class FrasesScreen extends ConsumerStatefulWidget {
  const FrasesScreen({super.key});

  @override
  ConsumerState<FrasesScreen> createState() => _FrasesScreenState();
}

class _FrasesScreenState extends ConsumerState<FrasesScreen> {
  String? _categoria;

  Future<void> _importar() async {
    try {
      final n = await ref.read(cerebroRepositoryProvider).importarFrases();
      if (mounted) showCerSnack(context, '💬 $n frase(s) importada(s) de livros, pesquisas e fontes.');
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
    invalidarAcervo(ref);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(frasesProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      bottomNavigationBar: const CerBottomNav(index: 4),
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('💬 Frases', style: TextStyle(color: Colors.white)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCerPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.format_quote_rounded),
        label: const Text('Nova frase'),
        onPressed: () async {
          await context.push('/cerebro/frases/nova');
          invalidarAcervo(ref);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) {
          final lista = d.frases
              .where((f) => _categoria == null || f.categoria == _categoria)
              .toList()
              .reversed
              .toList();
          return RefreshIndicator(
            color: kCerPrimary,
            onRefresh: () async => invalidarAcervo(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                if (d.fraseDoDia != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _ouro.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _ouro.withValues(alpha: 0.4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '☀️ FRASE DO DIA · dia ${d.diaDoAno} do ano',
                          style: const TextStyle(
                            color: _ouro,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '“${d.fraseDoDia!.texto}”',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                        if (d.fraseDoDia!.autor != null || d.fraseDoDia!.livro != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            '— ${d.fraseDoDia!.autor ?? d.fraseDoDia!.livro}',
                            style: const TextStyle(color: kCerTextSec, fontStyle: FontStyle.italic),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (d.paraImportar > 0) ...[
                  const SizedBox(height: 10),
                  CerCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${d.paraImportar} frase(s) guardadas em livros, pesquisas e fontes ainda não estão no banco.',
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                          ),
                        ),
                        FilledButton.tonal(onPressed: _importar, child: const Text('Importar')),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  '${d.frases.length} frase(s) · ${d.frases.where((f) => f.mostrar).length} no rodízio da frase do dia',
                  style: const TextStyle(color: kCerTextSec),
                ),
                if (d.categorias.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        selected: _categoria == null,
                        onSelected: (_) => setState(() => _categoria = null),
                        label: const Text('Todas'),
                        showCheckmark: false,
                      ),
                      for (final c in d.categorias)
                        ChoiceChip(
                          selected: _categoria == c,
                          onSelected: (s) => setState(() => _categoria = s ? c : null),
                          label: Text(c),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                for (final f in lista)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: CerCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () async {
                        await context.push('/cerebro/frases/${f.id}');
                        invalidarAcervo(ref);
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '#${f.numero}',
                                style: const TextStyle(color: kCerPrimary, fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(width: 8),
                              if (f.categoria != null)
                                Text(f.categoria!, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
                              const Spacer(),
                              if (f.diaDoAno != null)
                                Text(
                                  '${f.fixo ? '📌' : '🔁'} dia ${f.diaDoAno}',
                                  style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
                                ),
                              const SizedBox(width: 6),
                              Icon(
                                f.mostrar ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                                size: 16,
                                color: f.mostrar ? _ouro : kCerTextSec,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '“${f.texto}”',
                            style: const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.4),
                          ),
                          if (f.autor != null || f.livro != null || f.fonte != null || f.pesquisa != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              [
                                if (f.autor != null) '— ${f.autor}',
                                if (f.livro != null) '📚 ${f.livro}',
                                if (f.fonte != null) '✨ ${f.fonte}',
                                if (f.pesquisa != null) '🔎 ${f.pesquisa}',
                              ].join('  ·  '),
                              style: const TextStyle(color: kCerTextSec, fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class FraseFormScreen extends ConsumerWidget {
  final String? id;
  const FraseFormScreen({super.key, this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(frasesProvider)
      .when(
        loading: () => const Scaffold(
          backgroundColor: kCerBg,
          body: Center(child: CircularProgressIndicator(color: kCerPrimary)),
        ),
        error: (e, _) => Scaffold(
          backgroundColor: kCerBg,
          appBar: AppBar(backgroundColor: kCerBg),
          body: Center(
            child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
          ),
        ),
        data: (d) => _FraseForm(f: id == null ? null : d.frases.where((x) => x.id == id).firstOrNull, d: d),
      );
}

class _FraseForm extends ConsumerStatefulWidget {
  final Frase? f;
  final FrasesPayload d;
  const _FraseForm({required this.f, required this.d});

  @override
  ConsumerState<_FraseForm> createState() => _FraseFormState();
}

class _FraseFormState extends ConsumerState<_FraseForm> {
  Frase? get f => widget.f;
  late final _texto = TextEditingController(text: f?.texto);
  late final _autor = TextEditingController(text: f?.autor);
  late final _categoria = TextEditingController(text: f?.categoria);
  late final _dia = TextEditingController(text: f?.fixo == true ? '${f!.diaDoAno}' : '');
  late bool _mostrar = f?.mostrar ?? true;
  late String? _livro = f?.livroId;
  late String? _fonte = f?.fonteId;
  late String? _pesquisa = f?.pesquisaId;
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_texto, _autor, _categoria, _dia]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_texto.text.trim().isEmpty) {
      showCerSnack(context, 'Escreva a frase.', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).salvarFrase({
        'id': ?f?.id,
        'texto': _texto.text.trim(),
        'autor': _autor.text.trim(),
        'categoria': _categoria.text.trim(),
        'mostrar': _mostrar,
        'diaAno': int.tryParse(_dia.text.trim()),
        'livroId': _livro,
        'fonteId': _fonte,
        'pesquisaId': _pesquisa,
      });
      invalidarAcervo(ref);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  Widget _escolha(String titulo, List<Opcao> opcoes, String? atual, ValueChanged<String?> set, String emoji) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      cerSecao(titulo),
      if (opcoes.isEmpty) const Text('Nada cadastrado ainda.', style: TextStyle(color: kCerTextSec, fontSize: 13)),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final o in opcoes.take(40))
            ChoiceChip(
              selected: atual == o.id,
              onSelected: (s) => set(s ? o.id : null),
              label: Text('$emoji ${o.titulo}', overflow: TextOverflow.ellipsis),
              showCheckmark: false,
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(f == null ? 'Nova frase' : 'Frase #${f!.numero}', style: const TextStyle(color: Colors.white)),
        actions: [
          if (f != null)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: () async {
                await ref.read(cerebroRepositoryProvider).excluirFrase(f!.id);
                invalidarAcervo(ref);
                if (context.mounted) context.pop();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          TextField(controller: _texto, minLines: 3, maxLines: 8, style: cerTxt, decoration: cerDec('Frase')),
          const SizedBox(height: 10),
          TextField(controller: _autor, style: cerTxt, decoration: cerDec('Autor (opcional)')),
          if (f?.dataCriacao != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '🗓️ Criada em ${dataHora(f!.dataCriacao!)}',
                style: const TextStyle(color: kCerTextSec, fontSize: 12),
              ),
            ),
          cerSecao('Categoria'),
          TextField(
            controller: _categoria,
            style: cerTxt,
            decoration: cerDec('Categoria', hint: 'Mentalidade, negócios, fé…'),
          ),
          if (widget.d.categorias.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 6,
                children: [
                  for (final c in widget.d.categorias)
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(c, style: const TextStyle(fontSize: 12)),
                      onPressed: () => setState(() => _categoria.text = c),
                    ),
                ],
              ),
            ),
          cerSecao('Frase do dia'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _mostrar,
            onChanged: (v) => setState(() => _mostrar = v),
            title: const Text('👁️ Mostrar frase', style: TextStyle(color: Colors.white)),
            subtitle: const Text(
              'Entra no rodízio da frase do dia (uma por dia).',
              style: TextStyle(color: kCerTextSec, fontSize: 12),
            ),
          ),
          TextField(
            controller: _dia,
            keyboardType: TextInputType.number,
            style: cerTxt,
            decoration: cerDec('📌 Dia do ano fixo (1–366, opcional)', hint: 'Ex: 1 = 1º de janeiro'),
          ),
          if (f?.diaDoAno != null && f?.fixo != true)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'No rodízio, ela aparece no dia ${f!.diaDoAno} do ano (e repete a cada volta).',
                style: const TextStyle(color: kCerTextSec, fontSize: 12),
              ),
            ),
          _escolha('Livro (conexão)', widget.d.livros, _livro, (v) => setState(() => _livro = v), '📚'),
          _escolha('Fonte de inspiração', widget.d.fontes, _fonte, (v) => setState(() => _fonte = v), '✨'),
          _escolha('Pesquisas (conexão)', widget.d.pesquisas, _pesquisa, (v) => setState(() => _pesquisa = v), '🔎'),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary, minimumSize: const Size.fromHeight(50)),
            onPressed: _salvando ? null : _salvar,
            child: Text(_salvando ? 'Salvando…' : 'Salvar frase'),
          ),
        ],
      ),
    );
  }
}
