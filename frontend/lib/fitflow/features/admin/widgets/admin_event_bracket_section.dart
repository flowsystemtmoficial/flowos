import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/auth/auth_provider.dart';

class AdminEventBracketSection extends ConsumerStatefulWidget {
  final String eventId;
  final Color primary;

  const AdminEventBracketSection({
    super.key,
    required this.eventId,
    required this.primary,
  });

  @override
  ConsumerState<AdminEventBracketSection> createState() => _AdminEventBracketSectionState();
}

class _AdminEventBracketSectionState extends ConsumerState<AdminEventBracketSection> {
  bool _isLoading = true;
  bool _isBusy = false;
  String? _error;
  List<dynamic> _divisions = [];
  String? _selectedDivisionKey;
  Map<String, dynamic>? _activeBracket;

  @override
  void initState() {
    super.initState();
    _loadDivisions();
  }

  Future<void> _loadDivisions({String? selectKey}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final divisions = await client.query('events:listBracketDivisions', {
        'token': token,
        'eventId': widget.eventId,
      }) as List<dynamic>? ?? [];

      if (!mounted) return;

      final key = selectKey ?? _selectedDivisionKey ?? (divisions.isNotEmpty ? divisions.first['divisionKey'] as String? : null);
      setState(() {
        _divisions = divisions;
        _selectedDivisionKey = key;
        _isLoading = false;
      });

      if (key != null) {
        await _loadBracket(key, silent: true);
      } else {
        setState(() => _activeBracket = null);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadBracket(String divisionKey, {bool silent = false}) async {
    if (!silent) {
      setState(() => _isBusy = true);
    }
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final data = await client.query('events:getBracket', {
        'token': token,
        'eventId': widget.eventId,
        'divisionKey': divisionKey,
      }) as Map<String, dynamic>?;

      if (!mounted) return;
      setState(() {
        _selectedDivisionKey = divisionKey;
        _activeBracket = data;
        if (!silent) _isBusy = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
        );
        setState(() => _isBusy = false);
      }
    }
  }

  Future<bool> _confirmGenerate({dynamic division, bool all = false}) async {
    if (all) {
      final eligible = _divisions.where((d) => (d['status'] as String? ?? '') != 'insufficient').toList();
      if (eligible.isEmpty) return false;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Gerar todas as chaves', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: eligible.map((d) => _buildAthletesPreview(d, compact: true)).toList(),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar', style: TextStyle(color: Colors.white54))),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: widget.primary),
              child: const Text('Gerar todas', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
      return confirmed == true;
    }

    if (division == null) return false;
    final athletes = division['athletes'] as List<dynamic>? ?? [];
    final label = division['divisionLabel'] as String? ?? 'Divisão';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Gerar chave — $label', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(child: _buildAthletesPreview(division)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: widget.primary),
            child: const Text('Gerar chave', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Widget _buildAthletesPreview(dynamic division, {bool compact = false}) {
    final athletes = division['athletes'] as List<dynamic>? ?? [];
    final label = division['divisionLabel'] as String? ?? '';
    final count = division['athleteCount'] as int? ?? athletes.length;

    if (athletes.length == 2) {
      final a = athletes[0] as Map<String, dynamic>;
      final b = athletes[1] as Map<String, dynamic>;
      return Container(
        margin: EdgeInsets.only(bottom: compact ? 14 : 0),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: widget.primary.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (compact) ...[
              Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 8),
            ] else
              Text(
                'Esta chave terá 2 atletas:',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
              ),
            const SizedBox(height: 10),
            _athletePreviewRow(
              a['name']?.toString() ?? 'Atleta',
              a['academy']?.toString(),
              a['belt']?.toString(),
              a['photoUrl']?.toString(),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.1))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text('VS', style: TextStyle(color: widget.primary, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.5)),
                  ),
                  Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.1))),
                ],
              ),
            ),
            _athletePreviewRow(
              b['name']?.toString() ?? 'Atleta',
              b['academy']?.toString(),
              b['belt']?.toString(),
              b['photoUrl']?.toString(),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: EdgeInsets.only(bottom: compact ? 14 : 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (compact)
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))
          else
            Text(
              '$count atletas nesta divisão:',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
            ),
          const SizedBox(height: 10),
          ...athletes.map((athlete) {
            final a = athlete as Map<String, dynamic>;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _athletePreviewRow(
                a['name']?.toString() ?? 'Atleta',
                a['academy']?.toString(),
                a['belt']?.toString(),
                a['photoUrl']?.toString(),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _athleteInitialBox(String name, {double size = 34, double radius = 8}) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: widget.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: TextStyle(color: widget.primary, fontWeight: FontWeight.bold, fontSize: size * 0.38),
      ),
    );
  }

  Widget _athleteAvatar(String name, String? photoUrl, {double size = 34, double radius = 8}) {
    final url = photoUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _athleteInitialBox(name, size: size, radius: radius),
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return _athleteInitialBox(name, size: size, radius: radius);
          },
        ),
      );
    }
    return _athleteInitialBox(name, size: size, radius: radius);
  }

  Widget _athletePreviewRow(String name, String? academy, String? belt, String? photoUrl) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _athleteAvatar(name, photoUrl),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
              if (academy != null && academy.isNotEmpty)
                Text(academy, style: const TextStyle(color: Colors.white38, fontSize: 11)),
              if (belt != null && belt.isNotEmpty)
                Text('Faixa $belt', style: TextStyle(color: widget.primary.withValues(alpha: 0.85), fontSize: 10)),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _generateBracket({dynamic division, String? divisionKey, bool all = false}) async {
    final confirmed = await _confirmGenerate(division: division, all: all);
    if (!confirmed) return;

    setState(() => _isBusy = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('events:generateBracket', {
        'token': token,
        'eventId': widget.eventId,
        if (all) 'all': true,
        if (!all && divisionKey != null) 'divisionKey': divisionKey,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(all ? 'Chaves geradas.' : 'Chaveamento gerado.'),
          backgroundColor: Colors.green.shade900,
        ),
      );
      await _loadDivisions(selectKey: divisionKey ?? _selectedDivisionKey);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _setWinner(String matchId, String? winnerId) async {
    final divisionKey = _selectedDivisionKey;
    if (divisionKey == null) return;

    setState(() => _isBusy = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final updated = await client.mutation('events:setMatchResult', {
        'token': token,
        'eventId': widget.eventId,
        'divisionKey': divisionKey,
        'matchId': matchId,
        'winnerId': winnerId,
      }) as Map<String, dynamic>?;

      if (!mounted) return;
      setState(() {
        _activeBracket = updated;
        _isBusy = false;
      });
      await _loadDivisions(selectKey: divisionKey);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
      setState(() => _isBusy = false);
    }
  }

  Future<bool> _confirmDelete({dynamic division, bool all = false}) async {
    if (all) {
      final generated = _divisions.where((d) => (d['status'] as String? ?? '') == 'generated').length;
      if (generated == 0) return false;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Desfazer todas as chaves', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Text(
            'Isso remove $generated chave(s) gerada(s). Os resultados das lutas serão perdidos.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar', style: TextStyle(color: Colors.white54))),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade800),
              child: const Text('Desfazer todas', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
      return confirmed == true;
    }

    if (division == null) return false;
    final label = division['divisionLabel'] as String? ?? 'Divisão';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Desfazer chave — $label', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text(
          'A chave desta divisão será removida. Você poderá gerá-la novamente depois.',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade800),
            child: const Text('Desfazer chave', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _deleteBracket({dynamic division, String? divisionKey, bool all = false}) async {
    final confirmed = await _confirmDelete(division: division, all: all);
    if (!confirmed) return;

    setState(() => _isBusy = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('events:deleteBracket', {
        'token': token,
        'eventId': widget.eventId,
        if (all) 'all': true,
        if (!all && divisionKey != null) 'divisionKey': divisionKey,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(all ? 'Chaves removidas.' : 'Chaveamento desfeito.'),
          backgroundColor: Colors.orange.shade900,
        ),
      );
      setState(() => _activeBracket = null);
      await _loadDivisions(selectKey: divisionKey ?? _selectedDivisionKey);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'CHAVEAMENTO',
              style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5),
            ),
            if (!_isLoading && _divisions.isNotEmpty) ...[
              if (_divisions.any((d) => (d['status'] as String? ?? '') == 'generated'))
                TextButton.icon(
                  onPressed: _isBusy ? null : () => _deleteBracket(all: true),
                  icon: Icon(Icons.delete_outline, size: 16, color: Colors.red.shade300),
                  label: Text('Desfazer todas', style: TextStyle(color: Colors.red.shade300, fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              TextButton.icon(
                onPressed: _isBusy ? null : () => _generateBracket(all: true),
                icon: Icon(Icons.auto_awesome, size: 16, color: widget.primary),
                label: Text('Gerar todas', style: TextStyle(color: widget.primary, fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (_isLoading)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(strokeWidth: 2)))
        else if (_error != null)
          _messageCard(_error!, isError: true)
        else if (_divisions.isEmpty)
          _messageCard('Nenhum inscrito confirmado/pago para montar divisões.')
        else ...[
          ..._divisions.map(_buildDivisionTile),
          if (_selectedDivisionKey != null && _activeBracket != null) ...[
            const SizedBox(height: 20),
            _buildBracketView(_activeBracket!),
          ] else if (_selectedDivisionKey != null) ...[
            const SizedBox(height: 20),
            _messageCard('Chave ainda não gerada para esta divisão.'),
          ],
        ],
      ],
    );
  }

  Widget _messageCard(String text, {bool isError = false}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: (isError ? Colors.red : Colors.white).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: (isError ? Colors.red : Colors.white).withValues(alpha: 0.08)),
      ),
      child: Text(text, style: TextStyle(color: isError ? Colors.red.shade200 : Colors.white54, fontSize: 13)),
    );
  }

  Widget _buildDivisionTile(dynamic division) {
    final key = division['divisionKey'] as String? ?? '';
    final label = division['divisionLabel'] as String? ?? key;
    final count = division['athleteCount'] as int? ?? 0;
    final status = division['status'] as String? ?? 'pending';
    final isSelected = _selectedDivisionKey == key;
    final athletes = division['athletes'] as List<dynamic>? ?? [];

    Color badgeColor;
    String badgeLabel;
    switch (status) {
      case 'generated':
        badgeColor = const Color(0xFF66BB6A);
        badgeLabel = 'Gerada';
        break;
      case 'insufficient':
        badgeColor = const Color(0xFFFFC107);
        badgeLabel = '< 2 atletas';
        break;
      default:
        badgeColor = Colors.white38;
        badgeLabel = 'Pendente';
    }

    String athletesSummary = '';
    if (athletes.length == 2) {
      final a = athletes[0] as Map<String, dynamic>;
      final b = athletes[1] as Map<String, dynamic>;
      athletesSummary = '${a['name']} vs ${b['name']}';
    } else if (athletes.isNotEmpty) {
      athletesSummary = athletes
          .take(3)
          .map((a) => (a as Map<String, dynamic>)['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty)
          .join(', ');
      if (athletes.length > 3) athletesSummary += ' +${athletes.length - 3}';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected ? widget.primary.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isSelected ? widget.primary.withValues(alpha: 0.35) : Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            dense: true,
            onTap: () => _loadBracket(key),
            title: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$count atleta${count == 1 ? '' : 's'}', style: const TextStyle(color: Colors.white38, fontSize: 11)),
                if (athletesSummary.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  if (athletes.length == 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          _athleteAvatar(
                            (athletes[0] as Map<String, dynamic>)['name']?.toString() ?? '?',
                            (athletes[0] as Map<String, dynamic>)['photoUrl']?.toString(),
                            size: 28,
                            radius: 14,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text('vs', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
                          ),
                          _athleteAvatar(
                            (athletes[1] as Map<String, dynamic>)['name']?.toString() ?? '?',
                            (athletes[1] as Map<String, dynamic>)['photoUrl']?.toString(),
                            size: 28,
                            radius: 14,
                          ),
                        ],
                      ),
                    ),
                  Text(
                    athletesSummary,
                    style: TextStyle(color: widget.primary.withValues(alpha: 0.9), fontSize: 11, fontWeight: FontWeight.w500),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(badgeLabel, style: TextStyle(color: badgeColor, fontSize: 10, fontWeight: FontWeight.bold)),
                ),
                if (status != 'insufficient') ...[
                  const SizedBox(width: 8),
                  if (status == 'generated')
                    IconButton(
                      onPressed: _isBusy ? null : () => _deleteBracket(division: division, divisionKey: key),
                      icon: Icon(Icons.delete_outline, color: Colors.red.shade300, size: 20),
                      tooltip: 'Desfazer chave',
                    ),
                  IconButton(
                    onPressed: _isBusy ? null : () => _generateBracket(division: division, divisionKey: key),
                    icon: Icon(Icons.emoji_events_outlined, color: widget.primary, size: 20),
                    tooltip: status == 'generated' ? 'Regenerar chave' : 'Gerar chave',
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBracketView(Map<String, dynamic> data) {
    final bracket = data['bracket'] as Map<String, dynamic>? ?? {};
    final rounds = bracket['rounds'] as List<dynamic>? ?? [];
    final label = data['divisionLabel'] as String? ?? '';
    final divisionKey = _selectedDivisionKey;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
            ),
            if (divisionKey != null)
              TextButton.icon(
                onPressed: _isBusy ? null : () {
                  dynamic division;
                  for (final d in _divisions) {
                    if (d['divisionKey'] == divisionKey) {
                      division = d;
                      break;
                    }
                  }
                  _deleteBracket(division: division, divisionKey: divisionKey);
                },
                icon: Icon(Icons.delete_outline, size: 16, color: Colors.red.shade300),
                label: Text('Desfazer chave', style: TextStyle(color: Colors.red.shade300, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: rounds.map((round) => _buildRoundColumn(round, rounds.length)).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildRoundColumn(dynamic round, int totalRounds) {
    final roundIndex = round['roundIndex'] as int? ?? 0;
    final matches = round['matches'] as List<dynamic>? ?? [];
    final title = roundIndex == totalRounds - 1 ? 'Final' : 'Rodada ${roundIndex + 1}';

    return Container(
      width: 220,
      margin: const EdgeInsets.only(right: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(title.toUpperCase(), style: const TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          ),
          ...matches.map((m) => _buildMatchCard(m, roundIndex == totalRounds - 1)),
        ],
      ),
    );
  }

  Widget _buildMatchCard(dynamic match, bool isFinal) {
    final matchId = match['matchId'] as String? ?? '';
    final a = match['competitorA'] as Map<String, dynamic>?;
    final b = match['competitorB'] as Map<String, dynamic>?;
    final winnerId = match['winnerId'] as String?;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          _competitorButton(
            label: a?['name']?.toString() ?? '—',
            photoUrl: a?['photoUrl']?.toString(),
            isWinner: winnerId != null && winnerId == a?['id'],
            isFinal: isFinal,
            enabled: a != null && b != null && !_isBusy,
            onTap: a != null
                ? () {
                    if (winnerId == a['id']) {
                      _setWinner(matchId, null);
                    } else {
                      _setWinner(matchId, a['id'] as String?);
                    }
                  }
                : null,
          ),
          Divider(height: 1, color: Colors.white.withValues(alpha: 0.06)),
          _competitorButton(
            label: b?['name']?.toString() ?? '—',
            photoUrl: b?['photoUrl']?.toString(),
            isWinner: winnerId != null && winnerId == b?['id'],
            isFinal: isFinal,
            enabled: a != null && b != null && !_isBusy,
            onTap: b != null
                ? () {
                    if (winnerId == b['id']) {
                      _setWinner(matchId, null);
                    } else {
                      _setWinner(matchId, b['id'] as String?);
                    }
                  }
                : null,
          ),
          if (winnerId != null)
            InkWell(
              onTap: _isBusy ? null : () => _setWinner(matchId, null),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.08),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
                ),
                child: const Text('Remover vitória', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 10)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _competitorButton({
    required String label,
    String? photoUrl,
    required bool isWinner,
    required bool isFinal,
    required bool enabled,
    VoidCallback? onTap,
  }) {
    return Material(
      color: isWinner ? Colors.green.withValues(alpha: 0.12) : Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              if (label != '—') ...[
                _athleteAvatar(label, photoUrl, size: 32, radius: 16),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isWinner ? Colors.green.shade200 : (enabled ? Colors.white : Colors.white38),
                    fontSize: 12,
                    fontWeight: isWinner ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
              if (isWinner)
                Icon(Icons.emoji_events, size: 14, color: isFinal ? const Color(0xFFFFC107) : Colors.green.shade300),
            ],
          ),
        ),
      ),
    );
  }
}
