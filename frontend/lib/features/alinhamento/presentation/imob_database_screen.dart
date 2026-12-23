import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../data/imob_database.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'clientes_cadastro.dart';
import 'imob_database_dialogs.dart';
import 'infra_workspace_config.dart';

const _kOpenWidth = 44.0;
const _kRowHeight = 40.0;
const _kAutoRefresh = Duration(seconds: 15);

double _width(ImobDbColumn c) => switch (c.type) {
      'bool' => 110,
      'int' || 'number' || 'month' || 'color' => 130,
      'money' || 'date' || 'select' => 150,
      'longtext' || 'urls' || 'json' || 'url' => 280,
      _ => 210,
    };

IconData _typeIcon(String type) => switch (type) {
      'int' || 'number' => Icons.tag_rounded,
      'money' => Icons.attach_money_rounded,
      'date' || 'datetime' || 'month' => Icons.calendar_today_rounded,
      'bool' => Icons.check_box_outlined,
      'select' => Icons.arrow_drop_down_circle_outlined,
      'relation' => Icons.north_east_rounded,
      'url' || 'urls' => Icons.link_rounded,
      'color' => Icons.palette_outlined,
      'json' => Icons.data_object_rounded,
      _ => Icons.notes_rounded,
    };

/// Triforce › Infraestruturas de IA › ImobGrowth › Banco de dados › `<tabela>`.
///
/// Grade no estilo Notion. A tela é genérica: colunas, opções e permissões vêm do servidor.
class ImobDatabaseScreen extends ConsumerStatefulWidget {
  final String table;
  const ImobDatabaseScreen({super.key, required this.table});

  @override
  ConsumerState<ImobDatabaseScreen> createState() => _ImobDatabaseScreenState();
}

class _ImobDatabaseScreenState extends ConsumerState<ImobDatabaseScreen> {
  /// Também alimenta o painel lateral, que fica em outra rota.
  final _data = ValueNotifier<ImobDbPage?>(null);
  final _horizontal = ScrollController();
  final _searchField = TextEditingController();
  Timer? _debounce;
  Map<String, int> _counts = const {};
  Object? _error;
  bool _loading = true;
  String? _sort;
  bool _desc = false;
  int _page = 0;
  int _request = 0;
  Timer? _autoRefresh;
  late final AppLifecycleListener _lifecycle;

  ImobDatabaseRepository get _repo => ref.read(imobDatabaseRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
    _autoRefresh = Timer.periodic(_kAutoRefresh, (_) => _refresh());
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  /// Atualização automática. Sem checar `ModalRoute.isCurrent`: o painel lateral aberto também precisa atualizar.
  void _refresh() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) return;
    if (!mounted || _loading || (_debounce?.isActive ?? false)) return;
    _load(silent: true);
  }

  @override
  void dispose() {
    _autoRefresh?.cancel();
    _lifecycle.dispose();
    _debounce?.cancel();
    _data.dispose();
    _horizontal.dispose();
    _searchField.dispose();
    super.dispose();
  }

  /// [silent]: sem barra de progresso e, se falhar, mantém o que está na tela.
  Future<void> _load({bool silent = false}) async {
    final request = ++_request;
    if (!silent) setState(() => _loading = true);
    try {
      final data = await _repo.rows(widget.table, search: _searchField.text, sort: _sort, desc: _desc, page: _page);
      if (!mounted || request != _request) return;
      // Excluiu a última linha da página: volta uma.
      if (data.rows.isEmpty && _page > 0) {
        _page--;
        return _load(silent: silent);
      }
      _data.value = data;
      setState(() {
        _error = null;
        _loading = false;
      });
      _loadCounts();
    } catch (e) {
      if (!mounted || request != _request || silent) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadCounts() async {
    try {
      final counts = await _repo.counts();
      if (mounted) setState(() => _counts = counts);
    } catch (_) {
      // Os totais das abas são só apoio; a grade já mostra o erro principal.
    }
  }

  void _snack(Object message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$message'.replaceFirst('Exception: ', ''))),
    );
  }

  Future<bool> _save(String id, ImobDbColumn column, Object? value) async {
    try {
      await _repo.save(widget.table, {column.key: value}, id: id);
      await _load();
      return true;
    } catch (e) {
      _snack(e);
      return false;
    }
  }

  Future<void> _edit(BuildContext ctx, ImobDbRow row, int index) async {
    final data = _data.value;
    if (data == null) return;
    final column = data.columns[index];
    final value = row.cells[index];
    if (!column.editable || row.locked) {
      await showImobDbValue(ctx, column, _display(column, value));
      return;
    }
    if (column.type == 'bool') {
      await _save(row.id, column, value != true);
      return;
    }
    // O imóvel de um lead só pode ser do mesmo cliente.
    final tenant = data.columns.indexWhere((c) => c.key == 'tenant_id');
    final result = await showImobDbEditor(ctx, column, value, group: tenant < 0 ? null : '${row.cells[tenant]}');
    if (result == null || '${result.value ?? ''}' == '${value ?? ''}') return;
    await _save(row.id, column, result.value);
  }

  Future<void> _create() async {
    final data = _data.value;
    if (data == null) return;
    if (data.createMode == 'tenant') {
      final form = await showImobDbTenantForm(context);
      if (form == null || !mounted) return;
      try {
        await cadastrarClienteImob(
          ref,
          name: form.name,
          slug: form.slug,
          email: form.email,
          password: form.password,
          whatsapp: form.whatsapp,
          city: form.city,
          monthlyFee: form.monthlyFee,
        );
        _snack('Cliente criado.');
      } catch (e) {
        _snack(e);
      }
      await _load();
      return;
    }
    final created = await showImobDbNewRow(context, data, (values) => _repo.save(widget.table, values));
    if (created) await _load();
  }

  Future<bool> _delete(BuildContext ctx, ImobDbRow row) async {
    try {
      final preview = await _repo.deletePreview(widget.table, row.id);
      if (!ctx.mounted) return false;
      final confirm = await showImobDbDelete(ctx, preview);
      if (confirm == null) return false;
      await _repo.delete(widget.table, row.id, confirm);
      await _load();
      return true;
    } catch (e) {
      _snack(e);
      return false;
    }
  }

  void _sortBy(String key) {
    // Cresce → decresce → ordem padrão.
    if (_sort != key) {
      _sort = key;
      _desc = false;
    } else if (!_desc) {
      _desc = true;
    } else {
      _sort = null;
      _desc = false;
    }
    _page = 0;
    _load();
  }

  String _display(ImobDbColumn c, Object? v) {
    if (v == null || v == '') return '';
    switch (c.type) {
      case 'money':
        return NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$').format(v as num);
      case 'select':
      case 'relation':
        return c.optionLabel(v);
      case 'bool':
        return v == true ? 'Sim' : 'Não';
      case 'date':
        final d = DateTime.tryParse('$v');
        return d == null ? '$v' : dataLonga(d);
      case 'datetime':
        final d = DateTime.tryParse('$v')?.toLocal();
        return d == null ? '$v' : DateFormat('dd/MM/yyyy HH:mm').format(d);
      default:
        return '$v';
    }
  }

  Widget _value(ImobDbColumn c, Object? v, {bool single = true}) {
    if (c.type == 'bool') {
      return Icon(
        v == true ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
        size: 18,
        color: v == true ? InfraWorkspaceScope.of(context).accent : kAlnTextSec,
      );
    }
    final text = _display(c, v);
    if (text.isEmpty) return Text(single ? '' : 'Vazio', style: alnText(13, color: kAlnTextSec));
    if (c.type == 'select') return AlnPill(label: text, color: _pillColor('$v'));
    return Text(
      single ? text.replaceAll('\n', ' ') : text,
      maxLines: single ? 1 : 12,
      overflow: TextOverflow.ellipsis,
      style: alnText(13),
    );
  }

  Color _pillColor(String v) => switch (v) {
        'active' || 'available' || 'paid' || 'em_dia' || 'fechado' || 'answered' => const Color(0xFF34D399),
        'pending' || 'reserved' || 'em_contato' || 'visita' || 'open' || 'cortesia' => kAlnGold,
        'suspended' || 'atrasado' || 'cancelado' || 'perdido' => const Color(0xFFF87171),
        _ => const Color(0xFF60A5FA),
      };

  Widget _cell(ImobDbColumn c, {required Widget child, VoidCallback? onTap}) => InkWell(
        onTap: onTap,
        child: Container(
          width: _width(c),
          height: _kRowHeight,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: const BoxDecoration(
            border: Border(right: BorderSide(color: kAlnBorder), bottom: BorderSide(color: kAlnBorder)),
          ),
          child: child,
        ),
      );

  Widget _grid(ImobDbPage data) {
    final total = data.columns.fold<double>(_kOpenWidth, (sum, c) => sum + _width(c));
    return Scrollbar(
      controller: _horizontal,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _horizontal,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: total,
          child: Column(children: [
            Container(
              color: kAlnSurface,
              child: Row(children: [
                const SizedBox(width: _kOpenWidth, height: _kRowHeight),
                for (final c in data.columns)
                  _cell(
                    c,
                    onTap: c.type == 'json' ? null : () => _sortBy(c.key),
                    child: Row(children: [
                      Icon(_typeIcon(c.type), size: 14, color: kAlnTextSec),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(c.label,
                            overflow: TextOverflow.ellipsis,
                            style: alnText(12.5, weight: FontWeight.w700, color: kAlnTextSec)),
                      ),
                      if (_sort == c.key)
                        Icon(_desc ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded, size: 14),
                    ]),
                  ),
              ]),
            ),
            Expanded(
              child: data.rows.isEmpty
                  ? Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text('Nenhum registro.', style: alnText(13, color: kAlnTextSec)),
                      ),
                    )
                  : ListView.builder(
                      itemCount: data.rows.length,
                      itemBuilder: (context, i) {
                        final row = data.rows[i];
                        return Row(children: [
                          SizedBox(
                            width: _kOpenWidth,
                            height: _kRowHeight,
                            child: IconButton(
                              tooltip: 'Abrir',
                              iconSize: 16,
                              onPressed: () => _openRow(row),
                              icon: Icon(row.locked ? Icons.lock_outline_rounded : Icons.open_in_full_rounded,
                                  color: kAlnTextSec),
                            ),
                          ),
                          for (final (j, c) in data.columns.indexed)
                            _cell(c, onTap: () => _edit(context, row, j), child: _value(c, row.cells[j])),
                        ]);
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }

  /// Painel lateral com todas as propriedades da linha.
  Future<void> _openRow(ImobDbRow opened) {
    var last = opened;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: Colors.black54,
      pageBuilder: (dialogContext, _, __) {
        final width = MediaQuery.sizeOf(dialogContext).width;
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: kAlnSurface,
            child: SizedBox(
              width: width < 520 ? width : 520,
              height: double.infinity,
              child: SafeArea(
                child: ValueListenableBuilder<ImobDbPage?>(
                  valueListenable: _data,
                  builder: (context, data, _) {
                    if (data == null) return const SizedBox.shrink();
                    // Se a edição tirou a linha da página (busca ou ordem), mantém a última versão.
                    last = data.rows.where((r) => r.id == last.id).firstOrNull ?? last;
                    final row = last;
                    return ListView(padding: const EdgeInsets.all(20), children: [
                      Row(children: [
                        Expanded(child: Text(row.title, style: alnText(20, weight: FontWeight.w800))),
                        if (data.canDelete && !row.locked)
                          IconButton(
                            tooltip: 'Excluir',
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                            onPressed: () async {
                              final deleted = await _delete(context, row);
                              if (deleted && dialogContext.mounted) Navigator.pop(dialogContext);
                            },
                          ),
                        IconButton(
                          tooltip: 'Fechar',
                          icon: const Icon(Icons.close_rounded, color: kAlnTextSec),
                          onPressed: () => Navigator.pop(dialogContext),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      for (final (j, c) in data.columns.indexed)
                        InkWell(
                          onTap: () => _edit(context, row, j),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              SizedBox(
                                width: 150,
                                child: Row(children: [
                                  Icon(_typeIcon(c.type), size: 14, color: kAlnTextSec),
                                  const SizedBox(width: 6),
                                  Expanded(child: Text(c.label, style: alnText(12.5, color: kAlnTextSec))),
                                ]),
                              ),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: _value(c, row.cells[j], single: false),
                                ),
                              ),
                            ]),
                          ),
                        ),
                    ]);
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfg = InfraWorkspaceScope.of(context);
    final data = _data.value;
    final meta = kImobDbTables.where((t) => t.$1 == widget.table).firstOrNull;
    final pages = data == null ? 1 : (data.total / data.pageSize).ceil().clamp(1, 1 << 30);

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      mostrarAssistente: false,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(meta?.$3 ?? Icons.storage_rounded, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · ${meta?.$2 ?? ''}', style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar (atualiza sozinho a cada ${_kAutoRefresh.inSeconds} s)',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(children: [
            for (final (key, label, _) in kImobDbTables)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(_counts.containsKey(key) ? '$label  ${_counts[key]}' : label),
                  selected: key == widget.table,
                  onSelected: (_) => context.go('${cfg.basePath}/banco-de-dados/$key'),
                ),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _searchField,
                style: alnText(13),
                decoration: alnInputDecoration(hint: 'Buscar'),
                onChanged: (_) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 400), () {
                    _page = 0;
                    _load();
                  });
                },
              ),
            ),
            if (data?.createMode != null) ...[
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Novo'),
              ),
            ],
          ]),
        ),
        if (data?.note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(data!.note!, style: alnText(12, color: kAlnTextSec)),
          ),
        SizedBox(height: 2, child: _loading ? const LinearProgressIndicator() : null),
        Expanded(
          child: _error != null
              ? Center(
                  child: Text('Erro ao carregar: ${'$_error'.replaceFirst('Exception: ', '')}',
                      style: alnText(13, color: Colors.redAccent)),
                )
              : data == null
                  ? const SizedBox.shrink()
                  : _grid(data),
        ),
        if (data != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Text('${data.total} registro(s) · página ${data.page + 1} de $pages',
                  style: alnText(12, color: kAlnTextSec)),
              IconButton(
                onPressed: _page > 0
                    ? () {
                        _page--;
                        _load();
                      }
                    : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              IconButton(
                onPressed: _page + 1 < pages
                    ? () {
                        _page++;
                        _load();
                      }
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ]),
          ),
      ]),
    );
  }
}
