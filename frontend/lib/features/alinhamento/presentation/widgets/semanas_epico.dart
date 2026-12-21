import 'package:flutter/material.dart';

import '../../data/semanas.dart';
import '../../data/semanas_estrategia.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show corScore;
import 'campanha_comum.dart';
import 'dias_epico.dart' show AnelScore, patenteDoDia;

// Semanas 🗓 — "Sala de Guerra": campanha da semana atual, ordens, mapa do ciclo e cards.

String _ddmm(String iso) => iso.length < 10 ? '' : '${iso.substring(8, 10)}/${iso.substring(5, 7)}';

// ── Herói: campanha da semana atual ──

class SemanaHeroi extends StatelessWidget {
  final SemanaRegistro s;
  final SemanaRegistro? anterior;
  final DateTime hoje;
  final void Function(String rota) onRota;
  const SemanaHeroi({super.key, required this.s, required this.anterior, required this.hoje, required this.onRota});

  @override
  Widget build(BuildContext context) {
    final score = s.score;
    final cor = score == null ? kCampTeal : corScore(score);
    final patente = patenteDoDia(score);
    final ini = DateTime.tryParse(s.inicio);
    final dia = ini == null
        ? 1
        : (DateTime.utc(hoje.year, hoje.month, hoje.day).difference(DateTime.utc(ini.year, ini.month, ini.day)).inDays + 1)
              .clamp(1, 7);
    final delta = deltaSemana(s, anterior);
    final anel = AnelScore(score: score, rotulo: 'SCORE DA SEMANA');

    final cabecalho = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${patente.emoji} ${patente.titulo}', style: alnText(12, weight: FontWeight.w900, color: cor, spacing: 1.4)),
        const SizedBox(height: 6),
        Text(s.titulo, style: alnText(22, weight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(
          'Dia $dia de 7 · ${dia == 7 ? 'último dia' : 'restam ${7 - dia}'} · ${s.diasRegistrados}/7 registrados',
          style: alnText(12, color: kAlnTextSec),
        ),
        const SizedBox(height: 8),
        Text(
          s.foco == null ? '👁 Sem foco definido' : '👁 ${s.foco}',
          style: alnText(14, weight: FontWeight.w700, color: s.foco == null ? kAlnTextSec : Colors.white),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (delta.score != null || delta.sono != null || delta.habitos != null) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text('vs semana anterior:', style: alnText(11.5, color: kAlnTextSec)),
              deltaCampanha('Score', delta.score),
              deltaCampanha('Sono', delta.sono, suf: 'h'),
              deltaCampanha('Hábitos', delta.habitos, suf: ' pts'),
            ],
          ),
        ],
      ],
    );

    final barras = Column(
      children: [
        barraCampanha('✅ Tarefas', s.notaDa(Frente.tarefas), '${s.m('tarefas')['feitas'] ?? 0}/${s.totalTarefas}'),
        barraCampanha('💪 Hábitos', s.notaDa(Frente.habitos), '${s.m('habitos')['feitos'] ?? 0}/${s.m('habitos')['programados'] ?? 0}'),
        barraCampanha('💤 Sono', s.notaSono, s.n('horasSono') == null ? '—' : '${numCurto(s.n('horasSono')!)}h'),
        barraCampanha(
          '📋 Revisão',
          s.revisada ? 100 : (s.checklistTotal == 0 ? null : (s.checklistFeitos / s.checklistTotal * 100).round()),
          '${s.checklistFeitos}/${s.checklistTotal}',
        ),
      ],
    );

    final batalhas = LayoutBuilder(
      builder: (context, c) {
        final emLinha = c.maxWidth >= 620;
        final w = emLinha ? (c.maxWidth - 16) / 3 : c.maxWidth;
        final vitais = s.vitais;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < 3; i++)
              SizedBox(width: w, child: _batalha(i, i < vitais.length ? vitais[i] : null)),
          ],
        );
      },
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
          const SizedBox(height: 16),
          tituloCampanha('⚔ AS 3 BATALHAS DA SEMANA', cor: kAlnGold),
          const SizedBox(height: 8),
          batalhas,
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kCampTeal, foregroundColor: Colors.black),
                onPressed: () => onRota(rotaSemana(s.inicio)),
                icon: const Icon(Icons.shield_rounded, size: 18),
                label: const Text('Abrir a semana'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: kAlnGold,
                  side: BorderSide(color: kAlnGold.withValues(alpha: 0.5)),
                ),
                onPressed: () => onRota('/alinhamento/semana'),
                icon: const Icon(Icons.map_rounded, size: 18),
                label: const Text('Planejar a próxima'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _batalha(int i, Map<String, dynamic>? v) {
    final vencida = v?['feita'] == true;
    final cor = v == null ? kAlnTextSec : (vencida ? kCampVerde : kAlnGold);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => onRota(rotaSemana(s.inicio)),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: cor.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cor.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Text(v == null ? '➕' : (vencida ? '🏆' : '⚔️'), style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                v == null ? 'Definir batalha ${i + 1}' : '${v['titulo']}',
                style: alnText(12.5, weight: FontWeight.w700, color: v == null ? kAlnTextSec : Colors.white),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Mapa da campanha + Raio-X das frentes ──

class SemanaCampanha extends StatelessWidget {
  final String? titulo;
  final List<SlotSemana> slots;
  final void Function(String rota) onRota;
  const SemanaCampanha({super.key, required this.titulo, required this.slots, required this.onRota});

  @override
  Widget build(BuildContext context) {
    if (slots.isEmpty) return const SizedBox.shrink();
    final placar = placarDaCampanha(slots);
    final gargalo = gargaloDaCampanha(slots);
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
      decoration: caixaCampanha(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tituloCampanha('🗺 MAPA DA CAMPANHA${titulo == null ? '' : ' · $titulo'}', cor: kCampTeal),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              chipCampanha('🏰 ${placar.conquistadas}/${slots.length} conquistadas', kCampVerde),
              chipCampanha('🔥 ${placar.revisadasSeguidas} revisadas em sequência', kCampAmbar),
              chipCampanha('⚔ ${placar.batalhas} batalhas vencidas', kAlnGold),
              chipCampanha('⏱ ${placar.tempoProdutivoMin ~/ 60}h produtivas', kCampTeal),
            ],
          ),
          const SizedBox(height: 12),
          linhaCampanha('Território', [for (var i = 0; i < slots.length; i++) _territorio(i)]),
          const SizedBox(height: 12),
          Text('Raio-X das frentes', style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec)),
          const SizedBox(height: 4),
          for (final f in Frente.values)
            linhaCampanha('${f.emoji} ${f.rotulo}', [for (final s in slots) _celula(f, s)]),
          if (gargalo != null) ...[
            const SizedBox(height: 10),
            Text(
              '🎯 Gargalo do ciclo: ${gargalo.frente.rotulo} (média ${gargalo.media}%)',
              style: alnText(13, weight: FontWeight.w800, color: corScore(gargalo.media)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _territorio(int i) {
    final slot = slots[i];
    final s = slot.semana;
    return TerritorioCelula(
      rotulo: '${i + 1}',
      dica: 'S${i + 1} · ${_ddmm(slot.inicio)}${s?.score == null ? ' · sem registro' : ' · score ${s!.score}'}',
      territorio: s?.territorio ?? Territorio.nevoa,
      atual: s?.atual == true,
      onTap: () => onRota(rotaSemana(slot.inicio)),
    );
  }

  Widget _celula(Frente f, SlotSemana slot) {
    final nota = slot.semana?.notaDa(f);
    return celulaRaioX(nota, '${f.rotulo} · ${_ddmm(slot.inicio)} · ${nota == null ? '—' : '$nota%'}');
  }
}

// ── Painel da campanha (herói + ordens + mapa) ──

class SemanasPainel extends StatelessWidget {
  final SemanasPayload campanha;
  final DateTime hoje;
  final void Function(String rota) onRota;
  const SemanasPainel({super.key, required this.campanha, required this.hoje, required this.onRota});

  @override
  Widget build(BuildContext context) {
    final atual = campanha.semanas.where((s) => s.atual).firstOrNull;
    final anterior = atual == null ? null : semanaEm(campanha.semanas, somarDias(atual.inicio, -7));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (atual != null) ...[
          SemanaHeroi(s: atual, anterior: anterior, hoje: hoje, onRota: onRota),
          OrdensCard(titulo: '♟ ORDENS DA SEMANA', ordens: ordensDaSemana(atual, anterior), onRota: onRota),
        ],
        SemanaCampanha(titulo: campanha.ciclo?['titulo'] as String?, slots: slotsDaCampanha(campanha), onRota: onRota),
      ],
    );
  }
}

// ── Card de semana (histórico) ──

class SemanaCardEpico extends StatelessWidget {
  final SemanaRegistro s;
  final SemanaRegistro? anterior;
  final VoidCallback onTap;
  const SemanaCardEpico({super.key, required this.s, required this.anterior, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final score = s.score;
    final cor = corScore(score);
    final tri = s.trimestre;
    final correntes = s.correntes;
    final delta = deltaSemana(s, anterior).score;
    final meta = [
      if (tri != null) 'S${tri['semana']} · ${tri['titulo']}',
      s.meses.map((m) => m['titulo']).join(' / '),
    ].where((t) => t.isNotEmpty).join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: caixaCampanha(borda: s.atual ? kCampTeal : (score == null ? null : cor.withValues(alpha: 0.35))),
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
                    Expanded(child: Text(s.titulo, style: alnText(15, weight: FontWeight.w800))),
                    if (s.atual) const AlnPill(label: 'atual', color: kCampTeal),
                    if (score != null) ...[
                      const SizedBox(width: 8),
                      chipCampanha('${patenteDoDia(score).emoji} $score', cor),
                    ],
                  ],
                ),
                if (meta.isNotEmpty) Text(meta, style: alnText(11.5, color: kAlnTextSec)),
                if (s.foco != null) ...[
                  const SizedBox(height: 6),
                  Text('👁 ${s.foco}', style: alnText(13, weight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 8),
                if (s.futura)
                  Text(
                    s.foco == null ? '🌫 Próxima campanha: toque para planejar' : '🌫 Próxima campanha: foco já definido',
                    style: alnText(12.5, color: kAlnTextSec),
                  )
                else ...[
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        [for (final v in s.vitais) v == null ? '▫️' : (v['feita'] == true ? '🏆' : '⚔️')].join(' '),
                        style: const TextStyle(fontSize: 13),
                      ),
                      Text(s.s('statusTarefas') ?? '', style: alnText(12)),
                      Text(s.s('statusHabitos') ?? '', style: alnText(12)),
                      Text('💤 ${s.s('statusSono') ?? ''}', style: alnText(12)),
                      Text(s.s('statusVidas') ?? '', style: alnText(12)),
                      Text('🏛 ${s.s('statusPilares') ?? ''}', style: alnText(12)),
                      Text('📋 ${s.checklistFeitos}/${s.checklistTotal}', style: alnText(12, color: kAlnTextSec)),
                      if (correntes != null)
                        Text(
                          '⛓️ ${correntes.intactas}/${correntes.total} correntes',
                          style: alnText(12, color: const Color(0xFF34D399)),
                        ),
                      deltaCampanha('Score', delta),
                    ],
                  ),
                  if (s.revisada || (!s.atual && s.temAtividade)) ...[
                    const SizedBox(height: 8),
                    chipCampanha(s.revisada ? '✅ revisada' : '📋 falta revisar', s.revisada ? kCampVerde : kCampAmbar),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
