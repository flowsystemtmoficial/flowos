import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/aprendizado.dart';
import '../data/cerebro_repository.dart';
import 'cer_widgets.dart';
import 'cerebro_theme.dart';
import 'sementes_screen.dart' show corDestaque;

Color corNivel(String nivel) => Color(nivelInfo(nivel).$5);

String rotaNivel(String tipo, String id, {String? nome}) =>
    Uri(path: '/cerebro/nivel', queryParameters: {'tipo': tipo, 'id': id, 'nome': ?nome}).toString();

void invalidarAprendizado(WidgetRef ref) {
  ref.invalidate(aprendizadoProvider);
  ref.invalidate(nivelAlvoProvider);
  ref.invalidate(revisoesProvider);
}

/// Registrar uma sessão de prática deliberada.
Future<void> registrarPratica(
  BuildContext context,
  WidgetRef ref, {
  required String tipo,
  required String id,
  String? nome,
}) async {
  final pratiquei = TextEditingController();
  final feedback = TextEditingController();
  final ajuste = TextEditingController();
  final minutos = TextEditingController(text: '25');
  int? dificuldade;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kCerSurfaceAlt,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '⏰ Prática deliberada${nome != null ? ' · $nome' : ''}',
                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Foco num ponto específico, feedback imediato e ajuste para a próxima.',
                style: TextStyle(color: kCerTextSec, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: pratiquei,
                minLines: 2,
                maxLines: 5,
                style: cerTxt,
                decoration: cerDec('🎯 O que pratiquei'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: feedback,
                minLines: 1,
                maxLines: 4,
                style: cerTxt,
                decoration: cerDec('❌ Onde errei / feedback'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ajuste,
                minLines: 1,
                maxLines: 4,
                style: cerTxt,
                decoration: cerDec('🔧 Ajuste para a próxima vez'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: minutos,
                keyboardType: TextInputType.number,
                style: cerTxt,
                decoration: cerDec('⏱ Minutos'),
              ),
              const SizedBox(height: 10),
              const Text('Dificuldade', style: TextStyle(color: kCerTextSec, fontSize: 12.5)),
              Wrap(
                spacing: 6,
                children: [
                  for (var n = 1; n <= 5; n++)
                    ChoiceChip(
                      selected: dificuldade == n,
                      onSelected: (s) => set(() => dificuldade = s ? n : null),
                      label: Text('$n'),
                      showCheckmark: false,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: corNivel('pratica'),
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Registrar prática', style: TextStyle(color: Colors.black)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (ok == true) {
    try {
      await ref.read(cerebroRepositoryProvider).salvarPratica({
        'tipo': tipo,
        'id': id,
        'nome': nome,
        'minutos': int.tryParse(minutos.text.trim()) ?? 0,
        'pratiquei': pratiquei.text.trim(),
        'feedback': feedback.text.trim(),
        'ajuste': ajuste.text.trim(),
        'dificuldade': dificuldade,
      });
      if (context.mounted) showCerSnack(context, '⏰ Prática registrada.');
    } catch (e) {
      if (context.mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
    invalidarAprendizado(ref);
  }
  for (final c in [pratiquei, feedback, ajuste, minutos]) {
    c.dispose();
  }
}

/// "Coloque em prática": atalhos para os tópicos e habilidades de um item consumido.
class ColoqueEmPratica extends StatelessWidget {
  final List<String> topicos;
  final List<({String id, String nome})> habilidades;
  const ColoqueEmPratica({super.key, this.topicos = const [], this.habilidades = const []});

  @override
  Widget build(BuildContext context) {
    if (topicos.isEmpty && habilidades.isEmpty) return const SizedBox.shrink();
    final cor = corNivel('pratica');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '⏰ Coloque em prática',
            style: TextStyle(color: cor, fontWeight: FontWeight.w800),
          ),
          const Text(
            'Conhecimento só vira competência com prática deliberada. Registre a primeira sessão:',
            style: TextStyle(color: kCerTextSec, fontSize: 12.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in habilidades)
                ActionChip(
                  label: Text('🧠 ${h.nome}'),
                  onPressed: () => context.push(rotaNivel('habilidade', h.id, nome: h.nome)),
                ),
              for (final t in topicos)
                ActionChip(
                  label: Text('🏷️ $t'),
                  onPressed: () => context.push(rotaNivel('topico', t, nome: t)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── A pirâmide ───────────────────────────────────────────────────────────────

class AprendizadoScreen extends ConsumerStatefulWidget {
  const AprendizadoScreen({super.key});

  @override
  ConsumerState<AprendizadoScreen> createState() => _AprendizadoScreenState();
}

class _AprendizadoScreenState extends ConsumerState<AprendizadoScreen> {
  String _filtro = 'conceitos';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(aprendizadoProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('🧠 Níveis do Aprendizado', style: TextStyle(color: Colors.white)),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) {
          final total = d.niveis['total'] ?? const {};
          final lista = d.alvos.where((a) => a.nivel == _filtro).toList();
          Widget camada(String nivel, double largura) {
            final info = nivelInfo(nivel);
            final sel = _filtro == nivel;
            return GestureDetector(
              onTap: () => setState(() => _filtro = nivel),
              child: Container(
                width: largura,
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: Color(info.$5).withValues(alpha: sel ? 1 : 0.75),
                  borderRadius: BorderRadius.circular(8),
                  border: sel ? Border.all(color: Colors.white, width: 2) : null,
                ),
                child: Column(
                  children: [
                    Text(
                      '${info.$3} ${info.$2}',
                      style: TextStyle(
                        color: nivel == 'pratica' ? Colors.black : Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '${info.$4} · ${total[nivel] ?? 0}',
                      style: TextStyle(color: nivel == 'pratica' ? Colors.black87 : Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            color: kCerPrimary,
            onRefresh: () async => invalidarAprendizado(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              children: [
                const Text(
                  'Acumule referências, coloque em prática, internalize.',
                  style: TextStyle(color: kCerTextSec),
                ),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, c) {
                    final w = c.maxWidth;
                    return Column(
                      children: [camada('maestria', w * 0.45), camada('pratica', w * 0.72), camada('conceitos', w)],
                    );
                  },
                ),
                const SizedBox(height: 10),
                Text(
                  'Tópicos ${_r(d.niveis['topicos'])} · Estudos ${_r(d.niveis['estudos'])} · Habilidades ${_r(d.niveis['habilidades'])}'
                  ' · ${d.minutosSemana} min de prática na semana',
                  style: const TextStyle(color: kCerTextSec, fontSize: 12),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: corNivel('maestria'),
                    minimumSize: const Size.fromHeight(46),
                  ),
                  icon: const Icon(Icons.replay_rounded),
                  label: Text('🔁 Revisar hoje (${d.revisoesHoje})'),
                  onPressed: () async {
                    await context.push('/cerebro/revisar');
                    invalidarAprendizado(ref);
                  },
                ),
                for (final s in d.sugestoes)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(s, style: const TextStyle(color: Colors.white, fontSize: 13)),
                  ),
                const SizedBox(height: 16),
                SecaoTitulo('${nivelInfo(_filtro).$3} ${nivelInfo(_filtro).$2} (${lista.length})'),
                if (lista.isEmpty) const Text('Nada neste nível.', style: TextStyle(color: kCerTextSec)),
                for (final a in lista)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: CerCard(
                      padding: const EdgeInsets.all(12),
                      onTap: () async {
                        await context.push(rotaNivel(a.tipo, a.id, nome: a.nome));
                        invalidarAprendizado(ref);
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(kTiposAlvo[a.tipo]?.$2 ?? '•'),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  a.nome,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                ),
                              ),
                              Text(
                                '${a.cumpridos}/5',
                                style: TextStyle(color: corNivel(a.nivel), fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                          Text(
                            '${kTiposAlvo[a.tipo]?.$1} · ${a.referencias} referência(s) · ${a.praticas} prática(s) · ${a.horas}h',
                            style: const TextStyle(color: kCerTextSec, fontSize: 12),
                          ),
                          if (a.proximo != null)
                            Text(a.proximo!, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                if (d.recentes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const SecaoTitulo('Práticas recentes', icon: Icons.history_rounded),
                  for (final p in d.recentes)
                    Text(
                      '${p.dia != null ? dataLonga(p.dia!) : ''} · ${kTiposAlvo[p.tipo]?.$2 ?? ''} ${p.nome ?? p.alvoId} · ${p.minutos} min'
                      '${p.pratiquei != null ? ' — ${p.pratiquei}' : ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kCerTextSec, fontSize: 12.5),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  String _r(Map<String, int>? m) =>
      m == null ? '—' : '📋${m['conceitos'] ?? 0} ⏰${m['pratica'] ?? 0} 🧙${m['maestria'] ?? 0}';
}

// ── Nível de um alvo ─────────────────────────────────────────────────────────

class NivelAlvoScreen extends ConsumerWidget {
  final String tipo;
  final String id;
  final String? nome;
  const NivelAlvoScreen({super.key, required this.tipo, required this.id, this.nome});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(nivelAlvoProvider('$tipo|$id'))
      .when(
        loading: () => const Scaffold(
          backgroundColor: kCerBg,
          body: Center(child: CircularProgressIndicator(color: kCerPrimary)),
        ),
        error: (e, _) => Scaffold(
          backgroundColor: kCerBg,
          appBar: AppBar(backgroundColor: kCerBg),
          body: Center(
            child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
          ),
        ),
        data: (a) => _NivelAlvo(key: ValueKey('$tipo|$id'), a: a),
      );
}

class _NivelAlvo extends ConsumerStatefulWidget {
  final AlvoAprendizado a;
  const _NivelAlvo({super.key, required this.a});

  @override
  ConsumerState<_NivelAlvo> createState() => _NivelAlvoState();
}

class _NivelAlvoState extends ConsumerState<_NivelAlvo> {
  AlvoAprendizado get a => widget.a;
  late final _explicacao = TextEditingController(text: a.explicacao);
  late final _aplicado = TextEditingController(text: a.aplicado);
  late final _ensinei = TextEditingController(text: a.ensinei);
  late final _meta = TextEditingController(text: '${a.metaHoras}');
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_explicacao, _aplicado, _ensinei, _meta]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar({String? nivelManual, bool limparManual = false}) async {
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).salvarMaestria({
        'tipo': a.tipo,
        'id': a.id,
        'explicacao': _explicacao.text.trim(),
        'aplicado': _aplicado.text.trim(),
        'ensinei': _ensinei.text.trim(),
        'metaHoras': int.tryParse(_meta.text.trim()),
        if (nivelManual != null || limparManual) 'nivelManual': nivelManual,
      });
      invalidarAprendizado(ref);
      if (mounted) showCerSnack(context, '🧠 Salvo.');
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
    if (mounted) setState(() => _salvando = false);
  }

  @override
  Widget build(BuildContext context) {
    final info = nivelInfo(a.nivel);
    final cor = Color(info.$5);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('${kTiposAlvo[a.tipo]?.$2} ${a.nome}', style: const TextStyle(color: Colors.white)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: corNivel('pratica'),
        foregroundColor: Colors.black,
        icon: const Icon(Icons.timer_rounded),
        label: const Text('Registrar prática'),
        onPressed: () => registrarPratica(context, ref, tipo: a.tipo, id: a.id, nome: a.nome),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${info.$3} ${info.$2}',
                  style: TextStyle(color: cor, fontSize: 20, fontWeight: FontWeight.w900),
                ),
                Text(
                  '${info.$4}${a.manual ? ' (definido manualmente)' : ''}',
                  style: const TextStyle(color: kCerTextSec, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                Text(
                  '${a.referencias} referência(s) · ${a.praticas} prática(s) · ${a.horas}h de ${a.metaHoras}h',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                if (a.proximo != null) ...[
                  const SizedBox(height: 6),
                  Text('👉 ${a.proximo}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          SecaoTitulo('Critérios de maestria · ${a.cumpridos}/5', icon: Icons.workspace_premium_rounded),
          for (final c in a.criterios)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                c.ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: c.ok ? const Color(0xFF10B981) : kCerTextSec,
              ),
              title: Text(c.label, style: const TextStyle(color: Colors.white)),
              subtitle: Text(c.detalhe, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
            ),
          cerSecao('✍️ Explique com as suas palavras'),
          TextField(
            controller: _explicacao,
            minLines: 3,
            maxLines: 12,
            style: cerTxt,
            decoration: cerDec('Explicação simples', hint: 'Como você explicaria isso para uma criança de 12 anos?'),
          ),
          cerSecao('🛠️ Onde apliquei'),
          TextField(
            controller: _aplicado,
            minLines: 1,
            maxLines: 4,
            style: cerTxt,
            decoration: cerDec('Projeto, situação real'),
          ),
          cerSecao('🗣️ Quem eu ensinei'),
          TextField(
            controller: _ensinei,
            minLines: 1,
            maxLines: 4,
            style: cerTxt,
            decoration: cerDec('Conteúdo, mentoria, conversa'),
          ),
          cerSecao('⏱️ Meta de horas de prática'),
          TextField(controller: _meta, keyboardType: TextInputType.number, style: cerTxt, decoration: cerDec('Horas')),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary, minimumSize: const Size.fromHeight(46)),
            onPressed: _salvando ? null : () => _salvar(),
            child: Text(_salvando ? 'Salvando…' : 'Salvar evidências'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Definir nível à mão:', style: TextStyle(color: kCerTextSec, fontSize: 12)),
              for (final n in kNiveisAprendizado.skip(1))
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text('${n.$3} ${n.$2}', style: const TextStyle(fontSize: 11.5)),
                  onPressed: () => _salvar(nivelManual: n.$1),
                ),
              if (a.manual)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('↺ Automático', style: TextStyle(fontSize: 11.5)),
                  onPressed: () => _salvar(limparManual: true),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SecaoTitulo('Práticas deliberadas (${a.sessoes.length})', icon: Icons.timer_rounded),
          if (a.sessoes.isEmpty)
            const Text(
              'Nenhuma prática ainda. O 2º nível começa na primeira sessão.',
              style: TextStyle(color: kCerTextSec),
            ),
          for (final s in a.sessoes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CerCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${s.dia != null ? dataLonga(s.dia!) : ''} · ${s.minutos} min${s.dificuldade != null ? ' · dificuldade ${s.dificuldade}/5' : ''}',
                            style: const TextStyle(color: kCerTextSec, fontSize: 12),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close_rounded, size: 16, color: kCerTextSec),
                          onPressed: () async {
                            await ref.read(cerebroRepositoryProvider).excluirPratica(s.id);
                            invalidarAprendizado(ref);
                          },
                        ),
                      ],
                    ),
                    if (s.pratiquei != null) Text('🎯 ${s.pratiquei}', style: const TextStyle(color: Colors.white)),
                    if (s.feedback != null)
                      Text('❌ ${s.feedback}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    if (s.ajuste != null)
                      Text('🔧 ${s.ajuste}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Revisão espaçada ─────────────────────────────────────────────────────────

class RevisaoEspacadaScreen extends ConsumerStatefulWidget {
  const RevisaoEspacadaScreen({super.key});

  @override
  ConsumerState<RevisaoEspacadaScreen> createState() => _RevisaoEspacadaScreenState();
}

class _RevisaoEspacadaScreenState extends ConsumerState<RevisaoEspacadaScreen> {
  int _indice = 0;
  bool _revelado = false;
  int _lembrei = 0;
  int _esqueci = 0;

  Future<void> _responder(ItemRevisao it, bool lembrei) async {
    try {
      await ref.read(cerebroRepositoryProvider).responderRevisao(it.id, lembrei);
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
    setState(() {
      lembrei ? _lembrei++ : _esqueci++;
      _indice++;
      _revelado = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(revisoesProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('🔁 Revisar hoje', style: TextStyle(color: Colors.white)),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) {
          if (_indice >= d.itens.length) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🧙', style: TextStyle(fontSize: 48)),
                    const SizedBox(height: 10),
                    Text(
                      d.itens.isEmpty
                          ? 'Nada para revisar hoje.'
                          : 'Revisão concluída: $_lembrei lembrei · $_esqueci revisar de novo.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                    if (d.total > d.itens.length)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextButton(
                          onPressed: () {
                            ref.invalidate(revisoesProvider);
                            setState(() => _indice = 0);
                          },
                          child: const Text('Carregar mais'),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }
          final it = d.itens[_indice];
          final cor = it.cor != null ? corDestaque(it.cor!) : kCerPrimary;
          final pergunta = it.tipo == 'frase'
              ? 'Quem disse / o que significa esta frase?'
              : it.tipo == 'conceito'
              ? 'O que é este conceito? Defina com as suas palavras antes de revelar.'
              : 'Lembra deste conceito? Explique antes de revelar.';
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${_indice + 1} de ${d.itens.length}${d.total > d.itens.length ? ' (de ${d.total} hoje)' : ''} · etapa ${it.etapa + 1}/5',
                  style: const TextStyle(color: kCerTextSec),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: kCerSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border(left: BorderSide(color: cor, width: 6)),
                    ),
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            if ((it.contexto ?? '').isNotEmpty)
                              Text(
                                it.tipo == 'frase'
                                    ? (_revelado ? '— ${it.contexto}' : '')
                                    : it.tipo == 'conceito'
                                    ? '📋 ${it.contexto}'
                                    : '🌱 ${it.contexto}',
                                style: it.tipo == 'conceito'
                                    ? const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)
                                    : const TextStyle(color: kCerTextSec),
                                textAlign: TextAlign.center,
                              ),
                            const SizedBox(height: 12),
                            if (it.tipo == 'frase' || _revelado)
                              Text(
                                it.tipo == 'frase' ? '“${it.texto}”' : it.texto,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  height: 1.45,
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            else
                              Text(
                                pergunta,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white70, fontSize: 16),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (!_revelado)
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kCerPrimary, minimumSize: const Size.fromHeight(52)),
                    onPressed: () => setState(() => _revelado = true),
                    child: const Text('Revelar'),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: kCerBorder),
                            minimumSize: const Size.fromHeight(52),
                          ),
                          onPressed: () => _responder(it, false),
                          child: const Text('🔁 Não lembrei'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            minimumSize: const Size.fromHeight(52),
                          ),
                          onPressed: () => _responder(it, true),
                          child: const Text('✅ Lembrei'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
