import 'package:flutter/material.dart';

import '../../data/meses.dart';
import '../../data/meses_estrategia.dart';
import '../../data/semanas_estrategia.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show corScore;
import 'campanha_comum.dart';
import 'dias_epico.dart' show AnelScore, patenteDoDia;

// Meses 📅 — "Sala de Guerra do Ano": campanha do mês, ordens, mapa do ano e histórico.

const _azul = Color(0xFF60A5FA);
const _canais = {'youtube': '▶️', 'produtos': '🛍', 'instagram': '📸'};
const _iniciais = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];

String _brl(num v) {
  final p = v.abs().toStringAsFixed(2).split('.');
  final inteiro = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
  return '${v < 0 ? '-' : ''}R\$ $inteiro,${p[1]}';
}

Territorio _territorioDe(num? performance) {
  if (performance == null) return Territorio.nevoa;
  if (performance >= 60) return Territorio.conquistado;
  return performance < 40 ? Territorio.perdido : Territorio.disputa;
}

/// Semanas do mês como territórios.
Widget _faixaSemanas(MesRegistro m, DateTime hoje, void Function(String rota) onRota) {
  final segunda = diaIso(DateTime(hoje.year, hoje.month, hoje.day - (hoje.weekday - 1)));
  return Row(
    children: [
      for (final (i, s) in m.semanasDoMes.indexed)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: TerritorioCelula(
              rotulo: s['performance'] == null ? 'S${i + 1}' : 'S${i + 1} · ${(s['performance'] as num).round()}',
              dica: '${s['titulo'] ?? 'Semana ${i + 1}'}',
              territorio: _territorioDe(s['performance'] as num?),
              atual: s['inicio'] == segunda,
              onTap: () => onRota(rotaSemana('${s['inicio']}')),
            ),
          ),
        ),
    ],
  );
}

// ── Herói: campanha do mês atual ──

class MesHeroi extends StatelessWidget {
  final MesRegistro m;
  final MesRegistro? anterior;
  final DateTime hoje;
  final void Function(String rota) onRota;
  const MesHeroi({super.key, required this.m, required this.anterior, required this.hoje, required this.onRota});

  @override
  Widget build(BuildContext context) {
    final score = m.score;
    final cor = score == null ? _azul : corScore(score);
    final patente = patenteDoDia(score);
    final restam = DateTime.utc(hoje.year, hoje.month + 1, 0).day - hoje.day;
    final delta = deltaMes(m, anterior);
    final anel = AnelScore(score: score, rotulo: 'SCORE DO MÊS');

    final cabecalho = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${patente.emoji} ${patente.titulo}', style: alnText(12, weight: FontWeight.w900, color: cor, spacing: 1.4)),
        const SizedBox(height: 6),
        Text(m.titulo, style: alnText(22, weight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(
          restam == 0 ? 'Último dia do mês' : 'Faltam $restam ${restam == 1 ? 'dia' : 'dias'}',
          style: alnText(12, color: kAlnTextSec),
        ),
        const SizedBox(height: 8),
        Text(
          m.foco == null ? '🎯 Sem foco definido' : '🎯 ${m.foco}',
          style: alnText(14, weight: FontWeight.w700, color: m.foco == null ? kAlnTextSec : Colors.white),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (delta.score != null || delta.efetividade != null) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text('vs mês anterior:', style: alnText(11.5, color: kAlnTextSec)),
              deltaCampanha('Score', delta.score),
              deltaCampanha('Efetividade', delta.efetividade, suf: ' pts'),
            ],
          ),
        ],
      ],
    );

    final pilares = m.n('mediaPilares');
    final efetividade = m.n('efetividadeMensal')?.round();
    final barras = Column(
      children: [
        barraCampanha('⚡ Performance', score, score == null ? '—' : '$score%'),
        barraCampanha('✅ Efetividade', efetividade, efetividade == null ? '—' : '$efetividade%'),
        barraCampanha('🏛 Pilares', pilares == null ? null : (pilares * 10).round(), pilares == null ? '—' : '${numCurto(pilares)}/10'),
        barraCampanha(
          '📋 Revisão',
          m.revisado ? 100 : (m.checklistTotal == 0 ? null : (m.checklistFeitos / m.checklistTotal * 100).round()),
          '${m.checklistFeitos}/${m.checklistTotal}',
        ),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: heroiCampanha(cor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth >= 720) {
                return Row(
                  children: [
                    anel,
                    const SizedBox(width: 22),
                    Expanded(flex: 5, child: cabecalho),
                    const SizedBox(width: 22),
                    Expanded(flex: 4, child: barras),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: anel),
                  const SizedBox(height: 14),
                  cabecalho,
                  const SizedBox(height: 14),
                  barras,
                ],
              );
            },
          ),
          if (m.semanasDoMes.isNotEmpty) ...[
            const SizedBox(height: 16),
            tituloCampanha('⚔ SEMANAS DO MÊS', cor: kAlnGold),
            const SizedBox(height: 8),
            _faixaSemanas(m, hoje, onRota),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _azul, foregroundColor: Colors.black),
                onPressed: () => onRota(rotaMes(m.mes)),
                icon: const Icon(Icons.shield_rounded, size: 18),
                label: const Text('Abrir o mês'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: kAlnGold,
                  side: BorderSide(color: kAlnGold.withValues(alpha: 0.5)),
                ),
                onPressed: () => onRota(rotaMes(somarMeses(m.mes, 1))),
                icon: const Icon(Icons.map_rounded, size: 18),
                label: const Text('Planejar o próximo'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Mapa do ano + Raio-X ──

class MapaDoAno extends StatelessWidget {
  final int ano;
  final List<SlotMes> slots;
  final void Function(String rota) onRota;
  const MapaDoAno({super.key, required this.ano, required this.slots, required this.onRota});

  @override
  Widget build(BuildContext context) {
    final placar = placarDoAno(slots);
    final gargalo = gargaloDoAno(slots);
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
      decoration: caixaCampanha(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tituloCampanha('🗺 MAPA DE $ano', cor: _azul),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              chipCampanha('🏰 ${placar.conquistados}/12 meses conquistados', kCampVerde),
              chipCampanha('🔥 ${placar.revisadosSeguidos} revisados em sequência', kCampAmbar),
              chipCampanha('⚔ ${placar.semanasConquistadas} semanas conquistadas', kAlnGold),
              if (placar.balanco != null)
                chipCampanha('💰 ${_brl(placar.balanco!)}', placar.balanco! >= 0 ? kCampTeal : kCampVermelho),
            ],
          ),
          const SizedBox(height: 12),
          linhaCampanha('Trimestre', [for (var t = 0; t < 4; t++) _trimestre(t)]),
          linhaCampanha('Território', [for (var i = 0; i < 12; i++) _mes(i)]),
          const SizedBox(height: 12),
          Text('Raio-X das frentes', style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec)),
          const SizedBox(height: 4),
          for (final f in FrenteMes.values)
            linhaCampanha('${f.emoji} ${f.rotulo}', [
              for (final s in slots)
                celulaRaioX(
                  s.registro?.notaDa(f),
                  '${f.rotulo} · ${s.mes.substring(5, 7)}/$ano · ${s.registro?.notaDa(f) ?? '—'}',
                ),
            ]),
          if (gargalo != null) ...[
            const SizedBox(height: 10),
            Text(
              '🎯 Gargalo do ano: ${gargalo.frente.rotulo} (média ${gargalo.media}%)',
              style: alnText(13, weight: FontWeight.w800, color: corScore(gargalo.media)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _trimestre(int t) {
    final media = mediaTrimestre(slots, t);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: media == null ? kAlnBorder : corScore(media), width: 2)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          media == null ? 'T${t + 1}' : 'T${t + 1} · $media',
          style: alnText(11, weight: FontWeight.w800, color: media == null ? kAlnTextSec : corScore(media)),
        ),
      ),
    );
  }

  Widget _mes(int i) {
    final slot = slots[i];
    final m = slot.registro;
    return TerritorioCelula(
      rotulo: _iniciais[i],
      dica: '${m?.titulo ?? slot.mes.substring(5, 7)}${m?.score == null ? ' · sem registro' : ' · score ${m!.score}'}',
      territorio: m?.territorio ?? Territorio.nevoa,
      atual: m?.atual == true,
      onTap: () => onRota(rotaMes(slot.mes)),
    );
  }
}

// ── Card de mês ──

class MesCardEpico extends StatelessWidget {
  final MesRegistro m;
  final MesRegistro? anterior;
  final DateTime hoje;
  final void Function(String rota) onRota;
  const MesCardEpico({super.key, required this.m, required this.anterior, required this.hoje, required this.onRota});

  @override
  Widget build(BuildContext context) {
    final score = m.score;
    final cor = corScore(score);
    final efetividade = m.n('efetividadeMensal')?.round();
    final pilares = m.n('mediaPilares');
    final balanco = m.n('balanco');
    final delta = deltaMes(m, anterior).score;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onRota(rotaMes(m.mes)),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: caixaCampanha(borda: m.atual ? _azul : (score == null ? null : cor.withValues(alpha: 0.35))),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: score == null ? kAlnBorder : cor, width: 4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(m.titulo, style: alnText(15, weight: FontWeight.w800))),
                    if (m.atual) const AlnPill(label: 'atual', color: _azul),
                    if (score != null) ...[
                      const SizedBox(width: 8),
                      chipCampanha('${patenteDoDia(score).emoji} $score', cor),
                    ],
                  ],
                ),
                if (m.foco != null) ...[
                  const SizedBox(height: 4),
                  Text('🎯 ${m.foco}', style: alnText(13, weight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
                if (m.semanasDoMes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _faixaSemanas(m, hoje, onRota),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (efetividade != null) Text('✅ Efetividade $efetividade%', style: alnText(12)),
                    if (pilares != null) Text('🏛 ${numCurto(pilares)}/10', style: alnText(12)),
                    if (balanco != null) Text('💰 ${_brl(balanco)}', style: alnText(12)),
                    for (final e in m.canaisComDado.entries) Text('${_canais[e.key] ?? ''} ${e.value}', style: alnText(12)),
                    deltaCampanha('Score', delta),
                  ],
                ),
                if (m.revisado || (!m.atual && m.temAtividade)) ...[
                  const SizedBox(height: 8),
                  chipCampanha(m.revisado ? '✅ revisado' : '📋 falta revisar', m.revisado ? kCampVerde : kCampAmbar),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Painel completo ──

class MesesPainel extends StatefulWidget {
  final int ano;
  final List<MesRegistro> meses; // mais recente primeiro
  final List<MesRegistro> anoAnterior; // só para comparar janeiro
  final DateTime hoje;
  final void Function(String rota) onRota;
  const MesesPainel({
    super.key,
    required this.ano,
    required this.meses,
    this.anoAnterior = const [],
    required this.hoje,
    required this.onRota,
  });

  @override
  State<MesesPainel> createState() => _MesesPainelState();
}

class _MesesPainelState extends State<MesesPainel> {
  bool _nevoaAberta = false;

  MesRegistro? _anteriorDe(MesRegistro m) {
    final mes = somarMeses(m.mes, -1);
    return mesEm(widget.meses, mes) ?? mesEm(widget.anoAnterior, mes);
  }

  @override
  Widget build(BuildContext context) {
    final atual = widget.meses.where((m) => m.atual).firstOrNull;
    final vivos = widget.meses.where((m) => m.atual || m.temAtividade).toList();
    final nevoa = widget.meses.where((m) => !m.atual && !m.temAtividade).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (atual != null) ...[
          MesHeroi(m: atual, anterior: _anteriorDe(atual), hoje: widget.hoje, onRota: widget.onRota),
          OrdensCard(titulo: '♟ ORDENS DO MÊS', ordens: ordensDoMes(atual, _anteriorDe(atual)), onRota: widget.onRota),
        ],
        MapaDoAno(ano: widget.ano, slots: slotsDoAno(widget.ano, widget.meses), onRota: widget.onRota),
        for (final m in vivos)
          MesCardEpico(m: m, anterior: _anteriorDe(m), hoje: widget.hoje, onRota: widget.onRota),
        if (nevoa.isNotEmpty)
          TextButton.icon(
            onPressed: () => setState(() => _nevoaAberta = !_nevoaAberta),
            icon: Icon(_nevoaAberta ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: kAlnTextSec),
            label: Text(
              '🌫 ${nevoa.length} ${nevoa.length == 1 ? 'mês' : 'meses'} na névoa',
              style: alnText(13, color: kAlnTextSec, weight: FontWeight.w700),
            ),
          ),
        if (_nevoaAberta)
          for (final m in nevoa)
            MesCardEpico(m: m, anterior: _anteriorDe(m), hoje: widget.hoje, onRota: widget.onRota),
      ],
    );
  }
}
