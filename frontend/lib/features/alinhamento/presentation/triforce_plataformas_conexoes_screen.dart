import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

typedef _PlataformaMeta = ({
  String id,
  String nome,
  String emoji,
  String descricao,
  Color cor,
});

const _plataformas = <_PlataformaMeta>[
  (
    id: 'fitflow',
    nome: 'FitFlow',
    emoji: '🏋️',
    descricao: 'Academias, estúdios, treinos e retenção de alunos',
    cor: Color(0xFF10B981),
  ),
  (
    id: 'sentinela',
    nome: 'Sentinela GPS',
    emoji: '🛰️',
    descricao: 'Rastreamento veicular, telemetria e gestão de frotas',
    cor: Color(0xFF00E5FF),
  ),
  (
    id: 'agenda',
    nome: 'Agenda OS',
    emoji: '💈',
    descricao: 'Agendamentos, barbearias, clínicas e recorrência',
    cor: Color(0xFF8B5CF6),
  ),
  (
    id: 'grillflow',
    nome: 'GrillFlow',
    emoji: '🔥',
    descricao: 'Restaurantes, pedidos, cardápio e atendimento IA',
    cor: Color(0xFFF97316),
  ),
  (
    id: 'autoflow',
    nome: 'AutoFlow',
    emoji: '🚗',
    descricao: 'Oficinas, estética automotiva e revisões programadas',
    cor: Color(0xFF38BDF8),
  ),
];

/// Tela dentro de Plataformas para conectar Infraestruturas de IA às plataformas do ecossistema.
class TriforcePlataformasConexoesScreen extends ConsumerStatefulWidget {
  const TriforcePlataformasConexoesScreen({super.key});

  @override
  ConsumerState<TriforcePlataformasConexoesScreen> createState() => _TriforcePlataformasConexoesScreenState();
}

class _TriforcePlataformasConexoesScreenState extends ConsumerState<TriforcePlataformasConexoesScreen> {
  String? _savingInfraId;

  List<String> _platformIdsOf(BizInfra infra) {
    final raw = infra.primaryKpi['platform_ids'];
    if (raw is List) {
      return [
        for (final e in raw)
          if ('$e'.trim().isNotEmpty) '$e'.trim(),
      ];
    }
    return const [];
  }

  Future<void> _toggleConnection(BizInfra infra, String platformId, bool connect) async {
    setState(() => _savingInfraId = infra.id);
    try {
      final current = [..._platformIdsOf(infra)];
      if (connect) {
        if (!current.contains(platformId)) current.add(platformId);
      } else {
        current.remove(platformId);
      }

      final updatedPrimaryKpi = <String, dynamic>{
        ...infra.primaryKpi,
        'platform_ids': current,
      };

      final market = infra.foundation.values['market']?.trim() ?? '';
      final niche = infra.foundation.values['niche']?.trim() ?? '';
      final mechanism = infra.foundation.values['mechanism']?.trim() ?? '';
      final pains = infra.foundation.values['pains']?.trim() ?? '';
      final offerDef = infra.foundation.values['offer_definition']?.trim() ?? '';

      await ref.read(businessRepositoryProvider).salvar('infrastructure', {
        'name': infra.name,
        'description': infra.description,
        'client': infra.client,
        'environment': infra.environment.isNotEmpty ? infra.environment : 'producao',
        'status': infra.status.isNotEmpty ? infra.status : 'planejada',
        'revenue': infra.revenue,
        'market': market.isNotEmpty ? market : 'Geral',
        'niche': niche.isNotEmpty ? niche : 'Operação AI-First',
        'mechanism': mechanism.isNotEmpty ? mechanism : infra.name,
        'pains': pains.isNotEmpty ? pains : 'Gargalos operacionais',
        'offer_definition': offerDef.isNotEmpty ? offerDef : '${infra.name} · Oferta',
        if (infra.rawArchitecture.isNotEmpty) 'architecture': infra.rawArchitecture,
        'layers': {
          for (final entry in infra.layers.entries) entry.key: entry.value.toJson(),
        },
        'primary_kpi': updatedPrimaryKpi,
      }, id: infra.id);

      ref.invalidate(businessProvider);
      if (mounted) {
        final plat = _plataformas.where((p) => p.id == platformId).firstOrNull;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              connect
                  ? '🔗 "${infra.name}" conectada a ${plat?.nome ?? platformId}!'
                  : '🔌 "${infra.name}" desconectada de ${plat?.nome ?? platformId}.',
            ),
            backgroundColor: connect ? const Color(0xFF10B981) : kAlnSurfaceAlt,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar conexão: $e'), backgroundColor: const Color(0xFFEF4444)),
        );
      }
    } finally {
      if (mounted) setState(() => _savingInfraId = null);
    }
  }

  Future<void> _abrirModalConectar(
    BuildContext context,
    _PlataformaMeta plataforma,
    List<BizInfra> infras,
  ) async {
    final disponiveis = infras.where((i) => !_platformIdsOf(i).contains(plataforma.id)).toList();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('${plataforma.emoji} Conectar Infra a ${plataforma.nome}', style: alnText(16.5, weight: FontWeight.w800)),
        content: SizedBox(
          width: 460,
          child: disponiveis.isEmpty
              ? Text(
                  'Todas as infraestruturas cadastradas já estão conectadas a ${plataforma.nome} (ou nenhuma infraestrutura foi criada ainda).',
                  style: alnText(13, color: kAlnTextSec),
                )
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: disponiveis.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final infra = disponiveis[idx];
                      final niche = infra.foundation.values['niche'] ?? '';
                      return ListTile(
                        tileColor: kAlnSurfaceAlt,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: kAlnBorder),
                        ),
                        leading: Icon(Icons.hub_rounded, color: plataforma.cor),
                        title: Text(infra.name, style: alnText(13.5, weight: FontWeight.w700)),
                        subtitle: niche.isNotEmpty ? Text(niche, style: alnText(11.5, color: kAlnTextSec)) : null,
                        trailing: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: plataforma.cor, foregroundColor: Colors.black),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _toggleConnection(infra, plataforma.id, true);
                          },
                          child: const Text('Conectar'),
                        ),
                      );
                    },
                  ),
                ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bizAsync = ref.watch(businessProvider);

    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.plataformas),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('🔌 Conexões · Plataformas & Infraestruturas', style: alnText(18.5, weight: FontWeight.w800)),
      ),
      body: bizAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessProvider)),
        data: (biz) {
          final infras = biz.infrastructures;
          final totalConexoes = infras.fold<int>(0, (acc, i) => acc + _platformIdsOf(i).length);
          final plataformasConectadas = _plataformas
              .where((p) => infras.any((i) => _platformIdsOf(i).contains(p.id)))
              .length;

          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => ref.invalidate(businessProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 96),
              children: [
                // KPI Summary
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _KpiChip(
                      icon: Icons.cable_rounded,
                      color: const Color(0xFF00E5FF),
                      label: 'Conexões Ativas',
                      value: '$totalConexoes',
                    ),
                    _KpiChip(
                      icon: Icons.apps_rounded,
                      color: const Color(0xFF10B981),
                      label: 'Plataformas Conectadas',
                      value: '$plataformasConectadas / ${_plataformas.length}',
                    ),
                    _KpiChip(
                      icon: Icons.hub_rounded,
                      color: const Color(0xFF8B5CF6),
                      label: 'Infraestruturas Disponíveis',
                      value: '${infras.length}',
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                Text('🌐 Plataformas do Ecossistema', style: alnText(16, weight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  'Conecte uma ou mais infraestruturas de IA a cada plataforma para centralizar operação, ofertas e automações.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 14),

                // Cards por Plataforma (lado a lado)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final cols = w >= 1080 ? 3 : (w >= 680 ? 2 : 1);
                    const gap = 14.0;
                    final cardW = cols == 1 ? w : (w - gap * (cols - 1)) / cols;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final p in _plataformas)
                          SizedBox(
                            width: cardW,
                            child: _PlatformCard(
                              plataforma: p,
                              conectadas: infras.where((i) => _platformIdsOf(i).contains(p.id)).toList(),
                              busyInfraId: _savingInfraId,
                              onConnectTap: () => _abrirModalConectar(context, p, infras),
                              onDisconnect: (infra) => _toggleConnection(infra, p.id, false),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 28),

                // Matriz rápida por Infraestrutura
                Text('🏗️ Todas as Infraestruturas', style: alnText(16, weight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  'Ligue ou desligue a conexão de cada infraestrutura com as plataformas em 1 clique.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 12),
                if (infras.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: kAlnSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: Text(
                      'Nenhuma infraestrutura cadastrada ainda. Crie uma em INFRA IA → Infraestruturas ou via Mapeamento Supremo.',
                      style: alnText(13, color: kAlnTextSec),
                    ),
                  )
                else
                  for (final infra in infras) ...[
                    Builder(
                      builder: (context) {
                        final ids = _platformIdsOf(infra);
                        final niche = infra.foundation.values['niche'] ?? '';
                        final busy = _savingInfraId == infra.id;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: kAlnSurface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: kAlnBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.hub_rounded, size: 18, color: Color(0xFF8B5CF6)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(infra.name, style: alnText(14.5, weight: FontWeight.w800)),
                                  ),
                                  if (niche.isNotEmpty) AlnPill(label: niche, color: kAlnTextSec),
                                  if (busy) ...[
                                    const SizedBox(width: 8),
                                    const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: kAlnPrimary),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  for (final p in _plataformas)
                                    FilterChip(
                                      selected: ids.contains(p.id),
                                      selectedColor: p.cor.withValues(alpha: 0.2),
                                      checkmarkColor: p.cor,
                                      label: Text('${p.emoji} ${p.nome}', style: alnText(11.5, weight: FontWeight.w700)),
                                      onSelected: busy ? null : (v) => _toggleConnection(infra, p.id, v),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _KpiChip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _KpiChip({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: alnText(11, color: kAlnTextSec)),
              Text(value, style: alnText(18, weight: FontWeight.w900, color: color)),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlatformCard extends StatelessWidget {
  final _PlataformaMeta plataforma;
  final List<BizInfra> conectadas;
  final String? busyInfraId;
  final VoidCallback onConnectTap;
  final ValueChanged<BizInfra> onDisconnect;

  const _PlatformCard({
    required this.plataforma,
    required this.conectadas,
    required this.busyInfraId,
    required this.onConnectTap,
    required this.onDisconnect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            plataforma.cor.withValues(alpha: conectadas.isNotEmpty ? 0.14 : 0.06),
            kAlnSurface,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: conectadas.isNotEmpty ? plataforma.cor.withValues(alpha: 0.45) : kAlnBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: plataforma.cor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(plataforma.emoji, style: const TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plataforma.nome, style: alnText(15.5, weight: FontWeight.w800)),
                    Text(
                      plataforma.descricao,
                      style: alnText(11.5, color: kAlnTextSec),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (conectadas.isEmpty)
            Text('Nenhuma infraestrutura conectada.', style: alnText(12, color: kAlnTextSec))
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final infra in conectadas)
                  InputChip(
                    backgroundColor: plataforma.cor.withValues(alpha: 0.15),
                    side: BorderSide(color: plataforma.cor.withValues(alpha: 0.4)),
                    label: Text(infra.name, style: alnText(11.5, weight: FontWeight.w700)),
                    deleteIcon: const Icon(Icons.close_rounded, size: 14),
                    onDeleted: busyInfraId == infra.id ? null : () => onDisconnect(infra),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: plataforma.cor,
              side: BorderSide(color: plataforma.cor.withValues(alpha: 0.5)),
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.add_link_rounded, size: 16),
            label: const Text('Conectar Infraestrutura'),
            onPressed: onConnectTap,
          ),
        ],
      ),
    );
  }
}
