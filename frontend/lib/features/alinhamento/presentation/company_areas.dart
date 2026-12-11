import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';
import 'company_editor.dart';
import 'company_examples.dart';

enum CompanyScopeFilter {
  all('Todas as atividades'),
  inScope('🎯 No escopo da infra'),
  pending('⏳ A avaliar');

  final String label;
  const CompanyScopeFilter(this.label);
}

class CompanyAreas extends ConsumerStatefulWidget {
  final String infrastructureId;
  final CompanyRow data;
  final bool gymExamples;

  const CompanyAreas({
    super.key,
    required this.infrastructureId,
    required this.data,
    required this.gymExamples,
  });

  @override
  ConsumerState<CompanyAreas> createState() => _CompanyAreasState();
}

class _CompanyAreasState extends ConsumerState<CompanyAreas> {
  CompanyScopeFilter _filter = CompanyScopeFilter.all;
  String? _busyActivityId;

  Future<void> _toggleScope(
    CompanyRow current,
    String targetApplicability,
  ) async {
    final activityId = current['activity_id'] ?? current['id'];
    setState(() => _busyActivityId = activityId);

    try {
      final details = companyRow(current['details']);
      if (targetApplicability == 'nao_aplica' &&
          (details['not_applicable_reason']?.toString().trim().isEmpty ?? true)) {
        details['not_applicable_reason'] = 'Fora do escopo da infraestrutura.';
      }

      await ref.read(companyRepositoryProvider).save(
            'process',
            widget.infrastructureId,
            {
              'area_id': current['area_id'],
              'activity_id': activityId,
              'name': current['name'],
              'applicability': targetApplicability,
              'maturity': current['maturity'] ?? 'desconhecida',
              'priority': current['priority'] ?? 'media',
              'revision': current['revision'] ?? 0,
              'details': details,
            },
          );

      ref.invalidate(companyMapProvider(widget.infrastructureId));
    } catch (e) {
      if (mounted) avisoBiz(context, e);
    } finally {
      if (mounted) setState(() => _busyActivityId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final processes = companyRows(widget.data['processes']);
    final allAreas = companyRows(widget.data['areas']);

    // Métricas de Cobertura da Infraestrutura
    final frontAreas = allAreas.where((a) => a['office'] == 'front').toList();
    final backAreas = allAreas.where((a) => a['office'] == 'back').toList();

    int countScope(List<CompanyRow> areas) {
      int count = 0;
      for (final a in areas) {
        final acts = companyRows(a['activities']);
        for (final act in acts) {
          final saved = processes
              .where((r) => r['activity_id'] == act['id'])
              .firstOrNull;
          if (saved?['applicability'] == 'aplica') count++;
        }
      }
      return count;
    }

    int totalActivities(List<CompanyRow> areas) =>
        areas.fold(0, (acc, a) => acc + companyRows(a['activities']).length);

    final frontInScope = countScope(frontAreas);
    final frontTotal = totalActivities(frontAreas);
    final backInScope = countScope(backAreas);
    final backTotal = totalActivities(backAreas);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Título e Introdução
        Text(
          'Mapeamento Estrutural da Empresa',
          style: alnText(20, weight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          'Mapeie e selecione exatamente em quais atividades e áreas a infraestrutura opera. Selecione no interruptor para definir o escopo de atuação.',
          style: alnText(12.5, color: kAlnTextSec),
        ),
        const SizedBox(height: 16),

        // Barra de Métricas e Filtros
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.035),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _ScopeIndicator(
                      title: 'CORE BUSINESS (FRONT OFFICE)',
                      count: frontInScope,
                      total: frontTotal,
                      color: const Color(0xFF38BDF8),
                      icon: Icons.storefront_rounded,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _ScopeIndicator(
                      title: 'BACK OFFICE (SALA DE MÁQUINAS)',
                      count: backInScope,
                      total: backTotal,
                      color: const Color(0xFFA78BFA),
                      icon: Icons.dns_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 14),

              // Chips de Filtro
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Text(
                      'Filtrar visualização: ',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                    const SizedBox(width: 8),
                    for (final f in CompanyScopeFilter.values) ...[
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f.label),
                          selected: _filter == f,
                          selectedColor: const Color(0xFF0284C7),
                          onSelected: (selected) {
                            if (selected) setState(() => _filter = f);
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Seções: Core Business (Front Office) e Back Office
        for (final office in ['front', 'back']) ...[
          _buildOfficeHeader(office, office == 'front' ? frontInScope : backInScope,
              office == 'front' ? frontTotal : backTotal),
          const SizedBox(height: 12),

          for (final area in allAreas.where((a) => a['office'] == office))
            _buildAreaCard(area, processes),

          const SizedBox(height: 24),
        ],
      ],
    );
  }

  Widget _buildOfficeHeader(String office, int inScope, int total) {
    final isFront = office == 'front';
    final color = isFront ? const Color(0xFF38BDF8) : const Color(0xFFA78BFA);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isFront ? Icons.storefront_rounded : Icons.dns_rounded,
                color: color,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isFront
                      ? 'Core Business · Front Office'
                      : 'Back Office · Suporte & Escala',
                  style: alnText(16, color: color, weight: FontWeight.w900),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$inScope / $total no escopo',
                  style: alnText(11.5, color: color, weight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isFront
                ? 'Áreas que geram receitas e fazem a empresa crescer, se conectam diretamente ao mercado e ao cliente.'
                : 'Áreas que dão suporte ao negócio, garantindo estrutura, controle, conformidade e eficiência para que a empresa funcione e escale.',
            style: alnText(12.5, color: Colors.white70),
          ),
          if (isFront) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFFBBF24).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                    color: const Color(0xFFFBBF24).withValues(alpha: 0.3)),
              ),
              child: Text(
                '⭐ Princípio: Core Business não se terceiriza',
                style: alnText(11,
                    weight: FontWeight.w800, color: const Color(0xFFFBBF24)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAreaCard(CompanyRow area, List<CompanyRow> processes) {
    final isFront = area['office'] == 'front';
    final color = isFront ? const Color(0xFF38BDF8) : const Color(0xFFA78BFA);

    final rawActivities = [
      ...companyRows(area['activities']).map(
        (row) => {
          ...row,
          'activity_id': row['id'],
          'area_id': area['id'],
        },
      ),
      ...processes.where(
        (row) =>
            row['area_id'] == area['id'] &&
            '${row['activity_id']}'.startsWith('custom_'),
      ),
    ];

    // Aplicar Filtro
    final filteredActivities = rawActivities.where((activity) {
      final actId = activity['activity_id'] ?? activity['id'];
      final saved = processes.where((r) => r['activity_id'] == actId).firstOrNull;
      final currentApp = saved?['applicability'] ?? 'avaliar';

      return switch (_filter) {
        CompanyScopeFilter.all => true,
        CompanyScopeFilter.inScope => currentApp == 'aplica',
        CompanyScopeFilter.pending => currentApp != 'aplica',
      };
    }).toList();

    final areaInScope = rawActivities.where((act) {
      final actId = act['activity_id'] ?? act['id'];
      final saved = processes.where((r) => r['activity_id'] == actId).firstOrNull;
      return saved?['applicability'] == 'aplica';
    }).length;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: BizCard(
        color: color,
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          initiallyExpanded: true,
          title: Row(
            children: [
              Expanded(
                child: Text(
                  '${area['name']}',
                  style: alnText(15, weight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: areaInScope > 0
                      ? const Color(0xFF34D399).withValues(alpha: 0.15)
                      : Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: areaInScope > 0
                        ? const Color(0xFF34D399).withValues(alpha: 0.4)
                        : Colors.white12,
                  ),
                ),
                child: Text(
                  '$areaInScope / ${rawActivities.length} atua',
                  style: alnText(
                    11,
                    weight: FontWeight.w700,
                    color: areaInScope > 0
                        ? const Color(0xFF34D399)
                        : kAlnTextSec,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Text(
            '${area['purpose']}',
            style: alnText(12, color: kAlnTextSec),
          ),
          children: [
            if (widget.gymExamples)
              Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  'Perguntas para uma academia: ${companyGymExamples[area['id']] ?? ''}',
                  style: alnText(12, color: kBizCyan),
                ),
              ),
            if (filteredActivities.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Nenhuma atividade encontrada com o filtro atual.',
                  style: alnText(12, color: kAlnTextSec),
                ),
              )
            else
              for (final activity in filteredActivities)
                _buildActivityTile(activity, processes, area),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => editCompanyMap(
                  context,
                  widget.infrastructureId,
                  'process',
                  {
                    'area_id': area['id'],
                    'activity_id': 'custom_${const Uuid().v4()}',
                    'name': '',
                    'revision': 0,
                  },
                  title: 'Nova atividade · ${area['name']}',
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Adicionar atividade personalizada'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityTile(
    CompanyRow activity,
    List<CompanyRow> processes,
    CompanyRow area,
  ) {
    final actId = activity['activity_id'] ?? activity['id'];
    final saved = processes.where((r) => r['activity_id'] == actId).firstOrNull;
    final current = saved ?? {...activity, 'revision': 0, 'area_id': area['id']};

    final applicability = '${current['applicability'] ?? 'avaliar'}';
    final isInScope = applicability == 'aplica';
    final isExcluded = applicability == 'nao_aplica';
    final isBusy = _busyActivityId == actId;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isInScope
            ? const Color(0xFF34D399).withValues(alpha: 0.08)
            : Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isInScope
              ? const Color(0xFF34D399).withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Row(
        children: [
          // Checkbox / Switch rápido para selecionar se a infraestrutura trabalha aqui
          if (isBusy)
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Tooltip(
              message: isInScope
                  ? 'Infraestrutura TRABALHA nesta atividade (Clique para alternar)'
                  : 'Clique para definir que a infraestrutura TRABALHA aqui',
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  final nextApp = isInScope ? 'avaliar' : 'aplica';
                  _toggleScope(current, nextApp);
                },
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isInScope
                        ? const Color(0xFF059669)
                        : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isInScope
                          ? const Color(0xFF34D399)
                          : Colors.white24,
                    ),
                  ),
                  child: Icon(
                    isInScope ? Icons.check_rounded : Icons.crop_square_rounded,
                    size: 18,
                    color: isInScope ? Colors.white : Colors.white38,
                  ),
                ),
              ),
            ),
          const SizedBox(width: 12),

          // Nome e Descrição da Atividade
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${current['name']}',
                        style: alnText(
                          13,
                          weight: isInScope ? FontWeight.w800 : FontWeight.w500,
                          color: isInScope ? Colors.white : Colors.white70,
                        ),
                      ),
                    ),
                    if (isInScope)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF059669).withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'TRABALHA AQUI',
                          style: alnText(9,
                              weight: FontWeight.w800,
                              color: const Color(0xFF34D399)),
                        ),
                      )
                    else if (isExcluded)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'FORA DO ESCOPO',
                          style: alnText(9,
                              weight: FontWeight.w700,
                              color: Colors.redAccent),
                        ),
                      ),
                  ],
                ),
                if (current['mapped'] == true) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Mapeado${companyRow(current['details'])['responsible']?.toString().isNotEmpty == true ? ' · Resp: ${companyRow(current['details'])['responsible']}' : ''}',
                    style: alnText(11, color: kAlnTextSec),
                  ),
                ],
              ],
            ),
          ),

          // Botão para abrir o editor completo do processo
          IconButton(
            icon: const Icon(Icons.edit_note_rounded, size: 20, color: Colors.white54),
            tooltip: 'Detalhar processo',
            onPressed: () => editCompanyMap(
              context,
              widget.infrastructureId,
              'process',
              current,
              title: '${current['name']}',
            ),
          ),
        ],
      ),
    );
  }
}

class _ScopeIndicator extends StatelessWidget {
  final String title;
  final int count, total;
  final Color color;
  final IconData icon;

  const _ScopeIndicator({
    required this.title,
    required this.count,
    required this.total,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final pct = total > 0 ? (count / total) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: alnText(11, weight: FontWeight.w800, color: color),
              ),
            ),
            Text(
              '$count / $total atua',
              style: alnText(11.5, weight: FontWeight.w900, color: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            backgroundColor: Colors.white12,
            valueColor: AlwaysStoppedAnimation(color),
            minHeight: 5,
          ),
        ),
      ],
    );
  }
}
