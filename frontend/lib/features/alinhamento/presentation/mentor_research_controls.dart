import 'package:flutter/material.dart';
import '../data/mentor_controller.dart';
import 'alinhamento_theme.dart';

class MentorResearchControls extends StatefulWidget {
  final MentorController controller;
  const MentorResearchControls({super.key, required this.controller});
  @override
  State<MentorResearchControls> createState() => _MentorResearchControlsState();
}

class _MentorResearchControlsState extends State<MentorResearchControls> {
  late final input = TextEditingController(
    text: widget.controller.researchTopic,
  );
  @override
  void didUpdateWidget(covariant MentorResearchControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (input.text != widget.controller.researchTopic) {
      input.text = widget.controller.researchTopic;
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.travel_explore, size: 18, color: Color(0xFF00E5FF)),
          title: Text(
            'Pesquisar na internet',
            style: alnText(12, weight: FontWeight.w700),
          ),
          subtitle: Text(
            '${state.status['research_daily'] ?? 0}/${state.status['researchDailyLimit'] ?? 5} pesquisas hoje · busca na web em tempo real',
            style: alnText(10.5, color: kAlnTextSec),
          ),
          value: state.researchEnabled,
          onChanged: state.busy || state.status['researchEnabled'] == false
              ? null
              : (value) {
                  state.researchEnabled = value;
                  state.emit();
                },
        ),
        if (state.researchEnabled)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: TextField(
              controller: input,
              enabled: !state.busy,
              maxLength: 400,
              minLines: 1,
              maxLines: 2,
              style: alnText(12),
              decoration: InputDecoration(
                labelText: '🌐 Tema público para pesquisar na web',
                labelStyle: alnText(11.5, color: const Color(0xFF00E5FF)),
                hintText: 'Ex.: mercado de automação de IA para clínicas no Brasil',
                hintStyle: alnText(11.5, color: Colors.white30),
                isDense: true,
                counterText: '',
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onChanged: (value) => state.researchTopic = value,
            ),
          ),
      ],
    );
  }
}
