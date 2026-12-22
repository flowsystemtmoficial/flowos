import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'alinhamento_theme.dart';
import 'secao_recolhivel.dart';

/// Blocos visuais das páginas estratégicas do ImobGrowth (App e Sites).

const Color kImobCard = Color(0xFF101218);

/// Seção numerada: "01 · título", com traço colorido e conteúdo.
class ImobStrategicSection extends StatelessWidget {
  final String number;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Widget child;

  const ImobStrategicSection({
    super.key,
    required this.number,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SecaoRecolhivel(
      titulo: title,
      cabecalho: Row(
        children: [
          Text(number,
              style: alnText(26,
                  weight: FontWeight.w800, color: color.withValues(alpha: 0.5))),
          const SizedBox(width: 12),
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: alnText(17, weight: FontWeight.w800)),
                Text(subtitle, style: alnText(11.5, color: kAlnTextSec)),
              ],
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Align(
              alignment: Alignment.centerLeft,
              child: Container(height: 2, width: 64, color: color)),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class ImobKpiTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const ImobKpiTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 170,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kImobCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 10),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: alnText(20, weight: FontWeight.w800, color: color)),
          const SizedBox(height: 2),
          Text(label, style: alnText(11, color: kAlnTextSec)),
        ],
      ),
    );
  }
}

class ImobPanel extends StatelessWidget {
  final Widget child;
  final Color? border;

  const ImobPanel({super.key, required this.child, this.border});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border ?? kAlnBorder),
      ),
      child: child,
    );
  }
}

/// Faixa de topo (gradiente) com título, selo de saúde e KPIs.
class ImobStrategicHero extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final (String, Color, IconData) health;
  final List<Widget> kpis;

  const ImobStrategicHero({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.health,
    required this.kpis,
  });

  @override
  Widget build(BuildContext context) {
    final (label, hColor, hIcon) = health;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [color.withValues(alpha: 0.22), kAlnSurface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: alnText(22, weight: FontWeight.w800)),
                  Text(subtitle, style: alnText(12, color: kAlnTextSec)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: hColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: hColor.withValues(alpha: 0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(hIcon, size: 15, color: hColor),
                    const SizedBox(width: 6),
                    Text(label,
                        style: alnText(12,
                            weight: FontWeight.w800, color: hColor)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(spacing: 12, runSpacing: 12, children: kpis),
        ],
      ),
    );
  }
}

enum ImobCheckStatus { pendente, andamento, feito }

class ImobCheckItem {
  final String id;
  final String titulo;
  final String detalhe;
  final IconData icon;
  const ImobCheckItem(this.id, this.titulo, this.detalhe, this.icon);
}

/// Checklist em grupos com Pendente/Andamento/Feito, salvo em SharedPreferences.
class ImobChecklistView extends StatefulWidget {
  final String prefsKey;
  final List<(String, List<ImobCheckItem>)> groups;

  /// Chamado a cada mudança/carga com (feitos, total).
  final void Function(int done, int total)? onProgress;

  const ImobChecklistView({
    super.key,
    required this.prefsKey,
    required this.groups,
    this.onProgress,
  });

  @override
  State<ImobChecklistView> createState() => _ImobChecklistViewState();
}

class _ImobChecklistViewState extends State<ImobChecklistView> {
  static const _emerald = Color(0xFF10B981);
  static const _amber = Color(0xFFF59E0B);

  Map<String, int> _checks = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  int get _total => widget.groups.fold(0, (a, g) => a + g.$2.length);

  int get _done => widget.groups
      .expand((g) => g.$2)
      .where((i) => _statusOf(i.id) == ImobCheckStatus.feito)
      .length;

  ImobCheckStatus _statusOf(String id) {
    final i = (_checks[id] ?? 0).clamp(0, ImobCheckStatus.values.length - 1);
    return ImobCheckStatus.values[i];
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(widget.prefsKey);
    if (raw != null) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        _checks = m.map((k, v) => MapEntry(k, (v as num).toInt()));
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {});
    widget.onProgress?.call(_done, _total);
  }

  Future<void> _set(String id, ImobCheckStatus s) async {
    setState(() => _checks = {..._checks, id: s.index});
    widget.onProgress?.call(_done, _total);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(widget.prefsKey, jsonEncode(_checks));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in widget.groups) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8, top: 4),
            child: Text(g.$1.toUpperCase(),
                style: alnText(11,
                    weight: FontWeight.w800, color: kAlnTextSec, spacing: 0.8)),
          ),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [for (final i in g.$2) _card(i)],
          ),
          const SizedBox(height: 10),
        ],
        Text('Status salvo neste navegador/dispositivo.',
            style: alnText(10.5, color: kAlnTextSec)),
      ],
    );
  }

  Widget _card(ImobCheckItem i) {
    final s = _statusOf(i.id);
    final color = switch (s) {
      ImobCheckStatus.feito => _emerald,
      ImobCheckStatus.andamento => _amber,
      ImobCheckStatus.pendente => Colors.white38,
    };
    return Container(
      width: 350,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(i.icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(i.titulo,
                      style: alnText(13, weight: FontWeight.w800))),
            ],
          ),
          const SizedBox(height: 6),
          Text(i.detalhe, style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 10),
          SegmentedButton<ImobCheckStatus>(
            showSelectedIcon: false,
            style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            segments: const [
              ButtonSegment(
                  value: ImobCheckStatus.pendente, label: Text('Pendente')),
              ButtonSegment(
                  value: ImobCheckStatus.andamento, label: Text('Andamento')),
              ButtonSegment(value: ImobCheckStatus.feito, label: Text('Feito')),
            ],
            selected: {s},
            onSelectionChanged: (v) => _set(i.id, v.first),
          ),
        ],
      ),
    );
  }
}
