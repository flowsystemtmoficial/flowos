import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/resultados.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

// Ciclos de Revisão & Ciclo de Resultados 🎯 — planeje e execute com eficiência para alcançar os resultados que deseja.
// Pilha (Anos · Trimestres → foco em planejamento | Meses · Semanas · Dias → foco em execução), feedback de progresso ↑,
// feedback de resultado ↓ e a roda Planejamento → Execução → Revisão → Refinamento.

const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);
const _corResultado = Color(0xFFF5B82E);

const _corNivel = {
  'ano': Color(0xFFFDE68A),
  'trimestre': Color(0xFFFDA4AF),
  'mes': Color(0xFFBFDBFE),
  'semana': Color(0xFF99F6E4),
  'dia': Color(0xFFE9D5FF),
};

const _corEtapa = {
  'planejamento': Color(0xFFF43F5E),
  'execucao': Color(0xFF10B981),
  'revisao': Color(0xFF38BDF8),
  'refinamento': Color(0xFFA855F7),
};

BoxDecoration _card({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

String _ddmm(String? iso) => iso == null || iso.length < 10 ? '' : '${iso.substring(8, 10)}/${iso.substring(5, 7)}';

class CiclosResultadosScreen extends ConsumerWidget {
  const CiclosResultadosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: kAlnBackground,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('🎯 Ciclos de Revisão & Resultados', style: alnText(17, weight: FontWeight.w800)),
    ),
    body: ref
        .watch(ciclosResultadosProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(ciclosResultadosProvider)),
          data: (d) => RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => ref.invalidate(ciclosResultadosProvider),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 48),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Planeje e execute com eficiência para alcançar os resultados que deseja.',
                        style: alnText(13, color: kAlnTextSec),
                      ),
                      if (d.lembretes.isNotEmpty) ...[const SizedBox(height: 12), _Lembretes(d: d)],
                      const SizedBox(height: 16),
                      _Roda(d: d),
                      const SizedBox(height: 22),
                      Text('🗄 Pilha de revisões', style: alnText(16, weight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        'Feedback de progresso ↑: os dias alimentam a semana, que alimenta o mês… '
                        'Feedback de resultado ↓: o ano orienta o trimestre, que orienta o mês…',
                        style: alnText(11.5, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 10),
                      _Grupo(
                        titulo: '🧭 Macrociclos · Foco em Planejamento 🎯',
                        niveis: d.pilha.where((p) => p.foco == 'planejamento').toList(),
                      ),
                      const SizedBox(height: 10),
                      _Grupo(
                        titulo: '📅 Microciclos · Foco em Execução ✅',
                        niveis: d.pilha.where((p) => p.foco == 'execucao').toList(),
                      ),
                      const SizedBox(height: 22),
                      Text('↓ Feedback de resultado (cascata)', style: alnText(16, weight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      _Cascata(d: d),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
  );
}

class _Lembretes extends StatelessWidget {
  final CiclosResultados d;
  const _Lembretes({required this.d});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: _card(borda: kAlnGold.withValues(alpha: 0.5)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('⏰ Cadência de revisão', style: alnText(14, weight: FontWeight.w700)),
        for (final l in d.lembretes)
          InkWell(
            onTap: l.rota == null ? null : () => context.push(l.rota!),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Text(l.emoji),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l.texto, style: alnText(13))),
                  const Icon(Icons.chevron_right_rounded, color: kAlnTextSec, size: 18),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

// Roda do Ciclo de Resultados (4 etapas em volta do centro).
class _Roda extends StatelessWidget {
  final CiclosResultados d;
  const _Roda({required this.d});

  @override
  Widget build(BuildContext context) {
    Widget etapa(EtapaResultado e) {
      final atual = e.chave == d.etapaAtual;
      final cor = _corEtapa[e.chave] ?? kAlnPrimary;
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.push(e.rota),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: atual ? cor.withValues(alpha: 0.22) : kAlnSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: atual ? cor : kAlnBorder, width: atual ? 2 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${e.n}. ${e.emoji}',
                      style: alnText(15, weight: FontWeight.w900, color: cor),
                    ),
                  ),
                  Icon(
                    e.ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: e.ok ? _verde : kAlnTextSec,
                  ),
                ],
              ),
              Text(e.titulo, style: alnText(12.5, weight: FontWeight.w700)),
              Text(e.detalhe, style: alnText(11, color: kAlnTextSec)),
              if (atual)
                Text(
                  '◀ você está aqui',
                  style: alnText(10.5, weight: FontWeight.w700, color: cor),
                ),
            ],
          ),
        ),
      );
    }

    final e = {for (final x in d.etapas) x.chave: x};
    if (e.length < 4) return const SizedBox.shrink();
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: etapa(e['planejamento']!)),
            const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.arrow_forward_rounded, color: kAlnTextSec),
            ),
            Expanded(child: etapa(e['execucao']!)),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              const Expanded(
                child: Center(child: Icon(Icons.arrow_upward_rounded, color: kAlnTextSec)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(color: _corResultado, borderRadius: BorderRadius.circular(40)),
                child: Text(
                  'Ciclo de\nResultados 📈',
                  textAlign: TextAlign.center,
                  style: alnText(13, weight: FontWeight.w900, color: Colors.black87),
                ),
              ),
              const Expanded(
                child: Center(child: Icon(Icons.arrow_downward_rounded, color: kAlnTextSec)),
              ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(child: etapa(e['refinamento']!)),
            const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.arrow_back_rounded, color: kAlnTextSec),
            ),
            Expanded(child: etapa(e['revisao']!)),
          ],
        ),
      ],
    );
  }
}

class _Grupo extends StatelessWidget {
  final String titulo;
  final List<NivelRevisao> niveis;
  const _Grupo({required this.titulo, required this.niveis});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: _card(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: alnText(13.5, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final n in niveis) _Nivel(n: n),
      ],
    ),
  );
}

class _Nivel extends StatelessWidget {
  final NivelRevisao n;
  const _Nivel({required this.n});

  @override
  Widget build(BuildContext context) {
    final cor = _corNivel[n.nivel] ?? kAlnPrimary;
    final t = n.tendencia;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.push(n.rota),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: cor.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: n.pendente ? kAlnGold : cor.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            Text(n.emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(n.titulo, style: alnText(14, weight: FontWeight.w800)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          n.periodo,
                          overflow: TextOverflow.ellipsis,
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                      ),
                    ],
                  ),
                  Text(n.resumo.join(' · '), style: alnText(11.5, color: kAlnTextSec)),
                  const SizedBox(height: 2),
                  Text(
                    n.revisado
                        ? '✅ revisado${n.nota != null ? ' · nota ${n.nota}' : ''}'
                        : (n.pendente ? '⏰ revisão pendente' : '○ ainda não revisado'),
                    style: alnText(
                      11.5,
                      weight: FontWeight.w600,
                      color: n.revisado ? _verde : (n.pendente ? kAlnGold : kAlnTextSec),
                    ),
                  ),
                ],
              ),
            ),
            if (n.execucao != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${n.execucao}%', style: alnText(16, weight: FontWeight.w900)),
                  if (t != null)
                    Text(
                      '${t >= 0 ? '▲' : '▼'} ${t.abs()}',
                      style: alnText(11, weight: FontWeight.w700, color: t >= 0 ? _verde : _vermelho),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Cascata extends StatelessWidget {
  final CiclosResultados d;
  const _Cascata({required this.d});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, c) in d.cascata.indexed) ...[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          margin: EdgeInsets.only(left: i * 10.0),
          decoration: _card(borda: (_corNivel[c.nivel] ?? kAlnBorder).withValues(alpha: 0.6)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${c.emoji} ${c.titulo}', style: alnText(13, weight: FontWeight.w800)),
              if (c.itens.isEmpty) Text('— vazio', style: alnText(12, color: kAlnGold)),
              for (final it in c.itens) Text('• $it', style: alnText(12.5)),
            ],
          ),
        ),
        if (i < d.cascata.length - 1)
          Padding(
            padding: EdgeInsets.only(left: 16 + i * 10.0),
            child: const Icon(Icons.south_rounded, size: 16, color: kAlnTextSec),
          ),
      ],
      if (d.alertas.isNotEmpty) ...[
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: _vermelho.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('🔗 Elos quebrados', style: alnText(13, weight: FontWeight.w800)),
              for (final a in d.alertas) Text(a, style: alnText(12.5)),
            ],
          ),
        ),
      ],
    ],
  );
}

// ── Refinamento dos Processos 📈 ──

class RefinamentosScreen extends ConsumerWidget {
  const RefinamentosScreen({super.key});

  Future<void> _acao(BuildContext context, WidgetRef ref, String nome, Map<String, dynamic> dados, {String? ok}) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia(nome, dados);
      ref.invalidate(refinamentosProvider);
      ref.invalidate(ciclosResultadosProvider);
      ref.invalidate(planejamentoSemanalProvider);
      if (ok != null && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok)));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _aceitar(BuildContext context, WidgetRef ref, Refinamento r) async {
    final tipo = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kAlnSurface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text('Como aplicar este refinamento?', style: alnText(15, weight: FontWeight.w700)),
            ),
            for (final (api, label) in kTiposRefinamento)
              ListTile(
                title: Text(label, style: alnText(14)),
                onTap: () => Navigator.pop(ctx, api),
              ),
          ],
        ),
      ),
    );
    if (tipo != null && context.mounted) {
      await _acao(context, ref, 'decidirRefinamento', {
        'id': r.id,
        'status': 'aceito',
        'tipo': tipo,
      }, ok: '✅ Aceito: aparece no próximo Planejamento Semanal.');
    }
  }

  Future<void> _novo(BuildContext context, WidgetRef ref) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('📈 Novo refinamento', style: alnText(17, weight: FontWeight.w700)),
        content: TextField(
          controller: c,
          maxLines: 3,
          style: alnText(14),
          decoration: alnInputDecoration(hint: 'O que mudar no processo?'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Adicionar')),
        ],
      ),
    );
    if (ok == true && c.text.trim().isNotEmpty && context.mounted) {
      await _acao(context, ref, 'novoRefinamento', {'texto': c.text.trim()});
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: kAlnBackground,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('📈 Refinamento dos Processos', style: alnText(17, weight: FontWeight.w800)),
    ),
    floatingActionButton: FloatingActionButton(
      backgroundColor: kAlnPrimary,
      onPressed: () => _novo(context, ref),
      child: const Icon(Icons.add_rounded),
    ),
    body: ref
        .watch(refinamentosProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(refinamentosProvider)),
          data: (lista) {
            final grupos = [
              ('novo', '📥 Caixa de entrada', 'Coletados dos fechamentos, retrospectivas, PDCA, kaizens e revisões.'),
              ('aceito', '🔧 A aplicar', 'Entram no próximo Planejamento Semanal.'),
              ('aplicado', '✅ Aplicados', 'Viraram o novo jeito de fazer.'),
              ('descartado', '🗑 Descartados', ''),
            ];
            return ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Etapa 4 do Ciclo de Resultados: cada aprendizado vira uma mudança concreta no processo.',
                        style: alnText(12.5, color: kAlnTextSec),
                      ),
                      for (final (status, titulo, sub) in grupos)
                        if (lista.any((r) => r.status == status)) ...[
                          const SizedBox(height: 16),
                          Text(titulo, style: alnText(15, weight: FontWeight.w800)),
                          if (sub.isNotEmpty) Text(sub, style: alnText(11.5, color: kAlnTextSec)),
                          const SizedBox(height: 6),
                          for (final r in lista.where((x) => x.status == status))
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: _card(),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.texto,
                                    style: alnText(13.5, color: status == 'descartado' ? kAlnTextSec : Colors.white),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      r.origemLabel,
                                      if (r.dia != null) _ddmm(r.dia),
                                      if (r.tipo != null)
                                        kTiposRefinamento.where((t) => t.$1 == r.tipo).map((t) => t.$2).firstOrNull ??
                                            '',
                                    ].where((s) => s.isNotEmpty).join(' · '),
                                    style: alnText(11, color: kAlnTextSec),
                                  ),
                                  Wrap(
                                    spacing: 4,
                                    children: [
                                      if (status == 'novo') ...[
                                        TextButton(
                                          onPressed: () => _aceitar(context, ref, r),
                                          child: const Text('Aceitar'),
                                        ),
                                        TextButton(
                                          onPressed: () => _acao(context, ref, 'decidirRefinamento', {
                                            'id': r.id,
                                            'status': 'descartado',
                                          }),
                                          child: const Text('Descartar'),
                                        ),
                                      ],
                                      if (status == 'aceito')
                                        TextButton(
                                          onPressed: () => _acao(context, ref, 'decidirRefinamento', {
                                            'id': r.id,
                                            'status': 'aplicado',
                                          }, ok: '📈 Processo refinado!'),
                                          child: const Text('Marcar aplicado'),
                                        ),
                                      if (status == 'descartado')
                                        TextButton(
                                          onPressed: () =>
                                              _acao(context, ref, 'decidirRefinamento', {'id': r.id, 'status': 'novo'}),
                                          child: const Text('Recuperar'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                        ],
                      if (lista.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 40),
                          child: Text(
                            'Nada para refinar ainda. Preencha "o que melhorar" no fechamento do dia, as retrospectivas e as revisões.',
                            style: alnText(13, color: kAlnTextSec),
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
