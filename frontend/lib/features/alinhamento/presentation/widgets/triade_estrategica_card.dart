import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/identidade.dart';
import '../../data/projeto.dart';
import '../../data/visao.dart';
import '../alinhamento_theme.dart';
import '../assistente_bot.dart' show abrirAssistente;
import 'matriz_diferenciacao_dialog.dart';

/// Diagrama da Tríade Estratégica (Visual OKR & Guri Sonhador).
/// Conecta o Objetivo Ambicioso 🎯 no topo com:
/// - O Caderno Roxo de Metas 🏹 (Métricas numéricas repetitivas)
/// - O Post-it Amarelo de Projetos ✅ (Entregáveis únicos com backlog de tarefas diferentes)
class TriadeEstrategicaCard extends ConsumerWidget {
  final Visao sonho;
  final VoidCallback onChanged;

  const TriadeEstrategicaCard({
    super.key,
    required this.sonho,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metas = ref.watch(metasProvider).valueOrNull?.metas ?? const <Meta>[];
    final projetos = ref.watch(projetosProvider).valueOrNull?.projetos ?? const <Projeto>[];

    // Metas vinculadas a este sonho
    final metasDoSonho = metas.where((m) => m.visionId == sonho.id).toList();

    // Projetos vinculados a este sonho
    final projetosDoSonho = projetos.where((p) => p.visionId == sonho.id).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Cabeçalho da Tríade
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF5B82E).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFF5B82E).withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('⚡', style: TextStyle(fontSize: 14)),
                  const SizedBox(width: 6),
                  Text(
                    'TRÍADE ESTRATÉGICA (SFC & OKR)',
                    style: alnText(11.5, weight: FontWeight.w900, color: const Color(0xFFF5B82E), spacing: 0.8),
                  ),
                ],
              ),
            ),
            const Spacer(),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFF5B82E),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
              icon: const Text('💎', style: TextStyle(fontSize: 14)),
              label: Text('Matriz QQPC', style: alnText(12, weight: FontWeight.w800, color: const Color(0xFFF5B82E))),
              onPressed: () => abrirMatrizDiferenciacaoDialog(context),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 🎯 O ALVO NO TOPO (Objetivo Ambicioso)
        _AlvoTopoCard(sonho: sonho),
        const SizedBox(height: 16),

        // Conector Visual (Setas bifurcando)
        Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(width: 80, height: 1.5, color: const Color(0xFF8B5CF6).withValues(alpha: 0.6)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('BIFURCAÇÃO DA EXECUÇÃO', style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec)),
              ),
              Container(width: 80, height: 1.5, color: const Color(0xFFEAB308).withValues(alpha: 0.6)),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // AS DUAS COLUNAS: METAS (ESQUERDA) × PROJETOS (DIREITA)
        LayoutBuilder(
          builder: (ctx, constraints) {
            final isDesktop = constraints.maxWidth >= 720;
            if (isDesktop) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _CadernoMetasCard(
                      sonho: sonho,
                      metas: metasDoSonho,
                      onChanged: onChanged,
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: _PostItProjetosCard(
                      sonho: sonho,
                      projetos: projetosDoSonho,
                      onChanged: onChanged,
                    ),
                  ),
                ],
              );
            }
            return Column(
              children: [
                _CadernoMetasCard(
                  sonho: sonho,
                  metas: metasDoSonho,
                  onChanged: onChanged,
                ),
                const SizedBox(height: 16),
                _PostItProjetosCard(
                  sonho: sonho,
                  projetos: projetosDoSonho,
                  onChanged: onChanged,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ── 🎯 O ALVO NO TOPO ──

class _AlvoTopoCard extends StatelessWidget {
  final Visao sonho;
  const _AlvoTopoCard({required this.sonho});

  @override
  Widget build(BuildContext context) {
    final t = sonho.titulo.toLowerCase();
    final noPresente = t.contains('estou') || t.contains('sou') || t.contains('tenho') || t.contains('vivo');
    final dias = sonho.diasParaAlvo;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF16152B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF472B6).withValues(alpha: 0.5), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF472B6).withValues(alpha: 0.1),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF472B6).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('OBJETIVO AMBICIOSO (O ALVO)', style: alnText(10.5, weight: FontWeight.w900, color: const Color(0xFFF472B6))),
              ),
              const Spacer(),
              if (dias != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black38,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.timer_outlined, size: 13, color: Color(0xFFF5B82E)),
                      const SizedBox(width: 4),
                      Text(
                        dias < 0 ? 'Expirou há ${-dias}d' : (dias == 0 ? 'Vence hoje' : 'Faltam $dias dias'),
                        style: alnText(11, weight: FontWeight.w800, color: const Color(0xFFF5B82E)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            sonho.titulo,
            style: alnText(18, weight: FontWeight.w900, color: Colors.white).copyWith(height: 1.35),
          ),
          if (sonho.objetivoEssencial != null && sonho.objetivoEssencial!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              sonho.objetivoEssencial!,
              style: alnText(13, color: Colors.white70).copyWith(height: 1.4),
            ),
          ],
          const SizedBox(height: 14),

          // Pílulas de Anatomia
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _pilula(
                label: 'Construído no Presente',
                ok: noPresente,
                dica: noPresente ? 'Ativo no agora' : 'Dica: Redija no presente contínuo',
              ),
              _pilula(
                label: 'Clareza & Nicho',
                ok: sonho.titulo.length >= 15,
                dica: 'Destino nítido',
              ),
              _pilula(
                label: 'Ambição',
                ok: true,
                dica: 'Entre os melhores',
              ),
              _pilula(
                label: 'Urgência Temporal',
                ok: sonho.dataAlvo != null,
                dica: sonho.dataAlvo != null ? dataLonga(sonho.dataAlvo!) : 'Defina um prazo firme',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pilula({required String label, required bool ok, required String dica}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ok ? const Color(0xFF10B981).withValues(alpha: 0.4) : const Color(0xFFF5B82E).withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.info_outline_rounded, size: 12, color: ok ? const Color(0xFF10B981) : const Color(0xFFF5B82E)),
          const SizedBox(width: 5),
          Text(label, style: alnText(11, weight: FontWeight.w700, color: Colors.white70)),
        ],
      ),
    );
  }
}

// ── 🏹 O CADERNO ROXO DE METAS (Métricas Repetitivas) ──

class _CadernoMetasCard extends ConsumerWidget {
  final Visao sonho;
  final List<Meta> metas;
  final VoidCallback onChanged;

  const _CadernoMetasCard({
    required this.sonho,
    required this.metas,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A132F), // Roxo profundo do caderno
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.5), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8B5CF6).withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Estilo Caderno Roxo
          Row(
            children: [
              const Text('📓', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Metas 🏹',
                      style: alnText(15, weight: FontWeight.w900, color: const Color(0xFFA78BFA)),
                    ),
                    Text(
                      'Métricas mensuráveis repetitivas',
                      style: alnText(11, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('${metas.length}', style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFFA78BFA))),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'A repetição da MESMA tarefa para acumular um resultado mensurável concreto.',
              style: alnText(11, color: Colors.white70),
            ),
          ),
          const SizedBox(height: 14),

          // Lista de Metas
          if (metas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'Nenhuma meta conectada a este objetivo.\nAdicione métricas repetitivas para medir o avanço!',
                  textAlign: TextAlign.center,
                  style: alnText(12, color: kAlnTextSec),
                ),
              ),
            )
          else
            for (final m in metas)
              _metaTile(context, ref, m),

          const SizedBox(height: 10),
          // Botão Criar Meta
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFA78BFA),
                side: BorderSide(color: const Color(0xFF8B5CF6).withValues(alpha: 0.5)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text('Adicionar Meta Repetitiva', style: alnText(12.5, weight: FontWeight.w700)),
              onPressed: () async {
                await abrirAssistente(context, fluxo: 'meta', preset: {'visao': sonho.id});
                ref.invalidate(metasProvider);
                onChanged();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaTile(BuildContext context, WidgetRef ref, Meta m) {
    final calc = m.calc;
    final progresso = m.progressoAtual;
    final falta = calc?.falta;
    final metaDiaria = calc?.metaDiaria;
    final dias = calc?.diasRestantes;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black38,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAlnBorder),
      ),
      child: InkWell(
        onTap: () => context.push('/alinhamento/metas/${m.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    m.titulo,
                    style: alnText(13, weight: FontWeight.w700, color: Colors.white),
                  ),
                ),
                Text(
                  '$progresso%',
                  style: alnText(12, weight: FontWeight.w800, color: const Color(0xFFA78BFA)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: (progresso / 100).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: kAlnBorder,
                valueColor: const AlwaysStoppedAnimation(Color(0xFF8B5CF6)),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (m.alvo != null)
                  Text(
                    '${m.atual.toStringAsFixed(0)} / ${m.alvo!.toStringAsFixed(0)} ${m.unidade ?? ''}',
                    style: alnText(11, color: kAlnTextSec),
                  ),
                const Spacer(),
                if (metaDiaria != null && metaDiaria > 0)
                  Text(
                    'Meta diária: ${metaDiaria.toStringAsFixed(1)}/dia',
                    style: alnText(11, weight: FontWeight.w700, color: const Color(0xFFF5B82E)),
                  )
                else if (falta != null && falta <= 0)
                  Text('🏆 Batida', style: alnText(11, weight: FontWeight.w800, color: const Color(0xFF10B981))),
              ],
            ),
            if (dias != null) ...[
              const SizedBox(height: 4),
              Text(
                dias > 0
                    ? 'Tempo: $dias dias restantes (mais tempo = menor meta diária)'
                    : 'Prazo vencido',
                style: alnText(10.5, color: kAlnTextSec),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── ✅ O POST-IT AMARELO DE PROJETOS (Entregáveis Únicos) ──

class _PostItProjetosCard extends StatelessWidget {
  final Visao sonho;
  final List<Projeto> projetos;
  final VoidCallback onChanged;

  const _PostItProjetosCard({
    required this.sonho,
    required this.projetos,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF241E0B), // Amarelo/âmbar profundo do post-it
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEAB308).withValues(alpha: 0.5), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEAB308).withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Estilo Post-it Amarelo com Alfinete
          Row(
            children: [
              const Text('📌', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Projetos / Planos de Ação ✅',
                      style: alnText(15, weight: FontWeight.w900, color: const Color(0xFFFACC15)),
                    ),
                    Text(
                      'Entregáveis com backlog de tarefas',
                      style: alnText(11, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAB308).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('${projetos.length}', style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFFFACC15))),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Backlog de tarefas vitais DIFERENTES para construir um entregável ou evento concreto.',
              style: alnText(11, color: Colors.white70),
            ),
          ),
          const SizedBox(height: 14),

          // Lista de Projetos
          if (projetos.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'Nenhum projeto vinculado a este objetivo.\nCrie um entregável (produto, rotina, livro, etc.)!',
                  textAlign: TextAlign.center,
                  style: alnText(12, color: kAlnTextSec),
                ),
              ),
            )
          else
            for (final p in projetos)
              _projetoTile(context, p),

          const SizedBox(height: 10),
          // Botão Criar Projeto
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFFACC15),
                side: BorderSide(color: const Color(0xFFEAB308).withValues(alpha: 0.5)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text('Adicionar Projeto / Entregável', style: alnText(12.5, weight: FontWeight.w700)),
              onPressed: () async {
                await context.push('/alinhamento/projetos/novo?visionId=${sonho.id}');
                onChanged();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _projetoTile(BuildContext context, Projeto p) {
    final feitas = p.stats.tarefasFeitas;
    final total = p.stats.totalTarefas;
    final pct = total > 0 ? ((feitas / total) * 100).toInt() : (p.status == StatusProjeto.concluido ? 100 : 0);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black38,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAlnBorder),
      ),
      child: InkWell(
        onTap: () => context.push('/alinhamento/projetos/${p.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(p.icone ?? '📁', style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    p.titulo,
                    style: alnText(13, weight: FontWeight.w700, color: Colors.white),
                  ),
                ),
                Text(
                  p.status.label,
                  style: alnText(11, weight: FontWeight.w800, color: const Color(0xFFFACC15)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: (pct / 100).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: kAlnBorder,
                valueColor: const AlwaysStoppedAnimation(Color(0xFFEAB308)),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  total > 0 ? '$feitas/$total tarefas concluídas' : 'Sem tarefas no backlog',
                  style: alnText(11, color: kAlnTextSec),
                ),
                const Spacer(),
                if (p.prazo != null)
                  Text(
                    'Prazo: ${dataLonga(p.prazo!)}',
                    style: alnText(10.5, color: kAlnTextSec),
                  ),
              ],
            ),
            if (p.stats.proximaAcao != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.arrow_forward_rounded, size: 12, color: Color(0xFFFACC15)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Próxima ação: ${p.stats.proximaAcao!.titulo}',
                      overflow: TextOverflow.ellipsis,
                      style: alnText(11, color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
