import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/bu_odisseia_ai.dart';
import '../data/bu_odisseia_io.dart';
import '../data/meses.dart' show AnoRegistro;
import 'alinhamento_theme.dart';
import 'imob_ai_io_dialogs.dart';
import '../data/imob_screen_export.dart';
import 'imob_export_button.dart';
import 'odisseia_prompt_dialog.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _corHorizonte = Color(0xFF7C3AED);
const _corAno = Color(0xFFF5B942);
const _corTrimestre = Color(0xFFE11D48);
const _corMes = Color(0xFF0EA5E9);
const _corSemana = Color(0xFF10B981);

const _temasPadrao = [
  'Trabalho duro',
  'Proteção e Nutrição',
  'Garantia de suprimentos (Solidez)',
  'Bônus',
];

const _mesesNomes = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

/// Mapa mental único e unificado do Plano Odisseia (Horizontes -> Anos -> Trimestres -> Estratégia & Meses/Semanas).
class OdisseiaAnoCard extends ConsumerStatefulWidget {
  final bool fullScreen;

  /// Nulo = Odisseia pessoal. Com escopo, é a Odisseia de uma BU/produto (2027–2031).
  final OdisseiaEscopo? escopo;
  const OdisseiaAnoCard({super.key, this.fullScreen = false, this.escopo});

  @override
  ConsumerState<OdisseiaAnoCard> createState() => _OdisseiaAnoCardState();
}

class _OdisseiaAnoCardState extends ConsumerState<OdisseiaAnoCard> {
  late int _inicio = widget.escopo == null ? DateTime.now().year : kOdisseiaBuAnoInicio;
  int? _selecionado;
  int? _trimestreAberto;
  bool _estrategiaAberta = true;
  bool _planejamentoAberto = true;

  bool get _bu => widget.escopo != null;

  // Pessoal: o provider de sempre (`anoProvider`, também invalidado por outras telas). BU: o provider do escopo.
  AutoDisposeFutureProvider<AnoRegistro> _ano(int ano) =>
      widget.escopo == null ? anoProvider(ano) : anoOdisseiaProvider(odisseiaChave(ano, widget.escopo));

  Future<void> _salvar(String acao, Map<String, dynamic> data) => salvarOdisseia(ref, widget.escopo, acao, data);

  /// Os 5 anos do escopo (null no ano que não carregar).
  Future<List<AnoRegistro?>> _anosBu() async {
    final e = widget.escopo!;
    final anos = <AnoRegistro?>[];
    for (var i = 0; i < kOdisseiaBuAnos; i++) {
      try {
        anos.add(await ref.read(anoOdisseiaProvider(odisseiaChave(kOdisseiaBuAnoInicio + i, e)).future));
      } catch (_) {
        anos.add(null);
      }
    }
    return anos;
  }

  Future<ImobExportDoc?> _exportarBu() async {
    final anos = await _anosBu();
    // Exportar sem um dos anos geraria um arquivo incompleto sem aviso.
    if (anos.contains(null)) throw Exception('Não deu para carregar todos os anos. Tente de novo.');
    return imobOdisseiaExport(anos, anoInicial: kOdisseiaBuAnoInicio, label: widget.escopo!.titulo);
  }

  // Odisseia de BU/produto: prompt para a IA montar o mapa e importação da resposta em JSON.
  Future<void> _gerarPromptBu() async {
    final e = widget.escopo!;
    final msg = ScaffoldMessenger.of(context);
    msg.showSnackBar(const SnackBar(content: Text('Reunindo os dados do sistema…')));
    final anos = await _anosBu();
    var dados = '';
    try {
      dados = await carregarContextoOdisseia(ref, e);
      msg.hideCurrentSnackBar();
    } catch (_) {
      msg.hideCurrentSnackBar();
      msg.showSnackBar(const SnackBar(backgroundColor: Colors.redAccent, content: Text('Não deu para carregar os dados do sistema. O prompt saiu sem eles.')));
    }
    if (!mounted) return;
    await showImobPrompt(context, title: 'Prompt IA · Odisseia ${e.titulo}', prompt: buildOdisseiaBuPrompt(e, anos: anos, dados: dados), onImport: _importarBu);
  }

  Future<void> _importarBu() async {
    final e = widget.escopo!;
    final result = await showImobImport<OdisseiaImport>(
      context,
      title: 'Importar Odisseia · ${e.titulo}',
      parse: OdisseiaImport.fromAiText,
      counts: (v) => v.counts,
    );
    if (result == null) return;
    final (imp, replace) = result;
    final msg = ScaffoldMessenger.of(context);
    try {
      await importarOdisseia(ref, e, imp, replace: replace);
      msg.showSnackBar(SnackBar(content: Text(replace ? 'Odisseia substituída pela importação.' : 'Odisseia mesclada com a importação.')));
    } catch (err) {
      msg.showSnackBar(SnackBar(backgroundColor: Colors.redAccent, content: Text('Falha ao importar: ${'$err'.replaceFirst('Exception: ', '')}')));
    }
  }

  Future<void> _editarTema(int ano, String temaAtual, {int? trimestre}) async {
    final temasMap = ref.read(_ano(ano)).valueOrNull?.m('temasTrimestres') ?? const {};
    final controller = TextEditingController(text: temaAtual);
    final dirCtrl = TextEditingController(
      text: '${temasMap['dir_ano'] ?? ''}',
    );
    final papelCtrl = TextEditingController(
      text: trimestre == null ? '' : '${temasMap['papel_${trimestre + 1}'] ?? ''}',
    );
    final focoCtrl = TextEditingController(
      text: trimestre == null ? '' : '${temasMap['foco_${trimestre + 1}'] ?? ''}',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(
          trimestre == null
              ? 'Tema de $ano'
              : 'Tema do ${trimestre + 1}º trimestre · $ano',
          style: alnText(18, weight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                maxLength: 80,
                style: alnText(15),
                decoration: InputDecoration(
                  labelText: trimestre == null ? 'Tema do Ano' : 'Tema do Trimestre',
                ),
              ),
              const SizedBox(height: 10),
              if (trimestre == null)
                TextField(
                  controller: dirCtrl,
                  maxLines: 3,
                  minLines: 2,
                  maxLength: 240,
                  style: alnText(14),
                  decoration: const InputDecoration(
                    labelText: 'Direcionamento Central Sugerido',
                    alignLabelWithHint: true,
                  ),
                )
              else ...[
                TextField(
                  controller: papelCtrl,
                  maxLines: 2,
                  minLines: 1,
                  maxLength: 200,
                  style: alnText(14),
                  decoration: const InputDecoration(
                    labelText: 'Papel Estratégico',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: focoCtrl,
                  maxLines: 2,
                  minLines: 1,
                  maxLength: 200,
                  style: alnText(14),
                  decoration: const InputDecoration(
                    labelText: 'Foco Dominante',
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    final novoTema = controller.text.trim();
    final novoDir = dirCtrl.text.trim();
    final novoPapel = papelCtrl.text.trim();
    final novoFoco = focoCtrl.text.trim();

    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();
    dirCtrl.dispose();
    papelCtrl.dispose();
    focoCtrl.dispose();

    if (confirmed != true || !mounted) return;
    try {
      await _salvar(
            trimestre == null ? 'salvarAnoRegistro' : 'salvarTemaTrimestre',
            trimestre == null
                ? {
                    'ano': ano,
                    'palavra': novoTema,
                    'direcionamentoCentral': novoDir,
                  }
                : {
                    'ano': ano,
                    'trimestre': trimestre + 1,
                    'tema': novoTema,
                    'papelEstrategico': novoPapel,
                    'focoDominante': novoFoco,
                  },
          );
      ref.invalidate(_ano(ano));
      ref.invalidate(anosProvider);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível salvar o tema. Tente novamente.'),
          ),
        );
      }
    }
  }

  Future<void> _editarMes(int ano, int mesNum, String mesNome) async {
    final temasMap =
        ref.read(_ano(ano)).valueOrNull?.m('temasTrimestres') ?? const {};
    final temaCtrl = TextEditingController(
      text: '${temasMap['mes_${mesNum}_tema'] ?? ''}',
    );
    final marcoCtrl = TextEditingController(
      text: '${temasMap['mes_${mesNum}_marco'] ?? ''}',
    );
    final revisaoCtrl = TextEditingController(
      text: '${temasMap['mes_${mesNum}_revisao'] ?? ''}',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(
          '$mesNome · $ano',
          style: alnText(18, weight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: temaCtrl,
                autofocus: true,
                maxLength: 80,
                style: alnText(15),
                decoration: const InputDecoration(
                  labelText: 'Tema do Mês',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: marcoCtrl,
                maxLines: 3,
                minLines: 2,
                maxLength: 240,
                style: alnText(14),
                decoration: const InputDecoration(
                  labelText: 'Marco Principal (Entregável do Mês)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: revisaoCtrl,
                maxLines: 3,
                minLines: 2,
                maxLength: 240,
                style: alnText(14),
                decoration: const InputDecoration(
                  labelText: 'Foco da Revisão Mensal',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    final tema = temaCtrl.text.trim();
    final marco = marcoCtrl.text.trim();
    final revisao = revisaoCtrl.text.trim();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    temaCtrl.dispose();
    marcoCtrl.dispose();
    revisaoCtrl.dispose();

    if (confirmed != true || !mounted) return;
    try {
      await _salvar('salvarMesOdisseia', {
        'ano': ano,
        'mes': mesNum,
        'tema': tema,
        'marco': marco,
        'revisao': revisao,
      });
      ref.invalidate(_ano(ano));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível salvar o mês. Tente novamente.'),
          ),
        );
      }
    }
  }

  Future<void> _editarSemana(int ano, int semanaGlobal, String tituloSemana) async {
    final temasMap =
        ref.read(_ano(ano)).valueOrNull?.m('temasTrimestres') ?? const {};
    final alvoCtrl = TextEditingController(
      text: '${temasMap['sem_${semanaGlobal}_alvo'] ?? ''}',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(
          '$tituloSemana · $ano',
          style: alnText(17, weight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 440,
          child: TextField(
            controller: alvoCtrl,
            autofocus: true,
            maxLines: 3,
            minLines: 2,
            maxLength: 160,
            style: alnText(14),
            decoration: const InputDecoration(
              labelText: 'Alvo da Semana',
              alignLabelWithHint: true,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    final alvo = alvoCtrl.text.trim();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    alvoCtrl.dispose();

    if (confirmed != true || !mounted) return;
    try {
      await _salvar('salvarSemanaOdisseia', {
        'ano': ano,
        'semana': semanaGlobal,
        'alvo': alvo,
      });
      ref.invalidate(_ano(ano));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível salvar o alvo da semana.'),
          ),
        );
      }
    }
  }

  Future<void> _abrirAlvosTrimestraisMetas(int ano, int q) async {
    final metasAsync = ref.read(metasProvider);
    final metas = metasAsync.valueOrNull?.metas
            .where((m) => m.atingidaEm == null)
            .toList() ??
        [];
    final temasMap =
        ref.read(_ano(ano)).valueOrNull?.m('temasTrimestres') ?? const {};

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Row(
          children: [
            Expanded(
              child: Text(
                'Metas · Alvo do ${q + 1}º Trimestre ($ano)',
                style: alnText(17, weight: FontWeight.w800),
              ),
            ),
            TextButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                context.push('/alinhamento/metas-planner');
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 15),
              label: const Text('Planner de Metas'),
            ),
          ],
        ),
        content: SizedBox(
          width: 560,
          height: 420,
          child: metas.isEmpty
              ? Center(
                  child: Text(
                    'Nenhuma meta ativa encontrada.',
                    style: alnText(13, color: kAlnTextSec),
                  ),
                )
              : ListView.separated(
                  itemCount: metas.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final m = metas[i];
                    final key = 'meta_${m.id}_q${q + 1}';
                    final alvoTri = '${temasMap[key] ?? ''}'.trim();
                    final alvoAnual = m.alvo != null
                        ? '${m.atual}/${m.alvo} ${m.unidade ?? ''}'.trim()
                        : '${m.progresso}%';
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.titulo,
                                  style: alnText(13.5, weight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Meta anual: $alvoAnual (${m.progresso}%)',
                                  style: alnText(11.5, color: kAlnTextSec),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  alvoTri.isNotEmpty
                                      ? 'Alvo ${q + 1}º Tri: $alvoTri'
                                      : 'Alvo ${q + 1}º Tri: não definido',
                                  style: alnText(
                                    12,
                                    weight: FontWeight.w700,
                                    color: alvoTri.isNotEmpty
                                        ? _corSemana
                                        : kAlnTextSec,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Definir alvo do ${q + 1}º trimestre',
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: _corTrimestre,
                              size: 18,
                            ),
                            onPressed: () async {
                              final ctrl = TextEditingController(text: alvoTri);
                              final ok = await showDialog<bool>(
                                context: ctx,
                                builder: (c2) => AlertDialog(
                                  backgroundColor: kAlnSurface,
                                  title: Text(
                                    'Alvo ${q + 1}º Tri · ${m.titulo}',
                                    style: alnText(15, weight: FontWeight.w800),
                                  ),
                                  content: TextField(
                                    controller: ctrl,
                                    autofocus: true,
                                    maxLength: 160,
                                    style: alnText(14),
                                    decoration: const InputDecoration(
                                      labelText: 'Alvo trimestral',
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(c2, false),
                                      child: const Text('Cancelar'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(c2, true),
                                      child: const Text('Salvar'),
                                    ),
                                  ],
                                ),
                              );
                              final val = ctrl.text.trim();
                              await Future<void>.delayed(
                                const Duration(milliseconds: 250),
                              );
                              ctrl.dispose();
                              if (ok != true) return;
                              await _salvar('salvarMetaTrimestre', {
                                'ano': ano,
                                'trimestre': q + 1,
                                'metaId': m.id,
                                'alvoTrimestral': val,
                              });
                              ref.invalidate(_ano(ano));
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final anoIdx = _selecionado == null ? null : (_selecionado! - _inicio);
    final hasYear = anoIdx != null && anoIdx >= 0 && anoIdx < 5;
    final hasQuarter = hasYear && _trimestreAberto != null;

    final estrategia = _layoutEstrategia(hasQuarter ? _selecionado : null, _trimestreAberto);
    final double canvasWidth = hasQuarter ? 2040 : (hasYear ? 1140 : 1040);
    final double canvasHeight = hasQuarter ? 760 + estrategia.desce : 520;

    final mapCanvas = InteractiveViewer(
      constrained: false,
      boundaryMargin: const EdgeInsets.all(160),
      minScale: 0.45,
      maxScale: 2.0,
      child: SizedBox(
        width: canvasWidth,
        height: canvasHeight,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _UnifiedOdisseiaPainter(
                  anoIndex: hasYear ? anoIdx : null,
                  trimestreIndex: hasQuarter ? _trimestreAberto : null,
                  estrategiaAberta: _estrategiaAberta,
                  planejamentoAberto: _planejamentoAberto,
                  categorias: estrategia.categorias,
                  itens: estrategia.itens,
                  desce: estrategia.desce,
                ),
              ),
            ),
            // Raiz: Plano Odisseia
            Positioned(
              left: 24,
              top: 222,
              width: 170,
              height: 52,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white24),
                ),
                child: Text(
                  'Plano Odisseia',
                  style: alnText(17, weight: FontWeight.w900),
                ),
              ),
            ),
            // Horizontes
            Positioned(
              left: 250,
              top: 96,
              width: 260,
              height: 46,
              child: _caixaNo(
                cor: _corHorizonte,
                child: TextButton(
                  style: _estiloNo,
                  onPressed: _bu ? null : () => context.push('/alinhamento/horizontes'),
                  child: Text(
                    _bu ? 'Horizontes da ${widget.escopo!.titulo} 👁' : 'Visualização dos Horizontes 👁',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(13, weight: FontWeight.w800),
                  ),
                ),
              ),
            ),
            if (!hasYear)
              for (final (i, pergunta) in (_bu
                      ? [
                          'Onde a ${widget.escopo!.titulo} estará em 1 ano? Que resultado terá provado quando o ano acabar?',
                          'Onde a ${widget.escopo!.titulo} estará em 3 anos? Que posição terá conquistado no mercado?',
                          'Onde a ${widget.escopo!.titulo} estará em 5 anos? O que terá se tornado quando a odisseia acabar?',
                        ]
                      : [
                          'Como minha vida será daqui 1 ano? Como eu vou me sentir quando o ano acabar?',
                          'Como minha vida será daqui 3 anos? Como eu vou me sentir quando o ciclo acabar?',
                          'Como minha vida será daqui 5 anos? Como eu vou me sentir quando a odisseia acabar?',
                        ]).indexed)
                Positioned(
                  left: 565,
                  top: 38 + i * 56,
                  width: 440,
                  height: 54,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      alignment: Alignment.centerLeft,
                    ),
                    onPressed: _bu ? null : () => context.push('/alinhamento/horizontes'),
                    child: Text(
                      pergunta,
                      style: alnText(12, weight: FontWeight.w600),
                    ),
                  ),
                ),
            // 5 Anos
            for (var i = 0; i < 5; i++) _anoNode(_inicio + i, i),
            // Trimestres do ano selecionado (no mesmo mapa!)
            if (hasYear)
              for (var q = 0; q < 4; q++) _trimestreNode(_selecionado!, q),
            // Estratégia & Planejamento (Meses + Semanas) do trimestre selecionado (no mesmo mapa!)
            if (hasQuarter) ..._quarterDetailNodes(_selecionado!, _trimestreAberto!, estrategia),
          ],
        ),
      ),
    );

    final headerBar = Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 12, 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          Text(
            '${_bu ? 'Odisseia · ${widget.escopo!.titulo}. ' : ''}Toque em um ano para expandir os trimestres e em um trimestre para ver Estratégia, Meses e Semanas. Arraste ou dê zoom para explorar.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!_bu) FilledButton.icon(
                onPressed: () => abrirGeradorPromptOdisseia(
                  context,
                  ref,
                  anoInicial: _selecionado ?? DateTime.now().year,
                ),
                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                label: const Text('Prompt IA Anual'),
                style: FilledButton.styleFrom(
                  backgroundColor: kAlnPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
              if (_bu) ImobAiButtons(onPrompt: _gerarPromptBu, trailing: ImobDocExportButton(compact: true, load: _exportarBu)),
              if (_bu) const SizedBox(width: 8),
              if (!_bu) const SizedBox(width: 8),
              if (!_bu) IconButton(
                tooltip: 'Ano anterior',
                onPressed: () => setState(() {
                  _inicio--;
                  _selecionado = null;
                  _trimestreAberto = null;
                }),
                icon: const Icon(Icons.chevron_left, color: kAlnTextSec),
              ),
              Text(
                '$_inicio–${_inicio + kOdisseiaBuAnos - 1}',
                style: alnText(12, color: kAlnTextSec),
              ),
              if (!_bu) IconButton(
                tooltip: 'Próximo ano',
                onPressed: () => setState(() {
                  _inicio++;
                  _selecionado = null;
                  _trimestreAberto = null;
                }),
                icon: const Icon(Icons.chevron_right, color: kAlnTextSec),
              ),
            ],
          ),
        ],
      ),
    );

    if (widget.fullScreen) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headerBar,
          Expanded(
            child: Container(
              color: kAlnBackground,
              child: mapCanvas,
            ),
          ),
        ],
      );
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: kAlnBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headerBar,
          SizedBox(height: canvasHeight, child: mapCanvas),
        ],
      ),
    );
  }

  /// Texto do nó sem área extra de toque, para caber na caixa.
  static final _estiloNo = TextButton.styleFrom(
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    minimumSize: const Size.fromHeight(40),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
  );

  /// Caixa de um nó que solta linhas: ocupa toda a largura da coluna, porque o
  /// painter desenha a saída a partir da borda direita dela.
  Widget _caixaNo({required Color cor, required Widget child, bool aberta = false, List<Widget> acoes = const []}) {
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: aberta ? cor.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: aberta ? cor : kAlnBorder),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Row(
          children: [
            Expanded(child: child),
            ...acoes,
            if (acoes.isNotEmpty) const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }

  Widget _anoNode(int ano, int indice) {
    final registro = ref.watch(_ano(ano));
    final selected = _selecionado == ano;
    return Positioned(
      left: 250,
      top: 206 + indice * 52,
      width: 395,
      height: 48,
      child: Align(
        alignment: Alignment.centerLeft,
        child: registro.when(
          loading: () => Text(
            'Ano $ano: carregando…',
            style: alnText(13, color: kAlnTextSec),
          ),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(_ano(ano)), compact: true),
          data: (a) {
            final tema = a.s('palavra') ?? 'Tema do Ano';
            return _caixaNo(
              cor: _corAno,
              aberta: selected,
              child: TextButton(
                style: _estiloNo,
                onPressed: () => setState(() {
                  if (selected) {
                    _selecionado = null;
                    _trimestreAberto = null;
                  } else {
                    _selecionado = ano;
                    _trimestreAberto = null;
                  }
                }),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Ano $ano: $tema',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: alnText(13.5, weight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _corAno.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '4',
                        style: alnText(
                          10,
                          weight: FontWeight.w800,
                          color: kAlnBackground,
                        ),
                      ),
                    ),
                    Icon(
                      selected ? Icons.expand_less : Icons.expand_more,
                      size: 16,
                      color: _corAno,
                    ),
                  ],
                ),
              ),
              acoes: [
                IconButton(
                  tooltip: 'Editar tema de $ano',
                  icon: const Icon(Icons.edit_outlined, size: 15, color: kAlnTextSec),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: () => _editarTema(ano, a.s('palavra') ?? ''),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _trimestreNode(int ano, int q) {
    final registro = ref.watch(_ano(ano)).valueOrNull;
    final tema = registro?.m('temasTrimestres')['${q + 1}'] as String? ??
        _temasPadrao[q];
    final open = _trimestreAberto == q;

    return Positioned(
      left: 690,
      top: 160 + q * 68,
      width: 390,
      height: 50,
      child: Center(
        child: _caixaNo(
          cor: _corTrimestre,
          aberta: open,
          child: TextButton(
            style: _estiloNo,
            onPressed: () => setState(
              () => _trimestreAberto = open ? null : q,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${q + 1}º Trimestre: $tema',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(12.5, weight: FontWeight.w700),
                  ),
                ),
                Icon(
                  open ? Icons.chevron_left : Icons.chevron_right,
                  size: 16,
                  color: _corTrimestre,
                ),
              ],
            ),
          ),
          acoes: [
            IconButton(
              tooltip: 'Editar tema do ${q + 1}º trimestre',
              icon: const Icon(Icons.edit_outlined, size: 15, color: kAlnTextSec),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              onPressed: () => _editarTema(ano, tema, trimestre: q),
            ),
            IconButton(
              tooltip: 'Abrir ciclo de 12 semanas',
              icon: const Icon(Icons.loop_rounded, size: 15, color: _corTrimestre),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              onPressed: () => context.push('/alinhamento/ciclos'),
            ),
          ],
        ),
      ),
    );
  }

  /// Posições verticais (centros) das categorias da Estratégia e dos itens de cada uma.
  /// Só a Odisseia de BU/produto lista os itens no mapa; o planejamento desce o que a lista ocupar.
  _Estrategia _layoutEstrategia(int? ano, int? q) {
    if (!_bu || ano == null || q == null || !_estrategiaAberta) {
      return const _Estrategia([40, 82, 124], [[], [], []], 0);
    }
    final temas = ref.watch(_ano(ano)).valueOrNull?.m('temasTrimestres') ?? const {};
    final categorias = <double>[];
    final itens = <List<(double, String)>>[];
    var topo = 24.0;
    for (final (tipo, _) in kOdisseiaAlvos) {
      final lista = odisseiaAlvos(temas, tipo, q + 1);
      final linhas = lista.isEmpty ? 1 : lista.length;
      categorias.add(topo + linhas * 19);
      itens.add([for (final (i, texto) in lista.indexed) (topo + i * 38 + 19, texto)]);
      topo += linhas * 38 + 10;
    }
    // 168 é onde começa a primeira semana quando nada é empurrado.
    return _Estrategia(categorias, itens, topo > 152 ? topo - 152 : 0);
  }

  /// Edita os objetivos, metas ou projetos de um trimestre (um por linha).
  Future<void> _editarAlvos(int ano, int q, String tipo, String rotulo) async {
    final temas = ref.read(_ano(ano)).valueOrNull?.m('temasTrimestres') ?? const {};
    final ctrl = TextEditingController(text: odisseiaAlvos(temas, tipo, q + 1).join('\n'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('$rotulo · ${q + 1}º Trimestre ($ano)', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 520,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            minLines: 4,
            maxLines: 10,
            style: alnText(14),
            decoration: const InputDecoration(labelText: 'Um por linha (até 6)', alignLabelWithHint: true),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    );
    final linhas = [for (final l in ctrl.text.split('\n')) if (l.trim().isNotEmpty) l.trim()].take(6).toList();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    ctrl.dispose();
    if (ok != true || !mounted) return;
    try {
      await _salvar('salvarEstrategiaTrimestre', {'ano': ano, 'trimestre': q + 1, tipo: linhas});
      ref.invalidate(_ano(ano));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar. Tente novamente.')),
        );
      }
    }
  }

  List<Widget> _quarterDetailNodes(int ano, int q, _Estrategia estrategia) {
    final baseMes = q * 3;
    final temasMap =
        ref.watch(_ano(ano)).valueOrNull?.m('temasTrimestres') ?? const {};

    return [
      _mapNode(
        left: 1125,
        top: 66,
        width: 170,
        label: 'Estratégia 🎯',
        color: _corTrimestre,
        badge: _estrategiaAberta ? '−' : '3',
        onTap: () => setState(() => _estrategiaAberta = !_estrategiaAberta),
      ),
      if (_estrategiaAberta && _bu)
        for (final (i, (tipo, rotulo)) in kOdisseiaAlvos.indexed) ...[
          _mapNode(
            left: 1340,
            top: estrategia.categorias[i] - 16,
            width: 210,
            label: estrategia.itens[i].isEmpty ? '$rotulo (adicionar)' : rotulo,
            color: _corTrimestre,
            onTap: () => _editarAlvos(ano, q, tipo, rotulo),
          ),
          for (final (y, texto) in estrategia.itens[i])
            _mapNode(
              left: 1600,
              top: y - 17,
              width: 420,
              height: 34,
              label: texto,
              color: _corTrimestre,
              onTap: () => _editarAlvos(ano, q, tipo, rotulo),
            ),
        ],
      if (_estrategiaAberta && !_bu) ...[
        _mapNode(
          left: 1340,
          top: 24,
          width: 210,
          label: 'Objetivos 🎯',
          color: _corTrimestre,
          onTap: () => context.push('/alinhamento/horizontes'),
        ),
        _mapNode(
          left: 1340,
          top: 66,
          width: 210,
          label: 'Metas 🎯 (Alvo Trimestral)',
          color: _corTrimestre,
          onTap: () => _abrirAlvosTrimestraisMetas(ano, q),
        ),
        _mapNode(
          left: 1340,
          top: 108,
          width: 210,
          label: 'Projetos Alvo 📝',
          color: _corTrimestre,
          onTap: () => context.push('/alinhamento/projetos'),
        ),
      ],
      _mapNode(
        left: 1125,
        top: 390 + estrategia.desce,
        width: 170,
        label: 'Planejamento 🗓️',
        color: _corMes,
        badge: _planejamentoAberto ? '−' : '3',
        onTap: () => setState(() => _planejamentoAberto = !_planejamentoAberto),
      ),
      if (_planejamentoAberto)
        for (var m = 0; m < 3; m++) ...[
          () {
            final mesNum = baseMes + m + 1;
            final mesNome = _mesesNomes[baseMes + m];
            final mesTema = '${temasMap['mes_${mesNum}_tema'] ?? ''}'.trim();
            return _mapNode(
              left: 1340,
              top: 220 + m * 170 + estrategia.desce,
              width: 270,
              label: mesTema.isNotEmpty ? '$mesNome: $mesTema' : mesNome,
              color: _corMes,
              onTap: () => _editarMes(ano, mesNum, mesNome),
            );
          }(),
          for (var w = 0; w < 4; w++)
            () {
              final semTrimestre = m * 4 + w + 1;
              final semGlobal = q * 12 + semTrimestre;
              final baseLabel = w == 3
                  ? 'Semana $semTrimestre: Revisão Mensal'
                  : 'Semana $semTrimestre';
              final alvoSem =
                  '${temasMap['sem_${semGlobal}_alvo'] ?? ''}'.trim();
              return _mapNode(
                left: 1655,
                top: 168 + m * 170 + w * 36 + estrategia.desce,
                width: 340,
                label: alvoSem.isNotEmpty ? '$baseLabel — $alvoSem' : baseLabel,
                color: _corSemana,
                onTap: () => _editarSemana(ano, semGlobal, baseLabel),
              );
            }(),
        ],
    ];
  }

  Widget _mapNode({
    required double left,
    required double top,
    required double width,
    double height = 32,
    required String label,
    required Color color,
    String? badge,
    required VoidCallback onTap,
  }) {
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(11.5, weight: FontWeight.w700),
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge,
                    style: alnText(10, weight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Layout da Estratégia: centro de cada categoria, seus itens (centro, texto) e quanto o planejamento desce.
class _Estrategia {
  final List<double> categorias;
  final List<List<(double, String)>> itens;
  final double desce;
  const _Estrategia(this.categorias, this.itens, this.desce);
}

class _UnifiedOdisseiaPainter extends CustomPainter {
  final List<double> categorias;
  final List<List<(double, String)>> itens;
  final double desce;
  final int? anoIndex;
  final int? trimestreIndex;
  final bool estrategiaAberta;
  final bool planejamentoAberto;

  _UnifiedOdisseiaPainter({
    required this.anoIndex,
    required this.trimestreIndex,
    required this.estrategiaAberta,
    required this.planejamentoAberto,
    required this.categorias,
    required this.itens,
    required this.desce,
  });

  void _curve(Canvas c, Offset a, Offset b, Color color, [double w = 1.8]) {
    final midX = (a.dx + b.dx) / 2;
    final p = Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(midX, a.dy, midX, b.dy, b.dx, b.dy);
    c.drawPath(
      p,
      Paint()
        ..color = color.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    const rootOut = Offset(194, 248);
    // Horizontes
    _curve(canvas, rootOut, const Offset(250, 119), _corHorizonte);
    if (anoIndex == null) {
      for (var i = 0; i < 3; i++) {
        _curve(
          canvas,
          const Offset(510, 119),
          Offset(565, 65 + i * 56.0),
          _corHorizonte,
        );
      }
    }

    // 5 Anos
    for (var i = 0; i < 5; i++) {
      _curve(canvas, rootOut, Offset(250, 230 + i * 52.0), _corAno);
    }

    // Ano -> 4 Trimestres
    if (anoIndex != null) {
      final anoOut = Offset(645, 230 + anoIndex! * 52.0);
      for (var q = 0; q < 4; q++) {
        _curve(canvas, anoOut, Offset(690, 185 + q * 68.0), _corTrimestre, 2.0);
      }

      // Trimestre -> Estratégia & Planejamento
      if (trimestreIndex != null) {
        final triOut = Offset(1080, 185 + trimestreIndex! * 68.0);
        _curve(canvas, triOut, const Offset(1125, 82), _corTrimestre, 2.0);
        _curve(canvas, triOut, Offset(1125, 406 + desce), _corMes, 2.0);

        if (estrategiaAberta) {
          const estOut = Offset(1295, 82);
          for (var i = 0; i < 3; i++) {
            _curve(canvas, estOut, Offset(1340, categorias[i]), _corTrimestre);
            for (final (y, _) in itens[i]) {
              _curve(canvas, Offset(1550, categorias[i]), Offset(1600, y), _corTrimestre);
            }
          }
        }

        if (planejamentoAberto) {
          final planOut = Offset(1295, 406 + desce);
          for (var m = 0; m < 3; m++) {
            final mesIn = Offset(1340, 236 + m * 170.0 + desce);
            final mesOut = Offset(1610, 236 + m * 170.0 + desce);
            _curve(canvas, planOut, mesIn, _corMes);
            for (var w = 0; w < 4; w++) {
              _curve(
                canvas,
                mesOut,
                Offset(1655, 184 + m * 170.0 + w * 36.0 + desce),
                _corSemana,
              );
            }
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _UnifiedOdisseiaPainter oldDelegate) =>
      oldDelegate.anoIndex != anoIndex ||
      oldDelegate.trimestreIndex != trimestreIndex ||
      oldDelegate.estrategiaAberta != estrategiaAberta ||
      oldDelegate.planejamentoAberto != planejamentoAberto ||
      oldDelegate.desce != desce ||
      !listEquals(oldDelegate.categorias, categorias) ||
      oldDelegate.itens.expand((l) => l).join() != itens.expand((l) => l).join();
}
