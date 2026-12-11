import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/acao.dart';
import '../data/alinhamento_repository.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'deep_work_dialog.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'gratidao_screen.dart' show GratidaoDiaChips;
import 'metas_planner_screen.dart' show MetaRitmoTile;
import 'hoje_screen.dart' show HojePorIdentidade;

// Zona de Ação ⚔️ — execução do plano de ação.
// Calendário Vital · Planos de Ação · Metas · Hábitos & Rotina, com a priorização das batalhas vitais do dia em
// 5 camadas e os 6 passos da execução diária. Objetivo: mais foco, motivação, consistência e performance;
// menos estresse e ansiedade.

const kCorAcao = Color(0xFFF97316);
const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);

const _saudacao = {'manha': '☀️ Bom dia', 'tarde': '🌤 Boa tarde', 'noite': '🌙 Boa noite'};
const _energiaEmoji = {'alta': '🔋', 'media': '🔋½', 'baixa': '🪫'};
const _semana = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];

BoxDecoration _card({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

Widget _barra(double v, Color cor, {double altura = 6}) => ClipRRect(
  borderRadius: BorderRadius.circular(4),
  child: LinearProgressIndicator(
    value: v.clamp(0, 1).toDouble(),
    minHeight: altura,
    color: cor,
    backgroundColor: kAlnSurfaceAlt,
  ),
);

void _recarregar(WidgetRef ref) => ref.invalidate(zonaAcaoProvider);

Future<void> _acao(BuildContext context, WidgetRef ref, String nome, Map<String, dynamic> dados, {String? ok}) async {
  try {
    await ref.read(alinhamentoRepositoryProvider).acaoDia(nome, dados);
    _recarregar(ref);
    if (ok != null && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok)));
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
}

Future<void> _concluir(BuildContext context, WidgetRef ref, String taskId, {bool feito = true}) async {
  try {
    final recompensa = await ref.read(alinhamentoRepositoryProvider).marcarHoje(taskId, feito);
    _recarregar(ref);
    if (feito && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(recompensa ?? '⚔️ Batalha vencida!')));
    }
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
}

class ZonaAcaoScreen extends ConsumerWidget {
  const ZonaAcaoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AlnScaffold(
    backgroundColor: kAlnBackground,
    bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.acao),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('⚔️ Zona de Ação', style: alnText(19, weight: FontWeight.w800, spacing: -0.4)),
      actions: [
        const AlnInfo(
          titulo: 'Zona de Ação',
          texto:
              'Execução do plano de ação: Calendário Vital, Planos, Metas e Hábitos.\n\n'
              'As batalhas do dia são priorizadas em camadas (urgente → não negociável → central → vital → secundária) '
              'e os 6 passos guiam o dia: 👊 vitais · blocos · proteger, depois 📋 registrar · refletir · vitórias.\n\n'
              'Objetivo: mais foco, motivação, consistência e performance; menos estresse e ansiedade.',
        ),
        IconButton(
          tooltip: 'Modo Deep Work (Foco)',
          icon: const Icon(Icons.center_focus_strong_rounded, color: Color(0xFFA78BFA)),
          onPressed: () {
            final z = ref.read(zonaAcaoProvider).value;
            final sugestoes = <String>[
              if (z != null)
                for (final t in z.ranking)
                  t.titulo,
            ];
            abrirModoDeepWork(context, tarefasSugeridas: sugestoes);
          },
        ),
        IconButton(
          tooltip: 'Check-in matinal',
          icon: const Icon(Icons.wb_sunny_outlined, color: Colors.white),
          onPressed: () {
            final z = ref.read(zonaAcaoProvider).value;
            if (z != null) abrirCheckin(context, ref, z);
          },
        ),
        IconButton(
          tooltip: 'Planner de Ação',
          icon: const Icon(Icons.bolt_rounded, color: Colors.white),
          onPressed: () => context.push('/alinhamento/planner'),
        ),
      ],
    ),
    body: ref
        .watch(zonaAcaoProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => Center(
            child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
          ),
          data: (z) => RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async {
              _recarregar(ref);
              ref.invalidate(lembretesProvider);
              ref.invalidate(hojeProvider);
            },
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AlnLembretesCard(),
                      _Cabecalho(z: z),
                      const SizedBox(height: 14),
                      // Ação principal: o próximo dos 6 passos.
                      _SeisPassos(z: z),
                      const SizedBox(height: 14),
                      _Vital3(z: z),
                      const SizedBox(height: 14),
                      _IndicadoresTop(z: z),
                      const SizedBox(height: 16),
                      // Todo o resto fica recolhido até você precisar.
                      _Secao('🏆', 'Tarefa central da semana', child: _CentralSemana(z: z)),
                      const _Secao('🎯', 'Metas de hoje', child: _MetasHoje()),
                      _Secao(
                        '🔁',
                        'Hábitos & Rotina de hoje',
                        resumo: '${z.habitosHoje.length} programado(s)',
                        child: _Habitos(z: z),
                      ),
                      _Secao('🗓', 'Calendário Vital', child: _Calendario(z: z)),
                      const _Secao('🧬', 'Batalhas por identidade e pilares', child: HojePorIdentidade()),
                      _Secao('✅', 'Planos de Ação', child: _Planos(z: z)),
                      _Secao('🎯', 'Metas', child: _Metas(z: z)),
                      _Secao(
                        '📊',
                        'Todos os indicadores',
                        resumo: '${z.indicadores.length} indicadores',
                        child: _Indicadores(z: z),
                      ),
                      _Secao('📄', 'Macrociclos', child: _Macrociclo(z: z)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
  );
}

/// Seção recolhida da Zona de Ação.
class _Secao extends StatelessWidget {
  final String emoji;
  final String titulo;
  final String? resumo;
  final Widget child;
  const _Secao(this.emoji, this.titulo, {this.resumo, required this.child});

  @override
  Widget build(BuildContext context) => AlnRecolhivel(
    emoji: emoji,
    titulo: titulo,
    resumo: resumo,
    children: [Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: child)],
  );
}

/// Os 3 indicadores principais (o resto fica em "Todos os indicadores").
class _IndicadoresTop extends StatelessWidget {
  final ZonaAcao z;
  const _IndicadoresTop({required this.z});

  static const _principais = ['performance', 'consistencia', 'blocos'];

  @override
  Widget build(BuildContext context) {
    final top = [for (final c in _principais) ...z.indicadores.where((i) => i.chave == c)];
    final itens = (top.isEmpty ? z.indicadores : top).take(3);
    if (itens.isEmpty) return const SizedBox.shrink();
    return AlnIndicadores(
      itens: [
        for (final i in itens)
          (
            emoji: i.emoji,
            rotulo: i.titulo,
            valor: i.valor == null ? '—' : '${i.valor}${i.unidade}',
            cor: i.valor == null
                ? null
                : (i.menorMelhor
                      ? (i.valor! <= 2 ? _verde : _vermelho)
                      : (i.valor! >= 70 ? _verde : (i.valor! >= 40 ? kAlnGold : _vermelho))),
          ),
      ],
    );
  }
}

class _Cabecalho extends StatelessWidget {
  final ZonaAcao z;
  const _Cabecalho({required this.z});

  @override
  Widget build(BuildContext context) {
    final intencao = z.dia['intencao'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_saudacao[z.periodo] ?? 'Olá'} · ${dataLonga(DateTime.tryParse(z.hoje) ?? DateTime.now())}',
          style: alnText(13, color: kAlnTextSec),
        ),
        const SizedBox(height: 4),
        Text(
          intencao != null ? '“$intencao”' : 'Poucas batalhas, bem escolhidas, vencidas com presença.',
          style: alnText(17, weight: FontWeight.w700),
        ),
        for (final m in z.mensagens)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: kCorAcao.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(m, style: alnText(12.5)),
            ),
          ),
      ],
    );
  }
}

// ── Os 6 Passos Vitais da Execução Diária ──
// 3 Passos de Ação 👊 (vitais · blocos · proteger) + 3 Passos de Mensuração 📋 (registrar · refletir · vitórias).

String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String _horaDe(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  return d == null ? '' : _hhmm(TimeOfDay.fromDateTime(d));
}

/// Abre o Check-in Matinal a partir de qualquer tela do app (carregando a Zona de Ação se necessário).
Future<void> abrirCheckinMatinalGlobal(BuildContext context, WidgetRef ref) async {
  try {
    final ZonaAcao z = await ref.read(zonaAcaoProvider.future);
    if (!context.mounted) return;
    await abrirCheckin(context, ref, z);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }
}

/// Check-in matinal opcional: intenção e estado (alimenta estresse, ansiedade e motivação).
Future<void> abrirCheckin(BuildContext context, WidgetRef ref, ZonaAcao z) async {
  final intencao = TextEditingController(text: z.dia['intencao'] as String?);
  final sentir = TextEditingController(text: z.dia['sentir'] as String?);
  final mindset = TextEditingController();
  final observacoesSono = TextEditingController();
  final gratidaoTexto = TextEditingController(text: z.dia['gratidao'] as String?);
  final now = DateTime.now();
  final hojeApi = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  var estresse = (z.dia['estresseManha'] as num?)?.toInt() ?? 3;
  var ansiedade = (z.dia['ansiedadeManha'] as num?)?.toInt() ?? 3;
  var energia = (z.dia['energia'] as num?)?.toInt() ?? 3;
  var motivacao = (z.dia['motivacao'] as num?)?.toInt() ?? 3;
  int? comoMeSinto;
  String? horaDormi;
  String? horaAcordei;
  String fmtHora(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('☀️ Check-in matinal', style: alnText(17, weight: FontWeight.w700)),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Respire 4s, segure 4s, solte 6s (5×). Depois:', style: alnText(12.5, color: kAlnTextSec)),
                const SizedBox(height: 10),
                TextField(
                  controller: intencao,
                  maxLines: 2,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Intenção do dia', hint: 'Hoje eu vou…'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: sentir,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Como quero me sentir', hint: 'calmo, focado, leve…'),
                ),
                const SizedBox(height: 12),
                _Escala(titulo: '🌡 Estresse', valor: estresse, inverter: true, on: (v) => setD(() => estresse = v)),
                _Escala(titulo: '🫁 Ansiedade', valor: ansiedade, inverter: true, on: (v) => setD(() => ansiedade = v)),
                _Escala(titulo: '🔋 Energia', valor: energia, on: (v) => setD(() => energia = v)),
                _Escala(titulo: '🔥 Motivação', valor: motivacao, on: (v) => setD(() => motivacao = v)),
                const SizedBox(height: 10),
                Text('🙂 Como me sinto', style: alnText(12.5, weight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (nota, label) in const [
                      (1, '😞 Péssimo'),
                      (2, '😕 Mal'),
                      (3, '😐 Ok'),
                      (4, '🙂 Bem'),
                      (5, '🤩 Excelente'),
                    ])
                      ChoiceChip(
                        selected: comoMeSinto == nota,
                        label: Text(label, style: alnText(11.5)),
                        onSelected: (_) => setD(() => comoMeSinto = nota),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: mindset,
                  style: alnText(13.5),
                  decoration: alnInputDecoration(
                    label: 'Mindset de performance (opcional)',
                    hint: 'Ex: Foco no que controlo, consistência…',
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(color: kAlnBorder, height: 1),
                const SizedBox(height: 10),
                Text('🌙 Sono da noite', style: alnText(13, weight: FontWeight.w700)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: horaDormi != null ? kAlnPrimary : kAlnBorder),
                        ),
                        icon: const Icon(Icons.bedtime_outlined, size: 16),
                        label: Text(horaDormi == null ? 'Dormi às…' : 'Dormi: $horaDormi'),
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: ctx,
                            initialTime: const TimeOfDay(hour: 23, minute: 0),
                          );
                          if (t != null) setD(() => horaDormi = fmtHora(t));
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: horaAcordei != null ? kAlnPrimary : kAlnBorder),
                        ),
                        icon: const Icon(Icons.wb_sunny_outlined, size: 16),
                        label: Text(horaAcordei == null ? 'Acordei às…' : 'Acordei: $horaAcordei'),
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: ctx,
                            initialTime: const TimeOfDay(hour: 7, minute: 0),
                          );
                          if (t != null) setD(() => horaAcordei = fmtHora(t));
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: observacoesSono,
                  style: alnText(13.5),
                  decoration: alnInputDecoration(
                    label: 'Observações do sono (opcional)',
                    hint: 'Acordei disposto, acordei no meio da noite…',
                  ),
                ),
                const SizedBox(height: 14),
                const Divider(color: kAlnBorder, height: 1),
                const SizedBox(height: 12),
                Text('🙏 Diário de gratidão', style: alnText(13, weight: FontWeight.w700)),
                const SizedBox(height: 8),
                Consumer(
                  builder: (context, ref, _) {
                    final diaAsync = ref.watch(diaProvider(hojeApi));
                    return diaAsync.when(
                      loading: () => const SizedBox(
                        height: 28,
                        child: Center(child: LinearProgressIndicator(color: kAlnPrimary)),
                      ),
                      error: (_, _) => GratidaoDiaChips(dia: hojeApi, gratidoes: const []),
                      data: (d) => GratidaoDiaChips(dia: hojeApi, gratidoes: d.gratidoes),
                    );
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: gratidaoTexto,
                  maxLines: 2,
                  style: alnText(13.5),
                  decoration: alnInputDecoration(
                    label: 'Por quê? (opcional)',
                    hint: 'Escreva sobre as gratidões de hoje…',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    ),
  );
  if (ok == true && context.mounted) {
    await _acao(context, ref, 'salvarExecucaoDia', {
      'intencao': intencao.text.trim(),
      'sentir': sentir.text.trim(),
      'estresseManha': estresse,
      'ansiedadeManha': ansiedade,
      'energia': energia,
      'motivacao': motivacao,
      if (gratidaoTexto.text.trim().isNotEmpty) 'gratidao': gratidaoTexto.text.trim(),
    });
    final temDadosDia = horaDormi != null ||
        horaAcordei != null ||
        comoMeSinto != null ||
        mindset.text.trim().isNotEmpty ||
        observacoesSono.text.trim().isNotEmpty;
    if (temDadosDia) {
      try {
        await ref.read(alinhamentoRepositoryProvider).salvarDia({
          'dia': hojeApi,
          'horaDormi': ?horaDormi,
          'horaAcordei': ?horaAcordei,
          'comoMeSinto': ?comoMeSinto,
          if (mindset.text.trim().isNotEmpty) 'mindset': mindset.text.trim(),
          if (observacoesSono.text.trim().isNotEmpty) 'observacoesSono': observacoesSono.text.trim(),
        });
        ref.invalidate(diaProvider(hojeApi));
      } catch (_) {}
    }
  }
}

class _FluxoCiclo extends StatelessWidget {
  final ZonaAcao z;
  const _FluxoCiclo({required this.z});

  @override
  Widget build(BuildContext context) {
    final etapas = <(String, String, Color, String?)>[
      ('🧭', 'Alinhamento da Vida', kAlnPrimary, '/alinhamento/zona'),
      ('✅', 'Execução do Plano', const Color(0xFF14B8A6), null),
      ('📋', 'Mensuração do Progresso', const Color(0xFFC026D3), null),
      ('📄', 'Revisão de Ciclos', const Color(0xFFE11D48), '/alinhamento/revisao'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < etapas.length; i++) ...[
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: etapas[i].$4 == null ? null : () => context.push(etapas[i].$4!),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: etapas[i].$3.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: etapas[i].$3.withValues(alpha: 0.6)),
                ),
                child: Text('${etapas[i].$1} ${etapas[i].$2}', style: alnText(11.5, weight: FontWeight.w600)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                i < etapas.length - 1 ? Icons.arrow_forward_rounded : Icons.replay_rounded,
                size: 16,
                color: kAlnTextSec,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SeisPassos extends ConsumerWidget {
  final ZonaAcao z;
  const _SeisPassos({required this.z});

  Future<void> _blocar(BuildContext context, WidgetRef ref) async {
    if (z.vital3.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Defina as atividades vitais primeiro.')));
      return;
    }
    for (final b in z.vital3.where((b) => b.horario == null)) {
      if (!context.mounted) break;
      final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: z.periodo == 'manha' ? 9 : (z.periodo == 'tarde' ? 14 : 19), minute: 0),
        helpText: '📌 Bloco: ${b.titulo}',
      );
      if (t == null || !context.mounted) break;
      await _acao(context, ref, 'blocarHorario', {'id': b.id, 'horario': _hhmm(t)});
    }
  }

  Future<void> _proteger(BuildContext context, WidgetRef ref) async {
    if (z.blocoAberto != null) return encerrarBloco(context, ref, z.blocoAberto!);
    final candidatas = [...z.vital3]..sort((a, b) => (a.horario ?? '99').compareTo(b.horario ?? '99'));
    if (candidatas.isEmpty) return abrirPriorizacao(context, ref, z);
    return _modoFoco(context, ref, candidatas.firstWhere((b) => b.sapo, orElse: () => candidatas.first));
  }

  Future<void> _refletir(BuildContext context, WidgetRef ref) async {
    final d = z.diario;
    final olhos = TextEditingController(text: d?['olhos'] as String?);
    final obst = TextEditingController(text: d?['obstaculos'] as String?);
    final notaTxt = TextEditingController();
    final palavrasAntigas = Map<String, dynamic>.from((d?['palavras'] as Map?) ?? const {});
    final palavras = {for (final f in z.fatores) f.id: TextEditingController(text: palavrasAntigas[f.id]?.toString())};
    var np = ((z.dia['notaPerformance'] as num?)?.toDouble() ?? 7).clamp(1, 10).toDouble();
    var foco = (z.dia['foco'] as num?)?.toInt() ?? 3;
    var estresse = (z.dia['estresseNoite'] as num?)?.toInt() ?? 3;
    var ansiedade = (z.dia['ansiedadeNoite'] as num?)?.toInt() ?? 3;
    final protegidos = z.blocosHoje.where((b) => b['protegido'] == 'sim').length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('📋 Reflita sobre a performance', style: alnText(17, weight: FontWeight.w700)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hoje: ${z.vencidasHoje.length} batalha(s) vencida(s) · $protegidos/${z.blocosHoje.length} bloco(s) protegido(s). '
                    'Avalie o processo, não só o resultado.',
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 10),
                  Text('Nota da performance: ${np.round()}/10', style: alnText(14, weight: FontWeight.w600)),
                  Slider(
                    value: np,
                    min: 1,
                    max: 10,
                    divisions: 9,
                    activeColor: kCorAcao,
                    onChanged: (v) => setD(() => np = v),
                  ),
                  TextField(
                    controller: olhos,
                    maxLines: 3,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: '👀 Como foi minha performance (em palavras)'),
                  ),
                  if (z.fatores.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Fatores sob meu controle (1 palavra cada)', style: alnText(13, weight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    for (final f in z.fatores)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TextField(
                          controller: palavras[f.id],
                          style: alnText(13.5),
                          decoration: alnInputDecoration(label: f.nome),
                        ),
                      ),
                  ],
                  const SizedBox(height: 4),
                  TextField(
                    controller: obst,
                    maxLines: 2,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: '🧱 O que atrapalhou (obstáculos)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notaTxt,
                    maxLines: 2,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: '🔧 Ajuste no processo para amanhã'),
                  ),
                  const SizedBox(height: 12),
                  _Escala(titulo: '🎯 Foco', valor: foco, on: (v) => setD(() => foco = v)),
                  _Escala(
                    titulo: '🌡 Estresse agora',
                    valor: estresse,
                    inverter: true,
                    on: (v) => setD(() => estresse = v),
                  ),
                  _Escala(
                    titulo: '🫁 Ansiedade agora',
                    valor: ansiedade,
                    inverter: true,
                    on: (v) => setD(() => ansiedade = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar no diário')),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await _acao(context, ref, 'refletirDia', {
        'notaPerformance': np.round(),
        'olhos': olhos.text.trim(),
        'obstaculos': obst.text.trim(),
        'notaTexto': notaTxt.text.trim(),
        'palavras': {for (final e in palavras.entries) e.key: e.value.text.trim()},
        'foco': foco,
        'estresseNoite': estresse,
        'ansiedadeNoite': ansiedade,
      }, ok: '📋 Performance registrada no Diário');
    }
  }

  Future<void> _vitorias(BuildContext context, WidgetRef ref) async {
    await abrirAssistente(context, fluxo: 'fechamento_dia');
    if (context.mounted) _recarregar(ref);
  }

  Future<void> _executar(BuildContext context, WidgetRef ref, PassoExecucao p) async {
    switch (p.chave) {
      case 'vitais':
        return abrirPriorizacao(context, ref, z);
      case 'blocos':
        return _blocar(context, ref);
      case 'proteger':
        return _proteger(context, ref);
      case 'registrar':
        return abrirRegistro(context, ref, z);
      case 'refletir':
        return _refletir(context, ref);
      case 'vitorias':
        return _vitorias(context, ref);
    }
  }

  Widget _grupo(BuildContext context, WidgetRef ref, String titulo, Color cor, List<PassoExecucao> passos) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: cor.withValues(alpha: 0.35)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: alnText(13, weight: FontWeight.w800, color: cor),
        ),
        const SizedBox(height: 4),
        for (final p in passos)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _executar(context, ref, p),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => _acao(context, ref, 'marcarPasso', {'passo': p.chave, 'feito': !p.feito}),
                    child: Icon(
                      p.feito ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      color: p.feito ? _verde : kAlnTextSec,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${p.n}. ${p.titulo} ${p.emoji}',
                          style: alnText(13.5, weight: FontWeight.w600, color: p.feito ? kAlnTextSec : Colors.white),
                        ),
                        if (!p.feito) Text(p.dica, style: alnText(11.5, color: kAlnTextSec)),
                        if (p.chave == 'proteger' && z.blocoAberto != null)
                          Text(
                            '🛡 Em andamento desde ${_horaDe(z.blocoAberto!['inicio'])}: ${z.blocoAberto!['titulo']} (toque para encerrar)',
                            style: alnText(11.5, color: kCorAcao),
                          ),
                      ],
                    ),
                  ),
                  if (!p.feito) const Icon(Icons.chevron_right_rounded, color: kAlnTextSec, size: 20),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feitos = z.passosFeitos;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(borda: kCorAcao.withValues(alpha: 0.45)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('👊 Os 6 Passos Vitais da Execução', style: alnText(15.5, weight: FontWeight.w800)),
              ),
              Text(
                '$feitos/6',
                style: alnText(16, weight: FontWeight.w900, color: feitos == 6 ? _verde : kCorAcao),
              ),
            ],
          ),
          Text(
            'Execute a coisa certa na hora certa, analise sua performance e refine seus processos.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 8),
          _barra(feitos / 6, feitos == 6 ? _verde : kCorAcao),
          const SizedBox(height: 10),
          _FluxoCiclo(z: z),
          _grupo(
            context,
            ref,
            '👊 3 Passos de Ação · Execução do Plano',
            const Color(0xFF14B8A6),
            z.passos.where((p) => p.grupo == 'acao').toList(),
          ),
          _grupo(
            context,
            ref,
            '📋 3 Passos de Mensuração · Progresso',
            const Color(0xFFC026D3),
            z.passos.where((p) => p.grupo == 'mensuracao').toList(),
          ),
        ],
      ),
    );
  }
}

class _Escala extends StatelessWidget {
  final String titulo;
  final int valor;
  final bool inverter;
  final ValueChanged<int> on;
  const _Escala({required this.titulo, required this.valor, required this.on, this.inverter = false});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(child: Text(titulo, style: alnText(13))),
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            onTap: () => on(i),
            child: Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(left: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i == valor
                    ? ((inverter ? 6 - i : i) >= 4 ? _verde : ((inverter ? 6 - i : i) <= 2 ? _vermelho : kAlnGold))
                    : kAlnSurfaceAlt,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$i',
                style: alnText(12, weight: FontWeight.w700, color: i == valor ? Colors.black : Colors.white),
              ),
            ),
          ),
      ],
    ),
  );
}

// ── Passo 3 · Proteja os blocos: modo foco + encerramento com autoavaliação ──

Future<void> _modoFoco(BuildContext context, WidgetRef ref, BatalhaPriorizada b) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: kAlnSurface,
  isScrollControlled: true,
  builder: (ctx) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            b.sapo ? '🐸 Coma o sapo · proteja o bloco' : '🛡 Proteja o bloco',
            style: alnText(13, color: kCorAcao, weight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(b.titulo, style: alnText(20, weight: FontWeight.w800)),
          if (b.horario != null) Text('📌 Bloco das ${b.horario}', style: alnText(13, color: kAlnTextSec)),
          const SizedBox(height: 14),
          Text(
            b.primeiroPasso != null
                ? '👣 Primeiro passo (2 min): ${b.primeiroPasso}'
                : '👣 Qual é a menor ação de 2 minutos para começar? Faça só ela.',
            style: alnText(14),
          ),
          const SizedBox(height: 10),
          Text(
            '📵 Celular em outro cômodo · notificações off · uma aba · bloco de ${b.minutos ?? 50} min.\n'
            'Se alguém interromper: "estou num bloco, falo com você às __". Se a mente fugir, anote e volte.',
            style: alnText(12.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: kCorAcao),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _acao(context, ref, 'iniciarBloco', {
                      'taskId': b.id,
                    }, ok: '🛡 Bloco iniciado. Proteja até o fim.');
                  },
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Iniciar bloco'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _concluir(context, ref, b.id);
                  },
                  child: const Text('Já venci ⚔️'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  ),
);

Future<void> encerrarBloco(BuildContext context, WidgetRef ref, Map<String, dynamic> bloco) async {
  var protegido = 'sim';
  var interrupcoes = 0;
  var venci = false;
  final nota = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('🛡 Encerrar bloco', style: alnText(17, weight: FontWeight.w700)),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${bloco['titulo']} · desde ${_horaDe(bloco['inicio'])}', style: alnText(13, color: kAlnTextSec)),
              const SizedBox(height: 12),
              Text('Consegui proteger o bloco?', style: alnText(13.5, weight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final (api, label) in const [('sim', '🛡 Sim'), ('parcial', '🟡 Parcial'), ('nao', '💥 Não')])
                    ChoiceChip(
                      selected: protegido == api,
                      showCheckmark: false,
                      label: Text(label),
                      onSelected: (_) => setD(() => protegido = api),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: Text('Interrupções', style: alnText(13.5))),
                  IconButton(
                    onPressed: interrupcoes == 0 ? null : () => setD(() => interrupcoes--),
                    icon: const Icon(Icons.remove_circle_outline_rounded, color: kAlnTextSec),
                  ),
                  Text('$interrupcoes', style: alnText(16, weight: FontWeight.w800)),
                  IconButton(
                    onPressed: () => setD(() => interrupcoes++),
                    icon: const Icon(Icons.add_circle_outline_rounded, color: kAlnTextSec),
                  ),
                ],
              ),
              TextField(
                controller: nota,
                style: alnText(13.5),
                decoration: alnInputDecoration(hint: 'O que quebrou o bloco? (opcional)'),
              ),
              if (bloco['taskId'] != null)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: venci,
                  onChanged: (v) => setD(() => venci = v == true),
                  title: Text('⚔️ Venci a batalha', style: alnText(13.5)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Encerrar')),
        ],
      ),
    ),
  );
  if (ok == true && context.mounted) {
    await _acao(context, ref, 'encerrarBloco', {
      'id': bloco['_id'],
      'protegido': protegido,
      'interrupcoes': interrupcoes,
      'nota': nota.text.trim(),
    }, ok: protegido == 'sim' ? '🛡 Bloco protegido!' : 'Registrado. Amanhã, proteja melhor o próximo.');
    if (venci && context.mounted) await _concluir(context, ref, '${bloco['taskId']}');
  }
}

// ── Passo 4 · Registre os hábitos e tarefas ──

Future<void> abrirRegistro(BuildContext context, WidgetRef ref, ZonaAcao z) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: kAlnSurface,
  builder: (_) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: _Registro(z: z),
  ),
);

class _Registro extends ConsumerStatefulWidget {
  final ZonaAcao z;
  const _Registro({required this.z});

  @override
  ConsumerState<_Registro> createState() => _RegistroState();
}

class _RegistroState extends ConsumerState<_Registro> {
  late final Set<String> _habitosFeitos = {
    for (final h in widget.z.habitosHoje)
      if (h['feito'] == true) '${h['id']}',
  };
  final Set<String> _vencidas = {};
  final Set<String> _renegociadas = {};
  final _imprevisto = TextEditingController();
  final _minutos = TextEditingController();
  final List<String> _imprevistos = [];
  bool _salvando = false;

  @override
  void dispose() {
    _imprevisto.dispose();
    _minutos.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    final repo = ref.read(alinhamentoRepositoryProvider);
    try {
      for (final h in widget.z.habitosHoje) {
        final id = '${h['id']}';
        final era = h['feito'] == true;
        final agora = _habitosFeitos.contains(id);
        if (era != agora) await repo.marcarHoje(id, agora);
      }
      for (final id in _vencidas) {
        await repo.marcarHoje(id, true);
      }
      for (final id in _renegociadas) {
        await repo.acaoDia('adiarBatalha', {'id': id});
      }
      await repo.acaoDia('marcarPasso', {'passo': 'registrar'});
      _recarregar(ref);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('📋 Dia registrado')));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _addImprevisto() async {
    final t = _imprevisto.text.trim();
    if (t.isEmpty) return;
    await _acao(context, ref, 'registrarImprevisto', {'titulo': t, 'minutos': _minutos.text.trim()});
    setState(() {
      _imprevistos.add(t);
      _imprevisto.clear();
      _minutos.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final z = widget.z;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('📋 Registre os hábitos e tarefas', style: alnText(18, weight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              'O que não é medido não melhora. Registre o real, sem julgamento.',
              style: alnText(12, color: kAlnTextSec),
            ),
            const SizedBox(height: 14),
            Text('🔁 Hábitos de hoje', style: alnText(14, weight: FontWeight.w700)),
            if (z.habitosHoje.isEmpty) Text('Nenhum hábito programado hoje.', style: alnText(12.5, color: kAlnTextSec)),
            for (final h in z.habitosHoje)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: _verde,
                value: _habitosFeitos.contains('${h['id']}'),
                onChanged: (v) =>
                    setState(() => v == true ? _habitosFeitos.add('${h['id']}') : _habitosFeitos.remove('${h['id']}')),
                title: Text('${h['titulo']}', style: alnText(13.5)),
              ),
            const SizedBox(height: 10),
            Text('⚔️ Batalhas vitais', style: alnText(14, weight: FontWeight.w700)),
            for (final v in z.vencidasHoje) Text('✅ ${v.titulo}', style: alnText(13, color: kAlnTextSec)),
            for (final b in z.vital3)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(b.titulo, style: alnText(13.5))),
                    ChoiceChip(
                      selected: _vencidas.contains(b.id),
                      showCheckmark: false,
                      label: const Text('Venci'),
                      onSelected: (s) => setState(() {
                        _renegociadas.remove(b.id);
                        s ? _vencidas.add(b.id) : _vencidas.remove(b.id);
                      }),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      selected: _renegociadas.contains(b.id),
                      showCheckmark: false,
                      label: const Text('Amanhã'),
                      onSelected: (s) => setState(() {
                        _vencidas.remove(b.id);
                        s ? _renegociadas.add(b.id) : _renegociadas.remove(b.id);
                      }),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Text('🌪 Entrou fora do plano?', style: alnText(14, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _imprevisto,
                    style: alnText(13.5),
                    decoration: alnInputDecoration(hint: 'Ex: reunião não prevista'),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 74,
                  child: TextField(
                    controller: _minutos,
                    keyboardType: TextInputType.number,
                    style: alnText(13.5),
                    decoration: alnInputDecoration(hint: 'min'),
                  ),
                ),
                IconButton(
                  onPressed: _addImprevisto,
                  icon: const Icon(Icons.add_circle_rounded, color: kCorAcao),
                ),
              ],
            ),
            for (final i in _imprevistos) Text('• $i', style: alnText(12.5, color: kAlnTextSec)),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kCorAcao, minimumSize: const Size.fromHeight(48)),
              onPressed: _salvando ? null : _salvar,
              child: Text(_salvando ? 'Registrando…' : 'Registrar o dia'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Cada dia conta para os macrociclos ──

class _Macrociclo extends StatelessWidget {
  final ZonaAcao z;
  const _Macrociclo({required this.z});

  @override
  Widget build(BuildContext context) {
    final m = z.macro;
    final exec = (m?['execucaoSemana'] as num?)?.toInt();
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.push('/alinhamento/revisao'),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: _card(borda: const Color(0xFFE11D48).withValues(alpha: 0.45)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('📄 Cada dia conta para os macrociclos', style: alnText(14.5, weight: FontWeight.w800)),
            const SizedBox(height: 6),
            if (m == null)
              Text(
                'Nenhum ciclo de 12 semanas ativo. Crie um para ver cada dia somando no longo prazo.',
                style: alnText(12.5, color: kAlnTextSec),
              )
            else ...[
              Text(
                '${m['titulo']} · semana ${m['semana']}/12 · ${m['feitas']}/${m['planejadas']} planejadas feitas',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _barra((exec ?? 0) / 100, (exec ?? 0) >= 85 ? _verde : kAlnGold)),
                  const SizedBox(width: 10),
                  Text(exec == null ? '—' : '$exec%', style: alnText(14, weight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Alvo da semana: 85%. A revisão de ciclos confere se você caminha na direção certa.',
                style: alnText(11, color: kAlnTextSec),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Vital 3 ──

class _Vital3 extends ConsumerWidget {
  final ZonaAcao z;
  const _Vital3({required this.z});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = z.vital3.length + z.vencidasHoje.length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(borda: kAlnPrimary.withValues(alpha: 0.45)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('⚔️ Batalhas Vitais do dia', style: alnText(15.5, weight: FontWeight.w800)),
              ),
              Text(
                '${z.vencidasHoje.length}/${total == 0 ? 3 : total}',
                style: alnText(15, weight: FontWeight.w900, color: kAlnPrimary),
              ),
            ],
          ),
          if (z.capacidadeMin != null)
            Text(
              'Capacidade livre hoje: ${z.livreMin ?? z.capacidadeMin} min (depois dos hábitos)',
              style: alnText(11.5, color: kAlnTextSec),
            ),
          const SizedBox(height: 10),
          if (z.blocoAberto != null)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: kCorAcao.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '🛡 Bloco em andamento: ${z.blocoAberto!['titulo']} · desde ${_horaDe(z.blocoAberto!['inicio'])}',
                      style: alnText(12.5),
                    ),
                  ),
                  TextButton(
                    onPressed: () => encerrarBloco(context, ref, z.blocoAberto!),
                    child: const Text('Encerrar'),
                  ),
                ],
              ),
            ),
          for (final b in z.vital3) _BatalhaTile(b: b),
          for (final v in z.vencidasHoje)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: _verde, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      v.titulo,
                      style: alnText(13.5, color: kAlnTextSec).copyWith(decoration: TextDecoration.lineThrough),
                    ),
                  ),
                ],
              ),
            ),
          if (z.vital3.isEmpty && z.vencidasHoje.isEmpty)
            Text(
              'Nenhuma batalha escolhida. As 5 camadas sugerem as 3 do dia.',
              style: alnText(13, color: kAlnTextSec),
            ),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => abrirPriorizacao(context, ref, z),
            icon: const Icon(Icons.layers_rounded, size: 18),
            label: Text(z.vital3.isEmpty ? 'Priorizar com as 5 camadas' : 'Repriorizar'),
          ),
        ],
      ),
    );
  }
}

class _BatalhaTile extends ConsumerWidget {
  final BatalhaPriorizada b;
  const _BatalhaTile({required this.b});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: kAlnSurfaceAlt,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: b.sapo ? kCorAcao.withValues(alpha: 0.6) : kAlnBorder),
    ),
    child: Row(
      children: [
        IconButton(
          tooltip: 'Concluir',
          icon: const Icon(Icons.radio_button_unchecked_rounded, color: kAlnTextSec),
          onPressed: () => _concluir(context, ref, b.id),
        ),
        Expanded(
          child: InkWell(
            onTap: () => _modoFoco(context, ref, b),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${b.sapo ? '🐸 ' : ''}${b.titulo}', style: alnText(14, weight: FontWeight.w600)),
                Text(
                  [
                    if (b.horario != null) '⏰ ${b.horario}',
                    if (b.minutos != null) '${b.minutos} min',
                    _energiaEmoji[b.energia] ?? '',
                    if (b.contexto.isNotEmpty) b.contexto,
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              ],
            ),
          ),
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded, color: kAlnTextSec),
          color: kAlnSurface,
          onSelected: (v) async {
            if (v == 'horario') {
              final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
              if (t != null && context.mounted) {
                await _acao(context, ref, 'blocarHorario', {
                  'id': b.id,
                  'horario': '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
                });
              }
            } else if (v == 'adiar' && context.mounted) {
              await _acao(context, ref, 'adiarBatalha', {
                'id': b.id,
              }, ok: 'Renegociado para amanhã. Sem culpa: foco no que ficou.');
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'horario',
              child: Text('⏰ Blocar horário', style: alnText(13.5)),
            ),
            PopupMenuItem(
              value: 'adiar',
              child: Text('↪️ Renegociar para amanhã', style: alnText(13.5)),
            ),
          ],
        ),
      ],
    ),
  );
}

// ── Priorização em 5 camadas ──

Future<void> abrirPriorizacao(BuildContext context, WidgetRef ref, ZonaAcao z) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: kAlnBackground,
  builder: (_) => FractionallySizedBox(heightFactor: 0.92, child: _Priorizacao(z: z)),
);

class _Priorizacao extends ConsumerStatefulWidget {
  final ZonaAcao z;
  const _Priorizacao({required this.z});

  @override
  ConsumerState<_Priorizacao> createState() => _PriorizacaoState();
}

class _PriorizacaoState extends ConsumerState<_Priorizacao> {
  late final Set<String> _sel = {
    ...(widget.z.vital3.isNotEmpty ? widget.z.vital3.map((b) => b.id) : widget.z.sugestao),
  };
  bool _salvando = false;

  @override
  Widget build(BuildContext context) {
    final z = widget.z;
    final minutos = z.ranking.where((r) => _sel.contains(r.id)).fold<int>(0, (s, r) => s + (r.minutos ?? 0));
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text('🎯 Camadas de priorização', style: alnText(17, weight: FontWeight.w800)),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 64,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final c in z.camadas)
                  Container(
                    width: 190,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.all(8),
                    decoration: _card(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${c.n} ${c.emoji} ${c.titulo}', style: alnText(12, weight: FontWeight.w700)),
                        Text(
                          c.pergunta,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: alnText(10.5, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Text(
              'Ordem: 0 urgentes → 2 tarefa central → 3 vitais → 4 secundárias. Dentro de cada camada, os critérios acima desempatam. '
              'Selecione até 3 (pré-selecionadas). ${_sel.length}/3 · $minutos min'
              '${z.livreMin != null ? ' de ${z.livreMin} livres' : ''}',
              style: alnText(12, color: (z.livreMin != null && minutos > z.livreMin!) ? _vermelho : kAlnTextSec),
            ),
          ),
          Expanded(
            child: z.ranking.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Nenhuma tarefa candidata. Marque tarefas como vitais, dê datas ou ligue-as a planos e metas.',
                        textAlign: TextAlign.center,
                        style: alnText(13, color: kAlnTextSec),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    children: [
                      for (final (i, r) in z.ranking.indexed) ...[
                        if (i == 0 || z.ranking[i - 1].camada != r.camada)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
                            child: Text(
                              'Camada ${r.camada} · ${r.camadaTitulo} ${r.camadaEmoji}',
                              style: alnText(13, weight: FontWeight.w800, color: kCorAcao),
                            ),
                          ),
                        _LinhaRanking(
                          r: r,
                          camadas: z.camadas,
                          selecionada: _sel.contains(r.id),
                          sugerida: z.sugestao.contains(r.id),
                          naoFazer: z.naoFazer.contains(r.id),
                          onTap: () => setState(() {
                            if (_sel.contains(r.id)) {
                              _sel.remove(r.id);
                            } else if (_sel.length < 3) {
                              _sel.add(r.id);
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Vital 3 = no máximo 3. Tire uma para entrar outra.')),
                              );
                            }
                          }),
                        ),
                      ],
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary, minimumSize: const Size.fromHeight(50)),
              onPressed: _salvando
                  ? null
                  : () async {
                      setState(() => _salvando = true);
                      await _acao(context, ref, 'definirVital3', {'ids': _sel.toList()}, ok: '🎯 Vital 3 definido');
                      if (context.mounted) Navigator.pop(context);
                    },
              child: Text(_salvando ? 'Salvando…' : 'Definir meu Vital 3'),
            ),
          ),
        ],
      ),
    );
  }
}

class _LinhaRanking extends StatelessWidget {
  final BatalhaPriorizada r;
  final List<CamadaPrioridade> camadas;
  final bool selecionada;
  final bool sugerida;
  final bool naoFazer;
  final VoidCallback onTap;
  const _LinhaRanking({
    required this.r,
    required this.camadas,
    required this.selecionada,
    required this.sugerida,
    required this.naoFazer,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: onTap,
    child: Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: selecionada ? kAlnPrimary.withValues(alpha: 0.14) : kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: selecionada ? kAlnPrimary : kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                selecionada ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                color: selecionada ? kAlnPrimary : kAlnTextSec,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${r.sapo ? '🐸 ' : ''}${r.titulo}',
                  style: alnText(14, weight: FontWeight.w600, color: naoFazer ? kAlnTextSec : Colors.white),
                ),
              ),
              Text(
                '${r.score}',
                style: alnText(15, weight: FontWeight.w900, color: kCorAcao),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _tag('${r.quadranteEmoji} ${r.quadranteTitulo}'),
              if (sugerida) _tag('✨ sugerida'),
              if (r.minutos != null) _tag('${r.minutos} min'),
              _tag(_energiaEmoji[r.energia] ?? ''),
              for (final m in r.motivos) _tag(m),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final c in camadas) ...[
                Expanded(
                  child: Tooltip(
                    message: '${c.titulo}: ${r.camadas[c.chave] ?? 0}/${c.max}',
                    child: Column(
                      children: [
                        _barra((r.camadas[c.chave] ?? 0) / (c.max == 0 ? 1 : c.max), kCorAcao, altura: 4),
                        const SizedBox(height: 2),
                        Text(c.emoji, style: const TextStyle(fontSize: 10)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
            ],
          ),
          if (r.contexto.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(r.contexto, style: alnText(11, color: kAlnTextSec)),
          ],
        ],
      ),
    ),
  );

  Widget _tag(String t) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: kAlnSurfaceAlt, borderRadius: BorderRadius.circular(8)),
    child: Text(t, style: alnText(10.5, color: kAlnTextSec)),
  );
}

// ── Indicadores ──

class _Indicadores extends StatelessWidget {
  final ZonaAcao z;
  const _Indicadores({required this.z});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final col = c.maxWidth >= 620 ? 3 : 2;
      final w = (c.maxWidth - (col - 1) * 10) / col;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final i in z.indicadores)
            SizedBox(
              width: w,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: _card(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('${i.emoji} ${i.titulo}', style: alnText(12.5, weight: FontWeight.w700)),
                        ),
                        Text(
                          i.valor == null ? '—' : '${i.valor}${i.unidade}',
                          style: alnText(16, weight: FontWeight.w900, color: _corIndicador(i)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(i.detalhe, style: alnText(10.5, color: kAlnTextSec)),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );

  Color _corIndicador(IndicadorAcao i) {
    final v = i.valor;
    if (v == null) return kAlnTextSec;
    if (i.menorMelhor) return v <= 2 ? _verde : (v >= 4 ? _vermelho : kAlnGold);
    return v >= 70 ? _verde : (v >= 40 ? kAlnGold : _vermelho);
  }
}

// ── Calendário Vital ──

class _Calendario extends StatefulWidget {
  final ZonaAcao z;
  const _Calendario({required this.z});

  @override
  State<_Calendario> createState() => _CalendarioState();
}

class _CalendarioState extends State<_Calendario> {
  int _sel = 0;

  @override
  Widget build(BuildContext context) {
    final dias = widget.z.calendario;
    if (dias.isEmpty) return Text('Sem itens na agenda.', style: alnText(13, color: kAlnTextSec));
    final dia = dias[_sel.clamp(0, dias.length - 1)];
    final itens = ((dia['itens'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 64,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: dias.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final d = DateTime.tryParse('${dias[i]['dia']}') ?? DateTime.now();
              final n = ((dias[i]['itens'] as List?) ?? const []).length;
              final vitais = (dias[i]['vitais'] as num?)?.toInt() ?? 0;
              return GestureDetector(
                onTap: () => setState(() => _sel = i),
                child: Container(
                  width: 58,
                  decoration: BoxDecoration(
                    color: i == _sel ? kCorAcao.withValues(alpha: 0.25) : kAlnSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: i == _sel ? kCorAcao : kAlnBorder),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(i == 0 ? 'hoje' : _semana[d.weekday - 1], style: alnText(10.5, color: kAlnTextSec)),
                      Text('${d.day}', style: alnText(17, weight: FontWeight.w800)),
                      Text(vitais > 0 ? '⚔️$vitais' : '$n', style: alnText(10, color: kAlnTextSec)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: _card(),
          child: itens.isEmpty
              ? Text('Dia livre. Proteja tempo para uma batalha vital.', style: alnText(13, color: kAlnTextSec))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final it in itens)
                      InkWell(
                        onTap: it['rota'] == null ? null : () => context.push('${it['rota']}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 46,
                                child: Text('${it['horario'] ?? ''}', style: alnText(12, color: kAlnTextSec)),
                              ),
                              Icon(
                                it['feito'] == true ? Icons.check_circle_rounded : Icons.circle_outlined,
                                size: 16,
                                color: it['feito'] == true ? _verde : kAlnTextSec,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${it['vital'] == true ? '⚔️ ' : ''}${it['titulo']}',
                                  style: alnText(13, color: it['feito'] == true ? kAlnTextSec : Colors.white),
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
    );
  }
}

// ── Hábitos & Rotina ──

class _Habitos extends ConsumerWidget {
  final ZonaAcao z;
  const _Habitos({required this.z});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hs = z.habitosHoje;
    if (hs.isEmpty) {
      return Text('Nenhum hábito programado para hoje.', style: alnText(13, color: kAlnTextSec));
    }
    final feitos = hs.where((h) => h['feito'] == true).length;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _barra(feitos / hs.length, _verde)),
              const SizedBox(width: 10),
              Text(
                '$feitos/${hs.length}',
                style: alnText(13, weight: FontWeight.w800, color: _verde),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final h in hs)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: _verde,
              value: h['feito'] == true,
              onChanged: (v) => _concluir(context, ref, '${h['id']}', feito: v == true),
              title: Text('${h['titulo']}', style: alnText(13.5)),
              secondary: h['horario'] == null ? null : Text('${h['horario']}', style: alnText(12, color: kAlnTextSec)),
            ),
        ],
      ),
    );
  }
}

// ── Planos de Ação ──

class _Planos extends StatelessWidget {
  final ZonaAcao z;
  const _Planos({required this.z});

  @override
  Widget build(BuildContext context) {
    final carga = z.carga;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (z.planosFoco.isEmpty && z.planosAtivos.isEmpty)
          Text('Nenhum plano ativo. Crie um plano poderoso no Planner.', style: alnText(13, color: kAlnTextSec)),
        for (final p in z.planosFoco)
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => context.push('/alinhamento/planner/${p['_id']}'),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: _card(borda: kAlnGold.withValues(alpha: 0.4)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('${p['icone'] ?? '✅'} ', style: const TextStyle(fontSize: 18)),
                      Expanded(
                        child: Text('${p['titulo']}', style: alnText(14, weight: FontWeight.w700)),
                      ),
                      Text(
                        '${p['progresso'] ?? 0}%',
                        style: alnText(13, weight: FontWeight.w800, color: kAlnGold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _barra(((p['progresso'] as num?) ?? 0) / 100, kAlnGold),
                  if (p['proximaAcao'] is Map) ...[
                    const SizedBox(height: 6),
                    Text('▶ Próxima ação: ${(p['proximaAcao'] as Map)['titulo']}', style: alnText(12.5)),
                  ],
                  for (final b in ((p['batalhas'] as List?) ?? const []))
                    Text('⚔️ ${(b as Map)['titulo']}', style: alnText(11.5, color: kAlnTextSec)),
                ],
              ),
            ),
          ),
        for (final p in z.planosAtivos)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            onTap: () => context.push('/alinhamento/planner/${p['_id']}'),
            leading: Text('${p['icone'] ?? '✅'}', style: const TextStyle(fontSize: 18)),
            title: Text('${p['titulo']}', style: alnText(13.5)),
            subtitle: p['proximaAcao'] is Map
                ? Text('▶ ${(p['proximaAcao'] as Map)['titulo']}', style: alnText(11.5, color: kAlnTextSec))
                : null,
            trailing: Text('${p['progresso'] ?? 0}%', style: alnText(12, color: kAlnTextSec)),
          ),
        if (carga != null && carga['capacidadeMin'] != null) ...[
          const SizedBox(height: 6),
          Text(
            'Carga do dia: ${carga['totalMin']} de ${carga['capacidadeMin']} min (${carga['usoPct']}%)',
            style: alnText(12, color: carga['acima'] == true ? _vermelho : kAlnTextSec),
          ),
        ],
      ],
    );
  }
}

// ── Metas ──

class _Metas extends StatelessWidget {
  final ZonaAcao z;
  const _Metas({required this.z});

  @override
  Widget build(BuildContext context) {
    if (z.metas.isEmpty) return Text('Nenhuma meta ativa.', style: alnText(13, color: kAlnTextSec));
    return Column(
      children: [
        for (final m in z.metas)
          InkWell(
            onTap: () => context.push('/alinhamento/metas/${m['_id']}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${m['foco'] == true ? '⭐ ' : '🎯 '}${m['titulo']}',
                          style: alnText(13.5, weight: FontWeight.w600),
                        ),
                      ),
                      if (m['diasRestantes'] != null)
                        Text(
                          (m['diasRestantes'] as num) >= 0 ? '${m['diasRestantes']}d' : 'atrasada',
                          style: alnText(11.5, color: (m['diasRestantes'] as num) >= 0 ? kAlnTextSec : _vermelho),
                        ),
                      const SizedBox(width: 8),
                      Text(
                        '${m['progresso'] ?? 0}%',
                        style: alnText(12.5, weight: FontWeight.w800, color: kAlnGold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  _barra(((m['progresso'] as num?) ?? 0) / 100, kAlnGold, altura: 5),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── Tarefa Central da semana (fixada) ──

class _CentralSemana extends ConsumerWidget {
  final ZonaAcao z;
  const _CentralSemana({required this.z});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = z.semana['central'] is Map ? Map<String, dynamic>.from(z.semana['central'] as Map) : null;
    final blocos = ((c?['blocosHoje'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final livres = ((z.semana['livresHoje'] as List?) ?? const []).length;
    const cor = Color(0xFF1F7A68);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.push('/alinhamento/semana'),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: _card(borda: cor),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '🏆 Tarefa Central da semana',
                    style: alnText(13, weight: FontWeight.w800, color: const Color(0xFF34D399)),
                  ),
                ),
                Text(
                  z.semana['planejada'] == true ? '🎯 semana planejada' : '🎯 planejar semana',
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (c == null)
              Text('Sem tarefa central. Toque para planejar a semana pelas camadas.', style: alnText(13.5))
            else ...[
              Text(
                '${c['feita'] == true ? '✅ ' : ''}${c['titulo'] ?? ''}',
                style: alnText(16, weight: FontWeight.w800),
              ),
              if (c['resultado'] != null) Text('${c['resultado']}', style: alnText(12, color: kAlnTextSec)),
              const SizedBox(height: 6),
              Text(
                blocos.isEmpty
                    ? 'Nenhum bloco da central hoje.'
                    : 'Hoje: ${blocos.map((b) => '${b['horario'] ?? ''} (${b['minutos']}min)${b['feito'] == true ? ' ✓' : ''}').join(' · ')}',
                style: alnText(12.5),
              ),
            ],
            if (livres > 0)
              Text('⏳ $livres bloco(s) livre(s) hoje para secundárias', style: alnText(11.5, color: kAlnTextSec)),
          ],
        ),
      ),
    );
  }
}

// ── Metas de hoje (÷ 365 e replanejada) ──

class _MetasHoje extends ConsumerWidget {
  const _MetasHoje();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(metasHojeProvider)
      .maybeWhen(
        orElse: () => const SizedBox.shrink(),
        data: (metas) => metas.isEmpty
            ? const SizedBox.shrink()
            : Container(
                padding: const EdgeInsets.all(14),
                decoration: _card(borda: const Color(0xFFF5B82E).withValues(alpha: 0.5)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('🎯 Metas de hoje', style: alnText(15.5, weight: FontWeight.w800)),
                        ),
                        TextButton(
                          onPressed: () => context.push('/alinhamento/metas-planner'),
                          child: const Text('Planner de Metas'),
                        ),
                      ],
                    ),
                    for (final m in metas.take(6)) ...[
                      MetaRitmoTile(m: m),
                      Text(
                        '✅ Hoje: +${m.feitoHoje ?? 0} de ${m.ritmo['diarioReplanejado'] ?? '—'} ${m.unidade ?? ''} (diária replanejada)',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                    ],
                  ],
                ),
              ),
      );
}
