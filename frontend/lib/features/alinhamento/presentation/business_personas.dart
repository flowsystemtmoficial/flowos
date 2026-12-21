import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'business_forms.dart';
import 'business_widgets.dart';

class BusinessPersonas extends StatelessWidget {
  final BusinessData data;
  const BusinessPersonas({super.key, required this.data});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text(
                'Quem é a pessoa por trás da decisão? A persona dá contexto real para a estratégia, a oferta e os agentes de IA.',
                    style: alnText(13, color: kAlnTextSec)),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: data.infrastructures.isEmpty ? null : () => showDialog(context: context, builder: (_) => PersonaDialog(infrastructures: data.infrastructures)),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
              label: const Text('Nova persona'),
            ),
          ]),
          if (data.infrastructures.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text('Crie primeiro uma infraestrutura para vincular a persona ao negócio certo.', textAlign: TextAlign.center, style: alnText(13, color: kAlnTextSec)),
            )
          else if (data.personas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Column(children: [
                const Icon(Icons.person_search_rounded, size: 42, color: Color(0xFFFB7185)),
                const SizedBox(height: 12),
                Text('Ainda não existe uma persona para esta operação.', style: alnText(15, weight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text('Crie uma para transformar dados soltos em uma visão clara de quem compra, o que sente e o que deseja.', textAlign: TextAlign.center, style: alnText(13, color: kAlnTextSec)),
              ]),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: LayoutBuilder(builder: (context, constraints) {
                final columns = constraints.maxWidth >= 900 ? 2 : 1;
                final width = (constraints.maxWidth - (columns - 1) * 14) / columns;
                return Wrap(spacing: 14, runSpacing: 14, children: [
                  for (final persona in data.personas) SizedBox(width: width, child: PersonaCard(persona: persona, infrastructures: data.infrastructures)),
                ]);
              }),
            ),
        ],
      );
}

class PersonaCard extends ConsumerWidget {
  final BizPersona persona;
  final List<BizInfra> infrastructures;
  const PersonaCard({super.key, required this.persona, required this.infrastructures});

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    if (!await confirmarBiz(context, 'Excluir a persona "${persona.name}"?')) return;
    try {
      await ref.read(businessRepositoryProvider).remover('persona', persona.id);
      ref.invalidate(businessProvider);
    } catch (error) {
      if (context.mounted) avisoBiz(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => BizCard(
        color: const Color(0xFFFB7185),
        onTap: () => showDialog(context: context, builder: (_) => PersonaDialog(persona: persona, infrastructures: infrastructures)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFFB7185).withValues(alpha: .15), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.person_rounded, color: Color(0xFFFB7185))),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(persona.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(16, weight: FontWeight.w800)),
              Text(persona.infrastructureName.isEmpty ? 'Infraestrutura vinculada' : persona.infrastructureName, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
            ])),
            IconButton(onPressed: () => showDialog(context: context, builder: (_) => PersonaDialog(persona: persona, infrastructures: infrastructures)), icon: const Icon(Icons.edit_outlined, size: 18), tooltip: 'Editar persona'),
            IconButton(onPressed: () => _remove(context, ref), icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFF87171)), tooltip: 'Excluir persona'),
          ]),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFB7185).withValues(alpha: .07), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFFB7185).withValues(alpha: .22))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(persona.centralProblem.isEmpty ? 'Contexto humano em construção.' : persona.centralProblem, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(13, weight: FontWeight.w700)),
              if (persona.transformation.isNotEmpty) ...[
                const SizedBox(height: 7),
                Text('Transformação: ${persona.transformation}', maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: const Color(0xFFFDA4AF))),
              ],
            ]),
          ),
        ]),
      );
}

class PersonaDialog extends ConsumerStatefulWidget {
  final BizPersona? persona;
  final List<BizInfra> infrastructures;
  const PersonaDialog({super.key, this.persona, required this.infrastructures});

  @override
  ConsumerState<PersonaDialog> createState() => _PersonaDialogState();
}

class _PersonaDialogState extends ConsumerState<PersonaDialog> {
  final _form = GlobalKey<FormState>();
  late String _infrastructureId;
  late String _status;
  bool _saving = false;
  late final Map<String, TextEditingController> _fields = {
    'name': TextEditingController(), 'profile': TextEditingController(), 'characteristics': TextEditingController(),
    'mindset_pains': TextEditingController(), 'central_problem': TextEditingController(), 'inaction_cost': TextEditingController(),
    'desires': TextEditingController(), 'aspirations': TextEditingController(), 'transformation': TextEditingController(),
    'language_quotes': TextEditingController(), 'objections': TextEditingController(), 'notes': TextEditingController(),
    'triggers': TextEditingController(), 'channels': TextEditingController(), 'communication_care': TextEditingController(),
  };

  @override
  void initState() {
    super.initState();
    final p = widget.persona;
    _infrastructureId = p?.infrastructureId ?? widget.infrastructures.first.id;
    _status = p?.status ?? 'ativa';
    if (p == null) return;
    final values = {'name': p.name, 'profile': p.profile, 'characteristics': p.characteristics, 'mindset_pains': p.mindsetPains, 'central_problem': p.centralProblem, 'inaction_cost': p.inactionCost, 'desires': p.desires, 'aspirations': p.aspirations, 'transformation': p.transformation, 'language_quotes': p.languageQuotes, 'objections': p.objections, 'notes': p.notes, 'triggers': p.triggers, 'channels': p.channels, 'communication_care': p.communicationCare};
    values.forEach((key, value) => _fields[key]!.text = value);
  }

  @override
  void dispose() { for (final field in _fields.values) { field.dispose(); } super.dispose(); }

  Widget _section(String title, String helper, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 2),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: alnText(14, weight: FontWeight.w800, color: const Color(0xFFFDA4AF))),
      const SizedBox(height: 3), Text(helper, style: alnText(11.5, color: kAlnTextSec)), const SizedBox(height: 10), ...children,
    ]),
  );

  Widget _field(String key, String label, {String? hint, int lines = 3, bool required = false}) => bizField(_fields[key]!, label, hint: hint, maxLines: lines, validator: required ? (value) => (value ?? '').trim().isEmpty ? 'Preencha este campo.' : null : null);

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).salvar('persona', {
        'id': widget.persona?.id, 'infrastructure_id': _infrastructureId, 'status': _status,
        for (final item in _fields.entries) item.key: item.value.text.trim(),
      });
      ref.invalidate(businessProvider);
      if (mounted) Navigator.pop(context);
    } catch (error) { if (mounted) avisoBiz(context, error); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: kAlnSurfaceAlt,
    title: Text(widget.persona == null ? 'Nova persona' : 'Editar persona', style: alnText(18, weight: FontWeight.w800)),
    content: SizedBox(width: 680, child: SingleChildScrollView(child: Form(key: _form, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Cada campo vira memória estruturada para o negócio e para os futuros agentes de IA.', style: alnText(12.5, color: kAlnTextSec)),
      const SizedBox(height: 16),
      bizDropdown(label: 'Infraestrutura', value: _infrastructureId, items: widget.infrastructures.map((item) => item.id).toList(), labelOf: (id) => widget.infrastructures.firstWhere((item) => item.id == id).name, onChanged: (value) => setState(() => _infrastructureId = value!)),
      _field('name', 'Nome da persona', hint: 'Ex.: Professor proprietário de CT', lines: 1, required: true),
      _section('Perfil', 'Quem é e em que contexto toma decisões.', [_field('profile', 'Cliente ideal inicial', lines: 3), _field('characteristics', 'Características principais', hint: 'Uma característica por linha', lines: 6)]),
      _section('Ponto A · Mentalidade e dores', 'A realidade atual, o problema central e o custo de não agir.', [_field('mindset_pains', 'Mentalidade e dores', lines: 6), _field('central_problem', 'Problema central', lines: 3), _field('inaction_cost', 'Custo da inação', lines: 3)]),
      _section('Ponto B · Desejos e aspirações', 'O resultado que a pessoa realmente quer viver.', [_field('desires', 'Desejos', lines: 5), _field('aspirations', 'Aspirações', lines: 4), _field('transformation', 'Transformação aspiracional', lines: 4)]),
      _section('Linguagem e objeções', 'Falas reais para orientar comunicação e respostas estratégicas.', [_field('language_quotes', 'Frases que representam a realidade', hint: 'Uma frase por linha', lines: 5), _field('objections', 'Objeções comerciais e respostas estratégicas', hint: 'Objeção + resposta por linha', lines: 7)]),
      _section('Como chegar até a pessoa', 'O que faz comprar, onde encontrar e o que cuidar ao falar.', [_field('triggers', 'Gatilhos de compra', hint: 'Um por linha', lines: 4), _field('channels', 'Canais', hint: 'Um por linha', lines: 4), _field('communication_care', 'Cuidados de comunicação', hint: 'Um por linha', lines: 4)]),
      _field('notes', 'Observações internas', lines: 3),
      bizDropdown(label: 'Status', value: _status, items: const ['ativa','rascunho','arquivada'], labelOf: (item) => item == 'ativa' ? 'Ativa' : item == 'rascunho' ? 'Rascunho' : 'Arquivada', onChanged: (value) => setState(() => _status = value!)),
    ])))),
    actions: [TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')), FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Salvando…' : 'Salvar persona'))],
  );
}
