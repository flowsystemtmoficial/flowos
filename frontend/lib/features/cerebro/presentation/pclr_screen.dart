import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/cerebro_repository.dart';
import '../data/pclr.dart';
import 'cerebro_theme.dart';

// Fluxograma PCLR 🔁: a segunda visão do Segundo Cérebro (a primeira são as 5 Camadas).

const _corEtapa = {
  'metas': Color(0xFFF59E0B),
  'pesquisa': Color(0xFF38BDF8),
  'captura': Color(0xFF6366F1),
  'lapidacao': Color(0xFFA855F7),
  'repeticao': Color(0xFFEC4899),
  'aplicacao': Color(0xFF10B981),
};

const _corCamadaPclr = [Color(0xFF38BDF8), Color(0xFF6366F1), Color(0xFFEC4899), Color(0xFFA855F7), Color(0xFF10B981)];

const _destinos = [
  ('✅', 'Planos de ação'),
  ('🚀', 'Produtos & Serviços'),
  ('💼', 'Reuniões'),
  ('🧑‍🎓', 'Vida acadêmica'),
];

void invalidarPclr(WidgetRef ref) {
  ref.invalidate(pclrProvider);
  ref.invalidate(metasAnuaisProvider);
  ref.invalidate(estudosDaMetaProvider);
  ref.invalidate(vidaAcademicaProvider);
}

class PclrScreen extends ConsumerWidget {
  const PclrScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pclrProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('🔁 Fluxograma PCLR', style: TextStyle(color: Colors.white)),
        actions: [
          TextButton(
            onPressed: () => context.push('/cerebro/camadas'),
            child: const Text('🌐 5 Camadas', style: TextStyle(color: kCerPrimary)),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) => RefreshIndicator(
          color: kCerPrimary,
          onRefresh: () async => invalidarPclr(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              Text(
                d.gargalos == 0
                    ? 'Fluxo limpo: nenhum gargalo agora. 🌊'
                    : '${d.gargalos} gargalo(s) no fluxo — destrave de cima para baixo.',
                style: const TextStyle(color: kCerTextSec, fontSize: 13),
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < d.etapas.length; i++) ...[
                _EtapaCard(e: d.etapas[i]),
                if (i < d.etapas.length - 1)
                  const Center(child: Icon(Icons.arrow_downward_rounded, color: kCerTextSec, size: 20)),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (emoji, nome) in _destinos)
                    Chip(
                      backgroundColor: kCerSurfaceAlt,
                      side: const BorderSide(color: kCerBorder),
                      label: Text('$emoji $nome', style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              CerCard(
                onTap: () => context.push('/cerebro/pesquisas'),
                child: Row(
                  children: [
                    const Text('🔁', style: TextStyle(fontSize: 22)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Ciclo de aprendizado: use os resultados das suas ideias para escolher o que estudar a seguir. '
                        'Cadastre a próxima pesquisa pelo TRI → Registrar algo → Nova pesquisa.',
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const SecaoTitulo('Camadas PCLR', icon: Icons.layers_rounded),
              for (final c in d.camadas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CerCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    onTap: () => context.push(c.rota),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: _corCamadaPclr[(c.n - 1).clamp(0, 4)],
                          child: Text(
                            '${c.n}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            c.titulo,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          '${c.total}',
                          style: const TextStyle(color: kCerTextSec, fontWeight: FontWeight.w700),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: kCerTextSec),
                      ],
                    ),
                  ),
                ),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  '↻ Da camada 5 de volta à 1: o que você aplica e mede vira nova pergunta para consumir.',
                  style: TextStyle(color: kCerTextSec, fontSize: 12),
                ),
              ),
              if (d.disciplinas > 0) ...[
                const SizedBox(height: 16),
                CerCard(
                  onTap: () => context.push('/cerebro/academico'),
                  child: Text(
                    '🧑‍🎓 ${d.disciplinas} disciplina(s) em curso · ${d.avaliacoesProximas} avaliação(ões) nos próximos 14 dias',
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EtapaCard extends StatelessWidget {
  final EtapaPclr e;
  const _EtapaCard({required this.e});

  @override
  Widget build(BuildContext context) {
    final cor = _corEtapa[e.chave] ?? kCerPrimary;
    return CerCard(
      padding: const EdgeInsets.all(14),
      onTap: () => context.push(e.rota),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: cor.withValues(alpha: .18), borderRadius: BorderRadius.circular(12)),
            child: Text(e.emoji, style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        e.titulo,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                    Text(
                      '${e.total}',
                      style: TextStyle(color: cor, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(e.detalhe, style: const TextStyle(color: kCerTextSec, fontSize: 12.5)),
                if (e.gargalo != null) ...[
                  const SizedBox(height: 6),
                  Text('⚠️ ${e.gargalo}', style: const TextStyle(color: Color(0xFFFBBF24), fontSize: 12.5)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Metas anuais ──

const _emojiTipo = {'livro': '📖', 'curso': '🎓', 'pesquisa': '🔎', 'estudo': '🧪'};
const _rotaTipo = {
  'livro': '/cerebro/biblioteca/',
  'curso': '/cerebro/cursos/',
  'pesquisa': '/cerebro/pesquisas/',
  'estudo': '/cerebro/estudos/',
};

class MetasAnuaisScreen extends ConsumerWidget {
  const MetasAnuaisScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(metasAnuaisProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('🎯 Metas anuais', style: TextStyle(color: Colors.white)),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) => d.metas.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Nenhuma meta anual no Triforce ainda. Crie suas metas lá e depois ligue o que estudar aqui.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kCerTextSec),
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                children: [
                  const Text(
                    'Comece pelo fim: para cada meta do ano, quem estudar (mestres), o que consumir (materiais) e o vocabulário'
                    ' a dominar (glossário mental).',
                    style: TextStyle(color: kCerTextSec, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  for (final m in d.metas)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: CerCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${m.foco ? '⭐ ' : '🎯 '}${m.titulo}',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Text('${m.progresso}%', style: const TextStyle(color: kCerTextSec)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ProgressoBar(progresso: m.progresso),
                            const SizedBox(height: 8),
                            if (m.itens.isEmpty)
                              const Text(
                                '⚠️ Sem pesquisa ligada: o que você precisa estudar para atingir esta meta?',
                                style: TextStyle(color: Color(0xFFFBBF24), fontSize: 12.5),
                              )
                            else
                              EstudosDaMetaSecao(metaId: m.id, compacto: true),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// "O que estudar para atingir": mestres, materiais e glossário mental de uma meta.
/// Usado nas Metas anuais do Segundo Cérebro e no detalhe da meta do Triforce.
class EstudosDaMetaSecao extends ConsumerWidget {
  final String metaId;
  final bool compacto;
  final Color corTexto;
  final Color corSec;
  const EstudosDaMetaSecao({
    super.key,
    required this.metaId,
    this.compacto = false,
    this.corTexto = Colors.white,
    this.corSec = kCerTextSec,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(estudosDaMetaProvider(metaId));
    return async.when(
      loading: () => const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator(minHeight: 2)),
      error: (e, _) => Text(erroAmigavel(e), style: TextStyle(color: corSec, fontSize: 12)),
      data: (d) {
        final sub = TextStyle(color: corSec, fontSize: 12, fontWeight: FontWeight.w600);
        if (d.vazio) {
          return Text(
            'Nada para estudar ligado ainda. No Segundo Cérebro, abra um livro, curso, pesquisa ou estudo e escolha esta'
            ' meta em "Meta anual".',
            style: TextStyle(color: corSec, fontSize: 12.5),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (d.mestres.isNotEmpty) ...[
              Text('🧙 Mestres (quem)', style: sub),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in d.mestres)
                    ActionChip(
                      backgroundColor: kCerSurfaceAlt,
                      side: const BorderSide(color: kCerBorder),
                      label: Text('${f['nome']}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                      onPressed: () => context.push('/cerebro/fontes/${f['_id']}'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            Text('📚 Materiais (como)', style: sub),
            for (final m in d.materiais.take(compacto ? 5 : 50))
              InkWell(
                onTap: () => context.push('${_rotaTipo[m['tipo']] ?? '/cerebro/'}${m['_id']}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Text(_emojiTipo[m['tipo']] ?? '•'),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${m['titulo']}',
                          style: TextStyle(color: corTexto, fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (m['status'] != null)
                        Text('${m['status']}'.replaceAll('_', ' '), style: TextStyle(color: corSec, fontSize: 11)),
                    ],
                  ),
                ),
              ),
            if (compacto && d.materiais.length > 5)
              Text('+ ${d.materiais.length - 5} material(is)', style: TextStyle(color: corSec, fontSize: 12)),
            if (d.glossario.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('📖 Glossário mental (${d.glossario.length})', style: sub),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in d.glossario.take(compacto ? 8 : 60))
                    ActionChip(
                      backgroundColor: kCerSurfaceAlt,
                      side: const BorderSide(color: kCerBorder),
                      label: Text('${c['nome']}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                      onPressed: () => context.push('/cerebro/conceitos/${c['_id']}'),
                    ),
                ],
              ),
            ],
            if (!compacto && d.habilidades.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('🧠 Habilidades da meta', style: sub),
              Text(d.habilidades.map((h) => h['nome']).join(' · '), style: TextStyle(color: corTexto, fontSize: 12.5)),
            ],
          ],
        );
      },
    );
  }
}

/// Liga um livro/curso/pesquisa/estudo a uma meta anual do Triforce (salva na hora).
class MetaAnualSelector extends ConsumerWidget {
  final String tipo;
  final String id;
  const MetaAnualSelector({super.key, required this.tipo, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(metasAnuaisProvider);
    return async.maybeWhen(
      orElse: () => const SizedBox.shrink(),
      data: (d) {
        if (d.metas.isEmpty) return const SizedBox.shrink();
        final atual = d.metaDe(tipo, id);
        return Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '🎯 Meta anual (para que estou estudando isso?)',
                style: TextStyle(color: kCerTextSec, fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in d.metas.take(20))
                    ChoiceChip(
                      selected: atual == m.id,
                      showCheckmark: false,
                      label: Text(m.titulo, overflow: TextOverflow.ellipsis),
                      onSelected: (s) async {
                        try {
                          await ref.read(cerebroRepositoryProvider).vincularMeta(tipo, id, s ? m.id : null);
                          invalidarPclr(ref);
                        } catch (e) {
                          if (context.mounted) showCerSnack(context, erroAmigavel(e), erro: true);
                        }
                      },
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
