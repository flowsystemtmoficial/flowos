import 'package:flutter/material.dart';
import 'alinhamento_theme.dart';
import 'business_map_layout.dart';

class BizMapNode extends StatelessWidget {
  final Map<String, dynamic> stage;
  final String? agentName;
  final bool selected;
  final VoidCallback onTap;
  const BizMapNode({
    super.key,
    required this.stage,
    required this.selected,
    required this.onTap,
    this.agentName,
  });

  @override
  Widget build(BuildContext context) {
    final lane = bizStageLane(stage['id'].toString());
    final color = bizMapColors[lane];
    const icons = [
      Icons.hub_outlined,
      Icons.local_fire_department_outlined,
      Icons.wb_sunny_outlined,
      Icons.ac_unit,
      Icons.check_circle_outline,
    ];
    return Semantics(
      button: true,
      selected: selected,
      label: 'Etapa ${stage['name']}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(
                    color.withValues(alpha: selected ? .22 : .1),
                    const Color(0xFF151B29),
                  ),
                  const Color(0xEE101522),
                ],
              ),
              border: Border.all(
                color: color.withValues(alpha: selected ? 1 : .35),
                width: selected ? 2 : 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: .16),
                        blurRadius: 22,
                      ),
                    ]
                  : [],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icons[lane], color: color, size: 21),
                    const Spacer(),
                    if (stage['target'] != null)
                      Text(
                        '≥ ${stage['target']}%',
                        style: alnText(
                          20,
                          weight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(
                  stage['name'].toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(15, weight: FontWeight.w700),
                ),
                const Spacer(),
                Row(
                  children: [
                    Icon(
                      agentName == null
                          ? Icons.radio_button_unchecked
                          : Icons.psychology_outlined,
                      size: 14,
                      color: color,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        agentName ?? 'Definir responsável',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: alnText(11, color: kAlnTextSec),
                      ),
                    ),
                    Icon(Icons.open_in_new, size: 12, color: color),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
