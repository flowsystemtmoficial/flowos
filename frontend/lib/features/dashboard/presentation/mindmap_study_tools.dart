part of 'flowos_mindmap_editor_screen.dart';

extension _MindMapStudyTools on _FlowOSMindMapEditorScreenState {
  Future<void> _buildDecomposition() async {
    final skill = await _askLearningText('Qual habilidade você quer aprender?');
    if (!mounted || skill == null) return;
    final aspects = await _askLearningText(
      'Aspectos fundamentais',
      hint: 'Um aspecto por linha',
    );
    if (!mounted || aspects == null) return;
    final plan = <(String, List<String>)>[];
    for (final aspect
        in aspects.split('\n').where((s) => s.trim().isNotEmpty)) {
      final topics = await _askLearningText(
        'Pequenos tópicos: ${aspect.trim()}',
        hint: 'Um tópico por linha. Estude um por vez.',
      );
      if (!mounted || topics == null) return;
      plan.add((
        aspect.trim(),
        topics
            .split('\n')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList(),
      ));
    }
    _pushUndo();
    _change(() {
      final root = _nodes.firstWhere(
        (n) => n['isRoot'] == true,
        orElse: () => _nodes.first,
      );
      // Preserve the existing map by adding the skill as a new branch.
      final skillId = _nodes.length == 1
          ? root['id'] as String
          : _FlowOSMindMapEditorScreenState._uuid.v4();
      void add(String id, String text, String parent) {
        _nodes.add({
          'id': id,
          'text': text,
          'x': 0.0,
          'y': 0.0,
          'color': '#8B5CF6',
        });
        _edges.add({'from': parent, 'to': id});
      }

      if (_nodes.length == 1) {
        root['text'] = skill;
      } else {
        add(skillId, skill, root['id'] as String);
      }
      for (final (aspect, topics) in plan) {
        final aspectId = _FlowOSMindMapEditorScreenState._uuid.v4();
        add(aspectId, aspect, skillId);
        for (final topic in topics) {
          add(_FlowOSMindMapEditorScreenState._uuid.v4(), topic, aspectId);
        }
      }
      _relayoutTree();
      _selectedNodeId = skillId;
      _studyRootId = skillId;
    });
    _markDirty();
    _showStudyTopics();
  }

  List<Map<String, dynamic>> get _studyTopics {
    final scope = _studyRootId == null
        ? null
        : {_studyRootId!, ..._descendantsOf(_studyRootId!)};
    return _nodes
        .where(
          (n) =>
              n['isRoot'] != true &&
              (scope == null || scope.contains(n['id'])) &&
              !_edges.any((e) => e['from'] == n['id']),
        )
        .toList();
  }

  void _showStudyTopics() {
    final topics = _studyTopics;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xED1F2833),
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.65,
          child: ListView(
            children: [
              ListTile(
                title: const Text('Mapa da decomposição'),
                subtitle: Text(
                  '${topics.where((n) => n['mastered'] == true).length}/${topics.length} tópicos dominados. Escolha um e concentre-se nele.',
                ),
              ),
              for (final node in topics)
                ListTile(
                  leading: Icon(
                    node['mastered'] == true
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(node['text'].toString()),
                  onTap: () {
                    Navigator.pop(ctx);
                    _change(() => _studyNodeId = node['id'] as String);
                    _focusNode(node['id'] as String);
                  },
                  trailing: IconButton(
                    tooltip: 'Alternar domínio',
                    icon: const Icon(Icons.school),
                    onPressed: () {
                      _pushUndo();
                      _change(
                        () => node['mastered'] = node['mastered'] != true,
                      );
                      _markDirty();
                      Navigator.pop(ctx);
                      _showStudyTopics();
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _studyControls() {
    final node = _nodeById(_studyNodeId!);
    if (node == null) return const SizedBox.shrink();
    return Positioned(
      top: 12,
      left: 12,
      right: 12,
      child: Card(
        color: const Color(0xED1F2833),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Foco: ${node['text']}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: () {
                      _pushUndo();
                      final remaining = _studyTopics
                          .where(
                            (n) =>
                                n['id'] != node['id'] && n['mastered'] != true,
                          )
                          .toList();
                      _change(() {
                        node['mastered'] = true;
                        _studyNodeId = remaining.isEmpty
                            ? null
                            : remaining.first['id'] as String;
                      });
                      _markDirty();
                      if (_studyNodeId != null) {
                        _focusNode(_studyNodeId!);
                      } else {
                        _learningMessage(
                          'Todos os tópicos foram marcados como dominados.',
                        );
                      }
                    },
                    child: const Text('Dominei · próximo'),
                  ),
                  TextButton(
                    onPressed: () => _change(() => _studyNodeId = null),
                    child: const Text('Ver mapa completo'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
