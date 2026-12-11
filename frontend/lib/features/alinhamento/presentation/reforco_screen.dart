import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/zona.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show corScore;
import 'visoes_infinitas_screen.dart' show SentimentoVisoesSecao;
import 'zona_screen.dart' show invalidarZona;

const _acoesMeta = [
  ('concluir', '🏆 Concluir'),
  ('proximo', '➡️ Próximo ciclo'),
  ('ajustar', '🎚️ Ajustar alvo'),
  ('descartar', '🚫 Lista do Não'),
];
const _acoesProjeto = [('proximo', '➡️ Continua'), ('concluir', '✅ Concluir'), ('pausar', '⏸️ Pausar')];
const _acoesSonho = [('manter', '💭 Manter'), ('pausar', '⏸️ Pausar'), ('nao', '🚫 Lista do Não')];

/// Revisão do ciclo com Reforço: as decisões voltam para "Crie o Plano".
class ReforcoCicloScreen extends ConsumerWidget {
  final String cicloId;
  const ReforcoCicloScreen({super.key, required this.cicloId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🔁 Revisão do ciclo · Reforço', style: alnText(17, weight: FontWeight.w800)),
      ),
      body: ref
          .watch(reforcoProvider(cicloId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (c) => _ReforcoForm(c: c),
          ),
    );
  }
}

class _ReforcoForm extends ConsumerStatefulWidget {
  final ReforcoCtx c;
  const _ReforcoForm({required this.c});

  @override
  ConsumerState<_ReforcoForm> createState() => _ReforcoFormState();
}

class _ReforcoFormState extends ConsumerState<_ReforcoForm> {
  late final Map<String, String> _metas = {for (final m in widget.c.metas) m.id: m.sugestao};
  late final Map<String, String> _processos = {for (final m in widget.c.metas) m.id: m.sugestaoProcesso};
  late final Map<String, TextEditingController> _alvos = {
    for (final m in widget.c.metas) m.id: TextEditingController(text: m.alvo == null ? '' : _num(m.alvo!)),
  };
  late final Map<String, String> _projetos = {for (final p in widget.c.projetos) p.id: 'proximo'};
  late final Map<String, String> _sonhos = {for (final s in widget.c.sonhos) s.id: 'manter'};
  late final Map<String, TextEditingController> _pilares = {
    for (final p in widget.c.pilares)
      p.id: TextEditingController(text: p.metaSemanalMin == null ? '' : _num(p.metaSemanalMin! / 60)),
  };
  final _aprendizado = TextEditingController();
  late final _proximoTitulo = TextEditingController(text: _sugerirTitulo(widget.c.cicloTitulo));
  final _proximaVisao = TextEditingController();
  bool _criarProximo = true;
  int? _carreira;
  String? _destravou;
  String? _faltou;
  bool _salvando = false;

  static String _num(num v) => v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1).replaceAll('.', ',');

  static String _sugerirTitulo(String atual) {
    final m = RegExp(r'(\d+)').firstMatch(atual);
    if (m == null) return 'Próximo ciclo';
    return atual.replaceFirst(m.group(1)!, '${int.parse(m.group(1)!) + 1}');
  }

  @override
  void dispose() {
    for (final c in [..._alvos.values, ..._pilares.values, _aprendizado, _proximoTitulo, _proximaVisao]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _aplicar() async {
    final c = widget.c;
    setState(() => _salvando = true);
    try {
      final r = await ref.read(alinhamentoRepositoryProvider).aplicarReforco({
        'cicloId': c.cicloId,
        'metas': [
          for (final m in c.metas)
            {
              'id': m.id,
              'acao': _metas[m.id],
              'processo': _processos[m.id],
              if (_metas[m.id] == 'ajustar')
                'novoAlvo': double.tryParse(_alvos[m.id]!.text.trim().replaceAll(',', '.')),
            },
        ],
        'projetos': [
          for (final p in c.projetos) {'id': p.id, 'acao': _projetos[p.id]},
        ],
        'sonhos': [
          for (final s in c.sonhos) {'id': s.id, 'acao': _sonhos[s.id]},
        ],
        'pilares': [
          for (final p in c.pilares)
            if (_pilares[p.id]!.text.trim().isNotEmpty || p.metaSemanalMin != null)
              {
                'id': p.id,
                'metaSemanalMin': () {
                  final h = double.tryParse(_pilares[p.id]!.text.trim().replaceAll(',', '.'));
                  return h == null ? null : (h * 60).round();
                }(),
              },
        ],
        'aprendizado': _aprendizado.text.trim(),
        'carreiraAlinhada': _carreira,
        'habilidadeDestravou': _destravou,
        'habilidadeFaltou': _faltou,
        if (_criarProximo) 'proximoCiclo': {'titulo': _proximoTitulo.text.trim(), 'visao': _proximaVisao.text.trim()},
      });
      invalidarZona(ref);
      ref.invalidate(ciclosProvider);
      ref.invalidate(metasProvider);
      ref.invalidate(pilaresProvider);
      ref.invalidate(visionBoardProvider);
      ref.invalidate(projetosProvider);
      ref.invalidate(listaNaoProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('🔁 Reforço aplicado: o plano foi ajustado.')));
      final novo = r['proximoCicloId'] as String?;
      if (novo != null) {
        context.pushReplacement('/alinhamento/ciclos/$novo');
      } else {
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Widget _secao(String emoji, String titulo, String dica) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$emoji $titulo', style: alnText(17, weight: FontWeight.w800)),
        Text(dica, style: alnText(12.5, color: kAlnTextSec)),
      ],
    ),
  );

  Widget _escolha(List<(String, String)> opcoes, String? atual, ValueChanged<String> set) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (v, l) in opcoes)
        ChoiceChip(
          selected: atual == v,
          onSelected: (_) => set(v),
          label: Text(l),
          labelStyle: alnText(12, weight: FontWeight.w600, color: atual == v ? Colors.white : kAlnTextSec),
          selectedColor: kAlnPrimary.withValues(alpha: 0.35),
          backgroundColor: kAlnSurfaceAlt,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return ListView(
      padding: const EdgeInsets.only(bottom: 48),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.cicloTitulo, style: alnText(22, weight: FontWeight.w800)),
              Text(
                'Execução média ${c.scoreMedio == null ? '—' : '${c.scoreMedio}%'} (alvo 85%) · termina ${dataLonga(c.fim)}',
                style: alnText(13, weight: FontWeight.w700, color: corScore(c.scoreMedio)),
              ),
              const SizedBox(height: 8),
              const AlnCitacao(
                'Reforço: o que você aprendeu neste ciclo volta para o plano. Decida o que continua, o que se ajusta e o que fica de fora.',
              ),
              _secao(
                '🎯',
                'Metas do ciclo',
                'Concluir, levar para o próximo ciclo, ajustar o alvo ou descartar (Lista do Não). '
                    'Atingiu o resultado? Mantenha o processo. Não atingiu? Mude o processo até atingir.',
              ),
              if (c.metas.isEmpty) Text('Nenhuma meta neste ciclo.', style: alnText(13, color: kAlnTextSec)),
              for (final m in c.metas)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(m.titulo, style: alnText(14, weight: FontWeight.w700)),
                          ),
                          Text(
                            '${m.progresso}%',
                            style: alnText(13, weight: FontWeight.w900, color: corScore(m.progresso)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _escolha(_acoesMeta, _metas[m.id], (v) => setState(() => _metas[m.id] = v)),
                      const SizedBox(height: 8),
                      Text(
                        m.processos.isEmpty
                            ? '⚙️ Processo: nenhum hábito/tarefa ligado a esta meta.'
                            : '⚙️ Processo: ${m.processos.map((p) => '${p.titulo} (${p.feitos}×)').join(' · ')}',
                        style: alnText(12, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 6),
                      _escolha(
                        const [('manter', '✅ Manter processo'), ('mudar', '🔧 Mudar processo')],
                        _processos[m.id],
                        (v) => setState(() => _processos[m.id] = v),
                      ),
                      if (_metas[m.id] == 'ajustar')
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: TextField(
                            controller: _alvos[m.id],
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: alnText(14),
                            decoration: alnInputDecoration(
                              label: 'Novo alvo${m.unidade != null ? ' (${m.unidade})' : ''}',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              if (c.projetos.isNotEmpty) ...[
                _secao('📁', 'Projetos do ciclo', 'Continua no próximo ciclo, concluído ou pausado de propósito.'),
                for (final p in c.projetos)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${p.icone ?? '📁'} ${p.titulo}', style: alnText(14, weight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        _escolha(_acoesProjeto, _projetos[p.id], (v) => setState(() => _projetos[p.id] = v)),
                      ],
                    ),
                  ),
              ],
              if (c.sonhos.isNotEmpty) ...[
                _secao('💭', 'Grandes Sonhos', 'Eles ainda são o que você quer conquistar?'),
                for (final s in c.sonhos)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${s.icone ?? '🚀'} ${s.titulo}', style: alnText(14, weight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        _escolha(_acoesSonho, _sonhos[s.id], (v) => setState(() => _sonhos[s.id] = v)),
                      ],
                    ),
                  ),
              ],
              if (c.pilares.isNotEmpty) ...[
                if (c.habilidades.isNotEmpty) ...[
                  _secao('🧠', 'Habilidades', 'Qual habilidade mais destravou meus resultados? Qual faltou?'),
                  Text('🔓 Mais destravou', style: alnText(12.5, weight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  _escolha(
                    [for (final h in c.habilidades) (h.id, h.nome)],
                    _destravou,
                    (v) => setState(() => _destravou = _destravou == v ? null : v),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '🧩 Faltou (vira habilidade ativa no próximo ciclo)',
                    style: alnText(12.5, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  _escolha(
                    [for (final h in c.habilidades) (h.id, h.nome)],
                    _faltou,
                    (v) => setState(() => _faltou = _faltou == v ? null : v),
                  ),
                ],
                _secao(
                  '💼',
                  'Carreira',
                  'Minha carreira está alinhada aos meus valores? (1–5) — uma das decisões mais importantes da vida.',
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (var n = 1; n <= 5; n++)
                      ChoiceChip(
                        selected: _carreira == n,
                        onSelected: (s) => setState(() => _carreira = s ? n : null),
                        label: Text('$n'),
                        showCheckmark: false,
                      ),
                  ],
                ),
                _secao('🏠', 'Pilares da Vida', 'Quanto tempo por semana cada pilar merece no próximo ciclo? (horas)'),
                for (final p in c.pilares)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${p.icone ?? '🏛️'} ${p.titulo}', style: alnText(13.5, weight: FontWeight.w700)),
                              Text(
                                'Equilíbrio ${p.equilibrio}% · ${(p.minutosSemana / 60).toStringAsFixed(1)}h nesta semana',
                                style: alnText(11.5, color: corScore(p.equilibrio)),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 90,
                          child: TextField(
                            controller: _pilares[p.id],
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: alnText(14),
                            decoration: alnInputDecoration(label: 'h/sem'),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              _secao('💡', 'Aprendizado do ciclo', 'O maior aprendizado vai para o Segundo Cérebro (#insight).'),
              TextField(
                controller: _aprendizado,
                minLines: 2,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                style: alnText(14),
                decoration: alnInputDecoration(hint: 'O que funcionou e o que muda no próximo ciclo?'),
              ),
              const SizedBox(height: 22),
              const SentimentoVisoesSecao(),
              _secao('🗓️', 'Próximo ciclo', 'Já começa com as metas e projetos que continuam.'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _criarProximo,
                onChanged: (v) => setState(() => _criarProximo = v),
                title: Text('Criar o próximo ciclo agora', style: alnText(14)),
              ),
              if (_criarProximo) ...[
                TextField(
                  controller: _proximoTitulo,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Nome do próximo ciclo'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _proximaVisao,
                  minLines: 2,
                  maxLines: 5,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Visão do próximo ciclo'),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                  onPressed: _salvando ? null : _aplicar,
                  child: _salvando
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text('🔁 Aplicar reforço e encerrar o ciclo', style: alnText(15, weight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Revisão do ano (macrociclo anual).
class RevisaoAnoScreen extends ConsumerWidget {
  final int? ano;
  const RevisaoAnoScreen({super.key, this.ano});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🎆 Revisão do ano', style: alnText(17, weight: FontWeight.w800)),
      ),
      body: ref
          .watch(revisaoAnoProvider(ano))
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (c) => _AnoForm(c: c),
          ),
    );
  }
}

class _AnoForm extends ConsumerStatefulWidget {
  final RevisaoAnoCtx c;
  const _AnoForm({required this.c});

  @override
  ConsumerState<_AnoForm> createState() => _AnoFormState();
}

class _AnoFormState extends ConsumerState<_AnoForm> {
  late final _destaques = TextEditingController(text: widget.c.revisao?['destaques'] as String?);
  late final _licoes = TextEditingController(text: widget.c.revisao?['licoes'] as String?);
  late final _palavra = TextEditingController(text: widget.c.revisao?['palavra'] as String?);
  late final _proximo = TextEditingController(text: widget.c.revisao?['proximo'] as String?);
  late int? _nota = (widget.c.revisao?['nota'] as num?)?.toInt();
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_destaques, _licoes, _palavra, _proximo]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarRevisaoAno({
        'ano': widget.c.ano,
        'destaques': _destaques.text.trim(),
        'licoes': _licoes.text.trim(),
        'palavra': _palavra.text.trim(),
        'nota': _nota,
        'proximo': _proximo.text.trim(),
      });
      ref.invalidate(revisaoAnoProvider);
      ref.invalidate(insightsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('🎆 Revisão do ano salva.')));
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final n = c.numeros;
    String v(String k) => n[k] == null ? '—' : '${n[k]}';
    final kpis = [
      ('⚔️ Batalhas vitais', v('vitaisVencidas')),
      ('⏱️ Horas executadas', n['minutos'] == null ? '—' : '${((n['minutos'] as num) / 60).round()}'),
      ('🔁 Hábitos', n['habitosPct'] == null ? '—' : '${n['habitosPct']}%'),
      ('🎯 Metas atingidas', v('metasAtingidas')),
      ('🏆 Conquistas', '${(n['conquistas'] as num? ?? 0) + (n['marcos'] as num? ?? 0)}'),
      ('🏅 Vitórias', v('vitorias')),
      ('📚 Livros lidos', v('livrosLidos')),
      ('💡 Insights', v('insights')),
      ('🔍 Revisões semanais', v('revisoesSemanais')),
    ];
    InputDecoration dec(String l, String h) => alnInputDecoration(label: l, hint: h);
    return ListView(
      padding: const EdgeInsets.only(bottom: 48),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${c.ano}', style: alnText(32, weight: FontWeight.w900, spacing: -1)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 18,
                runSpacing: 12,
                children: [
                  for (final (l, x) in kpis)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(x, style: alnText(19, weight: FontWeight.w900)),
                        Text(l, style: alnText(11.5, color: kAlnTextSec)),
                      ],
                    ),
                ],
              ),
              if (n['ansiedade'] != null || n['estresse'] != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Média do ano — ansiedade ${n['ansiedade'] ?? '—'} · estresse ${n['estresse'] ?? '—'} · procrastinação ${n['procrastinacao'] ?? '—'} (de 5)',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
              ],
              if (c.metasAtingidas.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('🎯 Metas atingidas', style: alnText(14, weight: FontWeight.w800)),
                for (final m in c.metasAtingidas.take(12)) Text('• $m', style: alnText(12.5)),
              ],
              if (c.ciclos.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('🗓️ Ciclos de 12 semanas', style: alnText(14, weight: FontWeight.w800)),
                for (final ci in c.ciclos)
                  Text('• ${ci['titulo']} — execução ${ci['scoreMedio'] ?? '—'}%', style: alnText(12.5)),
              ],
              const SizedBox(height: 22),
              const SentimentoVisoesSecao(),
              const SizedBox(height: 18),
              TextField(
                controller: _destaques,
                minLines: 2,
                maxLines: 6,
                style: alnText(14),
                decoration: dec('🌟 Destaques do ano', 'Do que você mais se orgulha?'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _licoes,
                minLines: 2,
                maxLines: 6,
                style: alnText(14),
                decoration: dec('💡 Lições', 'O que este ano te ensinou? (vai para o Segundo Cérebro)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _palavra,
                style: alnText(14),
                decoration: dec('🔤 Palavra do próximo ano', 'Ex: Foco, Coragem, Saúde'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _proximo,
                minLines: 2,
                maxLines: 6,
                style: alnText(14),
                decoration: dec('🧭 Próximo ano', 'Os sonhos, pilares e metas que guiarão o próximo ano'),
              ),
              const SizedBox(height: 12),
              Text('Nota do ano', style: alnText(13, weight: FontWeight.w700)),
              Wrap(
                spacing: 6,
                children: [
                  for (var i = 1; i <= 5; i++)
                    ChoiceChip(
                      selected: _nota == i,
                      onSelected: (_) => setState(() => _nota = i),
                      label: Text('⭐' * i),
                      showCheckmark: false,
                    ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                  onPressed: _salvando ? null : _salvar,
                  child: Text('Salvar revisão do ano', style: alnText(15, weight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Todos os insights num só lugar: Segundo Cérebro, projetos, conquistas, revisões, fechamentos e ciclos.
class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  int _dias = 90;
  String? _origem;

  static const _origens = {
    'cerebro': '🧠 Cérebro',
    'projeto': '📁 Projetos',
    'conquista': '🏆 Conquistas',
    'revisao': '🔍 Revisões',
    'dia': '🌙 Dias',
    'ciclo': '🗓️ Ciclos',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('💡 Insights', style: alnText(18, weight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAlnPrimary,
        foregroundColor: Colors.white,
        onPressed: () async {
          final t = await alnEditarTexto(context, titulo: 'Novo insight', texto: '');
          if (t == null || t.trim().isEmpty) return;
          await ref.read(alinhamentoRepositoryProvider).createNota({
            'texto': t.trim(),
            'para': 'recurso',
            'tags': ['insight'],
          });
          ref.invalidate(insightsProvider);
        },
        icon: const Text('💡'),
        label: const Text('Capturar'),
      ),
      body: ref
          .watch(insightsProvider(_dias))
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (itens) {
              final lista = _origem == null ? itens : itens.where((i) => i.origem == _origem).toList();
              return ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final d in [30, 90, 365])
                              ChoiceChip(
                                selected: _dias == d,
                                onSelected: (_) => setState(() => _dias = d),
                                label: Text(d == 365 ? '1 ano' : '$d dias'),
                                showCheckmark: false,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final e in _origens.entries)
                              ChoiceChip(
                                selected: _origem == e.key,
                                onSelected: (_) => setState(() => _origem = _origem == e.key ? null : e.key),
                                label: Text('${e.value} · ${itens.where((i) => i.origem == e.key).length}'),
                                showCheckmark: false,
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (lista.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              'Nenhum insight neste período.',
                              textAlign: TextAlign.center,
                              style: alnText(14, color: kAlnTextSec),
                            ),
                          ),
                        for (final i in lista)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: kAlnSurface,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: i.rota == null ? null : () => context.push(i.rota!),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${i.emoji} ${i.titulo}${i.data != null ? ' · ${dataLonga(i.data!)}' : ''}',
                                        style: alnText(11.5, weight: FontWeight.w700, color: kAlnTextSec),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(i.texto, style: alnText(13.5).copyWith(height: 1.4)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }
}
