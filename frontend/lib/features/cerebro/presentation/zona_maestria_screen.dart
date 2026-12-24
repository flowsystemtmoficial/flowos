import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/cerebro_repository.dart';
import '../data/zona.dart';
import 'aprendizado_screen.dart' show rotaNivel;
import 'camadas_screen.dart' show corCamada;
import 'cerebro_theme.dart';
import 'cursos_screen.dart' show CerBottomNav;
import 'package:flow_os/core/widgets/flow_error_view.dart';

// Zona de Maestria 🧠 — a tela central do Segundo Cérebro.
// Alinhamento do aprendizado contínuo: cursos, livros, pesquisas, tópicos, fontes de inspiração e frases
// alimentam a Zona de Maestria (habilidades valiosas + sabedoria) por meio do aprendizado ativo em 5 camadas,
// com o objetivo de expandir a neuroplasticidade e treinar o pensamento ativo.

const _rotasCamada = {
  1: '/cerebro/biblioteca',
  2: '/cerebro/hierarquia',
  3: '/cerebro/estudos',
  4: '/cerebro/ideias',
  5: '/cerebro/ideias?aba=resultados',
};

const _nivelInfo = {
  'vazio': ('⚪', 'Vazio', Color(0xFF6B7280)),
  'conceitos': ('📘', 'Conceitos', Color(0xFF38BDF8)),
  'pratica': ('🛠', 'Prática', Color(0xFFF59E0B)),
  'maestria': ('🧙', 'Maestria', Color(0xFF10B981)),
};

const _corNeuro = Color(0xFFEC4899);
const _corAtivo = Color(0xFFF59E0B);

class ZonaMaestriaScreen extends ConsumerWidget {
  const ZonaMaestriaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(zonaMaestriaProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      bottomNavigationBar: const CerBottomNav(index: 0),
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        title: const Text('🧠 Segundo Cérebro', style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            tooltip: 'Fluxograma PCLR',
            icon: const Icon(Icons.account_tree_rounded, color: Colors.white),
            onPressed: () => context.push('/cerebro/pclr'),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(zonaMaestriaProvider)),
        data: (d) => RefreshIndicator(
          color: kCerPrimary,
          onRefresh: () async => ref.invalidate(zonaMaestriaProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              const Text(
                'Alinhamento do aprendizado contínuo',
                style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Consumir → organizar → criar → aplicar → medir. Aprender ativamente expande a mente.',
                style: TextStyle(color: kCerTextSec, fontSize: 13),
              ),
              if (d.fraseDoDia != null) ...[const SizedBox(height: 14), _FraseDoDia(f: d.fraseDoDia!)],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _Indice(
                      emoji: '🧬',
                      titulo: 'Neuroplasticidade',
                      valor: d.n(d.neuro, 'indice'),
                      cor: _corNeuro,
                      sub: 'novidade · conexões · diversidade',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Indice(
                      emoji: '⚡',
                      titulo: 'Pensamento ativo',
                      valor: d.n(d.ativo, 'indice'),
                      cor: _corAtivo,
                      sub: 'recuperar · praticar · produzir',
                    ),
                  ),
                ],
              ),
              if (d.proximos.isNotEmpty) ...[
                const SizedBox(height: 16),
                CerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '🎯 Próximo passo ativo',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      for (final p in d.proximos.take(4))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(p, style: const TextStyle(color: Colors.white, fontSize: 13)),
                        ),
                      if (d.revisoesHoje > 0)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: kCerPrimary),
                            onPressed: () => context.push('/cerebro/revisar'),
                            icon: const Icon(Icons.replay_rounded, size: 18),
                            label: Text('Revisar ${d.revisoesHoje} agora'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],

              // ── Zona de Maestria ──
              const SizedBox(height: 24),
              const SecaoTitulo('Zona de Maestria', icon: Icons.workspace_premium_rounded),
              _ZonaCard(
                emoji: '💎',
                titulo: 'Habilidades valiosas',
                sub: 'Do conceito à prática deliberada até a maestria.',
                z: d.habilidades,
                vazio: 'Cadastre habilidades valiosas no Triforce para acompanhar a maestria aqui.',
              ),
              const SizedBox(height: 10),
              _ZonaCard(
                emoji: '🦉',
                titulo: 'Sabedoria',
                sub: 'Tópicos e estudos que você domina e sabe explicar.',
                z: d.sabedoria,
                vazio: 'Adicione tópicos aos seus livros, cursos e pesquisas para começar.',
              ),

              // ── Aprendizado contínuo (consumo) ──
              const SizedBox(height: 24),
              const SecaoTitulo('Aprendizado contínuo', icon: Icons.all_inclusive_rounded),
              LayoutBuilder(
                builder: (context, c) {
                  final colunas = c.maxWidth >= 640 ? 3 : 2;
                  final w = (c.maxWidth - (colunas - 1) * 10) / colunas;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final m in d.modulos)
                        SizedBox(
                          width: w,
                          child: _ModuloCard(m: m),
                        ),
                    ],
                  );
                },
              ),

              // ── Aprendizado ativo: 5 camadas ──
              const SizedBox(height: 24),
              SecaoTitulo(
                'Aprendizado ativo · 5 camadas',
                icon: Icons.layers_rounded,
                trailing: TextButton(onPressed: () => context.push('/cerebro/camadas'), child: const Text('Ver')),
              ),
              for (final c in d.camadas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CerCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    onTap: () => context.push(_rotasCamada[c.n] ?? '/cerebro/camadas'),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: corCamada(c.n),
                          child: Text(
                            '${c.n}',
                            style: TextStyle(
                              color: c.n == 3 ? Colors.black87 : Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.titulo,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                              ),
                              Text(c.detalhe, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
                            ],
                          ),
                        ),
                        Text(
                          '${c.total}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ),

              // ── Neuroplasticidade e pensamento ativo ──
              const SizedBox(height: 24),
              const SecaoTitulo('Expansão da neuroplasticidade', icon: Icons.hub_rounded),
              CerCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Barra(
                      'Novidade',
                      d.n(d.neuro, 'novidade'),
                      _corNeuro,
                      '${d.n(d.neuro, 'novos30')} entradas em 30 dias',
                    ),
                    _Barra('Conexões', d.n(d.neuro, 'conexao'), _corNeuro, 'tópicos presentes em 2+ tipos de fonte'),
                    _Barra('Diversidade', d.n(d.neuro, 'diversidade'), _corNeuro, 'amplitude de tópicos explorados'),
                    if (d.conexoes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Text('🔗 Pontes mais fortes', style: TextStyle(color: kCerTextSec, fontSize: 12)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final c in d.conexoes)
                            ActionChip(
                              backgroundColor: kCerSurfaceAlt,
                              side: const BorderSide(color: kCerBorder),
                              label: Text(
                                '${c.nome} · ${c.origens}',
                                style: const TextStyle(color: Colors.white, fontSize: 12),
                              ),
                              onPressed: () => context.push(
                                Uri(path: '/cerebro/topico', queryParameters: {'nome': c.nome}).toString(),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const SecaoTitulo('Pensamento ativo', icon: Icons.bolt_rounded),
              CerCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Barra(
                      'Recuperação',
                      d.n(d.ativo, 'recuperacao'),
                      _corAtivo,
                      '${d.n(d.ativo, 'diasRevisao7')}/7 dias com revisão',
                    ),
                    _Barra(
                      'Prática',
                      d.n(d.ativo, 'pratica'),
                      _corAtivo,
                      '${d.n(d.ativo, 'minutosSemana')} min nesta semana',
                    ),
                    _Barra('Produção', d.n(d.ativo, 'producao'), _corAtivo, 'conceitos, sínteses, estudos e ideias'),
                    const SizedBox(height: 8),
                    Text(
                      'Ativo × passivo (30 dias): ${d.n(d.ativo, 'acoesAtivas')} ações ativas · ${d.n(d.ativo, 'consumo')} consumos'
                      ' → ${d.n(d.ativo, 'proporcaoAtiva')}% ativo',
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () => context.push('/cerebro/revisar'),
                          child: const Text('🔁 Revisar'),
                        ),
                        OutlinedButton(
                          onPressed: () => context.push('/cerebro/aprendizado'),
                          child: const Text('🛠 Praticar'),
                        ),
                        OutlinedButton(
                          onPressed: () => context.push('/cerebro/estudos/novo'),
                          child: const Text('🧪 Estudo autoral'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FraseDoDia extends StatelessWidget {
  final ({String texto, String? autor}) f;
  const _FraseDoDia({required this.f});

  @override
  Widget build(BuildContext context) => CerCard(
    onTap: () => context.push('/cerebro/frases'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('💭 Frase do dia', style: TextStyle(color: kCerTextSec, fontSize: 12)),
        const SizedBox(height: 6),
        Text(
          '“${f.texto}”',
          style: const TextStyle(color: Colors.white, fontSize: 15, fontStyle: FontStyle.italic, height: 1.35),
        ),
        if (f.autor != null) ...[
          const SizedBox(height: 4),
          Text('— ${f.autor}', style: const TextStyle(color: kCerTextSec, fontSize: 12.5)),
        ],
      ],
    ),
  );
}

class _Indice extends StatelessWidget {
  final String emoji;
  final String titulo;
  final int valor;
  final Color cor;
  final String sub;
  const _Indice({required this.emoji, required this.titulo, required this.valor, required this.cor, required this.sub});

  @override
  Widget build(BuildContext context) => CerCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$emoji $titulo',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '$valor',
              style: TextStyle(color: cor, fontSize: 30, fontWeight: FontWeight.w900, height: 1),
            ),
            const Padding(
              padding: EdgeInsets.only(left: 2, bottom: 3),
              child: Text('/100', style: TextStyle(color: kCerTextSec, fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: valor / 100, minHeight: 6, color: cor, backgroundColor: kCerSurfaceAlt),
        ),
        const SizedBox(height: 6),
        Text(sub, style: const TextStyle(color: kCerTextSec, fontSize: 11)),
      ],
    ),
  );
}

class _Barra extends StatelessWidget {
  final String titulo;
  final int valor;
  final Color cor;
  final String sub;
  const _Barra(this.titulo, this.valor, this.cor, this.sub);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(titulo, style: const TextStyle(color: Colors.white, fontSize: 13)),
            ),
            Text(
              '$valor',
              style: TextStyle(color: cor, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: valor / 100, minHeight: 5, color: cor, backgroundColor: kCerSurfaceAlt),
        ),
        const SizedBox(height: 2),
        Text(sub, style: const TextStyle(color: kCerTextSec, fontSize: 11)),
      ],
    ),
  );
}

class _ZonaCard extends StatelessWidget {
  final String emoji;
  final String titulo;
  final String sub;
  final ZonaNivel z;
  final String vazio;
  const _ZonaCard({required this.emoji, required this.titulo, required this.sub, required this.z, required this.vazio});

  @override
  Widget build(BuildContext context) => CerCard(
    onTap: () => context.push('/cerebro/aprendizado'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  Text(sub, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
                ],
              ),
            ),
            Text(
              '${z.pontuacao}%',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (z.total == 0)
          Text(vazio, style: const TextStyle(color: kCerTextSec, fontSize: 12.5))
        else ...[
          // Distribuição por nível (barra empilhada).
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  for (final k in const ['maestria', 'pratica', 'conceitos', 'vazio'])
                    if ((z.niveis[k] ?? 0) > 0)
                      Expanded(
                        flex: z.niveis[k]!,
                        child: Container(color: _nivelInfo[k]!.$3),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            children: [
              for (final k in const ['maestria', 'pratica', 'conceitos', 'vazio'])
                Text(
                  '${_nivelInfo[k]!.$1} ${_nivelInfo[k]!.$2} ${z.niveis[k] ?? 0}',
                  style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final a in z.destaques.take(4))
            InkWell(
              onTap: () => context.push(rotaNivel(a.tipo, a.id, nome: a.nome)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Text(_nivelInfo[a.nivel]?.$1 ?? '•'),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        a.nome,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                    Text('${a.cumpridos}/5', style: const TextStyle(color: kCerTextSec, fontSize: 12)),
                  ],
                ),
              ),
            ),
        ],
      ],
    ),
  );
}

class _ModuloCard extends StatelessWidget {
  final ModuloZona m;
  const _ModuloCard({required this.m});

  @override
  Widget build(BuildContext context) => CerCard(
    padding: const EdgeInsets.all(12),
    onTap: () => context.push(m.rota),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(m.emoji, style: const TextStyle(fontSize: 20)),
            const Spacer(),
            Text(
              '${m.total}',
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          m.titulo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          m.detalhe,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
        ),
        if (m.atual != null) ...[
          const SizedBox(height: 8),
          Text(
            '▶ ${m.atual!.titulo}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
          if (m.atual!.progresso != null) ...[
            const SizedBox(height: 4),
            ProgressoBar(progresso: m.atual!.progresso!, height: 4),
          ],
        ],
      ],
    ),
  );
}
