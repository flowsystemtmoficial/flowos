import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_service.dart';
import '../data/alinhamento_repository.dart';
import '../data/zona.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'yinyang_screen.dart' show ProcessosCard, YinYangCard;

const kCoresEtapa = {
  EtapaZona.crie: Color(0xFFF5C542),
  EtapaZona.siga: Color(0xFF7C3AED),
  EtapaZona.revise: Color(0xFFC026D3),
};

Color corStatusBloco(String s) => switch (s) {
  'ok' => const Color(0xFF10B981),
  'atencao' => const Color(0xFFE8913A),
  _ => kAlnTextSec,
};

void invalidarZona(WidgetRef ref) {
  ref.invalidate(zonaProvider);
  ref.invalidate(yinYangProvider);
  ref.invalidate(revisaoSemanaProvider);
  ref.invalidate(fechamentoProvider);
  ref.invalidate(hojeProvider);
  ref.invalidate(tarefasVitaisProvider);
}

/// Melhoria do projeto → tarefa (e a melhoria fica marcada como planejada).
Future<void> virarTarefa(
  BuildContext context,
  WidgetRef ref, {
  required String melhoriaId,
  required String titulo,
  String? projectId,
}) async {
  final repo = ref.read(alinhamentoRepositoryProvider);
  try {
    await repo.criarTarefa({'titulo': titulo, 'vital': true, 'projectId': ?projectId});
    await repo.updateProjetoItem(melhoriaId, {'concluido': true});
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('🔨 Melhoria virou tarefa vital.')));
    }
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
  if (projectId != null) ref.invalidate(projetoProvider(projectId));
  invalidarZona(ref);
}

/// Faixa do fluxo Crie → Siga → Revise → Reforço, destacando a etapa atual.
class FluxoZona extends StatelessWidget {
  final EtapaZona? atual;
  const FluxoZona({super.key, this.atual});

  @override
  Widget build(BuildContext context) {
    Widget etapa(EtapaZona e) {
      final sel = e == atual;
      final cor = kCoresEtapa[e]!;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => context.go(e.rota),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: sel ? 0.3 : 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cor.withValues(alpha: sel ? 0.9 : 0.3)),
            ),
            child: Text(
              '${e.emoji} ${e.titulo}',
              textAlign: TextAlign.center,
              style: alnText(11.5, weight: sel ? FontWeight.w900 : FontWeight.w600),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            etapa(EtapaZona.crie),
            const Icon(Icons.chevron_right_rounded, color: kAlnTextSec, size: 18),
            etapa(EtapaZona.siga),
            const Icon(Icons.chevron_right_rounded, color: kAlnTextSec, size: 18),
            etapa(EtapaZona.revise),
          ],
        ),
        const SizedBox(height: 4),
        Text('🔁 Reforço: a revisão volta para ajustar o plano', style: alnText(11, color: kAlnTextSec)),
      ],
    );
  }
}

/// Card de um bloco da Zona (Pilares, Sonhos, Metas, Hábitos…).
class BlocoZonaCard extends ConsumerWidget {
  final BlocoZona b;
  const BlocoZonaCard({super.key, required this.b});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = corStatusBloco(b.status);
    return Material(
      color: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cor.withValues(alpha: 0.45)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          await context.push(b.rota);
          invalidarZona(ref);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Text(b.emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.titulo, style: alnText(15, weight: FontWeight.w800)),
                    Text(b.pergunta, style: alnText(12, color: kAlnTextSec)),
                    const SizedBox(height: 4),
                    Text(
                      b.resumo,
                      style: alnText(12.5, weight: FontWeight.w600, color: cor),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
            ],
          ),
        ),
      ),
    );
  }
}

class _Atalho extends StatelessWidget {
  final String emoji;
  final String titulo;
  final String texto;
  final String rota;
  final bool destaque;
  const _Atalho(this.emoji, this.titulo, this.texto, this.rota, {this.destaque = false});

  @override
  Widget build(BuildContext context) => Material(
    color: destaque ? kAlnPrimary.withValues(alpha: 0.15) : kAlnSurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: destaque ? kAlnPrimary : kAlnBorder),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => context.push(rota),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 4),
            Text(titulo, style: alnText(13.5, weight: FontWeight.w800)),
            Text(texto, style: alnText(11.5, color: kAlnTextSec)),
          ],
        ),
      ),
    ),
  );
}

Widget _grade(List<_Atalho> itens) => LayoutBuilder(
  builder: (context, c) {
    final cols = c.maxWidth >= 700 ? 3 : 2;
    final w = (c.maxWidth - 10 * (cols - 1)) / cols;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [for (final a in itens) SizedBox(width: w, child: a)],
    );
  },
);

/// Hub de uma etapa da Zona de Alinhamento (abas Planejar · Executar · Revisar).
class ZonaEtapaScreen extends ConsumerWidget {
  final EtapaZona etapa;
  const ZonaEtapaScreen({super.key, required this.etapa});

  int get _indice => switch (etapa) {
    EtapaZona.crie => 1,
    EtapaZona.siga => 2,
    EtapaZona.revise => 3,
  };

  String get _subtitulo => switch (etapa) {
    EtapaZona.crie => 'Macrociclos 🧭 — o que preservar, o que conquistar e o plano mensurável.',
    EtapaZona.siga => 'Microciclos ⏰ — suporte diário, organização das tarefas e o que fazer hoje.',
    EtapaZona.revise => 'O que funcionou? O que melhorar? Capture os aprendizados e reforce o plano.',
  };

  List<_Atalho> _atalhos(Zona? z) => switch (etapa) {
    EtapaZona.crie => const [
      _Atalho('👤', 'Valores & ID', 'Ideias governantes e hierarquia de valores.', '/alinhamento/governantes'),
      _Atalho('🧭', 'Bússola de Decisão', 'Decida pelos seus valores.', '/alinhamento/bussola'),
      _Atalho('👁️', '3 Visões Infinitas', 'Legado, experiências e transformação.', '/alinhamento/visoes-infinitas'),
      _Atalho('☯️', 'Yin Yang', 'Princípios × progresso em equilíbrio.', '/alinhamento/yinyang'),
      _Atalho('🥰', 'Dia, semana e vida ideal', 'Bem-estar: autonomia sobre o seu tempo.', '/alinhamento/semana-ideal'),
      _Atalho('🎬', 'Rituais de pré-performance', 'Prepare a mente para executar.', '/alinhamento/rituais'),
      _Atalho('📓', 'Diário de Performance', 'Avalie o processo em palavras.', '/alinhamento/diario'),
      _Atalho('📈', 'O que eu controlo', 'Gráfico de Mensuração de Performance.', '/alinhamento/fatores'),
      _Atalho('🧬', 'ID Pessoal', 'Quem você escolhe ser.', '/alinhamento/ids'),
      _Atalho('✨', 'Vision Board', 'Visões e grandes sonhos.', '/alinhamento/visoes'),
      _Atalho('🗓️', 'Ciclo de 12 semanas', 'Macrociclo de execução.', '/alinhamento/ciclos'),
      _Atalho('🔺', 'Pirâmide', '5 Pilares da Vida Produtiva.', '/alinhamento/piramide'),
      _Atalho('🧭', '8 Horizontes', 'Do propósito à ação.', '/alinhamento/horizontes'),
      _Atalho('🚫', 'Lista do Não', 'O que fica de fora.', '/alinhamento/lista-nao'),
    ],
    EtapaZona.siga => const [
      _Atalho('📁', 'Projetos', 'Planos de ação e batalhas.', '/alinhamento/projetos'),
      _Atalho('📋', 'Quadro & Matriz', 'Kanban e vital × urgente.', '/alinhamento/tarefas?visao=kanban'),
      _Atalho('🧠', 'Habilidades', 'Skills e materiais.', '/alinhamento/habilidades'),
      _Atalho('👥', 'Pessoas', 'Tempo de qualidade.', '/alinhamento/pessoas'),
      _Atalho('💭', 'Segundo Cérebro', 'Capture ideias.', '/alinhamento/cerebro'),
      _Atalho('🏆', 'Conquistas', 'Conquistas da jornada.', '/alinhamento/conquistas'),
    ],
    EtapaZona.revise => [
      _Atalho(
        '🌙',
        'Fechar o dia',
        'Microciclo diário · 1 minuto.',
        '/alinhamento/revisar/dia',
        destaque: z?.fechamentoFeito == false,
      ),
      _Atalho(
        '🔍',
        'Revisão da semana',
        'Microciclo semanal.',
        '/alinhamento/revisar/semana',
        destaque: z?.revisaoSemanaFeita == false,
      ),
      if (z?.cicloAtivo != null)
        _Atalho(
          '🔁',
          'Revisão do ciclo',
          'Reforço: semana ${z!.cicloAtivo!.semanaAtual.clamp(1, 13)}/12.',
          '/alinhamento/ciclos/${z.cicloAtivo!.id}/reforco',
          destaque: z.revisaoCicloPendente,
        )
      else
        const _Atalho('🗓️', 'Ciclos', 'Planeje um ciclo de 12 semanas.', '/alinhamento/ciclos'),
      _Atalho(
        '🎆',
        'Revisão do ano',
        'Macrociclo anual.',
        '/alinhamento/revisar/ano',
        destaque: z?.revisaoAnoSugerida == true,
      ),
      const _Atalho('💡', 'Insights', 'Todos os aprendizados.', '/alinhamento/revisar/insights'),
      const _Atalho('🧬', 'Reflexão por ID', 'Revisão de cada identidade.', '/alinhamento/ids'),
    ],
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final z = ref.watch(zonaProvider);
    final cor = kCoresEtapa[etapa]!;
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: AlnBottomNav(index: _indice),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('${etapa.emoji} ${etapa.titulo}', style: alnText(20, weight: FontWeight.w800, spacing: -0.4)),
        actions: [
          IconButton(
            tooltip: 'Sair',
            icon: const Icon(Icons.logout_rounded, color: kAlnTextSec, size: 20),
            onPressed: () => ref.read(authStateProvider.notifier).logout(),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: kAlnPrimary,
        onRefresh: () async => invalidarZona(ref),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 48),
          children: [
            AlnCentro(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FluxoZona(atual: etapa),
                  const SizedBox(height: 14),
                  Text(_subtitulo, style: alnText(13, color: kAlnTextSec)),
                  const SizedBox(height: 14),
                  if (etapa == EtapaZona.crie) ...[const YinYangCard(), const SizedBox(height: 14)],
                  if (etapa == EtapaZona.siga) ...[const ProcessosCard(), const SizedBox(height: 14)],
                  ...z.when(
                    loading: () => [const Center(child: CircularProgressIndicator(color: kAlnPrimary))],
                    error: (e, _) => [Text(e.toString(), style: alnText(13, color: kAlnTextSec))],
                    data: (d) => [
                      if (d.proximo != null) ...[ProximoPassoCard(p: d.proximo!), const SizedBox(height: 14)],
                      for (final b in d.da(etapa)) ...[BlocoZonaCard(b: b), const SizedBox(height: 10)],
                    ],
                  ),
                  if (etapa == EtapaZona.revise) const _MelhoriasPendentes(),
                  const SizedBox(height: 14),
                  AlnSecaoTitulo(titulo: 'Ferramentas', emoji: '🧩', cor: cor, fontSize: 17),
                  const SizedBox(height: 10),
                  _grade(_atalhos(z.value)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProximoPassoCard extends ConsumerWidget {
  final ProximoPasso p;
  const ProximoPassoCard({super.key, required this.p});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Material(
    color: kAlnPrimary.withValues(alpha: 0.14),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: kAlnPrimary),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        await context.push(p.rota);
        invalidarZona(ref);
      },
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Text('👉', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PRÓXIMO PASSO',
                    style: alnText(10.5, weight: FontWeight.w900, color: kAlnPrimary, spacing: 1.2),
                  ),
                  Text('${p.emoji} ${p.titulo}', style: alnText(14.5, weight: FontWeight.w800)),
                  Text(p.resumo, style: alnText(12, color: kAlnTextSec)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Melhorias dos projetos que ainda não viraram execução.
class _MelhoriasPendentes extends ConsumerWidget {
  const _MelhoriasPendentes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final melhorias = ref.watch(revisaoSemanaProvider).value?.melhorias ?? const [];
    if (melhorias.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AlnSecaoTitulo(
            titulo: 'Melhorias para planejar',
            emoji: '🔨',
            cor: kCoresEtapa[EtapaZona.revise]!,
            fontSize: 17,
          ),
          const SizedBox(height: 8),
          for (final m in melhorias)
            AlnLinha(
              lead: const Text('🔨', style: TextStyle(fontSize: 15)),
              texto: m.titulo,
              subtitulo: '📁 ${m.projeto}',
              onTap: () => context.push('/alinhamento/projetos/${m.projectId}'),
              trailing: TextButton(
                onPressed: () => virarTarefa(context, ref, melhoriaId: m.id, titulo: m.titulo, projectId: m.projectId),
                child: const Text('Virar tarefa'),
              ),
            ),
        ],
      ),
    );
  }
}

/// Card da tela Hoje: microciclos (fechar o dia, revisão da semana) e próximo passo da Zona.
class ZonaHojeCard extends ConsumerWidget {
  const ZonaHojeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final z = ref.watch(zonaProvider).value;
    if (z == null) return const SizedBox.shrink();
    final hora = DateTime.now().hour;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (z.proximo != null) ...[ProximoPassoCard(p: z.proximo!), const SizedBox(height: 10)],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Text('🧘'),
              label: const Text('Bem-estar'),
              onPressed: () => context.push('/alinhamento/bem-estar'),
            ),
            ActionChip(
              avatar: const Text('📅'),
              label: const Text('Registrar o dia'),
              onPressed: () {
                final d = DateTime.now();
                context.push(
                  '/alinhamento/dias/${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
                );
              },
            ),
            if (!z.fechamentoFeito && hora >= 16)
              ActionChip(
                avatar: const Text('🌙'),
                label: const Text('Fechar o dia'),
                onPressed: () async {
                  await context.push('/alinhamento/revisar/dia');
                  invalidarZona(ref);
                },
              ),
            if (!z.revisaoSemanaFeita)
              ActionChip(
                avatar: const Text('🔍'),
                label: const Text('Revisão da semana'),
                onPressed: () async {
                  await context.push('/alinhamento/revisar/semana');
                  invalidarZona(ref);
                },
              ),
            if (z.revisaoCicloPendente && z.cicloAtivo != null)
              ActionChip(
                avatar: const Text('🔁'),
                label: const Text('Revisão do ciclo'),
                onPressed: () => context.push('/alinhamento/ciclos/${z.cicloAtivo!.id}/reforco'),
              ),
          ],
        ),
      ],
    );
  }
}
