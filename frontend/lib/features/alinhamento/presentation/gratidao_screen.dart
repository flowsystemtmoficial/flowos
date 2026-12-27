import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/gratidao.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'widgets/gratidao_epico.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

String _api(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _data(DateTime? d) =>
    d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String _n(double? v) => v == null ? '—' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1));

void invalidarGratidao(WidgetRef ref) {
  ref.invalidate(gratidaoProvider);
  ref.invalidate(gratidaoDetalheProvider);
  ref.invalidate(diaProvider);
}

/// Novas gratidões são criadas só pelo Tri.
Future<void> novaGratidaoComTri(BuildContext context, WidgetRef ref, {String? dia}) async {
  await abrirAssistente(
    context,
    fluxo: 'gratidao',
    preset: {'dia': ?dia},
    rota: dia == null ? '/alinhamento/gratidao' : null,
  );
  invalidarGratidao(ref);
}

/// Edição de uma gratidão existente (título, ícone, categoria).
Future<void> editarGratidao(BuildContext context, WidgetRef ref, {required Gratidao g}) async {
  final titulo = TextEditingController(text: g.titulo);
  final icone = TextEditingController(text: g.icone ?? '🙏');
  final categoria = TextEditingController(text: g.categoria);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurfaceAlt,
      title: Text('Editar gratidão', style: alnText(17, weight: FontWeight.w800)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              SizedBox(
                width: 64,
                child: TextField(
                  controller: icone,
                  textAlign: TextAlign.center,
                  style: alnText(20),
                  decoration: alnInputDecoration(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: titulo,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Sou grato por…'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: categoria,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(label: 'Categoria (opcional)', hint: 'Pessoas, saúde, trabalho…'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
      ],
    ),
  );
  if (ok == true && titulo.text.trim().isNotEmpty) {
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarGratidao({
        'id': g.id,
        'titulo': titulo.text.trim(),
        'icone': icone.text.trim(),
        'categoria': categoria.text.trim(),
      });
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    invalidarGratidao(ref);
  }
  titulo.dispose();
  icone.dispose();
  categoria.dispose();
}

/// Tela do dia: marcar pelo que você foi grato hoje (conexão Dias ↔ Gratidão).
class GratidaoDiaChips extends ConsumerWidget {
  final String dia;
  final List<({String id, String titulo, String? icone, bool marcado, List<String> fotos})> gratidoes;
  const GratidaoDiaChips({super.key, required this.dia, required this.gratidoes});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final g in gratidoes)
          FilterChip(
            selected: g.marcado,
            label: Text('${g.icone ?? '🙏'} ${g.titulo}'),
            onSelected: (s) async {
              try {
                await ref.read(alinhamentoRepositoryProvider).marcarGratidaoDia(g.id, dia: dia, marcado: s);
              } catch (e) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
              }
              invalidarGratidao(ref);
            },
          ),
        ActionChip(
          avatar: const Icon(Icons.auto_awesome_rounded, size: 14),
          label: const Text('Nova gratidão (Tri)'),
          onPressed: () => novaGratidaoComTri(context, ref, dia: dia),
        ),
      ],
    );
  }
}

Widget _stat(String label, String valor, {IconData? icone, Color? cor, bool grande = false}) => Container(
  padding: EdgeInsets.all(grande ? 14 : 10),
  decoration: BoxDecoration(
    color: kAlnSurface,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: kAlnBorder),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (icone != null) ...[
        Icon(icone, size: 16, color: cor ?? kCorGratidao),
        const SizedBox(height: 6),
      ],
      Text(
        valor,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: alnText(grande ? 18 : 15, weight: FontWeight.w900, color: cor ?? Colors.white),
      ),
      const SizedBox(height: 2),
      Text(label, style: alnText(11, color: kAlnTextSec)),
    ],
  ),
);

Widget _grade(List<Widget> filhos, {required int minimo}) => LayoutBuilder(
  builder: (context, c) {
    final cols = (c.maxWidth / 150).floor().clamp(2, minimo);
    const gap = 8.0;
    final w = (c.maxWidth - gap * (cols - 1)) / cols;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [for (final f in filhos) SizedBox(width: w, child: f)],
    );
  },
);

/// Indicadores de uma gratidão (ou do diário inteiro): 4 destaques + todos os demais.
class StatsGratidaoGrade extends StatelessWidget {
  final StatsGratidao s;
  const StatsGratidaoGrade({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    final ultima = s.diasDesde == null ? '—' : (s.diasDesde == 0 ? 'Hoje' : 'há ${s.diasDesde}d');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _grade([
          _stat('Dias de gratidão', '${s.total}', icone: Icons.favorite_rounded, grande: true),
          _stat(
            'Frequência diária',
            s.frequenciaDiaria == null ? '—' : '${s.frequenciaDiaria}%',
            icone: Icons.calendar_today_rounded,
            cor: kAlnPrimary,
            grande: true,
          ),
          _stat('Última vez', ultima, icone: Icons.history_rounded, grande: true),
          _stat('Status', s.status, icone: Icons.bolt_rounded, cor: corStatusGratidao(s.status), grande: true),
        ], minimo: 4),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 4),
            iconColor: kAlnTextSec,
            collapsedIconColor: kAlnTextSec,
            title: Text('Todos os indicadores', style: alnText(12.5, color: kAlnTextSec, weight: FontWeight.w700)),
            children: [
              _grade([
                _stat('Semanas', '${s.semanas}'),
                _stat('Meses', '${s.meses}'),
                _stat('Anos', '${s.anos}'),
                _stat('Freq. semanal', '${_n(s.frequenciaSemanal)}×/sem'),
                _stat('Freq. mensal', '${_n(s.frequenciaMensal)}×/mês'),
                _stat('Freq. anual', '${_n(s.frequenciaAnual)}×/ano'),
              ], minimo: 6),
            ],
          ),
        ),
      ],
    );
  }
}

/// Diário de Gratidão: o Céu da Gratidão 🌌.
class GratidaoScreen extends ConsumerWidget {
  const GratidaoScreen({super.key});

  Future<void> _marcar(BuildContext context, WidgetRef ref, Gratidao g, bool marcado) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).marcarGratidaoDia(g.id, dia: _api(DateTime.now()), marcado: marcado);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    if (context.mounted) invalidarGratidao(ref);
  }

  Future<void> _abrir(BuildContext context, WidgetRef ref, Gratidao g) async {
    await context.push('/alinhamento/gratidao/${g.id}');
    if (context.mounted) invalidarGratidao(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.bemEstar),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🙏 Diário de Gratidão', style: alnText(18, weight: FontWeight.w800)),
      ),
      body: ref
          .watch(gratidaoProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(gratidaoProvider)),
            data: (d) {
              // Pendentes primeiro.
              final itens = [
                ...d.itens.where((g) => !d.hoje.contains(g.id)),
                ...d.itens.where((g) => d.hoje.contains(g.id)),
              ];
              return RefreshIndicator(
                color: kAlnPrimary,
                onRefresh: () async => invalidarGratidao(ref),
                child: AlnCentro(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    children: [
                      CeuGratidao(
                        itens: d.itens,
                        hoje: d.hoje,
                        sequencia: sequenciaGratidao(d.dias).atual,
                        onMarcar: (g, v) => _marcar(context, ref, g, v),
                        onAbrir: (g) => _abrir(context, ref, g),
                        onTri: () => novaGratidaoComTri(context, ref, dia: _api(DateTime.now())),
                      ),
                      FaixaReacender(
                        itens: d.itens,
                        hoje: d.hoje,
                        onAcender: (g) => _marcar(context, ref, g, true),
                        onAbrir: (g) => _abrir(context, ref, g),
                      ),
                      if (itens.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text('⭐ Minhas estrelas', style: alnText(15, weight: FontWeight.w800)),
                        const SizedBox(height: 10),
                        LayoutBuilder(
                          builder: (context, c) {
                            final largura = c.maxWidth >= 720 ? (c.maxWidth - 10) / 2 : c.maxWidth;
                            return Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                for (final g in itens)
                                  SizedBox(
                                    key: ValueKey(g.id),
                                    width: largura,
                                    child: EstrelaCard(
                                      g: g,
                                      marcada: d.hoje.contains(g.id),
                                      onMarcar: (v) => _marcar(context, ref, g, v),
                                      onAbrir: () => _abrir(context, ref, g),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                      if (d.dias.isNotEmpty) ...[const SizedBox(height: 20), RastroDeLuz(dias: d.dias)],
                      const SizedBox(height: 20),
                      Text('📖 O diário em números', style: alnText(15, weight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      StatsGratidaoGrade(s: d.geral),
                    ],
                  ),
                ),
              );
            },
          ),
    );
  }
}

/// Uma gratidão: indicadores e os dias conectados.
class GratidaoDetalheScreen extends ConsumerWidget {
  final String id;
  const GratidaoDetalheScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gratidaoDetalheProvider(id));
    final g = async.valueOrNull?.item;
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.bemEstar),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          g == null ? 'Gratidão' : '${g.icone ?? '🙏'} ${g.titulo}',
          style: alnText(17, weight: FontWeight.w800),
        ),
        actions: [
          if (g != null) ...[
            IconButton(
              tooltip: 'Editar',
              icon: const Icon(Icons.edit_rounded, color: Colors.white),
              onPressed: () => editarGratidao(context, ref, g: g),
            ),
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: () async {
                await ref.read(alinhamentoRepositoryProvider).excluirGratidao(g.id);
                invalidarGratidao(ref);
                if (context.mounted) context.pop();
              },
            ),
          ],
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(gratidaoDetalheProvider(id))),
        data: (d) => AlnCentro(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              if (d.item.categoria != null && d.item.categoria!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('#${d.item.categoria}', style: alnText(12.5, color: kAlnPrimary)),
                ),
              StatsGratidaoGrade(s: d.item.stats),
              const SizedBox(height: 4),
              Text(
                'Primeira vez: ${_data(d.item.stats.primeiraVez)} · última vez: ${_data(d.item.stats.ultimaVez)}',
                style: alnText(12, color: kAlnTextSec),
              ),
              const SizedBox(height: 20),
              AlbumGratidao(g: d.item, onMudou: () => invalidarGratidao(ref)),
              const SizedBox(height: 20),
              Text('📅 Dias (conexão)', style: alnText(15, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (d.dias.isEmpty) Text('Ainda não conectada a nenhum dia.', style: alnText(13, color: kAlnTextSec)),
              for (final x in d.dias)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: ListTile(
                    dense: true,
                    leading: const Text('🙏', style: TextStyle(fontSize: 18)),
                    title: Text(_data(x.dia), style: alnText(13.5, weight: FontWeight.w700)),
                    subtitle: x.nota == null ? null : Text(x.nota!, style: alnText(12, color: kAlnTextSec)),
                    trailing: const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
                    onTap: x.dia == null ? null : () => context.push('/alinhamento/dias/${_api(x.dia!)}'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
