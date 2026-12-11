import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/mentor_specialists.dart';
import 'alinhamento_theme.dart';

/// Modal para selecionar o especialista do Mentor IA ou criar novos.
class MentorSpecialistSheet extends ConsumerWidget {
  final MentorSpecialist selected;
  final ValueChanged<MentorSpecialist> onSelect;

  const MentorSpecialistSheet({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  static Future<void> show(
    BuildContext context, {
    required MentorSpecialist selected,
    required ValueChanged<MentorSpecialist> onSelect,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => MentorSpecialistSheet(selected: selected, onSelect: onSelect),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final specialists = ref.watch(specialistsProvider);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        maxWidth: 720,
      ),
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF13141C),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: kAlnBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.6),
            blurRadius: 30,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Handle bar
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: kAlnPrimary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: kAlnPrimary.withValues(alpha: 0.3)),
                    ),
                    child: const Center(
                      child: Icon(Icons.psychology_rounded, color: Color(0xFFA78BFA), size: 22),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Especialistas do Jarvis',
                          style: alnText(16, weight: FontWeight.w700, color: Colors.white),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Selecione a persona que irá conduzir a sua mentoria estratégica',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      showCreateSpecialistDialog(context, ref);
                    },
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Novo'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFA78BFA),
                      side: BorderSide(color: kAlnPrimary.withValues(alpha: 0.4)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      textStyle: alnText(12, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: kAlnBorder, height: 1),
            // Lista de especialistas
            Flexible(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: specialists.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final spec = specialists[index];
                  final isSelected = spec.id == selected.id;

                  return InkWell(
                    onTap: () {
                      onSelect(spec);
                      Navigator.pop(context);
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? kAlnPrimary.withValues(alpha: 0.14)
                            : Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? kAlnPrimary.withValues(alpha: 0.6)
                              : Colors.white.withValues(alpha: 0.07),
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? kAlnPrimary.withValues(alpha: 0.25)
                                  : Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? kAlnPrimary.withValues(alpha: 0.4)
                                    : Colors.transparent,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                spec.icon,
                                style: const TextStyle(fontSize: 22),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        spec.name,
                                        style: alnText(
                                          14,
                                          weight: FontWeight.w700,
                                          color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.9),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (spec.isCustom) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.amberAccent.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'PERSONALIZADO',
                                          style: alnText(8.5, weight: FontWeight.w800, color: Colors.amberAccent),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: kAlnPrimary.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        spec.defaultFocus.toUpperCase(),
                                        style: alnText(8.5, weight: FontWeight.w800, color: const Color(0xFFA78BFA)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  spec.role,
                                  style: alnText(12, weight: FontWeight.w600, color: const Color(0xFFA78BFA)),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  spec.description,
                                  style: alnText(11.5, color: kAlnTextSec),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            children: [
                              if (isSelected)
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: kAlnPrimary,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.check, size: 14, color: Colors.white),
                                ),
                              if (spec.isCustom)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  color: Colors.redAccent.withValues(alpha: 0.7),
                                  tooltip: 'Excluir especialista',
                                  onPressed: () async {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        backgroundColor: const Color(0xFF16161C),
                                        title: const Text('Excluir especialista?'),
                                        content: Text('Deseja remover "${spec.name}" permanentemente?'),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(ctx, false),
                                            child: const Text('Cancelar'),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.pop(ctx, true),
                                            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                                            child: const Text('Excluir'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirm == true) {
                                      ref.read(specialistsProvider.notifier).removeSpecialist(spec.id);
                                    }
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(color: kAlnBorder, height: 1),
            // Bottom button
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  showCreateSpecialistDialog(context, ref);
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Adicionar Especialista Personalizado'),
                style: FilledButton.styleFrom(
                  backgroundColor: kAlnPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  textStyle: alnText(13.5, weight: FontWeight.w700),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Diálogo para criar um novo Especialista no Mentor IA.
Future<void> showCreateSpecialistDialog(BuildContext context, WidgetRef ref) {
  final nameCtrl = TextEditingController();
  final roleCtrl = TextEditingController();
  final promptCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final questionsCtrl = TextEditingController();

  String selectedIcon = '🎯';
  String selectedFocus = 'business';

  const iconOptions = ['🎯', '💼', '📈', '💰', '⚔️', '🧠', '🚀', '🤖', '⚡', '🔍', '📊', '📢', '💎', '🛡️'];
  const focusOptions = {
    'business': 'Business (Infraestruturas & Conexões)',
    'financeiro': 'Financeiro (Contas, Entradas & Saídas)',
    'execucao': 'Execução (Tarefas & Hábitos)',
    'metas': 'Metas & Visão Estratégica',
    'conhecimento': 'Segundo Cérebro (Notas & Aprendizados)',
    'geral': 'Visão Geral (Todas as Áreas)',
  };

  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: const Color(0xFF13141C),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: kAlnBorder, width: 1.2),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: kAlnPrimary.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.person_add_rounded, color: Color(0xFFA78BFA), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Novo Especialista', style: alnText(16, weight: FontWeight.w700, color: Colors.white)),
                  Text('Adicione um mentor com foco e persona exclusivos', style: alnText(11.5, color: kAlnTextSec)),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                // Emoji selector
                Text('Ícone / Avatar', style: alnText(12, weight: FontWeight.w600, color: Colors.white70)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final icon in iconOptions)
                      InkWell(
                        onTap: () => setState(() => selectedIcon = icon),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: selectedIcon == icon
                                ? kAlnPrimary.withValues(alpha: 0.3)
                                : Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selectedIcon == icon ? kAlnPrimary : Colors.white12,
                              width: selectedIcon == icon ? 2 : 1,
                            ),
                          ),
                          child: Center(
                            child: Text(icon, style: const TextStyle(fontSize: 20)),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // Nome do Especialista
                Text('Nome do Especialista *', style: alnText(12, weight: FontWeight.w600, color: Colors.white70)),
                const SizedBox(height: 6),
                TextField(
                  controller: nameCtrl,
                  style: alnText(13, color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Ex: Especialista em Tráfego Pago & Aquisição',
                    hintStyle: alnText(12, color: Colors.white30),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.04),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kAlnBorder)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kAlnPrimary)),
                  ),
                ),
                const SizedBox(height: 14),

                // Papel / Cargo
                Text('Papel / Subtítulo *', style: alnText(12, weight: FontWeight.w600, color: Colors.white70)),
                const SizedBox(height: 6),
                TextField(
                  controller: roleCtrl,
                  style: alnText(13, color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Ex: Aquisição de Clientes, ROAS & Criativos',
                    hintStyle: alnText(12, color: Colors.white30),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.04),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kAlnBorder)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kAlnPrimary)),
                  ),
                ),
                const SizedBox(height: 14),

                // Foco de Dados do Triforce
                Text('Foco de Dados no Triforce', style: alnText(12, weight: FontWeight.w600, color: Colors.white70)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: selectedFocus,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF1A1C24),
                      style: alnText(12.5, color: Colors.white),
                      items: [
                        for (final entry in focusOptions.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => selectedFocus = val);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Descrição curta
                Text('Descrição Curta', style: alnText(12, weight: FontWeight.w600, color: Colors.white70)),
                const SizedBox(height: 6),
                TextField(
                  controller: descCtrl,
                  style: alnText(13, color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Ex: Otimização de campanhas pagas, escala e testes de criativos.',
                    hintStyle: alnText(12, color: Colors.white30),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.04),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kAlnBorder)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kAlnPrimary)),
                  ),
                ),
                const SizedBox(height: 14),

                // Instruções da Persona (Prompt de Especialista)
                Text('Instrução / Persona de Orientação *', style: alnText(12, weight: FontWeight.w600, color: Colors.white70)),
                const SizedBox(height: 4),
                Text(
                  'Como esse especialista deve pensar, avaliar os dados e aconselhar o usuário?',
                  style: alnText(11, color: kAlnTextSec),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: promptCtrl,
                  minLines: 3,
                  maxLines: 6,
                  style: alnText(12.5, color: Colors.white),
                  decoration: InputDecoration(
                    hintText:
                        'Ex: Você é um gestor de tráfego e growth hacker sênior. Avalie sempre o custo por aquisição, a taxa de conversão das páginas e o retorno sobre o investimento publicitário. Seja direto e proponha testes A/B imediatos.',
                    hintStyle: alnText(11.5, color: Colors.white30),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.04),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kAlnBorder)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kAlnPrimary)),
                  ),
                ),
                const SizedBox(height: 14),

                // Perguntas sugeridas
                Text('Perguntas Sugeridas (1 por linha)', style: alnText(12, weight: FontWeight.w600, color: Colors.white70)),
                const SizedBox(height: 6),
                TextField(
                  controller: questionsCtrl,
                  minLines: 2,
                  maxLines: 4,
                  style: alnText(12.5, color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Como otimizar meu CPL atual?\nQuais canais de aquisição devo testar primeiro?',
                    hintStyle: alnText(11.5, color: Colors.white30),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.04),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kAlnBorder)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kAlnPrimary)),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final role = roleCtrl.text.trim();
              final prompt = promptCtrl.text.trim();
              final desc = descCtrl.text.trim();

              if (name.isEmpty || role.isEmpty || prompt.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Preencha os campos obrigatórios (Nome, Papel e Persona).')),
                );
                return;
              }

              final questions = questionsCtrl.text
                  .split('\n')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList();

              final newSpecialist = MentorSpecialist(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                name: name,
                role: role,
                icon: selectedIcon,
                description: desc.isNotEmpty ? desc : role,
                systemPrompt: prompt,
                defaultFocus: selectedFocus,
                starterQuestions: questions,
                isCustom: true,
              );

              await ref.read(specialistsProvider.notifier).addSpecialist(newSpecialist);
              ref.read(activeSpecialistProvider.notifier).state = newSpecialist;

              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: const Color(0xFF1E202B),
                    content: Text('Especialista "$name" adicionado e ativado!'),
                  ),
                );
              }
            },
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            child: const Text('Criar Especialista'),
          ),
        ],
      ),
    ),
  );
}
