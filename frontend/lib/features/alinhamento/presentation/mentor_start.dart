import 'package:flutter/material.dart';
import '../data/mentor_specialists.dart';
import 'alinhamento_theme.dart';

class MentorStart extends StatelessWidget {
  final ValueChanged<String> onQuestion;
  final bool enabled;
  final MentorSpecialist? specialist;

  const MentorStart({
    super.key,
    required this.onQuestion,
    required this.enabled,
    this.specialist,
  });

  @override
  Widget build(BuildContext context) {
    final spec = specialist;
    final questions = (spec != null && spec.starterQuestions.isNotEmpty)
        ? spec.starterQuestions
        : const [
            'Quais devem ser minhas três prioridades hoje?',
            'Como está meu financeiro neste mês?',
            'O que falta para minhas infraestruturas gerarem resultado?',
            'Como meus projetos se conectam às minhas metas?',
          ];

    final compact = MediaQuery.sizeOf(context).width < 600;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 48 : 56,
              height: compact ? 48 : 56,
              decoration: BoxDecoration(
                color: kAlnPrimary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: kAlnPrimary.withValues(alpha: 0.35), width: 1.2),
              ),
              child: Center(
                child: spec != null
                    ? Text(spec.icon, style: const TextStyle(fontSize: 28))
                    : const Icon(Icons.auto_awesome, size: 30, color: kAlnPrimary),
              ),
            ),
            SizedBox(height: compact ? 12 : 18),
            Text(
              spec != null ? spec.name : 'Clareza para o seu próximo passo',
              textAlign: TextAlign.center,
              style: alnText(compact ? 20 : 22, weight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              spec != null ? spec.role : 'Mentor Estratégico do Triforce',
              textAlign: TextAlign.center,
              style: alnText(compact ? 12 : 13, weight: FontWeight.w600, color: const Color(0xFFA78BFA)),
            ),
            const SizedBox(height: 8),
            Text(
              spec != null && spec.description.isNotEmpty
                  ? spec.description
                  : 'Converse sobre suas metas, tarefas, finanças e negócios. O mentor consulta os registros relevantes do Triforce e indica as fontes da resposta.',
              textAlign: TextAlign.center,
              maxLines: compact ? 3 : null,
              overflow: compact ? TextOverflow.ellipsis : null,
              style: alnText(compact ? 12.5 : 13.5, color: kAlnTextSec),
            ),
            SizedBox(height: compact ? 16 : 24),
            if (compact)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final question in questions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: kAlnSurface,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: enabled ? () => onQuestion(question) : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    question,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: alnText(12.5, color: enabled ? Colors.white : Colors.white38),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: kAlnTextSec),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              )
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  for (final question in questions)
                    OutlinedButton(
                      onPressed: enabled ? () => onQuestion(question) : null,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                      ),
                      child: Text(question, textAlign: TextAlign.center, style: alnText(12.5)),
                    ),
                ],
              ),
            if (!compact) ...[
              const SizedBox(height: 20),
              Text(
                spec != null && spec.isInfra
                    ? '🔱 ${spec.name} com acesso a tudo desta infraestrutura.'
                    : '🔱 Jarvis com acesso total ao Triforce, às Infraestruturas de IA (ImobGrowth), ao BioFlow e a todas as plataformas do ecossistema.',
                textAlign: TextAlign.center,
                style: alnText(11, color: kAlnTextSec),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
