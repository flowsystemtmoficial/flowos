part of 'creative_journey_screen.dart';

extension _CreativePdca on _CreativeJourneyScreenState {
  Future<String?> _chooseProject() async {
    final result = await widget.client!.query('alinhamento:planner', {});
    if (!mounted) return null;
    final projects = ((result as Map)['planos'] as List?) ?? [];
    return showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Plano para o ciclo PDCA'),
        children: [
          if (projects.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Crie um Plano Ágil no Triforce para vincular o teste. O teste pode continuar registrado nesta jornada.',
              ),
            ),
          for (final project in projects)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, project['_id']),
              child: Text(project['titulo'].toString()),
            ),
        ],
      ),
    );
  }

  Future<void> _syncPdca(
    Map<String, dynamic> idea,
    Map<String, dynamic> test,
  ) async {
    if (_busy) return;
    _setBusy(true);
    try {
      final projectId =
          test['projectId']?.toString() ??
          _journey.data['projectId']?.toString() ??
          await _chooseProject();
      if (!mounted || projectId == null) return;
      final result = await widget.client!.mutation('alinhamento:salvarPdca', {
        'id': ?test['pdcaId'],
        'projectId': projectId,
        'titulo': idea['title'],
        'problema': _journey.goal,
        'hipotese': test['hypothesis'],
        'plano': test['plan'],
        'execucao': test['execution'],
        'resultado': test['result'],
        'aprendizado': test['learning'],
      });
      if (!mounted) return;
      final id = (result as Map)['id'];
      if (id == null) {
        throw StateError('O PDCA não retornou o identificador do ciclo.');
      }
      _replaceTest(idea['id'] as String, {
        ...test,
        'pdcaId': id,
        'projectId': projectId,
      });
      if (await _save() && mounted) {
        _message('Teste vinculado ao PDCA do plano escolhido.');
      }
    } catch (error) {
      if (mounted) _message('Não foi possível vincular ao PDCA: $error');
    } finally {
      if (mounted) _setBusy(false);
    }
  }

  Future<void> _readPdca(
    Map<String, dynamic> idea,
    Map<String, dynamic> test,
  ) async {
    if (_busy) return;
    _setBusy(true);
    try {
      final result = await widget.client!.query('alinhamento:planoAgil', {
        'id': test['projectId'],
      });
      if (!mounted) return;
      final cycles = ((result as Map)['pdcas'] as List?) ?? [];
      final matches = cycles.where((p) => p['_id'] == test['pdcaId']);
      if (matches.isEmpty) throw StateError('Ciclo PDCA não encontrado.');
      final cycle = matches.first;
      _replaceTest(idea['id'] as String, {
        ...test,
        'hypothesis': cycle['hipotese'] ?? '',
        'plan': cycle['plano'] ?? '',
        'execution': cycle['execucao'] ?? '',
        'result': cycle['resultado'] ?? '',
        'learning': cycle['aprendizado'] ?? '',
        'updatedAt': DateTime.now().toIso8601String(),
      });
      if (await _save() && mounted) {
        _message('Resultados atualizados a partir do PDCA.');
      }
    } catch (error) {
      if (mounted) _message('Não foi possível atualizar do PDCA: $error');
    } finally {
      if (mounted) _setBusy(false);
    }
  }
}
