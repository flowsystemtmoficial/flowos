import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/creative_journey.dart';
import 'creative_journey_form.dart';

part 'creative_journey_ideation.dart';
part 'creative_journey_experiments.dart';
part 'creative_journey_review.dart';
part 'creative_journey_ranking.dart';
part 'creative_journey_pdca.dart';

class CreativeJourneyScreen extends StatefulWidget {
  final Map<String, dynamic> initialData;
  final List<Map<String, dynamic>> nodes;
  final Future<void> Function(Map<String, dynamic>) onSave;
  final ConvexClient? client;
  const CreativeJourneyScreen({
    super.key,
    required this.initialData,
    required this.nodes,
    required this.onSave,
    this.client,
  });

  @override
  State<CreativeJourneyScreen> createState() => _CreativeJourneyScreenState();
}

class _CreativeJourneyScreenState extends State<CreativeJourneyScreen> {
  late CreativeJourney _journey;
  bool _dirty = false;
  bool _saving = false;
  bool _busy = false;
  void _setBusy(bool value) => setState(() => _busy = value);
  static const _uuid = Uuid();
  @override
  void initState() {
    super.initState();
    _journey = CreativeJourney(widget.initialData);
  }

  void _change(CreativeJourney journey) => setState(() {
    _journey = journey;
    _dirty = true;
  });
  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<bool> _save() async {
    if (_saving) return false;
    if (!_dirty) return true;
    setState(() => _saving = true);
    try {
      await widget.onSave(_journey.data);
      if (mounted) setState(() => _dirty = false);
      return true;
    } catch (error) {
      if (mounted) {
        _message(
          'Não foi possível salvar: $error. Suas alterações continuam abertas para tentar novamente.',
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _go(int stage) {
    final blocked = _journey.blockedAt(stage);
    if (blocked != null) {
      _message(blocked);
      return;
    }
    _change(_journey.update({'stage': stage}));
  }

  Widget _glass(Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white12),
          ),
          child: child,
        ),
      ),
    ),
  );

  Widget _field(
    String key,
    String label,
    String value,
    ValueChanged<String> onChanged, {
    int lines = 2,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey(
        '$key-${((_journey.data['rounds'] as List?) ?? []).length}',
      ),
      initialValue: value,
      minLines: lines,
      maxLines: lines + 2,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        alignLabelWithHint: true,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  Map<String, dynamic> _newIdea(String title, {String? nodeId}) => {
    'id': _uuid.v4(),
    'title': title,
    'nodeId': nodeId ?? _uuid.v4(),
    'impact': 3,
    'confidence': 3,
    'effort': 3,
    'tests': [],
  };

  Future<void> _addIdea() async {
    final value = await showCreativeForm(
      context,
      title: 'Nova ideia',
      fields: const [
        (key: 'title', label: 'Ideia ou oportunidade', required: true),
      ],
    );
    if (!mounted || value == null) return;
    _change(_journey.addIdeas([_newIdea(value['title']!)]));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_dirty && !_saving && !_busy,
    onPopInvokedWithResult: (didPop, _) async {
      if (_busy) return;
      if (!didPop && await _save() && mounted) {
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) Navigator.pop(this.context);
      }
    },
    child: Scaffold(
      backgroundColor: const Color(0xFF0D111B),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const FlowAppBarTitle(
          title: 'Ideação → Aplicação',
          icon: Icons.tips_and_updates,
          gradientColors: [Color(0xFFF5C542), Color(0xFFD98423)],
        ),
        actions: [
          IconButton(
            tooltip: 'Salvar jornada',
            onPressed: _saving || _busy ? null : () => _save(),
            icon: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
          ),
        ],
      ),
      body: AbsorbPointer(
        absorbing: _saving || _busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final step in creativeStages.indexed)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${step.$1 + 1} · ${step.$2}'),
                        selected: _journey.stage == step.$1,
                        onSelected: (_) => _go(step.$1),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            switch (_journey.stage) {
              0 => _goalSection(),
              1 => _divergentSection(),
              2 => _convergentSection(),
              3 => _experimentsSection(),
              _ => _reviewSection(),
            },
            if (_journey.stage < 4)
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () => _go(_journey.stage + 1),
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(
                    'Continuar: ${creativeStages[_journey.stage + 1]}',
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
