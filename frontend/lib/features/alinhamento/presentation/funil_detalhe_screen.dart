import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';
import '../data/alinhamento_repository.dart';
import '../data/funil_vendas.dart';
import '../data/funil_vendas_ai.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'funil_vendas_screen.dart';
import 'imob_ai_io_dialogs.dart';
import 'infra_workspace_config.dart';

/// Um funil (ou estratégia própria). As mudanças são salvas sozinhas.
class FunilDetalheScreen extends ConsumerWidget {
  final String id;
  final InfraWorkspaceConfig? infra;
  const FunilDetalheScreen({super.key, required this.id, this.infra});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      navIndex: infra == null ? AlnBottomNav.operacao : AlnBottomNav.infraIa,
      body: ref.watch(funisProvider).when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (_, _) => Center(
              child: TextButton(onPressed: () => ref.invalidate(funisProvider), child: const Text('Não carregou. Tentar de novo')),
            ),
            data: (todos) {
              final f = todos.where((f) => f.id == id).firstOrNull;
              if (f == null) return Center(child: Text('Funil não encontrado.', style: alnText(13, color: kAlnTextSec)));
              return _Editor(key: ValueKey(id), funil: f, outros: [for (final o in todos) if (!o.modelo && o.id != id) o], infra: infra);
            },
          ),
    );
  }
}

class _Editor extends ConsumerStatefulWidget {
  final Funil funil;
  final List<Funil> outros;
  final InfraWorkspaceConfig? infra;
  const _Editor({super.key, required this.funil, required this.outros, this.infra});

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final Funil f = widget.funil;
  // Guardados no initState porque o salvamento final acontece no dispose.
  late final ConvexClient _client;
  late final ProviderContainer _container;
  Timer? _espera;
  Future<void> _fila = Future.value();
  bool _falhou = false;
  bool _gerando = false;

  /// Muda quando o conteúdo é trocado por fora (importação), para os campos se redesenharem.
  int _versao = 0;

  String get _base => widget.infra == null ? kFunilEmpresaRota : '${widget.infra!.basePath}/funil-de-vendas';

  @override
  void initState() {
    super.initState();
    _client = ref.read(convexClientProvider);
    _container = ProviderScope.containerOf(context, listen: false);
  }

  @override
  void dispose() {
    if (_espera?.isActive ?? false) {
      _espera!.cancel();
      _gravar();
    }
    super.dispose();
  }

  void _mudou([VoidCallback? fn]) {
    setState(() => fn?.call());
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 900), _gravar);
  }

  /// Salva em fila, para uma gravação antiga não chegar depois da nova.
  Future<void> _gravar() => _fila = _fila.then((_) async {
        try {
          await salvarFunil(_client, f);
          _container.invalidate(funisProvider);
          if (mounted && _falhou) setState(() => _falhou = false);
        } catch (_) {
          if (mounted) setState(() => _falhou = true);
        }
      });

  void _aviso(String texto, {bool erro = false}) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(backgroundColor: erro ? Colors.redAccent : null, content: Text(texto)));

  double? _ler(String v) {
    final t = v.trim();
    return t.isEmpty ? null : double.tryParse(t.replaceAll('.', '').replaceAll(',', '.'));
  }

  String _escrever(double? v) => v == null ? '' : '$v'.replaceAll(RegExp(r'\.0$'), '').replaceAll('.', ',');

  Widget _campo(String chave, String rotulo, String valor, ValueChanged<String> onChanged, {double? largura, bool numero = false, int linhas = 1}) {
    final campo = TextFormField(
      key: ValueKey('$chave-$_versao'),
      initialValue: valor,
      style: alnText(13.5),
      minLines: linhas,
      maxLines: linhas == 1 ? 1 : linhas + 5,
      keyboardType: numero ? const TextInputType.numberWithOptions(decimal: true, signed: true) : null,
      decoration: InputDecoration(labelText: rotulo, isDense: true, alignLabelWithHint: true),
      onChanged: (v) => _mudou(() => onChanged(v)),
    );
    return largura == null ? campo : SizedBox(width: largura, child: campo);
  }

  Widget _caixa(String titulo, List<Widget> filhos) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: kAlnBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (titulo.isNotEmpty) ...[
            Text(titulo, style: alnText(14, weight: FontWeight.w900)),
            const SizedBox(height: 12),
          ],
          ...filhos,
        ]),
      );

  // ── Ações ──

  Future<void> _escolherData() async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(f.dataD) ?? DateTime.now().add(const Duration(days: 14)),
      firstDate: DateTime(2025),
      lastDate: DateTime(2035),
    );
    if (d != null && mounted) _mudou(() => f.dataD = d.toIso8601String().substring(0, 10));
  }

  Future<void> _prompt() async {
    final cfg = InfraWorkspaceConfig.byKey(f.infra);
    await showImobPrompt(
      context,
      title: 'Melhorar "${f.nome}" com IA',
      prompt: promptFunil(f, infraNome: cfg == null ? null : infraDisplayName(ref, cfg), setor: cfg?.sector),
      onImport: _importar,
    );
  }

  Future<void> _importar() async {
    final r = await showImobImport<FunilImport>(
      context,
      title: 'Importar funil',
      parse: FunilImport.fromAiText,
      counts: (v) => v.contagem(),
    );
    if (r == null || !mounted) return;
    _mudou(() {
      aplicarImportacao(f, r.$1, substituir: r.$2);
      _versao++;
    });
  }

  Future<void> _gerarTarefas() async {
    if (f.dataD.isEmpty) return _aviso('Defina o dia D antes de gerar as tarefas.');
    final pendentes = [for (final e in f.etapas) if (!e.tarefa) e];
    if (pendentes.isEmpty) return _aviso('Todas as etapas já têm tarefa.');
    final cfg = InfraWorkspaceConfig.byKey(f.infra);
    final repo = ref.read(alinhamentoRepositoryProvider);
    setState(() => _gerando = true);
    var criadas = 0;
    try {
      for (final e in pendentes) {
        final primeiro = e.checklist.where((c) => !c.ok).firstOrNull;
        await repo.criarTarefa({
          'titulo': '${e.nome} · ${f.nome}',
          'vital': true,
          'tipoTarefa': 'operacional',
          'statusTarefa': 'a_fazer',
          'dataPrevista': f.dataDa(e)!.toIso8601String().substring(0, 10),
          'primeiroPasso': ?primeiro?.t,
          'notaRapida': ?cfg?.taskTag,
        });
        e.tarefa = true;
        criadas++;
      }
      if (mounted) _aviso('$criadas tarefas criadas${cfg == null ? '' : ' nas Tarefas de ${infraDisplayName(ref, cfg)}'}.');
    } catch (e) {
      if (mounted) _aviso('Parou depois de $criadas tarefas: ${'$e'.replaceFirst('Exception: ', '')}', erro: true);
    }
    _container.invalidate(tarefasVitaisProvider);
    if (mounted) {
      setState(() => _gerando = false);
      _mudou();
    } else {
      await _gravar();
    }
  }

  /// Cria outro funil a partir deste e abre.
  Future<void> _criarCopia(Funil novo, String aviso, {bool abrir = true}) async {
    try {
      final id = await salvarFunil(_client, novo);
      _container.invalidate(funisProvider);
      if (!mounted) return;
      _aviso(aviso);
      if (abrir) context.go('$_base/$id');
    } catch (e) {
      if (mounted) _aviso('$e'.replaceFirst('Exception: ', ''), erro: true);
    }
  }

  Future<void> _excluir() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Excluir "${f.nome}"?', style: alnText(16, weight: FontWeight.w800)),
        content: Text('Não dá para desfazer. As tarefas já geradas continuam.', style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Excluir')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _espera?.cancel();
    try {
      await _fila;
      await _client.mutation('alinhamento:deleteFunil', {'id': f.id});
      _container.invalidate(funisProvider);
      if (mounted) context.go(f.modelo ? '$kFunilEmpresaRota/estrategias' : _base);
    } catch (e) {
      if (mounted) _aviso('$e'.replaceFirst('Exception: ', ''), erro: true);
    }
  }

  // ── Tela ──

  @override
  Widget build(BuildContext context) {
    final metas = f.metas();
    final gargalo = f.modelo ? null : f.gargalo;
    final cor = estrategiaPorKey(f.estrategia)?.cor ?? kAlnPrimary;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _topo(cor),
            if (!f.modelo) _metaReversa(metas),
            if (gargalo != null) _bannerGargalo(gargalo),
            for (var i = 0; i < f.etapas.length; i++) ...[
              if (i > 0) _ligacao(i, gargalo == i),
              _etapa(i, metas[i], cor, gargalo == i),
            ],
            const SizedBox(height: 10),
            Center(
              child: OutlinedButton.icon(
                onPressed: f.etapas.length >= 30 ? null : () => _mudou(() => f.etapas.add(FunilEtapa(nome: 'Nova etapa'))),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Adicionar etapa'),
              ),
            ),
            const SizedBox(height: 16),
            if (!f.modelo) ...[
              if (f.dataD.isNotEmpty) _cronograma(),
              _aprendizado(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _topo(Color cor) {
    final estrategia = estrategiaPorKey(f.estrategia);
    return _caixa('', [
      Row(children: [
        IconButton(
          onPressed: () => context.go(f.modelo ? '$kFunilEmpresaRota/estrategias' : _base),
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Voltar',
        ),
        Icon(estrategia?.icon ?? Icons.filter_alt_rounded, color: cor),
        const SizedBox(width: 8),
        Expanded(child: _campo('nome', f.modelo ? 'Estratégia' : 'Funil · ${estrategia?.nome ?? 'Personalizada'}', f.nome, (v) => f.nome = v)),
        if (_falhou)
          TextButton(onPressed: _gravar, child: Text('Não salvou. Tentar de novo', style: alnText(12, color: Colors.redAccent))),
      ]),
      const SizedBox(height: 10),
      _campo('descricao', 'A estratégia em poucas palavras', f.descricao, (v) => f.descricao = v, linhas: 2),
      const SizedBox(height: 12),
      if (!f.modelo)
        Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 230,
            child: DropdownButtonFormField<String>(
              initialValue: InfraWorkspaceConfig.byKey(f.infra) == null ? '' : f.infra,
              isExpanded: true,
              dropdownColor: kAlnSurface,
              style: alnText(13.5),
              decoration: const InputDecoration(labelText: 'Infraestrutura', isDense: true),
              items: [
                const DropdownMenuItem(value: '', child: Text('Nenhuma')),
                for (final c in InfraWorkspaceConfig.generated) DropdownMenuItem(value: c.key, child: Text(infraDisplayName(ref, c))),
              ],
              onChanged: (v) => _mudou(() => f.infra = v ?? ''),
            ),
          ),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [for (final s in kFunilStatus.entries) ButtonSegment(value: s.key, label: Text(s.value))],
            selected: {f.status},
            onSelectionChanged: (s) => _mudou(() => f.status = s.first),
          ),
          OutlinedButton.icon(
            onPressed: _escolherData,
            icon: const Icon(Icons.event_rounded, size: 18),
            label: Text(f.dataD.isEmpty ? 'Definir dia D' : 'Dia D: ${dataLonga(DateTime.parse(f.dataD))}'),
          ),
        ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: kImobAiColor, foregroundColor: Colors.black),
          onPressed: _prompt,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: const Text('Gerar prompt de IA'),
        ),
        if (!f.modelo) ...[
          FilledButton.icon(
            onPressed: _gerando ? null : _gerarTarefas,
            icon: const Icon(Icons.task_alt_rounded, size: 18),
            label: Text(_gerando ? 'Gerando…' : 'Gerar tarefas'),
          ),
          OutlinedButton(
            onPressed: () {
              _mudou(() => f.status = 'encerrado');
              _criarCopia(f.copia(nome: '${f.nome} (nova edição)')..proximoId = f.proximoId, 'Nova edição criada; a anterior ficou encerrada.');
            },
            child: const Text('Rodar de novo'),
          ),
          OutlinedButton(
            onPressed: () => _criarCopia(f.copia(nome: '${f.nome} (cópia)', infra: ''), 'Cópia criada. Escolha a infraestrutura.'),
            child: const Text('Duplicar'),
          ),
          OutlinedButton(
            onPressed: () => _criarCopia(f.copia(nome: f.nome, kind: 'modelo'), 'Salvo em Minhas estratégias.', abrir: false),
            child: const Text('Salvar como estratégia'),
          ),
        ],
        TextButton(onPressed: _excluir, child: Text('Excluir', style: alnText(13, color: Colors.redAccent))),
      ]),
    ]);
  }

  Widget _metaReversa(List<double?> metas) {
    final iLead = f.etapas.indexWhere((e) => e.lead);
    final leads = iLead < 0 ? null : metas[iLead];
    String por(double total, double? n) => total > 0 && n != null && n > 0 ? funilDinheiro(total / n) : '—';
    String roas(double receita, double gasto) => gasto > 0 ? '${(receita / gasto).toStringAsFixed(1).replaceAll('.', ',')}x' : '—';
    return _caixa('Meta reversa', [
      Text('Diga quantas vendas quer: cada etapa mostra quanto precisa entrar.', style: alnText(12, color: kAlnTextSec)),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [
        _campo('vendas', 'Vendas desejadas', f.vendas == 0 ? '' : _escrever(f.vendas), (v) => f.vendas = _ler(v) ?? 0, largura: 150, numero: true),
        _campo('ticket', 'Ticket (R\$)', f.ticket == 0 ? '' : _escrever(f.ticket), (v) => f.ticket = _ler(v) ?? 0, largura: 150, numero: true),
        _campo('inv', 'Investimento previsto (R\$)', f.investimento == 0 ? '' : _escrever(f.investimento), (v) => f.investimento = _ler(v) ?? 0,
            largura: 200, numero: true),
        _campo('invReal', 'Investido de fato (R\$)', f.investimentoReal == 0 ? '' : _escrever(f.investimentoReal),
            (v) => f.investimentoReal = _ler(v) ?? 0,
            largura: 200, numero: true),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: [
        FunilIndicador('Receita (real / meta)', '${funilDinheiro(f.receitaReal)} / ${funilDinheiro(f.receitaMeta)}'),
        FunilIndicador('Custo por lead previsto', por(f.investimento, leads)),
        FunilIndicador('CAC (real / previsto)', '${por(f.investimentoReal, f.vendasReais)} / ${por(f.investimento, f.vendas)}'),
        FunilIndicador('ROAS (real / previsto)', '${roas(f.receitaReal, f.investimentoReal)} / ${roas(f.receitaMeta, f.investimento)}'),
      ]),
    ]);
  }

  Widget _bannerGargalo(int i) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
        ),
        child: Text(
          'Gargalo em "${f.etapas[i].nome}": converteu ${f.conversaoReal(i)!.toStringAsFixed(1).replaceAll('.', ',')}% '
          'e o esperado era ${_escrever(f.etapas[i].taxa)}%. Ataque esta passagem primeiro.',
          style: alnText(13, weight: FontWeight.w700),
        ),
      );

  Widget _ligacao(int i, bool ruim) {
    final real = f.conversaoReal(i);
    final taxa = f.etapas[i].taxa;
    final texto = [
      if (f.etapas[i].fixa == null && taxa != null) '${_escrever(taxa)}% esperado',
      if (real != null) 'real ${real.toStringAsFixed(1).replaceAll('.', ',')}%',
    ].join(' · ');
    final cor = ruim
        ? Colors.redAccent
        : real != null && taxa != null && real >= taxa
            ? const Color(0xFF10B981)
            : kAlnTextSec;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.keyboard_double_arrow_down_rounded, size: 16, color: cor),
        if (texto.isNotEmpty) ...[const SizedBox(width: 6), Text(texto, style: alnText(11.5, weight: FontWeight.w700, color: cor))],
      ]),
    );
  }

  Widget _etapa(int i, double? meta, Color cor, bool ruim) {
    final e = f.etapas[i];
    final feitos = e.checklist.where((c) => c.ok).length;
    final largura = (1 - i * 0.05).clamp(0.7, 1.0);
    final data = f.dataDa(e);
    return LayoutBuilder(
      builder: (context, c) => Center(
        child: Container(
          // Estreita como um funil; no celular usa a largura toda.
          width: c.maxWidth < 600 ? c.maxWidth : c.maxWidth * largura,
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ruim ? Colors.redAccent : cor.withValues(alpha: 0.45)),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              key: PageStorageKey(e.id),
              shape: const Border(),
              collapsedShape: const Border(),
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: cor.withValues(alpha: 0.2),
                child: Text('${i + 1}', style: alnText(12, weight: FontWeight.w900, color: cor)),
              ),
              title: Text(e.nome, style: alnText(14.5, weight: FontWeight.w800)),
              subtitle: Text(
                [
                  if (!f.modelo && meta != null) 'Meta ${meta.round()} ${e.medida}' else if (e.medida.isNotEmpty) e.medida,
                  if (!f.modelo && e.real != null) 'real ${_escrever(e.real)}',
                  if (e.checklist.isNotEmpty) '$feitos/${e.checklist.length} feitos',
                  if (data != null) dataLonga(data),
                ].join(' · '),
                style: alnText(11.5, color: kAlnTextSec),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(spacing: 10, runSpacing: 10, children: [
                  _campo('${e.id}-nome', 'Nome da etapa', e.nome, (v) => e.nome = v, largura: 260),
                  _campo('${e.id}-medida', 'O que se conta', e.medida, (v) => e.medida = v, largura: 180),
                  if (!f.modelo)
                    _campo('${e.id}-real', 'Número real', _escrever(e.real), (v) => e.real = _ler(v), largura: 130, numero: true),
                  if (e.fixa == null)
                    _campo('${e.id}-taxa', 'Taxa esperada (%)', _escrever(e.taxa), (v) => e.taxa = _ler(v)?.clamp(0, 100).toDouble(),
                        largura: 140, numero: true),
                  _campo('${e.id}-fixa', 'Quantidade fixa', _escrever(e.fixa), (v) => e.fixa = _ler(v), largura: 140, numero: true),
                  _campo('${e.id}-dias', 'Dias do dia D (-10, 2)', '${e.dias}',
                      (v) => e.dias = (int.tryParse(v.trim().replaceAll('+', '')) ?? 0).clamp(-365, 365),
                      largura: 170, numero: true),
                ]),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  FilterChip(
                    label: const Text('Aqui entra a venda'),
                    selected: e.venda,
                    onSelected: (v) => _mudou(() {
                      for (final o in f.etapas) {
                        o.venda = false;
                      }
                      e.venda = v;
                    }),
                  ),
                  FilterChip(
                    label: const Text('Aqui capta o lead'),
                    selected: e.lead,
                    onSelected: (v) => _mudou(() {
                      for (final o in f.etapas) {
                        o.lead = false;
                      }
                      e.lead = v;
                    }),
                  ),
                ]),
                const SizedBox(height: 8),
                for (final item in e.checklist)
                  Row(key: ObjectKey(item), children: [
                    Checkbox(value: item.ok, onChanged: (v) => _mudou(() => item.ok = v ?? false)),
                    Expanded(
                      child: TextFormField(
                        initialValue: item.t,
                        style: alnText(13),
                        decoration: const InputDecoration(isDense: true, border: InputBorder.none, hintText: 'O que fazer'),
                        onChanged: (v) => _mudou(() => item.t = v),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _mudou(() => e.checklist.remove(item)),
                      icon: const Icon(Icons.close_rounded, size: 16),
                      tooltip: 'Remover item',
                    ),
                  ]),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: e.checklist.length >= 20 ? null : () => _mudou(() => e.checklist.add(FunilItem(''))),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Item'),
                  ),
                ),
                _campo('${e.id}-link', 'Link (página, grupo, anúncio…)', e.link, (v) => e.link = v),
                const SizedBox(height: 10),
                _campo('${e.id}-notas', 'Copy, roteiro e anotações', e.notas, (v) => e.notas = v, linhas: 3),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  IconButton(
                    onPressed: i == 0 ? null : () => _mudou(() => f.etapas.insert(i - 1, f.etapas.removeAt(i))),
                    icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                    tooltip: 'Subir',
                  ),
                  IconButton(
                    onPressed: i == f.etapas.length - 1 ? null : () => _mudou(() => f.etapas.insert(i + 1, f.etapas.removeAt(i))),
                    icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                    tooltip: 'Descer',
                  ),
                  IconButton(
                    onPressed: () => _mudou(() => f.etapas.removeAt(i)),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                    tooltip: 'Remover etapa',
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cronograma() {
    final ordem = [...f.etapas]..sort((a, b) => a.dias.compareTo(b.dias));
    return _caixa('Cronograma', [
      for (final e in ordem)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            SizedBox(width: 56, child: Text('D${e.dias >= 0 ? '+' : ''}${e.dias}', style: alnText(12, weight: FontWeight.w800))),
            SizedBox(width: 92, child: Text(dataLonga(f.dataDa(e)!), style: alnText(12, color: kAlnTextSec))),
            Expanded(child: Text(e.nome, style: alnText(12.5))),
            if (e.tarefa) const Icon(Icons.task_alt_rounded, size: 16, color: Color(0xFF10B981)),
          ]),
        ),
    ]);
  }

  Widget _aprendizado() {
    final proximo = widget.outros.any((o) => o.id == f.proximoId) ? f.proximoId : '';
    return _caixa('Depois do ciclo', [
      _campo('funcionou', 'O que funcionou', f.funcionou, (v) => f.funcionou = v, linhas: 2),
      const SizedBox(height: 10),
      _campo('mudar', 'O que mudar na próxima', f.mudar, (v) => f.mudar = v, linhas: 2),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: proximo,
            isExpanded: true,
            dropdownColor: kAlnSurface,
            style: alnText(13.5),
            decoration: const InputDecoration(labelText: 'Depois deste funil → (ex.: Renovação)', isDense: true),
            items: [
              const DropdownMenuItem(value: '', child: Text('Nada definido')),
              for (final o in widget.outros) DropdownMenuItem(value: o.id, child: Text(o.nome, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => _mudou(() => f.proximoId = v ?? ''),
          ),
        ),
        if (proximo.isNotEmpty)
          IconButton(
            // Pela Empresa: o próximo funil pode ser de outra infra.
            onPressed: () => context.go('$kFunilEmpresaRota/$proximo'),
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            tooltip: 'Abrir',
          ),
      ]),
    ]);
  }
}
