import 'package:flutter/material.dart';
import '../data/triforce_memory.dart';
import 'alinhamento_theme.dart';

class MemoryDraft {
  final MemoryRow initial;
  MemoryDraft(this.initial);
  late final title = TextEditingController(text: '${initial['title'] ?? ''}');
  late final body = TextEditingController(text: '${initial['body'] ?? ''}');
  late final source = TextEditingController(text: '${initial['source'] ?? ''}');
  late final tags = TextEditingController(
    text: (initial['tags'] as List? ?? []).join(', '),
  );
  late String category = '${initial['category'] ?? 'contexto'}',
      scope = '${initial['scope'] ?? 'geral'}',
      priority = '${initial['priority'] ?? 'normal'}';
  late bool pinned = initial['pinned'] == true,
      useInMentor = initial['use_in_mentor'] != false;
  MemoryRow get payload => {
    ...initial,
    'revision': initial['revision'] ?? 0,
    'title': title.text.trim(),
    'body': body.text.trim(),
    'source': source.text.trim(),
    'tags': tags.text
        .split(',')
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toList(),
    'category': category,
    'scope': scope,
    'priority': priority,
    'pinned': pinned,
    'use_in_mentor': useInMentor,
  };
  void dispose() {
    title.dispose();
    body.dispose();
    source.dispose();
    tags.dispose();
  }
}

class MemoryForm extends StatelessWidget {
  final MemoryDraft draft;
  final bool enabled;
  final VoidCallback onChanged;
  const MemoryForm({
    super.key,
    required this.draft,
    required this.enabled,
    required this.onChanged,
  });
  Widget field(
    String label,
    TextEditingController controller,
    int max, {
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      enabled: enabled,
      maxLength: max,
      minLines: lines,
      maxLines: lines == 1 ? 3 : 12,
      decoration: InputDecoration(
        labelText: label,
        alignLabelWithHint: true,
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) => onChanged(),
    ),
  );
  Widget select(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> apply,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final entry in options.entries)
          DropdownMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      onChanged: enabled
          ? (value) {
              apply(value!);
              onChanged();
            }
          : null,
    ),
  );
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      field('Título', draft.title, 160),
      field('O que o Triforce deve lembrar?', draft.body, 6000, lines: 5),
      select(
        'Categoria',
        draft.category,
        memoryCategories,
        (value) => draft.category = value,
      ),
      select('Área', draft.scope, memoryScopes, (value) => draft.scope = value),
      select(
        'Prioridade',
        draft.priority,
        memoryPriorities,
        (value) => draft.priority = value,
      ),
      field('Etiquetas separadas por vírgula', draft.tags, 408),
      field('Origem ou referência (opcional)', draft.source, 1000),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Fixar memória', style: alnText(14)),
        value: draft.pinned,
        onChanged: enabled
            ? (value) {
                draft.pinned = value;
                onChanged();
              }
            : null,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Usar no Jarvis', style: alnText(14)),
        subtitle: Text(
          'Poderá ser enviada ao Gemini junto com perguntas relevantes. O uso depende de a IA estar habilitada para sua conta.',
          style: alnText(11, color: kAlnTextSec),
        ),
        value: draft.useInMentor,
        onChanged: enabled
            ? (value) {
                draft.useInMentor = value;
                onChanged();
              }
            : null,
      ),
      const SizedBox(height: 12),
      Text(
        'Registre informações que você conferiu. Evite senhas e chaves de acesso. Uma memória não altera permissões nem executa ações.',
        style: alnText(11, color: kAlnTextSec),
      ),
    ],
  );
}
