import 'package:flutter/material.dart';
import '../data/mentor_controller.dart';
import 'alinhamento_theme.dart';

/// Campo opcional de tema da pesquisa web. O liga/desliga fica no botão "Web"
/// do compositor (evita duas chaves redundantes ocupando espaço no mobile).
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
    if (!state.researchEnabled) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: input,
        enabled: !state.busy,
        maxLength: 400,
        minLines: 1,
        maxLines: 2,
        style: alnText(12),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.travel_explore_rounded, size: 16, color: Color(0xFF00E5FF)),
          prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          hintText: 'Tema para pesquisar na web (opcional)',
          hintStyle: alnText(11.5, color: Colors.white30),
          filled: true,
          fillColor: const Color(0xFF00E5FF).withValues(alpha: 0.06),
          isDense: true,
          counterText: '',
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: const Color(0xFF00E5FF).withValues(alpha: 0.4)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: const Color(0xFF00E5FF).withValues(alpha: 0.4)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF00E5FF)),
          ),
        ),
        onChanged: (value) => state.researchTopic = value,
      ),
    );
  }
}
