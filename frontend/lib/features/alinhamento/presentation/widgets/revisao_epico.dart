import 'package:flutter/material.dart';

import '../../data/revisao_estrategia.dart';
import '../../data/semanas_estrategia.dart' show Territorio;
import '../alinhamento_theme.dart';
import '../aln_page_widgets.dart' show AlnInfo;
import '../piramide_screen.dart' show corScore;
import 'campanha_comum.dart';
import 'dias_epico.dart' show AnelScore, patenteDoDia;

// Torre de Comando 🏰 — a visão geral da Revisão de Ciclos.

const _corNivel = {
  'dia': Color(0xFFA855F7),
  'semana': Color(0xFF14B8A6),
  'mes': Color(0xFF3B82F6),
  'trimestre': Color(0xFFE11D48),
  'ano': Color(0xFFEAB308),
};

class RevisaoConteudo extends StatefulWidget {
  final Map<String, dynamic> d;

  /// Andar pedido na URL (`?abrir=`).
  final String? abrir;
  final void Function(String rota) onRota;
  final void Function(Map<String, dynamic> ciclo) onTempo;

  /// Ciclo de Resultados (etapas), montado pela tela.
  final Widget? fluxo;

  /// Conteúdo extra do painel (carrossel de dias, semanas).
  final Widget? Function(String nivel, DateTime hoje)? extra;

  const RevisaoConteudo({
    super.key,
    required this.d,
    required this.onRota,
    required this.onTempo,
    this.abrir,
    this.fluxo,
    this.extra,
  });

  @override
  State<RevisaoConteudo> createState() => _RevisaoConteudoState();
}

class _RevisaoConteudoState extends State<RevisaoConteudo> {
  late String _andar = andarInicial(widget.d, widget.abrir);

  @override
  void didUpdateWidget(RevisaoConteudo old) {
    super.didUpdateWidget(old);
    if (old.abrir != widget.abrir) _andar = andarInicial(widget.d, widget.abrir);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final hoje = DateTime.tryParse('${d['hoje']}') ?? DateTime.now();
    final ciclo = cicloDe(d, _andar);
    final extra = widget.extra?.call(_andar, hoje);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heroi(d: d, hoje: hoje),
        OrdensCard(titulo: '♟ ORDENS DE AGORA', ordens: ordensDaRevisao(d), onRota: widget.onRota),
        _Torre(d: d, andar: _andar, onAndar: (n) => setState(() => _andar = n), onRota: widget.onRota),
        if (ciclo != null)
          _Painel(
            key: ValueKey(_andar),
            c: ciclo,
            onRota: widget.onRota,
            onTempo: () => widget.onTempo(ciclo),
            extra: extra,
          ),
        if (widget.fluxo != null)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: caixaCampanha(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [tituloCampanha('🔁 CICLO DE RESULTADOS'), const SizedBox(height: 10), widget.fluxo!],
            ),
          ),
        _Relogio(d: d, onTempo: widget.onTempo),
      ],
    );
  }
}

class _Heroi extends StatelessWidget {
  final Map<String, dynamic> d;
  final DateTime hoje;
  const _Heroi({required this.d, required this.hoje});

  @override
  Widget build(BuildContext context) {
    final score = scoreDoSistema(d);
    final patente = patenteDoDia(score);
    final ciclos = listaDeMapas(d['ciclos']);
    final elos = elosQuebrados(d).length;
    final anel = AnelScore(score: score, rotulo: 'SISTEMA');
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tituloCampanha('ESTADO DO IMPÉRIO', cor: corScore(score)),
        Text('${patente.emoji} ${patente.titulo}', style: alnText(22, weight: FontWeight.w900, spacing: -0.4)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            chipCampanha('🔁 ${ciclosEmDia(d)}/${ciclos.length} ciclos em dia', kCampTeal),
            chipCampanha(elos == 0 ? '🔗 corrente inteira' : '⛓ $elos elo(s) quebrado(s)', elos == 0 ? kCampVerde : kCampVermelho),
            chipCampanha('⏳ faltam ${diasAteFimDoAno(hoje)} dias para fechar ${hoje.year}', kCampAmbar),
          ],
        ),
      ],
    );
    final barras = Column(
      children: [
        for (final i in listaDeMapas(d['indicadores']).take(3)) ...[
          barraCampanha('${i['emoji']} ${i['titulo']}', (i['valor'] as num?)?.round(), i['valor'] == null ? '—' : '${i['valor']}%'),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('${i['detalhe']}', style: alnText(10, color: kAlnTextSec)),
          ),
        ],
      ],
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: heroiCampanha(corScore(score)),
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth < 640
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [Center(child: anel), const SizedBox(height: 12), info, const SizedBox(height: 12), barras],
              )
            : Row(
                children: [
                  anel,
                  const SizedBox(width: 18),
                  Expanded(child: info),
                  const SizedBox(width: 18),
                  SizedBox(width: 300, child: barras),
                ],
              ),
      ),
    );
  }
}

class _Torre extends StatelessWidget {
  final Map<String, dynamic> d;
  final String andar;
  final void Function(String nivel) onAndar;
  final void Function(String rota) onRota;
  const _Torre({required this.d, required this.andar, required this.onAndar, required this.onRota});

  @override
  Widget build(BuildContext context) {
    final elos = elosQuebrados(d);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: caixaCampanha(),
      child: LayoutBuilder(
        builder: (context, box) {
          final passo = box.maxWidth < 600 ? 0.025 : 0.07;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  tituloCampanha('🏰 TORRE DOS CICLOS'),
                  const AlnInfo(
                    titulo: 'Torre dos ciclos',
                    texto:
                        'Cada andar dá direção ao de baixo: o ano ao trimestre, até o dia.\n\n'
                        '🔭 Macrociclos (ano, trimestre): foco em planejamento.\n'
                        '🔬 Microciclos (mês, semana, dia): foco em execução.\n\n'
                        'Em vermelho, onde a corrente se rompe. Toque para consertar.',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final (i, nivel) in kNiveisTorre.indexed)
                if (cicloDe(d, nivel) case final c?)
                  Center(
                    child: FractionallySizedBox(
                      widthFactor: 1 - passo * (kNiveisTorre.length - 1 - i),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Andar(c: c, passa: passaAdiante(d, nivel), aberto: andar == nivel, onTap: () => onAndar(nivel)),
                          for (final e in elos.where((e) => e.nivel == nivel)) _EloQuebrado(e: e, onTap: () => onRota(e.rota)),
                          if (nivel != 'dia' && !elos.any((e) => e.nivel == nivel))
                            const Icon(Icons.keyboard_double_arrow_down_rounded, size: 16, color: kCampVerde),
                          if (nivel != 'dia') const SizedBox(height: 2),
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _Andar extends StatelessWidget {
  final Map<String, dynamic> c;
  final List<String> passa;
  final bool aberto;
  final VoidCallback onTap;
  const _Andar({required this.c, required this.passa, required this.aberto, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cor = _corNivel[c['nivel']] ?? kAlnPrimary;
    final pendente = c['pendente'] == true;
    final execucao = (c['execucao'] as num?)?.round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: cor.withValues(alpha: aberto ? 0.22 : 0.09),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: pendente ? kAlnGold : cor.withValues(alpha: aberto ? 1 : 0.4), width: aberto ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Text('${c['emoji']}', style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${c['titulo']}', style: alnText(14, weight: FontWeight.w900)),
                      Text('${c['status']}', style: alnText(11, weight: FontWeight.w700, color: pendente ? kAlnGold : kAlnTextSec)),
                      for (final p in passa)
                        Text(p, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(11, color: kAlnTextSec)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  execucao == null ? '—' : '$execucao%',
                  style: alnText(17, weight: FontWeight.w900, color: corScore(execucao)),
                ),
                Icon(aberto ? Icons.expand_more_rounded : Icons.chevron_right_rounded, size: 18, color: kAlnTextSec),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EloQuebrado extends StatelessWidget {
  final Elo e;
  final VoidCallback onTap;
  const _EloQuebrado({required this.e, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.link_off_rounded, size: 14, color: kCampVermelho),
          const SizedBox(width: 6),
          Flexible(child: Text(e.texto, style: alnText(11, weight: FontWeight.w700, color: kCampVermelho))),
        ],
      ),
    ),
  );
}

/// Detalhe do andar escolhido.
class _Painel extends StatelessWidget {
  final Map<String, dynamic> c;
  final void Function(String rota) onRota;
  final VoidCallback onTempo;
  final Widget? extra;
  const _Painel({super.key, required this.c, required this.onRota, required this.onTempo, this.extra});

  @override
  Widget build(BuildContext context) {
    final cor = _corNivel[c['nivel']] ?? kAlnPrimary;
    final tempo = Map<String, dynamic>.from((c['tempoMes'] as Map?) ?? const {});
    final resumo = ((c['resumo'] as List?) ?? const []).map((e) => '$e').toList();
    // O dia é revisado nos próprios cards, logo abaixo.
    final acoes = c['nivel'] == 'dia' ? const <Map<String, dynamic>>[] : listaDeMapas(c['acoes']);
    // Do mais antigo para o mais recente.
    final historico = listaDeMapas(c['historico']).reversed.toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: caixaCampanha(borda: cor.withValues(alpha: 0.55)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(child: Text('${c['emoji']} ${c['titulo']}', style: alnText(17, weight: FontWeight.w900))),
              AlnInfo(titulo: '${c['titulo']}', texto: '${c['descricao']}\n\nLEMBRE-SE · ${c['lembrete']}'),
            ],
          ),
          Text(
            '⏳ ${c['duracao']} · ${c['status']}${c['periodo'] != null ? ' · ${c['periodo']}' : ''}',
            style: alnText(11.5, color: c['pendente'] == true ? kAlnGold : kAlnTextSec),
          ),
          if (resumo.isNotEmpty) ...[const SizedBox(height: 8), Text(resumo.join(' · '), style: alnText(12.5))],
          if (acoes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (i, a) in acoes.indexed)
                  i == 0
                      ? FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: cor),
                          onPressed: () => onRota('${a['rota']}'),
                          child: Text('${a['titulo']}'),
                        )
                      : OutlinedButton(onPressed: () => onRota('${a['rota']}'), child: Text('${a['titulo']}')),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                '⏱ No mês: ${duracaoMin(tempo['minutos'] as num?)} em ${tempo['vezes'] ?? 0} revisão(ões) · recomendado ~${duracaoMin(tempo['recomendado'] as num?)}',
                style: alnText(11.5, color: kAlnTextSec),
              ),
              TextButton(onPressed: onTempo, child: const Text('Registrar tempo')),
            ],
          ),
          if (historico.isNotEmpty) ...[
            const SizedBox(height: 6),
            tituloCampanha('🗄 HISTÓRICO'),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final h in historico)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: TerritorioCelula(
                        rotulo: '${h['titulo']}'.replaceFirst('Semana ', ''),
                        dica: '${h['titulo']} · ${h['feito'] == true ? 'revisado' : 'sem revisão'}\n${h['detalhe'] ?? ''}'.trim(),
                        territorio: h['feito'] == true ? Territorio.conquistado : Territorio.nevoa,
                        onTap: () => onRota('${h['rota']}'),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (extra != null) ...[const SizedBox(height: 14), extra!],
        ],
      ),
    );
  }
}

/// Tempo investido em revisão × recomendado no mês.
class _Relogio extends StatelessWidget {
  final Map<String, dynamic> d;
  final void Function(Map<String, dynamic> ciclo) onTempo;
  const _Relogio({required this.d, required this.onTempo});

  @override
  Widget build(BuildContext context) {
    final total = Map<String, dynamic>.from((d['tempoRevisao'] as Map?) ?? const {});
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: caixaCampanha(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tituloCampanha('⏱ RELÓGIO DO ESTRATEGISTA'),
          Text(
            '${duracaoMin(total['minutos'] as num?)} de ${duracaoMin(total['esperadoAteHoje'] as num?)} esperados até hoje'
            '${total['pct'] == null ? '' : ' · ${total['pct']}%'}',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 6),
          for (final c in listaDeMapas(d['ciclos'])) _linha(c),
        ],
      ),
    );
  }

  Widget _linha(Map<String, dynamic> c) {
    final tempo = Map<String, dynamic>.from((c['tempoMes'] as Map?) ?? const {});
    final feito = (tempo['minutos'] as num?) ?? 0;
    final alvo = (tempo['recomendado'] as num?) ?? 0;
    final nota = alvo > 0 ? (feito / alvo * 100).round().clamp(0, 100) : null;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => onTempo(c),
      child: barraCampanha('${c['emoji']} ${c['titulo']}', nota, '${duracaoMin(feito)} / ${duracaoMin(alvo)}'),
    );
  }
}
