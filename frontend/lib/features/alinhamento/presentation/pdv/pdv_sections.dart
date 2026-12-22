import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flow_os/features/grillflow/data/grill_desktop_versions.dart';
import 'package:flow_os/features/grillflow/data/grill_pdv_telemetry.dart';
import '../alinhamento_theme.dart';
import '../secao_recolhivel.dart';

const kPdvGreen = Color(0xFF10B981);
const kPdvRed = Color(0xFFEF4444);
const kPdvAmber = Color(0xFFF59E0B);
const kPdvGray = Color(0xFF94A3B8);
const kPdvBlue = Color(0xFF38BDF8);
const kPdvViolet = Color(0xFF8B5CF6);
const kPdvAccent = Color(0xFFFF6B00);

String pdvDateTime(DateTime? d) {
  if (d == null) return '—';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// "há 5 min", "há 3 h", "há 2 d". Nulo vira "nunca".
String pdvAgo(DateTime? d) {
  if (d == null) return 'nunca';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'agora';
  if (diff.inMinutes < 60) return 'há ${diff.inMinutes} min';
  if (diff.inHours < 48) return 'há ${diff.inHours} h';
  return 'há ${diff.inDays} d';
}

/// Cor por versão: a mais nova em verde, as demais em paletas distintas.
Color pdvVersionColor(String version, List<String> orderedNewestFirst) {
  const palette = [
    kPdvGreen,
    kPdvBlue,
    kPdvAmber,
    kPdvViolet,
    Color(0xFFEC4899),
    kPdvGray,
  ];
  final i = orderedNewestFirst.indexOf(version);
  return palette[(i < 0 ? palette.length - 1 : i) % palette.length];
}

List<String> pdvVersionsNewestFirst(Iterable<String> versions) {
  final list = versions.toSet().toList();
  list.sort((a, b) {
    final aOk = RegExp(r'^\d+\.\d+\.\d+').hasMatch(a),
        bOk = RegExp(r'^\d+\.\d+\.\d+').hasMatch(b);
    if (aOk != bOk) return aOk ? -1 : 1;
    return aOk ? compareDesktopVersions(b, a) : a.compareTo(b);
  });
  return list;
}

// ─── Blocos básicos ──────────────────────────────────────────────────────────

class PdvCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  const PdvCard({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: kAlnBorder),
    ),
    // O InkWell do cabeçalho precisa de um Material acima do fundo do card.
    child: Material(
      type: MaterialType.transparency,
      child: SecaoRecolhivel(
        titulo: title,
        cabecalho: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: kPdvAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, style: alnText(14.5, weight: FontWeight.w800)),
                ),
                ?trailing,
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 3),
              Text(subtitle!, style: alnText(11.5, color: kAlnTextSec)),
            ],
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [const SizedBox(height: 14), child],
        ),
      ),
    ),
  );
}

class PdvEmpty extends StatelessWidget {
  final String text;
  final IconData icon;
  const PdvEmpty(
    this.text, {
    super.key,
    this.icon = Icons.hourglass_empty_rounded,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: kAlnTextSec, size: 26),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: alnText(12.5, color: kAlnTextSec),
          ),
        ],
      ),
    ),
  );
}

class PdvChip extends StatelessWidget {
  final String label;
  final Color color;
  const PdvChip(this.label, this.color, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: alnText(11, weight: FontWeight.w800, color: color),
    ),
  );
}

Color pdvAdoptionColor(PdvAdoption a) => switch (a) {
  PdvAdoption.updated => kPdvGreen,
  PdvAdoption.outdated => kPdvAmber,
  PdvAdoption.noTelemetry => kPdvGray,
  PdvAdoption.noFeed => kPdvRed,
};

/// Mostra [wide] lado a lado quando cabe; senão empilha.
class PdvResponsiveRow extends StatelessWidget {
  final List<Widget> children;
  const PdvResponsiveRow({super.key, required this.children});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      if (c.maxWidth < 860) {
        return Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: 14),
              children[i],
            ],
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 14),
            Expanded(child: children[i]),
          ],
        ],
      );
    },
  );
}

// ─── 1. Faixa de saúde ───────────────────────────────────────────────────────

class PdvKpi {
  final String label;
  final String value;
  final Color color;
  final String? hint;
  const PdvKpi(this.label, this.value, {this.color = Colors.white, this.hint});
}

class PdvHealthStrip extends StatelessWidget {
  final PdvHealth health;
  final List<PdvKpi> kpis;
  const PdvHealthStrip({super.key, required this.health, required this.kpis});

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (health) {
      PdvHealth.good => ('Tudo certo', kPdvGreen, Icons.check_circle_rounded),
      PdvHealth.attention => (
        'Atenção',
        kPdvAmber,
        Icons.warning_amber_rounded,
      ),
      PdvHealth.critical => ('Crítico', kPdvRed, Icons.error_rounded),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Wrap(
        spacing: 28,
        runSpacing: 14,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 30),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: alnText(18, weight: FontWeight.w800, color: color),
                  ),
                  Text('Saúde do PDV', style: alnText(11, color: kAlnTextSec)),
                ],
              ),
            ],
          ),
          for (final k in kpis)
            Tooltip(
              message: k.hint ?? k.label,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    k.value,
                    style: alnText(20, weight: FontWeight.w800, color: k.color),
                  ),
                  Text(k.label, style: alnText(11, color: kAlnTextSec)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ─── 2. Adoção de versões ────────────────────────────────────────────────────

class PdvAdoptionCard extends StatelessWidget {
  final PdvOverview overview;
  final List<PdvRestaurantRow> rows;
  const PdvAdoptionCard({
    super.key,
    required this.overview,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    final versions = pdvVersionsNewestFirst(overview.byVersion.keys);
    final total = overview.byVersion.values.fold<int>(0, (a, b) => a + b);
    final byStatus = {
      for (final a in PdvAdoption.values)
        a: rows.where((r) => r.adoption == a).length,
    };

    return PdvCard(
      title: 'Versões em uso',
      subtitle: 'PCs por versão instalada e restaurantes por situação',
      icon: Icons.donut_large_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (total == 0)
            const PdvEmpty(
              'Nenhum PC reportou ainda. Publique uma versão do PDV com telemetria; os PCs aparecem aqui na próxima abertura.',
            )
          else
            Row(
              children: [
                SizedBox(
                  width: 150,
                  height: 150,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 34,
                      sections: [
                        for (final v in versions)
                          PieChartSectionData(
                            value: overview.byVersion[v]!.toDouble(),
                            color: pdvVersionColor(v, versions),
                            radius: 30,
                            title: '${overview.byVersion[v]}',
                            titleStyle: alnText(
                              12,
                              weight: FontWeight.w800,
                              color: Colors.black,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final v in versions)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: pdvVersionColor(v, versions),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  RegExp(r'^\d').hasMatch(v) ? 'v$v' : v,
                                  style: alnText(12.5, weight: FontWeight.w700),
                                ),
                              ),
                              Text(
                                '${overview.byVersion[v]} PC${overview.byVersion[v] == 1 ? '' : 's'} · ${(overview.byVersion[v]! * 100 / total).round()}%',
                                style: alnText(12, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          Text(
            'Restaurantes',
            style: alnText(12, weight: FontWeight.w700, color: kAlnTextSec),
          ),
          const SizedBox(height: 8),
          if (rows.isEmpty)
            Text(
              'Nenhum restaurante cadastrado.',
              style: alnText(12, color: kAlnTextSec),
            )
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 12,
                child: Row(
                  children: [
                    for (final a in PdvAdoption.values)
                      if (byStatus[a]! > 0)
                        Expanded(
                          flex: byStatus[a]!,
                          child: Container(color: pdvAdoptionColor(a)),
                        ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                for (final a in PdvAdoption.values)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: pdvAdoptionColor(a),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${a.label} (${byStatus[a]})',
                        style: alnText(11.5, color: kAlnTextSec),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ─── 3. Erros ao longo do tempo e erros mais frequentes ──────────────────────

class PdvErrorsChartCard extends StatelessWidget {
  final PdvOverview overview;
  const PdvErrorsChartCard({super.key, required this.overview});

  @override
  Widget build(BuildContext context) {
    final days = overview.byDay;
    final peak = days.fold<int>(0, (m, d) => math.max(m, d.error + d.warn));
    final maxY = math.max(4, peak).toDouble() * 1.15;
    final interval = math.max(1, (maxY / 4).ceil()).toDouble();

    return PdvCard(
      title: 'Erros nos últimos 14 dias',
      subtitle:
          '${overview.errors24h} erros e ${overview.warns24h} avisos nas últimas 24 h',
      icon: Icons.bug_report_rounded,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: kPdvRed,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text('Erro', style: alnText(11, color: kAlnTextSec)),
          const SizedBox(width: 10),
          Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: kPdvAmber,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text('Aviso', style: alnText(11, color: kAlnTextSec)),
        ],
      ),
      child: days.isEmpty
          ? const PdvEmpty('Sem dados de erros ainda.')
          : SizedBox(
              height: 190,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  alignment: BarChartAlignment.spaceAround,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    horizontalInterval: interval,
                    getDrawingHorizontalLine: (_) =>
                        const FlLine(color: kAlnBorder, strokeWidth: 1),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, _, rod, _) {
                        final d = days[group.x];
                        return BarTooltipItem(
                          '${d.day.substring(8)}/${d.day.substring(5, 7)}\n${d.error} erros · ${d.warn} avisos',
                          alnText(11.5, weight: FontWeight.w700),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: interval,
                        getTitlesWidget: (v, _) => Text(
                          v.toInt().toString(),
                          style: alnText(10, color: kAlnTextSec),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        getTitlesWidget: (v, _) {
                          final i = v.toInt();
                          if (i < 0 || i >= days.length || i.isOdd)
                            return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              days[i].day.substring(8),
                              style: alnText(10, color: kAlnTextSec),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < days.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: (days[i].error + days[i].warn).toDouble(),
                            width: 11,
                            borderRadius: BorderRadius.circular(3),
                            rodStackItems: [
                              BarChartRodStackItem(
                                0,
                                days[i].error.toDouble(),
                                kPdvRed,
                              ),
                              BarChartRodStackItem(
                                days[i].error.toDouble(),
                                (days[i].error + days[i].warn).toDouble(),
                                kPdvAmber,
                              ),
                            ],
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

class PdvTopErrorsCard extends StatelessWidget {
  final PdvOverview overview;
  const PdvTopErrorsCard({super.key, required this.overview});

  @override
  Widget build(BuildContext context) {
    final top = overview.top;
    final maxCount = top.fold<int>(1, (m, e) => math.max(m, e.count));
    return PdvCard(
      title: 'Erros mais frequentes',
      subtitle: 'Agrupados pela mesma mensagem e origem, últimos 14 dias',
      icon: Icons.local_fire_department_rounded,
      child: top.isEmpty
          ? const PdvEmpty(
              'Nenhum erro registrado. Bom sinal, ou os PCs ainda não estão na versão com telemetria.',
              icon: Icons.verified_rounded,
            )
          : Column(
              children: [
                for (final e in top)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            PdvChip(
                              e.level == 'WARN' ? 'AVISO' : 'ERRO',
                              e.level == 'WARN' ? kPdvAmber : kPdvRed,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              e.source,
                              style: alnText(
                                11.5,
                                weight: FontWeight.w700,
                                color: kAlnTextSec,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${e.count}×',
                              style: alnText(13, weight: FontWeight.w800),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          e.message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: alnText(12.5),
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: e.count / maxCount,
                            minHeight: 4,
                            backgroundColor: kAlnBorder,
                            color: e.level == 'WARN' ? kPdvAmber : kPdvRed,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${e.orgs} restaurante${e.orgs == 1 ? '' : 's'} · última ${pdvAgo(e.lastSeen)}${e.lastVersion == null ? '' : ' · v${e.lastVersion}'}',
                          style: alnText(11, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

// ─── 4. Logs de erro ─────────────────────────────────────────────────────────

class PdvLogsCard extends StatefulWidget {
  final PdvOverview overview;
  final Map<String, String> restaurantNames;
  const PdvLogsCard({
    super.key,
    required this.overview,
    required this.restaurantNames,
  });

  @override
  State<PdvLogsCard> createState() => _PdvLogsCardState();
}

class _PdvLogsCardState extends State<PdvLogsCard> {
  String? _org;
  String? _version;
  String? _level;
  int _shown = 30;

  @override
  Widget build(BuildContext context) {
    final all = widget.overview.recent;
    final orgs = {for (final l in all) l.orgSlug}.toList()..sort();
    final versions = pdvVersionsNewestFirst([
      for (final l in all) ?l.appVersion,
    ]);
    final logs = [
      for (final l in all)
        if ((_org == null || l.orgSlug == _org) &&
            (_version == null || l.appVersion == _version) &&
            (_level == null || l.level == _level))
          l,
    ];

    Widget dropdown<T>(
      String hint,
      T? value,
      List<T> items,
      String Function(T) label,
      ValueChanged<T?> onChanged,
    ) => SizedBox(
      width: 190,
      child: DropdownButtonFormField<T?>(
        initialValue: value,
        isExpanded: true,
        isDense: true,
        dropdownColor: kAlnSurfaceAlt,
        decoration: InputDecoration(
          labelText: hint,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
        items: [
          DropdownMenuItem<T?>(
            value: null,
            child: Text('Todos', style: alnText(12.5)),
          ),
          for (final i in items)
            DropdownMenuItem<T?>(
              value: i,
              child: Text(
                label(i),
                style: alnText(12.5),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (v) => setState(() {
          onChanged(v);
          _shown = 30;
        }),
      ),
    );

    return PdvCard(
      title: 'Logs de erro',
      subtitle:
          'Últimos registros enviados pelos PCs. Toque numa linha para ver a pilha de chamadas.',
      icon: Icons.receipt_long_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              dropdown<String>(
                'Restaurante',
                _org,
                orgs,
                (s) => widget.restaurantNames[s] ?? s,
                (v) => _org = v,
              ),
              dropdown<String>(
                'Versão',
                _version,
                versions,
                (s) => 'v$s',
                (v) => _version = v,
              ),
              dropdown<String>(
                'Nível',
                _level,
                const ['ERROR', 'WARN'],
                (s) => s == 'WARN' ? 'Aviso' : 'Erro',
                (v) => _level = v,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (logs.isEmpty)
            PdvEmpty(
              all.isEmpty
                  ? 'Nenhum log recebido ainda.'
                  : 'Nenhum log com esses filtros.',
              icon: Icons.inbox_rounded,
            )
          else ...[
            for (final l in logs.take(_shown))
              _LogTile(
                log: l,
                restaurant: widget.restaurantNames[l.orgSlug] ?? l.orgSlug,
              ),
            if (logs.length > _shown)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _shown += 30),
                  child: Text('Mostrar mais (${logs.length - _shown})'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _LogTile extends StatelessWidget {
  final PdvErrorLog log;
  final String restaurant;
  const _LogTile({required this.log, required this.restaurant});

  @override
  Widget build(BuildContext context) {
    final color = log.isError ? kPdvRed : kPdvAmber;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 10),
        dense: true,
        leading: Icon(
          log.isError ? Icons.error_rounded : Icons.warning_amber_rounded,
          color: color,
          size: 18,
        ),
        title: Text(
          log.message,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: alnText(12.5, weight: FontWeight.w600),
        ),
        subtitle: Text(
          '$restaurant · ${log.source} · ${log.appVersion == null ? 'versão ?' : 'v${log.appVersion}'} · ${pdvDateTime(log.occurredAt)}',
          style: alnText(11, color: kAlnTextSec),
          overflow: TextOverflow.ellipsis,
        ),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: kAlnBackground,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: kAlnBorder),
            ),
            child: SelectableText(
              [
                log.message,
                if (log.stack != null && log.stack!.isNotEmpty) log.stack!,
                'PC: ${log.deviceId ?? '—'}',
              ].join('\n\n'),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                color: Colors.white70,
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(
                  ClipboardData(
                    text:
                        '[${log.level}] $restaurant · ${log.source} · v${log.appVersion ?? '?'} · ${pdvDateTime(log.occurredAt)}\n'
                        '${log.message}\n${log.stack ?? ''}',
                  ),
                );
                messenger.showSnackBar(
                  const SnackBar(content: Text('Log copiado.')),
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 15),
              label: const Text('Copiar'),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── 6. Adoção por restaurante ───────────────────────────────────────────────

enum PdvRowSort {
  risk('Risco'),
  sales('Vendas 30d'),
  lastSeen('Última abertura');

  final String label;
  const PdvRowSort(this.label);
}

class PdvRestaurantsCard extends StatefulWidget {
  final List<PdvRestaurantRow> rows;
  const PdvRestaurantsCard({super.key, required this.rows});

  @override
  State<PdvRestaurantsCard> createState() => _PdvRestaurantsCardState();
}

class _PdvRestaurantsCardState extends State<PdvRestaurantsCard> {
  PdvRowSort _sort = PdvRowSort.risk;

  List<PdvRestaurantRow> get _sorted {
    final list = [...widget.rows];
    switch (_sort) {
      case PdvRowSort.risk:
        list.sort(
          (a, b) => b.risks.length.compareTo(a.risks.length) != 0
              ? b.risks.length.compareTo(a.risks.length)
              : a.restaurant.displayName.compareTo(b.restaurant.displayName),
        );
      case PdvRowSort.sales:
        list.sort(
          (a, b) => b.restaurant.sales30d.compareTo(a.restaurant.sales30d),
        );
      case PdvRowSort.lastSeen:
        list.sort(
          (a, b) =>
              (b.lastSeen ?? DateTime(0)).compareTo(a.lastSeen ?? DateTime(0)),
        );
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final maxSales = widget.rows.fold<int>(
      1,
      (m, r) => math.max(m, r.restaurant.sales30d),
    );
    return PdvCard(
      title: 'Adoção por restaurante',
      subtitle: 'Versão publicada x instalada, uso do PDV e sinais de risco',
      icon: Icons.storefront_rounded,
      trailing: Wrap(
        spacing: 6,
        children: [
          for (final s in PdvRowSort.values)
            ChoiceChip(
              label: Text(s.label, style: alnText(11)),
              selected: _sort == s,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => setState(() => _sort = s),
            ),
        ],
      ),
      child: widget.rows.isEmpty
          ? const PdvEmpty(
              'Nenhum restaurante cadastrado no GrillFlow ainda.',
              icon: Icons.storefront_outlined,
            )
          : Column(
              children: [
                for (final r in _sorted)
                  _RestaurantRow(row: r, maxSales: maxSales),
              ],
            ),
    );
  }
}

class _RestaurantRow extends StatelessWidget {
  final PdvRestaurantRow row;
  final int maxSales;
  const _RestaurantRow({required this.row, required this.maxSales});

  @override
  Widget build(BuildContext context) {
    final r = row.restaurant;
    final stat = row.stat;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.displayName,
                  style: alnText(13.5, weight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              PdvChip(row.adoption.label, pdvAdoptionColor(row.adoption)),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              _Mini(
                'Publicada',
                row.published == null ? '—' : 'v${row.published}',
              ),
              _Mini(
                'Instalada (menor)',
                row.oldestInstalled == null ? '—' : 'v${row.oldestInstalled}',
              ),
              _Mini(
                'PCs',
                stat == null ? '—' : '${stat.online}/${stat.devices} online',
              ),
              _Mini('Última abertura', pdvAgo(row.lastSeen)),
              _Mini(
                'Erros 24 h',
                '${row.errors24h}',
                color: row.errors24h > 0 ? kPdvRed : null,
              ),
              _Mini('Plano', r.plan ?? '—'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              SizedBox(
                width: 92,
                child: Text(
                  '${r.sales30d} vendas 30d',
                  style: alnText(11, color: kAlnTextSec),
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: r.sales30d / maxSales,
                    minHeight: 5,
                    backgroundColor: kAlnBorder,
                    color: kPdvBlue,
                  ),
                ),
              ),
            ],
          ),
          if (row.risks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final risk in row.risks) PdvChip(risk, kPdvAmber),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _Mini(this.label, this.value, {this.color});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        value,
        style: alnText(
          12.5,
          weight: FontWeight.w700,
          color: color ?? Colors.white,
        ),
      ),
      Text(label, style: alnText(10.5, color: kAlnTextSec)),
    ],
  );
}

// ─── 7. Changelog e roadmap ──────────────────────────────────────────────────

class PdvChangelogEntry {
  final String version;
  final String slug;
  final DateTime? at;
  const PdvChangelogEntry(this.version, this.slug, this.at);
}

/// Publicações recentes de todos os restaurantes (mais novas primeiro).
List<PdvChangelogEntry> buildChangelog(
  Map<String, DesktopFeed> feeds, {
  int limit = 12,
}) {
  final all = [
    for (final f in feeds.values)
      for (final h in f.history)
        PdvChangelogEntry(h.version, f.slug, h.publishedAt),
  ]..sort((a, b) => (b.at ?? DateTime(0)).compareTo(a.at ?? DateTime(0)));
  return all.take(limit).toList();
}

class PdvChangelogCard extends StatelessWidget {
  final List<PdvChangelogEntry> entries;
  final Map<String, String> restaurantNames;
  final VoidCallback onOpenTasks;
  const PdvChangelogCard({
    super.key,
    required this.entries,
    required this.restaurantNames,
    required this.onOpenTasks,
  });

  @override
  Widget build(BuildContext context) => PdvCard(
    title: 'Changelog e roadmap',
    subtitle: 'Publicações recentes do PDV e as tarefas de evolução',
    icon: Icons.timeline_rounded,
    trailing: OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: kAlnBorder),
        visualDensity: VisualDensity.compact,
      ),
      onPressed: onOpenTasks,
      icon: const Icon(Icons.task_alt_rounded, size: 15, color: kPdvAccent),
      label: Text('Tarefas', style: alnText(12, weight: FontWeight.w600)),
    ),
    child: entries.isEmpty
        ? const PdvEmpty(
            'Nada publicado ainda.',
            icon: Icons.rocket_launch_outlined,
          )
        : Column(
            children: [
              for (var i = 0; i < entries.length; i++)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 18,
                        child: Column(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.only(top: 5),
                              decoration: BoxDecoration(
                                color: i == 0 ? kPdvGreen : kPdvGray,
                                shape: BoxShape.circle,
                              ),
                            ),
                            if (i < entries.length - 1)
                              Expanded(
                                child: Container(width: 2, color: kAlnBorder),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'v${entries[i].version} · ${restaurantNames[entries[i].slug] ?? entries[i].slug}',
                                style: alnText(12.5, weight: FontWeight.w700),
                              ),
                              Text(
                                pdvDateTime(entries[i].at),
                                style: alnText(11, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
  );
}
