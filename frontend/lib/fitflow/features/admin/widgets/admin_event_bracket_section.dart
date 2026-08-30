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

  Future<void> _generateBracket({String? divisionKey, bool all = false}) async {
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
            if (!_isLoading && _divisions.isNotEmpty)
              TextButton.icon(
                onPressed: _isBusy ? null : () => _generateBracket(all: true),
                icon: Icon(Icons.auto_awesome, size: 16, color: widget.primary),
                label: Text('Gerar todas', style: TextStyle(color: widget.primary, fontSize: 12, fontWeight: FontWeight.bold)),
              ),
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

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected ? widget.primary.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isSelected ? widget.primary.withValues(alpha: 0.35) : Colors.white.withValues(alpha: 0.06)),
      ),
      child: ListTile(
        dense: true,
        onTap: () => _loadBracket(key),
        title: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
        subtitle: Text('$count atleta${count == 1 ? '' : 's'}', style: const TextStyle(color: Colors.white38, fontSize: 11)),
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
              IconButton(
                onPressed: _isBusy ? null : () => _generateBracket(divisionKey: key),
                icon: Icon(Icons.emoji_events_outlined, color: widget.primary, size: 20),
                tooltip: 'Gerar chave',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBracketView(Map<String, dynamic> data) {
    final bracket = data['bracket'] as Map<String, dynamic>? ?? {};
    final rounds = bracket['rounds'] as List<dynamic>? ?? [];
    final label = data['divisionLabel'] as String? ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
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
            isWinner: winnerId != null && winnerId == a?['id'],
            isFinal: isFinal,
            enabled: a != null && b != null && !_isBusy,
            onTap: a != null ? () => _setWinner(matchId, a['id'] as String?) : null,
          ),
          Divider(height: 1, color: Colors.white.withValues(alpha: 0.06)),
          _competitorButton(
            label: b?['name']?.toString() ?? '—',
            isWinner: winnerId != null && winnerId == b?['id'],
            isFinal: isFinal,
            enabled: a != null && b != null && !_isBusy,
            onTap: b != null ? () => _setWinner(matchId, b['id'] as String?) : null,
          ),
          if (winnerId != null)
            InkWell(
              onTap: _isBusy ? null : () => _setWinner(matchId, null),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.08),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
                ),
                child: const Text('Limpar resultado', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 10)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _competitorButton({
    required String label,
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
