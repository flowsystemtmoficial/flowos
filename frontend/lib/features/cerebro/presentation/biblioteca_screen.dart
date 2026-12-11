import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../alinhamento/presentation/assistente_bot.dart' show abrirAssistente;
import '../data/cerebro_repository.dart';
import '../data/livro.dart';
import 'cerebro_theme.dart';

enum _Filtro {
  todos('Todos', Icons.apps_rounded),
  lendo('Lendo', Icons.auto_stories_rounded),
  queroLer('Quero ler', Icons.bookmark_add_outlined),
  lidos('Lidos', Icons.check_circle_rounded),
  favoritos('Favoritos', Icons.favorite_rounded),
  outros('Pausados', Icons.pause_circle_outline_rounded);

  const _Filtro(this.label, this.icon);
  final String label;
  final IconData icon;

  bool aceita(Livro l) => switch (this) {
        _Filtro.todos => true,
        _Filtro.lendo => l.status == StatusLeitura.lendo,
        _Filtro.queroLer => l.status == StatusLeitura.queroLer,
        _Filtro.lidos => l.lido,
        _Filtro.favoritos => l.favorito,
        _Filtro.outros =>
          l.status == StatusLeitura.pausado || l.status == StatusLeitura.abandonado,
      };
}

class BibliotecaScreen extends ConsumerStatefulWidget {
  const BibliotecaScreen({super.key});

  @override
  ConsumerState<BibliotecaScreen> createState() => _BibliotecaScreenState();
}

class _BibliotecaScreenState extends ConsumerState<BibliotecaScreen> {
  _Filtro _filtro = _Filtro.todos;
  String _busca = '';
  String _ordenacao = 'padrao'; // 'padrao' | 'progresso' | 'nota' | 'az'
  int? _anoAlvo; // null = Todos os anos
  String? _contaFiltro; // null = Todas as contas; '__sem_conta__' = Sem conta definida
  bool _modoEstante = true; // true = Estante 3D visual; false = Lista executiva detalhada
  bool _buscandoCapas = false;
  bool _atribuindoAno = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.invalidate(bibliotecaProvider));
  }

  List<Livro> _aplicarFiltros(List<Livro> livros) {
    final q = _busca.trim().toLowerCase();
    final res = livros.where((l) {
      if (_anoAlvo != null && l.anoLeitura != _anoAlvo) return false;
      if (_contaFiltro != null) {
        if (_contaFiltro == '__sem_conta__') {
          if (l.conta != null && l.conta!.trim().isNotEmpty) return false;
        } else if ((l.conta ?? '').trim().toLowerCase() != _contaFiltro!.toLowerCase()) {
          return false;
        }
      }
      if (!_filtro.aceita(l)) return false;
      if (q.isEmpty) return true;
      return l.titulo.toLowerCase().contains(q) ||
          (l.autor ?? '').toLowerCase().contains(q) ||
          (l.conta ?? '').toLowerCase().contains(q) ||
          (l.camadaAprendizado ?? '').toLowerCase().contains(q) ||
          l.topicos.any((t) => t.toLowerCase().contains(q)) ||
          l.habilidades.any((h) => h.toLowerCase().contains(q));
    }).toList();

    switch (_ordenacao) {
      case 'progresso':
        res.sort((a, b) => b.progresso.compareTo(a.progresso));
        break;
      case 'nota':
        res.sort((a, b) => (b.nota ?? 0).compareTo(a.nota ?? 0));
        break;
      case 'az':
        res.sort((a, b) => a.titulo.toLowerCase().compareTo(b.titulo.toLowerCase()));
        break;
    }
    return res;
  }

  Future<void> _avancarPaginas(Livro l, int delta) async {
    final total = l.totalPaginas;
    final nova = total != null ? (l.paginasLidas + delta).clamp(0, total) : (l.paginasLidas + delta);
    try {
      await ref.read(cerebroRepositoryProvider).updateLivro(l.id, {'paginasLidas': nova});
      ref.invalidate(bibliotecaProvider);
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
  }

  Future<void> _toggleFavorito(Livro l) async {
    try {
      await ref.read(cerebroRepositoryProvider).toggleFavorito(l.id);
      ref.invalidate(bibliotecaProvider);
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
  }

  Future<void> _buscarCapasAutomaticas(List<Livro> livros) async {
    final semCapa = livros.where((l) => l.capaUrl == null || l.capaUrl!.trim().isEmpty).toList();
    if (semCapa.isEmpty || _buscandoCapas) return;
    setState(() => _buscandoCapas = true);
    var encontradas = 0;
    try {
      final repo = ref.read(cerebroRepositoryProvider);
      for (final l in semCapa) {
        final url = await buscarCapaAutomaticaLivro(l.titulo, l.autor);
        if (url != null) {
          await repo.updateLivro(l.id, {'capaUrl': url});
          encontradas++;
        }
      }
      ref.invalidate(bibliotecaProvider);
      if (mounted) {
        showCerSnack(
          context,
          encontradas > 0
              ? '✨ $encontradas capa(s) oficial(is) aplicada(s) automaticamente!'
              : 'Nenhuma capa nova encontrada automaticamente.',
        );
      }
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    } finally {
      if (mounted) setState(() => _buscandoCapas = false);
    }
  }

  Future<void> _atribuirAnoAosSemAno(List<Livro> livros, int ano) async {
    final semAno = livros.where((l) => l.anoLeitura == null).toList();
    if (semAno.isEmpty || _atribuindoAno) return;
    setState(() => _atribuindoAno = true);
    try {
      final repo = ref.read(cerebroRepositoryProvider);
      for (final l in semAno) {
        await repo.updateLivro(l.id, {'anoLeitura': ano});
      }
      ref.invalidate(bibliotecaProvider);
      if (mounted) {
        showCerSnack(context, '🎯 ${semAno.length} livro(s) vinculado(s) à Meta de $ano!');
      }
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    } finally {
      if (mounted) setState(() => _atribuindoAno = false);
    }
  }

  Future<void> _editarContaRapido(Livro l, List<String> contasExistentes) async {
    final controller = TextEditingController(text: l.conta ?? '');
    final opcoes = {...kContasSugeridasPadrao, ...contasExistentes}.toList();
    final escolhida = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: kCerSurfaceAlt,
          title: Row(
            children: [
              const Icon(Icons.shopping_bag_outlined, color: Color(0xFFF59E0B), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Onde está "${l.titulo}"?',
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Escolha a conta (ex: Amazon principal, Amazon conta 2, Kindle, Físico) ou digite uma nova:',
                  style: TextStyle(color: kCerTextSec, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Ex: Amazon (gabriel@gmail.com)',
                    hintStyle: const TextStyle(color: kCerTextSec),
                    prefixIcon: const Icon(Icons.account_circle_outlined, color: kCerPrimary),
                    filled: true,
                    fillColor: kCerSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: kCerBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in opcoes)
                      ActionChip(
                        avatar: Icon(iconeContaLivro(c), size: 13, color: corContaLivro(c)),
                        label: Text(c, style: const TextStyle(fontSize: 11.5, color: Colors.white)),
                        backgroundColor: controller.text.trim() == c
                            ? corContaLivro(c).withValues(alpha: 0.25)
                            : kCerSurface,
                        side: BorderSide(
                          color: controller.text.trim() == c ? corContaLivro(c) : kCerBorder,
                        ),
                        onPressed: () {
                          controller.text = c;
                          setDialogState(() {});
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kCerPrimary),
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Salvar conta'),
            ),
          ],
        ),
      ),
    );
    if (escolhida == null || !mounted) return;
    try {
      await ref.read(cerebroRepositoryProvider).updateLivro(l.id, {
        'conta': escolhida.isEmpty ? null : escolhida,
      });
      ref.invalidate(bibliotecaProvider);
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
  }

  Future<void> _editarAnoRapido(Livro l) async {
    final anos = [2025, 2026, 2027, 2028];
    final escolhido = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCerSurfaceAlt,
        title: Text(
          'Ano Alvo · ${l.titulo}',
          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final a in anos)
              ChoiceChip(
                label: Text('🎯 Meta $a'),
                selected: l.anoLeitura == a,
                selectedColor: const Color(0xFF60A5FA).withValues(alpha: 0.3),
                backgroundColor: kCerSurface,
                labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                onSelected: (_) => Navigator.pop(ctx, a),
              ),
          ],
        ),
      ),
    );
    if (escolhido == null || !mounted) return;
    try {
      await ref.read(cerebroRepositoryProvider).updateLivro(l.id, {'anoLeitura': escolhido});
      ref.invalidate(bibliotecaProvider);
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(bibliotecaProvider);

    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          tooltip: 'Voltar',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/alinhamento/cerebro');
            }
          },
        ),
        titleSpacing: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SEGUNDO CÉREBRO',
              style: TextStyle(
                color: kCerPrimary,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
              ),
            ),
            Text(
              'Biblioteca de Livros',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: kCerPrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: () async {
                await context.push('/cerebro/biblioteca/novo');
                ref.invalidate(bibliotecaProvider);
              },
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Novo Livro', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
          ),
          Tooltip(
            message: _modoEstante ? 'Alternar para Lista Executiva' : 'Alternar para Estante 3D de Capas',
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _modoEstante = !_modoEstante),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: kCerSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: kCerBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _modoEstante ? Icons.grid_view_rounded : Icons.view_list_rounded,
                      size: 15,
                      color: kCerPrimary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _modoEstante ? 'Estante 3D' : 'Lista',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => _ErroView(
          mensagem: erroAmigavel(e),
          onRetry: () => ref.invalidate(bibliotecaProvider),
        ),
        data: (payload) {
          final todos = payload.livros;
          final livros = _aplicarFiltros(todos);
          final anosDisponiveis = <int>{
            2026,
            2027,
            2028,
            for (final l in todos)
              if (l.anoLeitura != null) l.anoLeitura!,
          }.toList()
            ..sort();

          // Contagem por conta/localização
          final contagemContas = <String, int>{};
          var semContaCount = 0;
          for (final l in todos) {
            if (_anoAlvo != null && l.anoLeitura != _anoAlvo) continue;
            final c = (l.conta ?? '').trim();
            if (c.isEmpty) {
              semContaCount++;
            } else {
              contagemContas[c] = (contagemContas[c] ?? 0) + 1;
            }
          }

          final livrosSemCapa = todos.where((l) => l.capaUrl == null || l.capaUrl!.trim().isEmpty).length;
          final livrosSemAno = todos.where((l) => l.anoLeitura == null).length;

          // Estatísticas reativas ao Ano Alvo selecionado
          final baseAno = _anoAlvo == null
              ? todos
              : todos.where((l) => l.anoLeitura == _anoAlvo).toList();
          final lidosAno = baseAno.where((l) => l.lido).length;
          final lendoAno = baseAno.where((l) => l.status == StatusLeitura.lendo).length;
          final queroLerAno = baseAno.where((l) => l.status == StatusLeitura.queroLer).length;
          final paginasAno = baseAno.fold<int>(0, (acc, l) => acc + l.paginasLidas);

          return RefreshIndicator(
            color: kCerPrimary,
            onRefresh: () => ref.refresh(bibliotecaProvider.future),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                      // ── 1. Seletor de Ano Alvo + Ações Inteligentes ─────────
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              kCerPrimary.withValues(alpha: 0.16),
                              const Color(0xFF1E1B4B).withValues(alpha: 0.45),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: kCerPrimary.withValues(alpha: 0.35)),
                        ),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Icon(Icons.calendar_month_rounded, size: 16, color: Color(0xFFA78BFA)),
                                const Text(
                                  'ANO ALVO:',
                                  style: TextStyle(
                                    color: Color(0xFFC4B5FD),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                _AnoAlvoPill(
                                  label: 'Todos (${todos.length})',
                                  selected: _anoAlvo == null,
                                  onTap: () => setState(() => _anoAlvo = null),
                                ),
                                for (final ano in anosDisponiveis)
                                  _AnoAlvoPill(
                                    label: '$ano (${todos.where((l) => l.anoLeitura == ano).length})',
                                    selected: _anoAlvo == ano,
                                    onTap: () => setState(() => _anoAlvo = _anoAlvo == ano ? null : ano),
                                  ),
                              ],
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                if (livrosSemAno > 0)
                                  ActionChip(
                                    avatar: _atribuindoAno
                                        ? const SizedBox(
                                            width: 12,
                                            height: 12,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF60A5FA)),
                                          )
                                        : const Icon(Icons.flag_rounded, size: 14, color: Color(0xFF60A5FA)),
                                    label: Text(
                                      'Vincular $livrosSemAno livro(s) a ${_anoAlvo ?? 2027}',
                                      style: const TextStyle(
                                        color: Color(0xFF93C5FD),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    backgroundColor: const Color(0xFF1E3A8A).withValues(alpha: 0.35),
                                    side: BorderSide(color: const Color(0xFF60A5FA).withValues(alpha: 0.45)),
                                    onPressed: _atribuindoAno
                                        ? null
                                        : () => _atribuirAnoAosSemAno(todos, _anoAlvo ?? 2027),
                                  ),
                                if (livrosSemCapa > 0)
                                  ActionChip(
                                    avatar: _buscandoCapas
                                        ? const SizedBox(
                                            width: 12,
                                            height: 12,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF38BDF8)),
                                          )
                                        : const Icon(Icons.auto_awesome_rounded, size: 14, color: Color(0xFF38BDF8)),
                                    label: Text(
                                      _buscandoCapas
                                          ? 'Buscando capas...'
                                          : 'Buscar capas automáticas ($livrosSemCapa)',
                                      style: const TextStyle(
                                        color: Color(0xFF7DD3FC),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    backgroundColor: const Color(0xFF0C4A6E).withValues(alpha: 0.35),
                                    side: BorderSide(color: const Color(0xFF38BDF8).withValues(alpha: 0.45)),
                                    onPressed: _buscandoCapas ? null : () => _buscarCapasAutomaticas(todos),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // ── 2. Painel de Métricas do Ano Alvo ───────────────────
                      _PainelMetricasBiblioteca(
                        anoAlvo: _anoAlvo,
                        total: baseAno.length,
                        lidos: lidosAno,
                        lendo: lendoAno,
                        queroLer: queroLerAno,
                        paginasLidas: paginasAno,
                        favoritos: baseAno.where((l) => l.favorito).length,
                        notaMedia: payload.resumo.notaMedia,
                      ),
                      const SizedBox(height: 12),

                      // ── 2b. Foco de Leitura (Lendo Agora) ───────────────────
                      if (baseAno.any((l) => l.status == StatusLeitura.lendo)) ...[
                        _LendoAgoraSpotlight(
                          livros: baseAno.where((l) => l.status == StatusLeitura.lendo).toList(),
                          onAbrir: (l) => context.push('/cerebro/biblioteca/${l.id}'),
                          onAvancarPaginas: _avancarPaginas,
                        ),
                        const SizedBox(height: 12),
                      ],

                      // ── 3. Estrutura de Contas (Onde está cada livro) ───────
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: kCerSurface,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: kCerBorder),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              const Icon(Icons.shopping_bag_outlined, size: 15, color: Color(0xFFF59E0B)),
                              const SizedBox(width: 6),
                              const Text(
                                'CONTAS / ONDE ESTÁ:',
                                style: TextStyle(
                                  color: kCerTextSec,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                ),
                              ),
                              const SizedBox(width: 8),
                              _ContaFilterChip(
                                label: 'Todas as contas',
                                count: baseAno.length,
                                selected: _contaFiltro == null,
                                color: kCerPrimary,
                                icon: Icons.apps_rounded,
                                onTap: () => setState(() => _contaFiltro = null),
                              ),
                              for (final entry in contagemContas.entries)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: _ContaFilterChip(
                                    label: entry.key,
                                    count: entry.value,
                                    selected: _contaFiltro?.toLowerCase() == entry.key.toLowerCase(),
                                    color: corContaLivro(entry.key),
                                    icon: iconeContaLivro(entry.key),
                                    onTap: () => setState(
                                      () => _contaFiltro =
                                          _contaFiltro?.toLowerCase() == entry.key.toLowerCase() ? null : entry.key,
                                    ),
                                  ),
                                ),
                              if (semContaCount > 0)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: _ContaFilterChip(
                                    label: 'Sem conta definida',
                                    count: semContaCount,
                                    selected: _contaFiltro == '__sem_conta__',
                                    color: kCerTextSec,
                                    icon: Icons.help_outline_rounded,
                                    onTap: () => setState(
                                      () => _contaFiltro = _contaFiltro == '__sem_conta__' ? null : '__sem_conta__',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // ── 4. Busca + Filtro de Status de Leitura ──────────────
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              onChanged: (v) => setState(() => _busca = v),
                              style: const TextStyle(color: Colors.white, fontSize: 13.5),
                              decoration: InputDecoration(
                                hintText: 'Buscar por título, autor, conta Amazon, tópico ou habilidade...',
                                hintStyle: const TextStyle(color: kCerTextSec, fontSize: 13),
                                prefixIcon: const Icon(Icons.search_rounded, color: kCerTextSec, size: 19),
                                filled: true,
                                fillColor: kCerSurface,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: kCerBorder),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: kCerBorder),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: kCerSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: kCerBorder),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _ordenacao,
                                dropdownColor: kCerSurfaceAlt,
                                style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                                icon: const Icon(Icons.sort_rounded, color: kCerPrimary, size: 17),
                                items: const [
                                  DropdownMenuItem(value: 'padrao', child: Text('Recentes')),
                                  DropdownMenuItem(value: 'progresso', child: Text('Maior progresso')),
                                  DropdownMenuItem(value: 'nota', child: Text('Melhor nota')),
                                  DropdownMenuItem(value: 'az', child: Text('Ordem A–Z')),
                                ],
                                onChanged: (v) => setState(() => _ordenacao = v ?? 'padrao'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _Filtro.values
                              .map(
                                (f) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    avatar: Icon(
                                      f.icon,
                                      size: 14,
                                      color: _filtro == f ? Colors.white : kCerTextSec,
                                    ),
                                    label: Text(f.label),
                                    selected: _filtro == f,
                                    onSelected: (_) => setState(() => _filtro = f),
                                    backgroundColor: kCerSurface,
                                    selectedColor: kCerPrimary.withValues(alpha: 0.28),
                                    side: BorderSide(color: _filtro == f ? kCerPrimary : kCerBorder),
                                    labelStyle: TextStyle(
                                      color: _filtro == f ? Colors.white : kCerTextSec,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12.5,
                                    ),
                                    showCheckmark: false,
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── 5. Estante 3D ou Lista Executiva ────────────────────
                      if (todos.isEmpty)
                        const _VazioView()
                      else if (livros.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: Column(
                              children: [
                                const Icon(Icons.filter_alt_off_rounded, size: 40, color: kCerTextSec),
                                const SizedBox(height: 10),
                                const Text(
                                  'Nenhum livro encontrado com esses filtros.',
                                  style: TextStyle(color: kCerTextSec, fontSize: 14),
                                ),
                                if (_anoAlvo != null || _contaFiltro != null || _filtro != _Filtro.todos) ...[
                                  const SizedBox(height: 10),
                                  TextButton.icon(
                                    onPressed: () => setState(() {
                                      _anoAlvo = null;
                                      _contaFiltro = null;
                                      _filtro = _Filtro.todos;
                                    }),
                                    icon: const Icon(Icons.clear_all_rounded, size: 16),
                                    label: const Text('Limpar filtros'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        )
                      else if (_modoEstante)
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final cols = constraints.maxWidth >= 1220
                                ? 4
                                : constraints.maxWidth >= 860
                                    ? 3
                                    : constraints.maxWidth >= 540
                                        ? 2
                                        : 1;
                            final spacing = 12.0;
                            final itemWidth = (constraints.maxWidth - (cols - 1) * spacing) / cols;
                            return Wrap(
                              spacing: spacing,
                              runSpacing: spacing,
                              children: [
                                for (final l in livros)
                                  SizedBox(
                                    width: itemWidth,
                                    child: _LivroEstanteCard(
                                      livro: l,
                                      onTap: () => context.push('/cerebro/biblioteca/${l.id}'),
                                      onFavorito: () => _toggleFavorito(l),
                                      onEditarConta: () =>
                                          _editarContaRapido(l, payload.sugestoes.contas),
                                      onEditarAno: () => _editarAnoRapido(l),
                                    ),
                                  ),
                              ],
                            );
                          },
                        )
                      else
                        ...livros.map(
                          (l) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _LivroEstanteCard(
                              livro: l,
                              onTap: () => context.push('/cerebro/biblioteca/${l.id}'),
                              onFavorito: () => _toggleFavorito(l),
                              onEditarConta: () => _editarContaRapido(l, payload.sugestoes.contas),
                              onEditarAno: () => _editarAnoRapido(l),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AnoAlvoPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _AnoAlvoPill({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? kCerPrimary : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? const Color(0xFFC4B5FD) : Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : kCerTextSec,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ContaFilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  const _ContaFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.22) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color : Colors.white.withValues(alpha: 0.10),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: selected ? Colors.white : color),
            const SizedBox(width: 5),
            Text(
              '$label ($count)',
              style: TextStyle(
                color: selected ? Colors.white : kCerTextSec,
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PainelMetricasBiblioteca extends StatelessWidget {
  final int? anoAlvo;
  final int total;
  final int lidos;
  final int lendo;
  final int queroLer;
  final int paginasLidas;
  final int favoritos;
  final double? notaMedia;

  const _PainelMetricasBiblioteca({
    required this.anoAlvo,
    required this.total,
    required this.lidos,
    required this.lendo,
    required this.queroLer,
    required this.paginasLidas,
    required this.favoritos,
    required this.notaMedia,
  });

  @override
  Widget build(BuildContext context) {
    final itens = [
      (
        anoAlvo == null ? 'Total na Estante' : 'Plano $anoAlvo',
        '$total',
        Icons.library_books_rounded,
        kCerPrimary,
      ),
      (
        'Concluídos',
        '$lidos',
        Icons.check_circle_rounded,
        statusColor(StatusLeitura.lido),
      ),
      (
        'Lendo Agora',
        '$lendo',
        Icons.auto_stories_rounded,
        statusColor(StatusLeitura.lendo),
      ),
      (
        'Fila (Quero Ler)',
        '$queroLer',
        Icons.bookmark_add_outlined,
        statusColor(StatusLeitura.queroLer),
      ),
    ];

    final pctMeta = total > 0 ? ((lidos / total) * 100).round() : 0;

    return Column(
      children: [
        Row(
          children: itens
              .map(
                (i) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i == itens.last ? 0 : 8),
                    child: CerCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: i.$4.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(i.$3, size: 17, color: i.$4),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  i.$2,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  i.$1,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: kCerTextSec, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        CerCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.menu_book_rounded, size: 16, color: kCerPrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$paginasLidas páginas lidas · $favoritos favoritos · $pctMeta% concluído${anoAlvo != null ? ' em $anoAlvo' : ''}',
                  style: const TextStyle(color: kCerTextSec, fontSize: 12),
                ),
              ),
              if (notaMedia != null) ...[
                const Icon(Icons.star_rounded, size: 16, color: kCerNota),
                const SizedBox(width: 4),
                Text(
                  notaMedia!.toStringAsFixed(1).replaceAll('.', ','),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _LivroEstanteCard extends StatelessWidget {
  final Livro livro;
  final VoidCallback onTap;
  final VoidCallback onFavorito;
  final VoidCallback onEditarConta;
  final VoidCallback onEditarAno;

  const _LivroEstanteCard({
    required this.livro,
    required this.onTap,
    required this.onFavorito,
    required this.onEditarConta,
    required this.onEditarAno,
  });

  @override
  Widget build(BuildContext context) {
    final l = livro;
    final temConta = l.conta != null && l.conta!.trim().isNotEmpty;

    return CerCard(
      onTap: onTap,
      padding: const EdgeInsets.all(13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LivroCapaWidget(
            titulo: l.titulo,
            autor: l.autor,
            capaUrl: l.capaUrl,
            camada: l.camadaAprendizado,
            width: 72,
            height: 106,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.titulo,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                          if (l.autor != null && l.autor!.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              l.autor!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: kCerTextSec, fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: onFavorito,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          l.favorito ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          size: 18,
                          color: l.favorito ? kCerFavorito : kCerTextSec,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusChip(l.status),
                    if (l.camadaAprendizado != null && l.camadaAprendizado!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: kCerPrimary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          l.camadaAprendizado!,
                          style: const TextStyle(
                            color: Color(0xFFC4B5FD),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (l.nota != null) NotaEstrelas(nota: l.nota, size: 13),
                  ],
                ),
                const SizedBox(height: 8),
                // Linha de Conta (Onde está) + Ano Alvo clicáveis
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (temConta)
                      ContaLivroBadge(conta: l.conta!, onTap: onEditarConta)
                    else
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: onEditarConta,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: kCerBorder),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_shopping_cart_rounded, size: 11, color: kCerTextSec),
                              SizedBox(width: 4),
                              Text(
                                'Definir conta / onde está',
                                style: TextStyle(color: kCerTextSec, fontSize: 10.5, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: onEditarAno,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: l.anoLeitura != null
                              ? const Color(0xFF60A5FA).withValues(alpha: 0.14)
                              : Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: l.anoLeitura != null
                                ? const Color(0xFF60A5FA).withValues(alpha: 0.4)
                                : kCerBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 10.5,
                              color: l.anoLeitura != null ? const Color(0xFF60A5FA) : kCerTextSec,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              l.anoLeitura != null ? '${l.anoLeitura}' : '+ Ano alvo',
                              style: TextStyle(
                                color: l.anoLeitura != null ? const Color(0xFF93C5FD) : kCerTextSec,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (l.totalPaginas != null || l.status == StatusLeitura.lendo || l.paginasLidas > 0) ...[
                  const SizedBox(height: 9),
                  ProgressoBar(progresso: l.progresso, height: 5),
                  const SizedBox(height: 4),
                  Text(
                    paginasLabel(l),
                    style: const TextStyle(color: kCerTextSec, fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VazioView extends StatelessWidget {
  const _VazioView();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          const Icon(Icons.auto_stories_outlined, size: 56, color: kCerPrimary),
          const SizedBox(height: 16),
          const Text(
            'Sua biblioteca está vazia',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Clique no assistente 🤖 Tri no canto inferior direito para cadastrar seus livros, definir em qual conta Amazon eles estão e acompanhar sua meta anual.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kCerTextSec),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary),
            onPressed: () => abrirAssistente(context, fluxo: 'livro'),
            icon: const Icon(Icons.smart_toy_outlined, size: 18),
            label: const Text('Adicionar livro com o 🤖 Tri'),
          ),
        ],
      ),
    );
  }
}

class _ErroView extends StatelessWidget {
  const _ErroView({required this.mensagem, required this.onRetry});
  final String mensagem;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 48, color: kCerTextSec),
            const SizedBox(height: 12),
            Text(mensagem, textAlign: TextAlign.center, style: const TextStyle(color: kCerTextSec)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Tentar novamente')),
          ],
        ),
      ),
    );
  }
}

class _LendoAgoraSpotlight extends StatelessWidget {
  final List<Livro> livros;
  final void Function(Livro) onAbrir;
  final Future<void> Function(Livro, int) onAvancarPaginas;

  const _LendoAgoraSpotlight({
    required this.livros,
    required this.onAbrir,
    required this.onAvancarPaginas,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFFBBF24).withValues(alpha: 0.12),
            kCerSurface,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFBBF24).withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_stories_rounded, color: Color(0xFFFBBF24), size: 17),
              const SizedBox(width: 8),
              const Text(
                'LENDO AGORA · FOCO DE LEITURA',
                style: TextStyle(
                  color: Color(0xFFFDE68A),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              Text(
                '${livros.length} em andamento',
                style: const TextStyle(color: kCerTextSec, fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final l in livros)
                  Container(
                    width: 310,
                    margin: const EdgeInsets.only(right: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: kCerSurfaceAlt,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: kCerBorder),
                    ),
                    child: InkWell(
                      onTap: () => onAbrir(l),
                      borderRadius: BorderRadius.circular(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l.titulo,
                                  style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${l.progresso}%',
                                style: const TextStyle(color: Color(0xFFFBBF24), fontSize: 12, fontWeight: FontWeight.w900),
                              ),
                            ],
                          ),
                          if ((l.autor ?? '').isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              l.autor!,
                              style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: l.totalPaginas != null && l.totalPaginas! > 0
                                  ? (l.paginasLidas / l.totalPaginas!).clamp(0.0, 1.0)
                                  : 0,
                              minHeight: 6,
                              backgroundColor: Colors.white.withValues(alpha: 0.08),
                              valueColor: const AlwaysStoppedAnimation(Color(0xFFFBBF24)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l.totalPaginas != null
                                      ? '${l.paginasLidas} / ${l.totalPaginas} págs'
                                      : '${l.paginasLidas} págs lidas',
                                  style: const TextStyle(color: kCerTextSec, fontSize: 11),
                                ),
                              ),
                              _QuickPageChip(label: '+10 p', onTap: () => onAvancarPaginas(l, 10)),
                              const SizedBox(width: 6),
                              _QuickPageChip(label: '+25 p', onTap: () => onAvancarPaginas(l, 25)),
                            ],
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
    );
  }
}

class _QuickPageChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickPageChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFBBF24).withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0xFFFBBF24).withValues(alpha: 0.4)),
        ),
        child: Text(
          label,
          style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 10.5, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
