part of 'triforce_imobgrowth_niche_focus_screen.dart';

// Capítulos do mapeamento do nicho (perfil, dores, jornada, players, abordagem, tendências,
// teses e fontes). Compartilha ImobReveal, ImobGradientText e as cores da tela do nicho.

const _kStageColors = {
  'atrai': Color(0xFF38BDF8),
  'captura': Color(0xFF818CF8),
  'converte': Color(0xFF10B981),
  'entrega': Color(0xFFF59E0B),
  'fideliza': Color(0xFFF472B6),
};

Widget? _mapBody(String text, {Color color = Colors.white70, IconData? icon, Color? iconColor, double size = 13}) {
  if (text.trim().isEmpty) return null;
  final t = Text(text, style: alnText(size, color: color).copyWith(height: 1.5));
  if (icon == null) return t;
  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 14, color: iconColor)),
    const SizedBox(width: 7),
    Expanded(child: t),
  ]);
}

Widget _mapLabeled(String label, Widget child, Color color) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: alnText(9.5, weight: FontWeight.w800, color: color, spacing: 1.3)),
      const SizedBox(height: 6),
      child,
    ]);

Widget _mapChips(List<String> items, Color color) => Wrap(spacing: 8, runSpacing: 8, children: [
      for (final p in items)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: color.withValues(alpha: 0.5))),
          child: Text(p, style: alnText(11.5, weight: FontWeight.w600)),
        ),
    ]);

/// Duas colunas em tela larga, uma sobre a outra em tela estreita.
Widget _mapTwoCols(Widget a, Widget b, {int flexA = 1, int flexB = 1, double gap = 40, double breakpoint = 820}) =>
    LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < breakpoint) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, SizedBox(height: gap / 2), b]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: flexA, child: a),
        SizedBox(width: gap),
        Expanded(flex: flexB, child: b),
      ]);
    });

// ───────────────────────────── Quem é ─────────────────────────────

class _MapProfile extends StatelessWidget {
  final ImobNicheProfile p;
  const _MapProfile({required this.p});

  @override
  Widget build(BuildContext context) {
    final left = <Widget>[
      if (p.quem.isNotEmpty) Text(p.quem, style: alnText(17, weight: FontWeight.w700).copyWith(height: 1.45)),
      if (p.decisor.isNotEmpty) _mapLabeled('QUEM DECIDE', _mapBody(p.decisor, size: 14)!, kImobAccent),
      if (p.porte.isNotEmpty) _mapLabeled('PORTE', _mapBody(p.porte, size: 14)!, _kIndigo),
      if (p.rotina.isNotEmpty) _mapLabeled('A ROTINA', _mapBody(p.rotina, size: 14)!, _kFocus),
    ];
    final right = <Widget>[
      if (p.ferramentas.isNotEmpty) _mapLabeled('O QUE JÁ USAM', _mapChips(p.ferramentas, kImobAccent), kImobAccent),
      if (p.comoFalam.isNotEmpty)
        _mapLabeled(
          'COMO ELES FALAM',
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final q in p.comoFalam)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.fromLTRB(16, 2, 0, 2),
                decoration: const BoxDecoration(border: Border(left: BorderSide(color: _kPink, width: 3))),
                child: Text('“$q”', style: alnText(14, weight: FontWeight.w600, color: Colors.white).copyWith(height: 1.45)),
              ),
          ]),
          _kPink,
        ),
    ];
    Widget col(List<Widget> items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, w) in items.indexed) Padding(padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 20), child: w),
        ]);
    if (right.isEmpty) return col(left);
    if (left.isEmpty) return col(right);
    return _mapTwoCols(col(left), col(right), flexA: 6, flexB: 5);
  }
}

// ───────────────────────────── Dores ─────────────────────────────

class _MapPains extends StatelessWidget {
  final List<ImobNichePain> items;
  const _MapPains({required this.items});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, d) in items.indexed)
          ImobReveal(
            delayMs: 70 * (i % 6),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: kAlnBorder))),
              child: _mapTwoCols(
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    width: 44,
                    child: Text('${i + 1}'.padLeft(2, '0'), style: alnText(22, weight: FontWeight.w900, color: _kBad.withValues(alpha: 0.6))),
                  ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(d.titulo, style: alnText(17, weight: FontWeight.w800)),
                        if (kImobPainFrequencies[d.frequencia] != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: _kBad.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
                            child: Text(kImobPainFrequencies[d.frequencia]!.toUpperCase(),
                                style: alnText(9, weight: FontWeight.w900, color: _kBad, spacing: 0.8)),
                          ),
                      ]),
                      if (d.onde.isNotEmpty) ...[const SizedBox(height: 4), _mapBody(d.onde)!],
                    ]),
                  ),
                ]),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (d.custo.isNotEmpty)
                    _mapBody(d.custo, color: Colors.white, icon: Icons.payments_outlined, iconColor: _kBad, size: 14)!,
                  if (d.evidencia.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _mapBody(d.evidencia, color: kAlnTextSec, icon: Icons.fact_check_outlined, iconColor: kAlnTextSec, size: 12)!,
                  ],
                ]),
                flexA: 6,
                flexB: 5,
                gap: 24,
              ),
            ),
          ),
        Container(height: 1, color: kAlnBorder),
      ]);
}

// ───────────────────────────── Jornada ─────────────────────────────

class _MapJourney extends StatefulWidget {
  final List<ImobJourneyStage> stages;
  const _MapJourney({required this.stages});

  @override
  State<_MapJourney> createState() => _MapJourneyState();
}

class _MapJourneyState extends State<_MapJourney> {
  int _sel = 0;

  int _level(ImobJourneyStage s) => {'baixa': 1, 'media': 2, 'alta': 3}[s.intensidadeIa] ?? 0;

  @override
  Widget build(BuildContext context) {
    final stages = widget.stages;
    final sel = _sel.clamp(0, stages.length - 1);
    final stage = stages[sel];
    final color = _kStageColors[stage.etapa] ?? kImobAccent;

    final track = Row(children: [
      for (var i = 0; i < stages.length; i++)
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _sel = i),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  width: i == sel ? 46 : 36,
                  height: i == sel ? 46 : 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (_kStageColors[stages[i].etapa] ?? kImobAccent).withValues(alpha: i == sel ? 1 : 0.22),
                    border: Border.all(color: _kStageColors[stages[i].etapa] ?? kImobAccent, width: 2),
                    boxShadow: i == sel
                        ? [BoxShadow(color: (_kStageColors[stages[i].etapa] ?? kImobAccent).withValues(alpha: 0.55), blurRadius: 22, spreadRadius: 2)]
                        : null,
                  ),
                  child: Text('${i + 1}', style: alnText(15, weight: FontWeight.w900, color: i == sel ? Colors.black : Colors.white)),
                ),
                const SizedBox(height: 8),
                Text(stages[i].titulo,
                    style: alnText(13, weight: i == sel ? FontWeight.w900 : FontWeight.w600, color: i == sel ? Colors.white : kAlnTextSec)),
                const SizedBox(height: 5),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var k = 1; k <= 3; k++)
                    Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: k <= _level(stages[i]) ? _kAi : kAlnBorder,
                      ),
                    ),
                ]),
              ]),
            ),
          ),
        ),
    ]);

    final left = <Widget>[
      if (stage.hoje.isNotEmpty) _mapLabeled('COMO FUNCIONA HOJE', _mapBody(stage.hoje, size: 14)!, kAlnTextSec),
      if (stage.perda.isNotEmpty)
        _mapLabeled('ONDE SE PERDE DINHEIRO OU TEMPO', _mapBody(stage.perda, icon: Icons.trending_down_rounded, iconColor: _kBad, size: 14)!, _kBad),
      if (stage.pontosDeContato.isNotEmpty) _mapLabeled('PONTOS DE CONTATO', _mapChips(stage.pontosDeContato, color), color),
    ];
    final ai = Container(
      padding: const EdgeInsets.fromLTRB(20, 4, 0, 4),
      decoration: const BoxDecoration(border: Border(left: BorderSide(color: _kAi, width: 3))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.auto_awesome_rounded, size: 16, color: _kAi),
          const SizedBox(width: 8),
          Text('ONDE A IA ENTRA', style: alnText(10.5, weight: FontWeight.w900, color: _kAi, spacing: 1.4)),
          const Spacer(),
          if (kImobAiIntensities[stage.intensidadeIa] != null)
            Text('intensidade ${kImobAiIntensities[stage.intensidadeIa]!.toLowerCase()}', style: alnText(11, color: kAlnTextSec)),
        ]),
        const SizedBox(height: 12),
        if (stage.iaEntra.isEmpty) Text('Sem sugestões para esta etapa ainda.', style: alnText(12.5, color: kAlnTextSec)),
        for (final a in stage.iaEntra)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 3), child: Icon(Icons.bolt_rounded, size: 15, color: _kAi)),
              const SizedBox(width: 8),
              Expanded(child: Text(a, style: alnText(14, weight: FontWeight.w600).copyWith(height: 1.45))),
            ]),
          ),
        if (stage.kpi.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.speed_rounded, size: 15, color: _kGood),
            const SizedBox(width: 6),
            Flexible(child: Text('KPI: ${stage.kpi}', style: alnText(12.5, weight: FontWeight.w700, color: _kGood))),
          ]),
        ],
      ]),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      track,
      const SizedBox(height: 28),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        child: KeyedSubtree(
          key: ValueKey(stage.etapa),
          child: _mapTwoCols(
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, w) in left.indexed) Padding(padding: EdgeInsets.only(bottom: i == left.length - 1 ? 0 : 20), child: w),
            ]),
            ai,
            flexA: 5,
            flexB: 6,
          ),
        ),
      ),
    ]);
  }
}

// ───────────────────────────── Players ─────────────────────────────

class _MapPlayers extends StatelessWidget {
  final List<ImobPlayer> items;
  const _MapPlayers({required this.items});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 860;
        const labels = ['Player', 'Força', 'Fraqueza', 'Brecha'];
        Widget head(String l) => Text(l.toUpperCase(), style: alnText(9.5, weight: FontWeight.w800, color: _kFocus, spacing: 1.2));
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (wide)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [for (final l in labels) Expanded(child: Padding(padding: const EdgeInsets.only(right: 18), child: head(l)))]),
            ),
          for (final (i, p) in items.indexed)
            ImobReveal(
              delayMs: 70 * (i % 6),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: kAlnBorder))),
                child: Builder(builder: (context) {
                  final name = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.nome, style: alnText(16, weight: FontWeight.w800)),
                    if (p.tipo.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(p.tipo.toUpperCase(), style: alnText(9.5, weight: FontWeight.w800, color: kImobAccent, spacing: 1)),
                      ),
                    if (p.preco.isNotEmpty)
                      Padding(padding: const EdgeInsets.only(top: 4), child: Text(p.preco, style: alnText(12, color: kAlnTextSec))),
                  ]);
                  final cells = <Widget?>[
                    name,
                    _mapBody(p.forca, icon: Icons.add_circle_outline_rounded, iconColor: _kGood, size: 12.5),
                    _mapBody(p.fraqueza, icon: Icons.remove_circle_outline_rounded, iconColor: _kBad, size: 12.5),
                    _mapBody(p.brecha, color: Colors.white, icon: Icons.lightbulb_rounded, iconColor: kImobAccent, size: 12.5),
                  ];
                  if (wide) {
                    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final w in cells) Expanded(child: Padding(padding: const EdgeInsets.only(right: 18), child: w ?? const SizedBox.shrink())),
                    ]);
                  }
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    name,
                    for (var k = 1; k < cells.length; k++)
                      if (cells[k] != null)
                        Padding(padding: const EdgeInsets.only(top: 10), child: _mapLabeled(labels[k].toUpperCase(), cells[k]!, _kFocus)),
                  ]);
                }),
              ),
            ),
          Container(height: 1, color: kAlnBorder),
        ]);
      });
}

// ───────────────────────────── Abordagem ─────────────────────────────

class _MapApproach extends StatelessWidget {
  final ImobNicheApproach a;
  const _MapApproach({required this.a});

  @override
  Widget build(BuildContext context) {
    final top = <Widget>[
      if (a.gancho.isNotEmpty)
        _mapLabeled(
          'O GANCHO',
          ImobGradientText(a.gancho, colors: const [Colors.white, _kPink], style: alnText(22, weight: FontWeight.w900, spacing: -0.3).copyWith(height: 1.25)),
          _kPink,
        ),
      if (a.canais.isNotEmpty) _mapLabeled('ONDE ALCANÇAR', _mapChips(a.canais, _kPink), _kPink),
    ];
    final message = a.primeiraMensagem.isEmpty
        ? null
        : Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF0B0D13),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _kPink.withValues(alpha: 0.35)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.chat_bubble_outline_rounded, size: 15, color: _kPink),
                const SizedBox(width: 8),
                Expanded(child: Text('PRIMEIRA MENSAGEM', style: alnText(10.5, weight: FontWeight.w900, color: _kPink, spacing: 1.3))),
                TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: a.primeiraMensagem));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mensagem copiada.')));
                  },
                  icon: const Icon(Icons.copy_rounded, size: 14),
                  label: const Text('Copiar'),
                ),
              ]),
              const SizedBox(height: 8),
              SelectableText(a.primeiraMensagem, style: alnText(13.5, color: Colors.white70).copyWith(height: 1.55)),
            ]),
          );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (message == null)
        for (final (i, w) in top.indexed) Padding(padding: EdgeInsets.only(bottom: i == top.length - 1 ? 0 : 20), child: w)
      else if (top.isEmpty)
        message
      else
        _mapTwoCols(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, w) in top.indexed) Padding(padding: EdgeInsets.only(bottom: i == top.length - 1 ? 0 : 20), child: w),
          ]),
          message,
          flexA: 5,
          flexB: 6,
        ),
      if (a.objecoes.isNotEmpty) ...[
        const SizedBox(height: 36),
        Text('AS OBJEÇÕES E COMO RESPONDER', style: alnText(11, weight: FontWeight.w900, color: kAlnTextSec, spacing: 1.6)),
        const SizedBox(height: 10),
        for (final o in a.objecoes)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: kAlnBorder))),
            child: _mapTwoCols(
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text('“${o.objecao}”', style: alnText(14, weight: FontWeight.w800, color: _kFocus).copyWith(height: 1.4)),
              ),
              Text(o.resposta.isEmpty ? '—' : o.resposta, style: alnText(13.5, color: Colors.white70).copyWith(height: 1.5)),
              flexA: 4,
              flexB: 7,
              gap: 24,
            ),
          ),
      ],
    ]);
  }
}

// ───────────────────────────── Tendências ─────────────────────────────

class _MapTrends extends StatelessWidget {
  final List<String> items;
  const _MapTrends({required this.items});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, t) in items.indexed)
          ImobReveal(
            delayMs: 60 * (i % 6),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(top: 8, right: 12),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: kImobAccent, boxShadow: [BoxShadow(color: kImobAccent.withValues(alpha: 0.6), blurRadius: 8)]),
                ),
                Expanded(child: Text(t, style: alnText(14, color: Colors.white70).copyWith(height: 1.5))),
              ]),
            ),
          ),
      ]);
}

// ───────────────────────────── Teses ─────────────────────────────

class _MapTheses extends StatelessWidget {
  final Map<String, String> teses;
  const _MapTheses({required this.teses});

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final (i, (k, label)) in kImobThesisKeys.indexed)
        if ((teses[k] ?? '').isNotEmpty) (i + 1, label, teses[k]!),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (idx, (n, label, text)) in items.indexed)
        ImobReveal(
          delayMs: 90 * idx,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                width: 44,
                child: Column(children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _kIndigo, width: 2), color: _kIndigo.withValues(alpha: 0.14)),
                    child: Text('$n', style: alnText(14, weight: FontWeight.w900, color: _kIndigo)),
                  ),
                  if (idx < items.length - 1)
                    Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 4), color: _kIndigo.withValues(alpha: 0.25))),
                ]),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: idx < items.length - 1 ? 22 : 0, top: 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label.toUpperCase(), style: alnText(10.5, weight: FontWeight.w900, color: _kIndigo, spacing: 1.4)),
                    const SizedBox(height: 4),
                    Text(text, style: alnText(16, weight: FontWeight.w600).copyWith(height: 1.45)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
    ]);
  }
}

// ───────────────────────────── Fontes ─────────────────────────────

class _MapSources extends StatelessWidget {
  final List<ImobSource> items;
  const _MapSources({required this.items});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(height: 1, margin: const EdgeInsets.only(bottom: 20), color: kAlnBorder),
        Text('FONTES', style: alnText(10.5, weight: FontWeight.w900, color: kAlnTextSec, spacing: 1.6)),
        const SizedBox(height: 10),
        for (final f in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.link_rounded, size: 13, color: kAlnTextSec)),
              const SizedBox(width: 8),
              Expanded(
                child: SelectableText([f.titulo, f.ano, f.url].where((e) => e.isNotEmpty).join(' · '), style: alnText(11.5, color: kAlnTextSec)),
              ),
            ]),
          ),
        const SizedBox(height: 40),
      ]);
}
