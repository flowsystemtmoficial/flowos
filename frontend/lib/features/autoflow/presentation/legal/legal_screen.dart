import 'package:flutter/material.dart';

import '../../widgets/common.dart';
import 'legal_texts.dart';

/// Termos de uso ou política de privacidade.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.privacy});
  final bool privacy;

  @override
  Widget build(BuildContext context) {
    final sections = privacy ? privacySections : termsSections;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(privacy ? 'Privacidade' : 'Termos de uso')),
      body: PageList(
        children: [
          Text('Atualizado em $legalLastUpdated', style: theme.textTheme.bodySmall),
          for (final section in sections) ...[
            const SizedBox(height: 16),
            Text(section.title, style: theme.textTheme.titleMedium),
            for (final paragraph in section.paragraphs)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(paragraph)),
            for (final bullet in section.bullets)
              Padding(padding: const EdgeInsets.only(top: 4, left: 12), child: Text('• $bullet')),
          ],
          const SizedBox(height: 24),
          Text(privacy ? privacyFooterNote : termsFooterNote, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
