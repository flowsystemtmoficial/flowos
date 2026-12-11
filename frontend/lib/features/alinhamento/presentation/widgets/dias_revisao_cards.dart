import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/dias.dart';
import '../alinhamento_theme.dart';

const _ciano = Color(0xFF22D3EE);
const _rituais = [
  ('treinar', '🏆', 'Treinar'),
  ('leitura', '📚', 'Ler'),
  ('meditar', '🧠', 'Meditar'),
  ('pesquisar', '🔎', 'Pesquisar'),
  ('visualizacao', '👁️', 'Visualizar'),
  ('dieta', '🥗', 'Alimentação saudável'),
];

String _dataApi(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

class DiasRevisaoCards extends StatefulWidget {
  final List<DiaCiclo> dias;
  const DiasRevisaoCards({super.key, required this.dias});

  @override
  State<DiasRevisaoCards> createState() => _DiasRevisaoCardsState();
}

class _DiasRevisaoCardsState extends State<DiasRevisaoCards> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _navegar(double distancia) {
    if (!_scroll.hasClients) return;
    final destino = (_scroll.offset + distancia).clamp(0.0, _scroll.position.maxScrollExtent);
    _scroll.animateTo(destino, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final largura = (constraints.maxWidth - 24).clamp(0.0, 320.0);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.dias.length > 1)
            Row(
              children: [
                Text('Arraste para ver os dias', style: alnText(12, color: kAlnTextSec)),
                const Spacer(),
                IconButton(
                  tooltip: 'Dias anteriores no carrossel',
                  onPressed: () => _navegar(-(largura + 16)),
                  icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
                ),
                IconButton(
                  tooltip: 'Próximos dias no carrossel',
                  onPressed: () => _navegar(largura + 16),
                  icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ),
              ],
            ),
          ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
                PointerDeviceKind.stylus,
              },
            ),
            child: Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              scrollbarOrientation: ScrollbarOrientation.bottom,
              child: SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, dia) in widget.dias.indexed)
                      Padding(
                        padding: EdgeInsets.only(right: i < widget.dias.length - 1 ? 16 : 0),
                        child: SizedBox(
                          width: largura,
                          child: _DiaCard(key: ValueKey(_dataApi(dia.dia)), dia: dia),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _DiaCard extends ConsumerStatefulWidget {
  final DiaCiclo dia;
  const _DiaCard({super.key, required this.dia});

  @override
  ConsumerState<_DiaCard> createState() => _DiaCardState();
}

class _DiaCardState extends ConsumerState<_DiaCard> {
  bool _salvando = false;

  Future<void> _alterar(Future<void> Function() salvar) async {
    setState(() => _salvando = true);
    try {
      await salvar();
      ref.invalidate(diaProvider(_dataApi(widget.dia.dia)));
      ref.invalidate(diasProvider);
      ref.invalidate(zonaRevisaoProvider);
      ref.invalidate(zonaAlinhamentoProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _ritual(String chave, bool valor) async {
    final d = ref.read(diaProvider(_dataApi(widget.dia.dia))).valueOrNull ?? widget.dia;
    if (!valor &&
        ((chave == 'treinar' && ((d.intDe('treinoMin') ?? 0) > 0 || d.corridasDia != null)) ||
            (chave == 'leitura' && (d.intDe('leituraMin') ?? 0) > 0) ||
            (chave == 'meditar' && (d.intDe('meditacaoMin') ?? 0) > 0))) {
      await _abrir();
      return;
    }
    await _alterar(() {
      final campos = <String, dynamic>{'dia': _dataApi(widget.dia.dia)};
      if (chave == 'meditar') {
        campos['meditacaoManha'] = valor;
        if (!valor) campos['meditacaoNoite'] = false;
      } else {
        campos[chave] = valor;
      }
      return ref.read(alinhamentoRepositoryProvider).salvarDia(campos);
    });
  }

  Future<void> _abrir() async {
    await context.push('/alinhamento/dias/${_dataApi(widget.dia.dia)}');
    if (!mounted) return;
    ref.invalidate(diaProvider(_dataApi(widget.dia.dia)));
    ref.invalidate(diasProvider);
    ref.invalidate(zonaRevisaoProvider);
  }

  @override
  Widget build(BuildContext context) {
    final detalhe = ref.watch(diaProvider(_dataApi(widget.dia.dia)));
    final d = detalhe.valueOrNull ?? widget.dia;
    final hoje = DateUtils.isSameDay(d.dia, DateTime.now());
    final nome = DateFormat('EEEE', 'pt_BR').format(d.dia);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(hoje ? '▣ Hoje 👊' : d.diaSemana, style: alnText(14, weight: FontWeight.w700)),
            const Spacer(),
            Text('${d.dia.day}', style: alnText(12, color: kAlnTextSec)),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFF49343E).withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: _abrir,
                  child: _CapaDia(nome: nome),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '🔮  ${DateFormat('d MMM', 'pt_BR').format(d.dia)}',
                        style: alnText(16, weight: FontWeight.w800),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '🏆 Disciplina: ${d.habitosFeitos}/${d.habitosProgramados} hábitos',
                        style: alnText(12.5, color: const Color(0xFFD4CBD0)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: LinearProgressIndicator(
                              value: d.scoreAcao.clamp(0, 100) / 100,
                              minHeight: 6,
                              backgroundColor: Colors.white12,
                              color: _ciano,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text('${d.scoreAcao}% ❄️', style: alnText(12)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const _Faixa(titulo: 'NÃO NEGOCIÁVEIS ⚜️', cor: _ciano),
                      for (final (chave, emoji, titulo) in _rituais)
                        _CheckDia(
                          titulo: '$emoji  $titulo',
                          marcado: d.rituais[chave] == true,
                          onChanged: _salvando || detalhe.isLoading || detalhe.hasError
                              ? null
                              : (v) => _ritual(chave, v),
                        ),
                      const SizedBox(height: 12),
                      const _Faixa(titulo: 'MAUS HÁBITOS 🚨', cor: Color(0xFFF87171)),
                      if (detalhe.isLoading)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: LinearProgressIndicator(color: _ciano),
                        )
                      else if (detalhe.hasError)
                        TextButton(
                          onPressed: () => ref.invalidate(diaProvider(_dataApi(d.dia))),
                          child: const Text('Tentar carregar hábitos novamente'),
                        )
                      else if (d.mausHabitosDia.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text('Nenhum mau hábito cadastrado.', style: alnText(12, color: kAlnTextSec)),
                        )
                      else
                        for (final habito in d.mausHabitosDia)
                          _CheckDia(
                            titulo: habito.titulo,
                            marcado: habito.resistido,
                            onChanged: _salvando
                                ? null
                                : (v) => _alterar(
                                    () => ref
                                        .read(alinhamentoRepositoryProvider)
                                        .toggleMauHabitoDia(habito.id, dia: _dataApi(d.dia), resistido: v),
                                  ),
                          ),
                      Text('✓ = resisti ao mau hábito', style: alnText(10, color: kAlnTextSec)),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _abrir,
                        icon: const Icon(Icons.notes_rounded, size: 17),
                        label: const Text('Adicionar avaliação comportamental'),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFC4B5BD),
                          alignment: Alignment.centerLeft,
                          padding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CapaDia extends StatelessWidget {
  final String nome;
  const _CapaDia({required this.nome});

  @override
  Widget build(BuildContext context) => Container(
    height: 170,
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF00B8CA), Color(0xFF005C78), Color(0xFF082F49)],
      ),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          top: -12,
          left: 8,
          child: Text(
            nome.replaceAll('-feira', '').toUpperCase(),
            style: alnText(64, weight: FontWeight.w900, color: Colors.white.withValues(alpha: 0.08)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(nome.toUpperCase(), style: alnText(32, weight: FontWeight.w900, spacing: -1)),
              ),
              const SizedBox(height: 6),
              Text(
                'BEAST MODE ON',
                style: alnText(21, weight: FontWeight.w800, color: _ciano.withValues(alpha: 0.7), spacing: 1.5),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Faixa extends StatelessWidget {
  final String titulo;
  final Color cor;
  const _Faixa({required this.titulo, required this.cor});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
    color: cor.withValues(alpha: 0.18),
    child: Text(
      titulo,
      textAlign: TextAlign.center,
      style: alnText(12, weight: FontWeight.w800),
    ),
  );
}

class _CheckDia extends StatelessWidget {
  final String titulo;
  final bool marcado;
  final ValueChanged<bool>? onChanged;
  const _CheckDia({required this.titulo, required this.marcado, required this.onChanged});

  @override
  Widget build(BuildContext context) => CheckboxListTile(
    value: marcado,
    onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false),
    title: Text(titulo, style: alnText(13, color: const Color(0xFFE5DDE1))),
    activeColor: _ciano,
    checkColor: const Color(0xFF082F49),
    side: const BorderSide(color: Color(0xFFACA0A6)),
    controlAffinity: ListTileControlAffinity.leading,
    contentPadding: EdgeInsets.zero,
    dense: true,
    visualDensity: VisualDensity.compact,
  );
}
