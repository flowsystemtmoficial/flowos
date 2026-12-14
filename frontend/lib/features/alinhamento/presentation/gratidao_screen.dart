import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/gratidao.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;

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
          avatar: const Icon(Icons.auto_awesome_rounded, size: 14),
          label: const Text('Nova gratidão (Tri)'),
          onPressed: () => novaGratidaoComTri(context, ref, dia: dia),
        ),
      ],
    );
  }
}

Color _corStatus(String s) {
  if (s.contains('🔥')) return const Color(0xFFFB923C);
  if (s.contains('🟢')) return const Color(0xFF34D399);
  if (s.contains('🟡')) return const Color(0xFFFBBF24);
  if (s.contains('🔴')) return const Color(0xFFF87171);
  return kAlnTextSec;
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
          _stat('Status', s.status, icone: Icons.bolt_rounded, cor: _corStatus(s.status), grande: true),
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

class _Hero extends StatelessWidget {
  final int marcadas;
  final int total;
  final VoidCallback onTri;
  const _Hero({required this.marcadas, required this.total, required this.onTri});

  @override
  Widget build(BuildContext context) {
    final p = total == 0 ? 0.0 : (marcadas / total).clamp(0.0, 1.0);
    final completo = total > 0 && marcadas >= total;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kCorGratidao.withValues(alpha: 0.28), kAlnPrimary.withValues(alpha: 0.20)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kCorGratidao.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: p),
                    duration: const Duration(milliseconds: 500),
                    builder: (_, v, _) => CircularProgressIndicator(
                      value: v,
                      strokeWidth: 5,
                      backgroundColor: Colors.white12,
                      color: kCorGratidao,
                    ),
                  ),
                ),
                Text(completo ? '🎉' : '🙏', style: const TextStyle(fontSize: 26)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Hoje sou grato por', style: alnText(17, weight: FontWeight.w900)),
                const SizedBox(height: 2),
                Text(
                  total == 0
                      ? 'Conte ao Tri pelo que você é grato.'
                      : completo
                      ? 'Todas marcadas hoje. Que dia bonito!'
                      : '$marcadas de $total marcadas hoje',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: kCorGratidao,
                    foregroundColor: Colors.black,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: onTri,
                  icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                  label: const Text('Contar ao Tri'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CartaoGratidao extends StatelessWidget {
  final Gratidao g;
  final bool marcada;
  final ValueChanged<bool> onMarcar;
  final VoidCallback onAbrir;
  const _CartaoGratidao({required this.g, required this.marcada, required this.onMarcar, required this.onAbrir});

  @override
  Widget build(BuildContext context) {
    final cor = _corStatus(g.stats.status);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: marcada ? kCorGratidao.withValues(alpha: 0.10) : kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: marcada ? kCorGratidao : kAlnBorder),
        boxShadow: marcada ? [BoxShadow(color: kCorGratidao.withValues(alpha: 0.18), blurRadius: 14)] : null,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onAbrir,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 12, 12),
          child: Row(
            children: [
              InkResponse(
                onTap: () => onMarcar(!marcada),
                radius: 26,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: marcada ? kCorGratidao : Colors.transparent,
                      border: Border.all(color: marcada ? kCorGratidao : kAlnTextSec, width: 2),
                    ),
                    child: marcada ? const Icon(Icons.check_rounded, size: 18, color: Colors.black) : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: kAlnSurfaceAlt, borderRadius: BorderRadius.circular(12)),
                child: Text(g.icone ?? '🙏', style: const TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.titulo, style: alnText(14.5, weight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: cor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(g.stats.status, style: alnText(11, color: cor, weight: FontWeight.w700)),
                        ),
                        Text(
                          '${g.stats.total}× · ${_n(g.stats.frequenciaSemanal)}×/sem',
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                        if (g.categoria != null && g.categoria!.isNotEmpty)
                          Text('#${g.categoria}', style: alnText(11.5, color: kAlnPrimary)),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
            ],
          ),
        ),
      ),
    );
  }
}

/// Diário de Gratidão.
class GratidaoScreen extends ConsumerWidget {
  const GratidaoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hojeApi = _api(DateTime.now());
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.bemEstar),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🙏 Diário de Gratidão', style: alnText(18, weight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCorGratidao,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.auto_awesome_rounded),
        label: const Text('Nova gratidão com o Tri'),
        onPressed: () => novaGratidaoComTri(context, ref, dia: hojeApi),
      ),
      body: ref
          .watch(gratidaoProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (d) {
              final itens = [...d.itens]
                ..sort((a, b) {
                  final ma = d.hoje.contains(a.id) ? 1 : 0;
                  final mb = d.hoje.contains(b.id) ? 1 : 0;
                  return ma - mb;
                });
              return RefreshIndicator(
                color: kAlnPrimary,
                onRefresh: () async => invalidarGratidao(ref),
                child: AlnCentro(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    children: [
                      _Hero(
                        marcadas: d.hoje.length,
                        total: d.itens.length,
                        onTri: () => novaGratidaoComTri(context, ref, dia: hojeApi),
                      ),
                      const SizedBox(height: 20),
                      Text('📖 O diário', style: alnText(15, weight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        'Cada gratidão se conecta aos Dias e mostra com que frequência está presente na sua vida.',
                        style: alnText(12, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 10),
                      StatsGratidaoGrade(s: d.geral),
                      const SizedBox(height: 12),
                      Text('✅ Minhas gratidões', style: alnText(15, weight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      if (itens.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: kAlnSurface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: kAlnBorder),
                          ),
                          child: Text(
                            'Nenhuma gratidão ainda. Toque em "Contar ao Tri" e comece com 3.',
                            style: alnText(13.5, color: kCorGratidao),
                          ),
                        ),
                      for (final g in itens)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _CartaoGratidao(
                            g: g,
                            marcada: d.hoje.contains(g.id),
                            onMarcar: (v) async {
                              await ref
                                  .read(alinhamentoRepositoryProvider)
                                  .marcarGratidaoDia(g.id, dia: hojeApi, marcado: v);
                              invalidarGratidao(ref);
                            },
                            onAbrir: () async {
                              await context.push('/alinhamento/gratidao/${g.id}');
                              invalidarGratidao(ref);
                            },
                          ),
                        ),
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
        error: (e, _) => Center(
          child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
        ),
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
