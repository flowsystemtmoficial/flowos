import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/gratidao.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

const kCorGratidao = Color(0xFFF472B6);

String _api(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _data(DateTime? d) =>
    d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String _n(double? v) => v == null ? '—' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1));

void invalidarGratidao(WidgetRef ref) {
  ref.invalidate(gratidaoProvider);
  ref.invalidate(gratidaoDetalheProvider);
  ref.invalidate(diaProvider);
}

/// Nova gratidão (ou edição). Com [dia], já conecta ao dia.
Future<void> editarGratidao(BuildContext context, WidgetRef ref, {Gratidao? g, String? dia}) async {
  final titulo = TextEditingController(text: g?.titulo);
  final icone = TextEditingController(text: g?.icone ?? '🙏');
  final categoria = TextEditingController(text: g?.categoria);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurfaceAlt,
      title: Text(g == null ? 'Nova gratidão' : 'Editar gratidão', style: alnText(17, weight: FontWeight.w800)),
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
                  decoration: alnInputDecoration(label: 'Sou grato por…', hint: 'Minha família'),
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
        'id': ?g?.id,
        'titulo': titulo.text.trim(),
        'icone': icone.text.trim(),
        'categoria': categoria.text.trim(),
        'dia': ?dia,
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
  final List<({String id, String titulo, String? icone, bool marcado})> gratidoes;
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
          avatar: const Icon(Icons.add_rounded, size: 14),
          label: const Text('Nova gratidão'),
          onPressed: () => editarGratidao(context, ref, dia: dia),
        ),
      ],
    );
  }
}

Widget _stat(String label, String valor) => Container(
  width: 104,
  padding: const EdgeInsets.all(10),
  decoration: BoxDecoration(color: kAlnSurfaceAlt, borderRadius: BorderRadius.circular(12)),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(valor, style: alnText(16, weight: FontWeight.w900)),
      Text(label, style: alnText(10.5, color: kAlnTextSec)),
    ],
  ),
);

/// Os 11 indicadores de uma gratidão (ou do diário inteiro).
class StatsGratidaoGrade extends StatelessWidget {
  final StatsGratidao s;
  const StatsGratidaoGrade({super.key, required this.s});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      _stat('Total (dias)', '${s.total}'),
      _stat('Semanas', '${s.semanas}'),
      _stat('Meses', '${s.meses}'),
      _stat('Anos', '${s.anos}'),
      _stat('Freq. diária', s.frequenciaDiaria == null ? '—' : '${s.frequenciaDiaria}% dos dias'),
      _stat('Freq. semanal', '${_n(s.frequenciaSemanal)}×/sem'),
      _stat('Freq. mensal', '${_n(s.frequenciaMensal)}×/mês'),
      _stat('Freq. anual', '${_n(s.frequenciaAnual)}×/ano'),
      _stat('Última vez', s.diasDesde == null ? '—' : (s.diasDesde == 0 ? 'Hoje' : 'há ${s.diasDesde}d')),
      _stat('Status', s.status),
    ],
  );
}

/// Diário de Gratidão.
class GratidaoScreen extends ConsumerWidget {
  const GratidaoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hojeApi = _api(DateTime.now());
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🙏 Diário de Gratidão', style: alnText(18, weight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCorGratidao,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nova gratidão'),
        onPressed: () => editarGratidao(context, ref, dia: hojeApi),
      ),
      body: ref
          .watch(gratidaoProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (d) => RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => invalidarGratidao(ref),
              child: AlnCentro(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    Text(
                      'Pelo que você é grato? Marque hoje — cada gratidão se conecta aos Dias e mostra com que '
                      'frequência ela está presente na sua vida.',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 12),
                    Text('📖 O diário', style: alnText(15, weight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    StatsGratidaoGrade(s: d.geral),
                    const SizedBox(height: 20),
                    Text('✅ Hoje sou grato por', style: alnText(15, weight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text('${d.hoje.length} marcada(s) hoje', style: alnText(12, color: kAlnTextSec)),
                    const SizedBox(height: 10),
                    if (d.itens.isEmpty)
                      Text('Nenhuma gratidão ainda. Comece com 3.', style: alnText(13.5, color: kCorGratidao)),
                    for (final g in d.itens)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: kAlnSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: d.hoje.contains(g.id) ? kCorGratidao : kAlnBorder),
                        ),
                        child: ListTile(
                          leading: Checkbox(
                            value: d.hoje.contains(g.id),
                            activeColor: kCorGratidao,
                            onChanged: (v) async {
                              await ref
                                  .read(alinhamentoRepositoryProvider)
                                  .marcarGratidaoDia(g.id, dia: hojeApi, marcado: v == true);
                              invalidarGratidao(ref);
                            },
                          ),
                          title: Text('${g.icone ?? '🙏'} ${g.titulo}', style: alnText(14, weight: FontWeight.w700)),
                          subtitle: Text(
                            '${g.stats.status} · ${g.stats.total}× · ${_n(g.stats.frequenciaSemanal)}×/sem'
                            '${g.categoria != null ? ' · ${g.categoria}' : ''}',
                            style: alnText(12, color: kAlnTextSec),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
                          onTap: () async {
                            await context.push('/alinhamento/gratidao/${g.id}');
                            invalidarGratidao(ref);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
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
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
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
        error: (e, _) => Center(
          child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
        ),
        data: (d) => AlnCentro(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              if (d.item.categoria != null) Text(d.item.categoria!, style: alnText(12.5, color: kAlnTextSec)),
              const SizedBox(height: 8),
              StatsGratidaoGrade(s: d.item.stats),
              const SizedBox(height: 8),
              Text(
                'Primeira vez: ${_data(d.item.stats.primeiraVez)} · última vez: ${_data(d.item.stats.ultimaVez)}',
                style: alnText(12, color: kAlnTextSec),
              ),
              const SizedBox(height: 20),
              Text('📅 Dias (conexão)', style: alnText(15, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (d.dias.isEmpty) Text('Ainda não conectada a nenhum dia.', style: alnText(13, color: kAlnTextSec)),
              for (final x in d.dias)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Text('🙏'),
                  title: Text(_data(x.dia), style: alnText(13.5)),
                  subtitle: x.nota == null ? null : Text(x.nota!, style: alnText(12, color: kAlnTextSec)),
                  onTap: x.dia == null ? null : () => context.push('/alinhamento/dias/${_api(x.dia!)}'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
