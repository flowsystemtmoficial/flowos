import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/mentor_repository.dart';
import 'alinhamento_theme.dart';
import 'memory_editor.dart';
import 'mentor_research_result.dart';

/// Remove citações internas como [S1], [S15], [W1], [S1, S3] do texto.
String cleanMentorText(String raw) {
  return raw
      .replaceAll(RegExp(r'[ \t]*\[[SW]\d+(?:\s*,\s*[SW]\d+)*\]'), '')
      .replaceAll(RegExp(r' +([.,;:])'), r'$1')
      .trim();
}

/// Remove o cabeçalho interno [PAPEL ATIVO: ...] da bolha do usuário.
String cleanUserPromptText(String raw) {
  final match = RegExp(
    r'^\[PAPEL ATIVO:[^\]]+\][\s\S]*?\n\nSOLICITAÇÃO:\n([\s\S]*)$',
  ).firstMatch(raw);
  if (match != null) {
    return (match.group(1) ?? raw).trim();
  }
  return raw;
}

class MentorMessage extends StatelessWidget {
  final MentorRow message;
  final void Function(String prompt)? onSendPrompt;
  final bool busy;

  const MentorMessage({
    super.key,
    required this.message,
    this.onSendPrompt,
    this.busy = false,
  });

  List<({String label, String prompt})> _extractSuggestionButtons(
    String cleanBody,
    List<dynamic> sources,
  ) {
    final out = <({String label, String prompt})>[];
    for (final s in sources) {
      if (s is Map && '${s['source'] ?? ''}' == 'suggestion:prompt') {
        final label = '${s['label'] ?? ''}'.trim();
        final prompt = '${s['route'] ?? s['title'] ?? ''}'.trim();
        if (label.isNotEmpty && prompt.isNotEmpty) {
          out.add((label: label, prompt: prompt));
        }
      }
    }
    if (out.isNotEmpty) return out;

    final lower = cleanBody.toLowerCase();
    final hasOfferQuestion = RegExp(
      r'(quer que eu\s+(cadastr|cri|adicion|registr|estrutur|mont)|deseja que eu\s+(cadastr|cri|adicion|registr)|posso\s+(cadastrar|criar|adicionar|registrar)|sugestão estratégica:.*\?)',
      caseSensitive: false,
    ).hasMatch(cleanBody);

    if (hasOfferQuestion) {
      if (lower.contains('livro')) {
        out.add((
          label: '📚 Cadastrar esses livros na Biblioteca agora',
          prompt:
              'Sim! Cadastre agora na minha Biblioteca de Livros todos os livros que você acabou de sugerir (usando a ação criar_livro para cada um).',
        ));
      } else if (lower.contains('hábito') || lower.contains('habito')) {
        out.add((
          label: '💪 Criar hábitos sugeridos no sistema',
          prompt:
              'Sim! Crie agora no sistema os hábitos que você acabou de sugerir.',
        ));
      } else if (lower.contains('meta')) {
        out.add((
          label: '🎯 Criar metas sugeridas no Planner',
          prompt:
              'Sim! Crie agora no Planner de Metas as metas que você acabou de sugerir.',
        ));
      } else if (lower.contains('tarefa') || lower.contains('batalha')) {
        out.add((
          label: '✅ Criar tarefas sugeridas agora',
          prompt:
              'Sim! Crie agora nas minhas tarefas os itens que você acabou de sugerir.',
        ));
      } else {
        out.add((
          label: '✨ Confirmar e cadastrar sugestão no Triforce',
          prompt:
              'Sim! Pode cadastrar e executar agora no sistema a sugestão que você acabou de fazer.',
        ));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final user = message['role'] == 'user';
    final sources = (message['sources'] as List?) ?? [];
    final coverage = (message['coverage'] as List?) ?? [];
    final selected = coverage
        .where((e) => (e['selected'] as num? ?? 0) > 0)
        .length;
    final unavailable = coverage.where((e) => e['available'] == false).length;
    final partial = coverage.any(
      (e) => (e['total'] as num? ?? 0) > (e['selected'] as num? ?? 0),
    );
    final rawBody = '${message['body'] ?? ''}';
    final body = user ? cleanUserPromptText(rawBody) : cleanMentorText(rawBody);

    // Filtra apenas ações executadas (action:*) e links reais da Web (web:google),
    // ocultando os chips internos [S1], [S2]...
    final visibleChips = sources.where((s) {
      if (s is! Map) return false;
      final src = '${s['source'] ?? ''}';
      return src.startsWith('action:') || src == 'web:google';
    }).toList();

    final suggestionButtons = user
        ? const <({String label, String prompt})>[]
        : _extractSuggestionButtons(body, sources);

    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: user ? null : double.infinity,
        constraints: user ? const BoxConstraints(maxWidth: 720) : null,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: user
              ? kAlnPrimary.withValues(alpha: .15)
              : kAlnSurface.withValues(alpha: .85),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: .07)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (!user)
                  const Text('🔱', style: TextStyle(fontSize: 14))
                else
                  const Icon(
                    Icons.person_outline,
                    size: 14,
                    color: kAlnPrimary,
                  ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    user ? 'Você' : 'Jarvis',
                    style: alnText(11.5, weight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!user)
                  IconButton(
                    tooltip: 'Guardar na memória',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    icon: const Icon(Icons.bookmark_add_outlined, size: 15),
                    onPressed: () => editTriforceMemory(context, {
                      'title': body
                          .split('\n')
                          .first
                          .replaceAll(RegExp(r'[#*`]'), '')
                          .trim()
                          .substring(
                            0,
                            body
                                .split('\n')
                                .first
                                .replaceAll(RegExp(r'[#*`]'), '')
                                .trim()
                                .length
                                .clamp(0, 160),
                          ),
                      'body': body.substring(0, body.length.clamp(0, 6000)),
                      'category': 'aprendizado',
                      'source':
                          'Resposta do Jarvis. Revise as informações antes de salvar.',
                      'use_in_mentor': false,
                    }),
                  ),
                if (!user)
                  IconButton(
                    tooltip: 'Copiar resposta',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    icon: const Icon(Icons.copy_outlined, size: 14),
                    onPressed: () =>
                        Clipboard.setData(ClipboardData(text: body)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            _MentorMarkdownView(text: body),
            if (!user && suggestionButtons.isNotEmpty && onSendPrompt != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final btn in suggestionButtons)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: kAlnPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: busy ? null : () => onSendPrompt!(btn.prompt),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                      label: Text(
                        btn.label,
                        style: alnText(12, color: Colors.white, weight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ],
            if (!user && message['research'] is Map)
              MentorResearchResult(research: message['research']),
            if (user &&
                ['failed', 'uncertain'].contains(message['request_status']))
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Resposta não concluída.',
                      style: alnText(11, color: Colors.orangeAccent),
                    ),
                    if (onSendPrompt != null)
                      TextButton.icon(
                        onPressed: busy ? null : () => onSendPrompt!(body),
                        icon: const Icon(Icons.refresh_rounded, size: 14),
                        label: Text(
                          'Tentar de novo',
                          style: alnText(11, color: kAlnPrimary, weight: FontWeight.w700),
                        ),
                      ),
                  ],
                ),
              ),
            if (visibleChips.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final source in visibleChips)
                    Builder(
                      builder: (context) {
                        final isAction =
                            '${source['source'] ?? ''}'.startsWith('action:');
                        final route = '${source['route'] ?? ''}';
                        return ActionChip(
                          backgroundColor: isAction
                              ? const Color(0xFF10B981).withValues(alpha: 0.16)
                              : null,
                          side: isAction
                              ? BorderSide(
                                  color: const Color(0xFF10B981)
                                      .withValues(alpha: 0.5),
                                )
                              : null,
                          avatar: Icon(
                            isAction ? Icons.bolt_rounded : Icons.public,
                            size: 14,
                            color: isAction ? const Color(0xFF10B981) : null,
                          ),
                          label: Text(
                            '${source['label']}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  isAction ? FontWeight.w700 : FontWeight.normal,
                              color: isAction ? const Color(0xFF34D399) : null,
                            ),
                          ),
                          onPressed: source['source'] == 'web:google' &&
                                  isMentorWebLink(route)
                              ? () => launchUrl(
                                    Uri.parse(route),
                                    mode: LaunchMode.externalApplication,
                                  )
                              : (route.startsWith('/alinhamento/') ||
                                        route.startsWith('/cerebro/'))
                                  ? () => context.go(route)
                                  : null,
                        );
                      },
                    ),
                ],
              ),
            ],
            if (!user && coverage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '$selected fontes com registros selecionados${partial ? ' · Amostra de contexto' : ''}${unavailable > 0 ? ' · $unavailable fontes indisponíveis' : ''}',
                  style: alnText(10, color: kAlnTextSec),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Renderizador de Markdown leve e selecionável para as respostas do Mentor
/// (converte ### títulos, **negrito**, *itálico* e `código` sem mostrar asteriscos brutos).
class _MentorMarkdownView extends StatelessWidget {
  final String text;
  const _MentorMarkdownView({required this.text});

  @override
  Widget build(BuildContext context) {
    final baseStyle = alnText(13).copyWith(height: 1.52, color: Colors.white.withValues(alpha: 0.92));
    final lines = text.split('\n');
    final spans = <InlineSpan>[];

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trimLeft();

      if (trimmed.startsWith('### ')) {
        spans.add(
          TextSpan(
            children: _parseInline(
              trimmed.substring(4),
              alnText(14, weight: FontWeight.w800, color: const Color(0xFFC4B5FD)).copyWith(height: 1.7),
            ),
          ),
        );
      } else if (trimmed.startsWith('## ')) {
        spans.add(
          TextSpan(
            children: _parseInline(
              trimmed.substring(3),
              alnText(15, weight: FontWeight.w800, color: Colors.white).copyWith(height: 1.75),
            ),
          ),
        );
      } else if (trimmed.startsWith('# ')) {
        spans.add(
          TextSpan(
            children: _parseInline(
              trimmed.substring(2),
              alnText(16, weight: FontWeight.w900, color: Colors.white).copyWith(height: 1.8),
            ),
          ),
        );
      } else {
        spans.add(TextSpan(children: _parseInline(line, baseStyle)));
      }

      if (i < lines.length - 1) {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    return SelectableText.rich(
      TextSpan(style: baseStyle, children: spans),
    );
  }

  List<InlineSpan> _parseInline(String input, TextStyle base) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(
      r'\*\*\*(.+?)\*\*\*|\*\*(.+?)\*\*|\*([^\*\n]+?)\*|`([^`\n]+?)`',
    );
    var lastEnd = 0;
    for (final match in pattern.allMatches(input)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: input.substring(lastEnd, match.start), style: base));
      }
      if (match.group(1) != null) {
        spans.add(
          TextSpan(
            text: match.group(1),
            style: base.copyWith(
              fontWeight: FontWeight.w800,
              fontStyle: FontStyle.italic,
              color: Colors.white,
            ),
          ),
        );
      } else if (match.group(2) != null) {
        spans.add(
          TextSpan(
            text: match.group(2),
            style: base.copyWith(
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        );
      } else if (match.group(3) != null) {
        spans.add(
          TextSpan(
            text: match.group(3),
            style: base.copyWith(
              fontStyle: FontStyle.italic,
              color: const Color(0xFFE2E8F0),
            ),
          ),
        );
      } else if (match.group(4) != null) {
        spans.add(
          TextSpan(
            text: match.group(4),
            style: base.copyWith(
              fontFamily: 'monospace',
              color: const Color(0xFF38BDF8),
              backgroundColor: Colors.white.withValues(alpha: 0.08),
            ),
          ),
        );
      }
      lastEnd = match.end;
    }
    if (lastEnd < input.length) {
      spans.add(TextSpan(text: input.substring(lastEnd), style: base));
    }
    return spans;
  }
}
