import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../data/company_map.dart';
import '../data/market_mentor.dart';
import '../data/mentor_launch.dart';

Future<void> launchMarketMentor(
  BuildContext context, [
  CompanyRow market = const {},
]) async {
  final details = companyRow(market['details']);
  final name = TextEditingController(text: '${market['name'] ?? ''}');
  final region = TextEditingController(text: '${details['geography'] ?? ''}');
  final buyer = TextEditingController();
  final form = GlobalKey<FormState>();
  String? publicTopic;
  final question = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Analisar mercado com Mentor'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Defina um ponto de partida. O Mentor pode pesquisar esse tema público na internet. Revise o tema e a pergunta antes de enviar; a pesquisa pode gerar custo adicional.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: name,
                  maxLength: 160,
                  decoration: const InputDecoration(
                    labelText: 'Mercado',
                    hintText: 'Ex.: academias',
                  ),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Informe o mercado.'
                      : null,
                ),
                TextFormField(
                  controller: region,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Região (opcional)',
                    hintText: 'Ex.: Ceará ou Brasil',
                  ),
                ),
                TextFormField(
                  controller: buyer,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Empresa compradora (opcional)',
                    hintText: 'Ex.: academias independentes com até 300 alunos',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Voltar'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              publicTopic =
                  'Mercado de ${name.text.trim()}${region.text.trim().isEmpty ? '' : ' em ${region.text.trim()}'}';
              Navigator.pop(
                context,
                marketAnalysisQuestion(
                  name.text.trim(),
                  region.text.trim(),
                  buyer.text.trim(),
                ),
              );
            }
          },
          child: const Text('Abrir conversa'),
        ),
      ],
    ),
  );
  // O modal mantém seus campos durante a animação de fechamento.
  await Future<void>.delayed(const Duration(milliseconds: 300));
  name.dispose();
  region.dispose();
  buyer.dispose();
  if (question == null || !context.mounted) return;
  await context.push<void>(
    '/alinhamento/mentor',
    extra: MentorLaunch(
      specialist: marketMentor,
      question: question,
      marketId: market['id']?.toString(),
      researchTopic: publicTopic,
    ),
  );
}
