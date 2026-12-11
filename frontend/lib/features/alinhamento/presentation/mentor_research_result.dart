import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'alinhamento_theme.dart';
import 'grounding_suggestions.dart';

bool isMentorWebLink(dynamic value) {
  final uri = Uri.tryParse('$value');
  return uri != null &&
      uri.scheme == 'https' &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty;
}

class MentorResearchResult extends StatelessWidget {
  final Map research;
  const MentorResearchResult({super.key, required this.research});
  @override
  Widget build(BuildContext context) {
    final found = research['status'] == 'searched';
    final sources = research['sources'] as List? ?? [];
    final date = DateTime.tryParse('${research['at']}')?.toLocal();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            found
                ? 'Pesquisa na internet · ${date == null ? '' : '${date.day}/${date.month}/${date.year}'}'
                : 'Pesquisa sem resultado verificável',
            style: alnText(12, weight: FontWeight.w700),
          ),
          Text(
            '${research['topic'] ?? ''}',
            style: alnText(11, color: kAlnTextSec),
          ),
          if (found) ...[
            if ('${research['suggestions'] ?? ''}'.isNotEmpty)
              GroundingSuggestions(content: '${research['suggestions']}'),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Ver pesquisa e fontes'),
              children: [
                SelectableText('${research['text'] ?? ''}', style: alnText(13)),
                for (final source in sources)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('[${source['id']}] ${source['title']}'),
                    trailing: const Icon(Icons.open_in_new, size: 16),
                    onTap: isMentorWebLink(source['url'])
                        ? () => launchUrl(
                            Uri.parse(source['url']),
                            mode: LaunchMode.externalApplication,
                          )
                        : null,
                  ),
              ],
            ),
          ] else
            Text(
              'A busca não foi concluída ou não trouxe evidências suficientes. A resposta pode usar seus dados e hipóteses; tente uma pesquisa mais específica.',
              style: alnText(11, color: Colors.orangeAccent),
            ),
        ],
      ),
    );
  }
}
