import 'package:flutter/material.dart';

/// Classic single-elimination bracket tree: seed numbers on the first round,
/// boxes connected round-to-round by elbow lines, winner highlighted, champion
/// called out at the end — mirrors a printed tournament bracket sheet.
class BracketTreeView extends StatelessWidget {
  final List<dynamic> rounds;
  final List<Map<String, dynamic>> athletes;
  final List<Map<String, dynamic>>? allAthletes;
  final String? currentDivisionKey;
  final Map<String, List<Map<String, String>>>? athleteAssignedDivisions;
  final Color primary;
  final bool isBusy;
  final void Function(String matchId, String slot, String? registrationId) onSetCompetitor;
  final void Function(String matchId, String? winnerId) onSetWinner;
  final Widget Function(String name, String? photoUrl, {double size, double radius}) avatarBuilder;
  final String? highlightQuery;

  const BracketTreeView({
    super.key,
    required this.rounds,
    required this.athletes,
    this.allAthletes,
    this.currentDivisionKey,
    this.athleteAssignedDivisions,
    required this.primary,
    required this.isBusy,
    required this.onSetCompetitor,
    required this.onSetWinner,
    required this.avatarBuilder,
    this.highlightQuery,
  });

  static const double _boxHeight = 84;
  static const double _boxGap = 18;
  static const double _roundWidth = 260;
  static const double _connectorWidth = 32;
  static const double _championWidth = 180;

  @override
  Widget build(BuildContext context) {
    if (rounds.isEmpty) return const SizedBox.shrink();
    final round0 = rounds[0]['matches'] as List<dynamic>? ?? [];
    final n0 = round0.length;
    if (n0 == 0) return const SizedBox.shrink();

    final centers = <List<double>>[
      List.generate(n0, (i) => i * (_boxHeight + _boxGap) + _boxHeight / 2),
    ];
    for (var r = 1; r < rounds.length; r++) {
      final prev = centers[r - 1];
      final count = (rounds[r]['matches'] as List<dynamic>? ?? []).length;
      centers.add(List.generate(count, (i) => (prev[2 * i] + prev[2 * i + 1]) / 2));
    }

    final totalHeight = n0 * (_boxHeight + _boxGap) - _boxGap;
    final totalWidth = rounds.length * _roundWidth +
        rounds.length * _connectorWidth +
        _championWidth;

    final finalMatch = (rounds.last['matches'] as List<dynamic>? ?? []).isNotEmpty
        ? (rounds.last['matches'] as List<dynamic>)[0] as Map<String, dynamic>
        : null;
    final championId = finalMatch?['winnerId'] as String?;
    Map<String, dynamic>? champion;
    if (championId != null) {
      final a = finalMatch?['competitorA'] as Map<String, dynamic>?;
      final b = finalMatch?['competitorB'] as Map<String, dynamic>?;
      if (a?['id'] == championId) champion = a;
      if (b?['id'] == championId) champion = b;
    }

    final assignedAthleteIds = <String>{};
    if (rounds.isNotEmpty) {
      final round0 = rounds[0]['matches'] as List<dynamic>? ?? [];
      for (final m in round0) {
        if (m is Map<String, dynamic>) {
          final aId = (m['competitorA'] as Map<String, dynamic>?)?['id'] as String?;
          final bId = (m['competitorB'] as Map<String, dynamic>?)?['id'] as String?;
          if (aId != null && aId.isNotEmpty) assignedAthleteIds.add(aId);
          if (bId != null && bId.isNotEmpty) assignedAthleteIds.add(bId);
        }
      }
    }

    return SizedBox(
      width: totalWidth,
      height: totalHeight < _boxHeight ? _boxHeight : totalHeight,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _BracketLinesPainter(
                centers: centers,
                roundWidth: _roundWidth,
                connectorWidth: _connectorWidth,
                color: Colors.white.withValues(alpha: 0.18),
              ),
            ),
          ),
          for (var r = 0; r < rounds.length; r++)
            ..._matchesFor(r).asMap().entries.map((entry) {
              final i = entry.key;
              final match = entry.value;
              final left = r * (_roundWidth + _connectorWidth);
              final top = centers[r][i] - _boxHeight / 2;
              return Positioned(
                left: left,
                top: top,
                width: _roundWidth,
                height: _boxHeight,
                child: r == 0
                    ? _Round0MatchBox(
                        match: match,
                        seedA: i * 2 + 1,
                        seedB: i * 2 + 2,
                        athletes: athletes,
                        allAthletes: allAthletes,
                        currentDivisionKey: currentDivisionKey,
                        athleteAssignedDivisions: athleteAssignedDivisions,
                        assignedAthleteIds: assignedAthleteIds,
                        primary: primary,
                        isBusy: isBusy,
                        avatarBuilder: avatarBuilder,
                        onSetCompetitor: onSetCompetitor,
                        onSetWinner: onSetWinner,
                        highlightQuery: highlightQuery,
                      )
                    : _MatchBox(
                        match: match,
                        primary: primary,
                        isBusy: isBusy,
                        isFinal: r == rounds.length - 1,
                        avatarBuilder: avatarBuilder,
                        onSetWinner: onSetWinner,
                        highlightQuery: highlightQuery,
                      ),
              );
            }),
          Positioned(
            left: rounds.length * (_roundWidth + _connectorWidth),
            top: centers.last[0] - _boxHeight / 2,
            width: _championWidth,
            height: _boxHeight,
            child: _ChampionBox(
              champion: champion,
              primary: primary,
              avatarBuilder: avatarBuilder,
              highlightQuery: highlightQuery,
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _matchesFor(int roundIndex) {
    final matches = rounds[roundIndex]['matches'] as List<dynamic>? ?? [];
    return matches.map((m) => m as Map<String, dynamic>).toList();
  }
}

class _BracketLinesPainter extends CustomPainter {
  final List<List<double>> centers;
  final double roundWidth;
  final double connectorWidth;
  final Color color;

  _BracketLinesPainter({
    required this.centers,
    required this.roundWidth,
    required this.connectorWidth,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    for (var r = 0; r < centers.length - 1; r++) {
      final x1 = r * (roundWidth + connectorWidth) + roundWidth;
      final xMid = x1 + connectorWidth / 2;
      final x2 = (r + 1) * (roundWidth + connectorWidth);
      final thisRound = centers[r];
      final nextRound = centers[r + 1];

      for (var i = 0; i < thisRound.length; i++) {
        final y = thisRound[i];
        canvas.drawLine(Offset(x1, y), Offset(xMid, y), paint);
      }
      for (var k = 0; k < nextRound.length; k++) {
        final yA = thisRound[2 * k];
        final yB = thisRound[2 * k + 1];
        canvas.drawLine(Offset(xMid, yA), Offset(xMid, yB), paint);
        final yNext = nextRound[k];
        canvas.drawLine(Offset(xMid, yNext), Offset(x2, yNext), paint);
      }
    }

    if (centers.isNotEmpty) {
      final last = centers.last;
      final xStart = (centers.length - 1) * (roundWidth + connectorWidth) + roundWidth;
      final xEnd = xStart + connectorWidth;
      for (final y in last) {
        canvas.drawLine(Offset(xStart, y), Offset(xEnd, y), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BracketLinesPainter oldDelegate) {
    return oldDelegate.centers != centers || oldDelegate.color != color;
  }
}

class _SeedBadge extends StatelessWidget {
  final int seed;
  final Color primary;
  const _SeedBadge({required this.seed, required this.primary});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        seed.toString().padLeft(2, '0'),
        style: TextStyle(color: primary, fontSize: 9, fontWeight: FontWeight.bold),
      ),
    );
  }
}

bool _isAthletePaid(Map<String, dynamic>? data) {
  if (data == null) return true;
  if (data['isPaid'] == false) return false;
  if (data['isPaid'] == true) return true;
  final st = (data['paymentStatus'] ?? data['payment_status'] ?? '').toString().toLowerCase();
  if (st == 'pending' || st == 'pendente') return false;
  if (st == 'paid' || st == 'pago') return true;
  return true;
}

bool _isAthleteCancelled(Map<String, dynamic>? data) {
  if (data == null) return false;
  final status = (data['status'] ?? data['reg_status'] ?? '').toString().toLowerCase().trim();
  final payStatus = (data['paymentStatus'] ?? data['payment_status'] ?? '').toString().toLowerCase().trim();
  if (['cancelled', 'canceled', 'cancelado', 'cancelada', 'waitlist'].contains(status)) {
    return true;
  }
  if (['cancelled', 'canceled', 'cancelado', 'cancelada'].contains(payStatus) &&
      data['isPaid'] != true &&
      !['paid', 'confirmed', 'checked_in'].contains(status)) {
    return true;
  }
  return false;
}

Set<String> _extractAllowedModalityBuckets(String? rawModality) {
  final str = (rawModality ?? '').toUpperCase().trim();
  if (str.isEmpty) return {'GI'};
  final parts = str
      .split(RegExp(r'[\+,\/&]|(?:\s+E\s+)'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty);
  final buckets = <String>{};
  for (final part in parts) {
    if (part.contains('ABSOLUTO')) {
      buckets.add('ABSOLUTO');
    } else if (part.contains('NO-GI') || part.contains('NOGI') || part == 'NO GI') {
      buckets.add('NO-GI');
    } else {
      buckets.add('GI');
    }
  }
  return buckets.isEmpty ? {'GI'} : buckets;
}

String _resolveDivisionModalityBucket(String? divisionKeyOrLabel) {
  final raw = (divisionKeyOrLabel ?? '').toUpperCase().trim();
  final firstPart = raw.split('|').first.trim();
  if (firstPart.contains('ABSOLUTO') || raw.contains('ABSOLUTO')) return 'ABSOLUTO';
  if (firstPart.contains('NO-GI') || firstPart.contains('NOGI') || raw.startsWith('NO-GI')) return 'NO-GI';
  return 'GI';
}

class _Round0MatchBox extends StatelessWidget {
  final Map<String, dynamic> match;
  final int seedA;
  final int seedB;
  final List<Map<String, dynamic>> athletes;
  final List<Map<String, dynamic>>? allAthletes;
  final String? currentDivisionKey;
  final Map<String, List<Map<String, String>>>? athleteAssignedDivisions;
  final Set<String> assignedAthleteIds;
  final Color primary;
  final bool isBusy;
  final Widget Function(String name, String? photoUrl, {double size, double radius}) avatarBuilder;
  final void Function(String matchId, String slot, String? registrationId) onSetCompetitor;
  final void Function(String matchId, String? winnerId) onSetWinner;
  final String? highlightQuery;

  const _Round0MatchBox({
    required this.match,
    required this.seedA,
    required this.seedB,
    required this.athletes,
    this.allAthletes,
    this.currentDivisionKey,
    this.athleteAssignedDivisions,
    required this.assignedAthleteIds,
    required this.primary,
    required this.isBusy,
    required this.avatarBuilder,
    required this.onSetCompetitor,
    required this.onSetWinner,
    this.highlightQuery,
  });

  String? _getBracketLockReason(Map<String, dynamic> ath, String? selectedId) {
    final regId = ath['registrationId'] as String?;
    if (regId == null || regId == selectedId) return null;

    final rawMod = (ath['modality'] ?? '').toString().trim();
    final modLabel = rawMod.isEmpty ? 'GI' : rawMod;
    final allowedBuckets = _extractAllowedModalityBuckets(rawMod);
    final maxBrackets = allowedBuckets.length;
    final targetBucket = _resolveDivisionModalityBucket(currentDivisionKey);

    if (!allowedBuckets.contains(targetBucket)) {
      return 'Inscrito apenas em $modLabel (esta chave é $targetBucket)';
    }

    final assignedList = athleteAssignedDivisions?[regId] ?? const [];
    final otherDivs = assignedList
        .where((d) => (d['divisionKey'] ?? '') != (currentDivisionKey ?? ''))
        .toList();

    for (final d in otherDivs) {
      if (d['bucket'] == targetBucket) {
        return 'Já chaveado em $targetBucket: ${d['divisionLabel']}';
      }
    }

    if (otherDivs.length >= maxBrackets) {
      final labels = otherDivs.map((d) => d['divisionLabel'] ?? '').join(' / ');
      return 'Limite atingido (${otherDivs.length}/$maxBrackets • $modLabel): $labels';
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final matchId = match['matchId'] as String? ?? '';
    final rawA = match['competitorA'] as Map<String, dynamic>?;
    final rawB = match['competitorB'] as Map<String, dynamic>?;
    final a = _isAthleteCancelled(rawA) ? null : rawA;
    final b = _isAthleteCancelled(rawB) ? null : rawB;
    final winnerId = match['winnerId'] as String?;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          Expanded(
            child: _slotRow(
              context: context,
              seed: seedA,
              slot: 'A',
              matchId: matchId,
              competitor: a,
              opponent: b,
              isWinner: winnerId != null && winnerId == a?['id'],
              canMarkWinner: (winnerId != null && winnerId == a?['id']) || a != null,
            ),
          ),
          Divider(height: 1, color: Colors.white.withValues(alpha: 0.06)),
          Expanded(
            child: _slotRow(
              context: context,
              seed: seedB,
              slot: 'B',
              matchId: matchId,
              competitor: b,
              opponent: a,
              isWinner: winnerId != null && winnerId == b?['id'],
              canMarkWinner: (winnerId != null && winnerId == b?['id']) || b != null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _slotRow({
    required BuildContext context,
    required int seed,
    required String slot,
    required String matchId,
    required Map<String, dynamic>? competitor,
    required Map<String, dynamic>? opponent,
    required bool isWinner,
    required bool canMarkWinner,
  }) {
    final selectedId = competitor?['id'] as String?;
    final rawName = competitor?['name']?.toString();
    final gender = (competitor?['gender'] ?? '').toString().trim().toLowerCase();
    String? nameWithTag = rawName;
    if (rawName != null && rawName.isNotEmpty) {
      if (gender.isNotEmpty) {
        nameWithTag = '$rawName ${gender.contains('fem') ? '[F]' : '[M]'}';
      } else {
        Map<dynamic, dynamic>? found;
        for (final a in athletes) {
          if (a['registrationId']?.toString() == selectedId || a['id']?.toString() == selectedId) {
            found = a;
            break;
          }
        }
        final foundGender = (found?['gender'] ?? '').toString().trim().toLowerCase();
        if (foundGender.isNotEmpty) {
          nameWithTag = '$rawName ${foundGender.contains('fem') ? '[F]' : '[M]'}';
        }
      }
    }
    final name = nameWithTag;
    final opponentId = opponent?['id'] as String?;
    final opponentGender = (opponent?['gender'] ?? '').toString().trim().toLowerCase();
    final query = highlightQuery?.trim().toLowerCase() ?? '';
    final isHighlighted = query.isNotEmpty && name != null && name.toLowerCase().contains(query);
    final isCompetitorPaid = _isAthletePaid(competitor);

    // Atletas da mesma divisão vs bloqueados por regra de modalidade/limite de chaves
    final sameDivisionIds = athletes.map((a) => a['registrationId'] as String?).toSet();
    final lockReasons = <String, String>{};
    final lockedById = <String, Map<String, dynamic>>{};

    bool isBasicCandidate(Map<String, dynamic> ath) {
      if (_isAthleteCancelled(ath)) return false;
      final regId = ath['registrationId'] as String?;
      if (regId == null) return false;
      if (regId == selectedId) return true; // Atleta atual do slot
      if (assignedAthleteIds.contains(regId)) return false; // Já selecionado em outro slot desta chave
      if (regId == opponentId) return false; // Não pode contra si mesmo

      if (opponentGender.isNotEmpty) {
        final athGender = (ath['gender'] ?? '').toString().trim().toLowerCase();
        if (athGender.isNotEmpty) {
          final isOppFem = opponentGender.contains('fem');
          final isAthFem = athGender.contains('fem');
          if (isOppFem != isAthFem) return false;
        }
      }
      return true;
    }

    final availableSameDivision = <Map<String, dynamic>>[];
    for (final ath in athletes) {
      if (!isBasicCandidate(ath)) continue;
      final regId = ath['registrationId'] as String;
      final reason = _getBracketLockReason(ath, selectedId);
      if (reason != null) {
        lockReasons[regId] = reason;
        lockedById[regId] = ath;
      } else {
        availableSameDivision.add(ath);
      }
    }

    // Atletas de outras divisões/faixas (para casar lutas)
    final otherAthletes = <Map<String, dynamic>>[];
    for (final ath in (allAthletes ?? const <Map<String, dynamic>>[])) {
      final regId = ath['registrationId'] as String?;
      if (regId == null || sameDivisionIds.contains(regId)) continue;
      if (!isBasicCandidate(ath)) continue;
      final reason = _getBracketLockReason(ath, selectedId);
      if (reason != null) {
        lockReasons[regId] = reason;
        lockedById[regId] = ath;
      } else {
        otherAthletes.add(ath);
      }
    }
    final lockedAthletes = lockedById.values.toList();

    return Container(
      decoration: BoxDecoration(
        color: isWinner
            ? Colors.green.withValues(alpha: 0.12)
            : (isHighlighted ? primary.withValues(alpha: 0.22) : Colors.transparent),
        borderRadius: BorderRadius.circular(6),
        border: isHighlighted ? Border.all(color: primary, width: 1.5) : null,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Row(
        children: [
          _SeedBadge(seed: seed, primary: primary),
          const SizedBox(width: 6),
          if (name != null && name.isNotEmpty) ...[
            avatarBuilder(name, competitor?['photoUrl']?.toString(), size: 26, radius: 6),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: InkWell(
              onTap: isBusy
                  ? null
                  : () {
                      _showAthleteSearchPickerSheet(
                        context: context,
                        slotLabel: 'Slot ${seed.toString().padLeft(2, '0')} (Luta $matchId)',
                        currentSelectedId: selectedId,
                        availableSameDivision: availableSameDivision,
                        otherAthletes: otherAthletes,
                        lockedAthletes: lockedAthletes,
                        lockReasons: lockReasons,
                        athleteAssignedDivisions: athleteAssignedDivisions,
                        primary: primary,
                        avatarBuilder: avatarBuilder,
                        onSelect: (chosenId) => onSetCompetitor(matchId, slot, chosenId),
                      );
                    },
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name != null && name.isNotEmpty ? name : '— vazio (clique p/ buscar) —',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: name != null && name.isNotEmpty
                                  ? (isWinner
                                      ? Colors.green.shade200
                                      : (isHighlighted ? primary : Colors.white))
                                  : Colors.white38,
                              fontSize: 10.5,
                              fontWeight: (isWinner || isHighlighted || (name != null && name.isNotEmpty))
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          if (competitor != null && !isCompetitorPaid) ...[
                            const SizedBox(height: 1),
                            Tooltip(
                              message: 'Atleta com pagamento pendente',
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFBBF24).withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(3),
                                  border: Border.all(color: const Color(0xFFFBBF24), width: 0.8),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.warning_amber_rounded, size: 8, color: Color(0xFFFBBF24)),
                                    SizedBox(width: 2),
                                    Flexible(
                                      child: Text(
                                        'FALTA PAGAR',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: Color(0xFFFBBF24), fontSize: 6.5, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      Icons.search,
                      size: 13,
                      color: isBusy ? Colors.white24 : primary.withValues(alpha: 0.8),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (selectedId != null)
            IconButton(
              icon: const Icon(Icons.close, size: 13, color: Colors.white38),
              tooltip: 'Desocupar vaga (deixar vazio)',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              onPressed: isBusy ? null : () => onSetCompetitor(matchId, slot, null),
            ),
          if (isHighlighted)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Icon(Icons.person_pin_circle, size: 15, color: primary),
            ),
          IconButton(
            onPressed: canMarkWinner && !isBusy
                ? () => onSetWinner(matchId, isWinner ? null : selectedId)
                : null,
            icon: Icon(
              isWinner ? Icons.emoji_events : Icons.emoji_events_outlined,
              size: 14,
              color: isWinner ? Colors.green.shade300 : Colors.white24,
            ),
            tooltip: isWinner ? 'Remover vitória' : 'Marcar vencedor',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
          ),
        ],
      ),
    );
  }
}

class _MatchBox extends StatelessWidget {
  final Map<String, dynamic> match;
  final Color primary;
  final bool isBusy;
  final bool isFinal;
  final Widget Function(String name, String? photoUrl, {double size, double radius}) avatarBuilder;
  final void Function(String matchId, String? winnerId) onSetWinner;
  final String? highlightQuery;

  const _MatchBox({
    required this.match,
    required this.primary,
    required this.isBusy,
    required this.isFinal,
    required this.avatarBuilder,
    required this.onSetWinner,
    this.highlightQuery,
  });

  @override
  Widget build(BuildContext context) {
    final matchId = match['matchId'] as String? ?? '';
    final rawA = match['competitorA'] as Map<String, dynamic>?;
    final rawB = match['competitorB'] as Map<String, dynamic>?;
    final a = _isAthleteCancelled(rawA) ? null : rawA;
    final b = _isAthleteCancelled(rawB) ? null : rawB;
    final winnerId = match['winnerId'] as String?;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isFinal ? const Color(0xFFFFC107).withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: _row(matchId: matchId, competitor: a, isWinner: winnerId != null && winnerId == a?['id'], canMark: (winnerId != null && winnerId == a?['id']) || a != null),
          ),
          Divider(height: 1, color: Colors.white.withValues(alpha: 0.06)),
          Expanded(
            child: _row(matchId: matchId, competitor: b, isWinner: winnerId != null && winnerId == b?['id'], canMark: (winnerId != null && winnerId == b?['id']) || b != null),
          ),
        ],
      ),
    );
  }

  Widget _row({
    required String matchId,
    required Map<String, dynamic>? competitor,
    required bool isWinner,
    required bool canMark,
  }) {
    final name = competitor?['name']?.toString() ?? '—';
    final id = competitor?['id'] as String?;
    final query = highlightQuery?.trim().toLowerCase() ?? '';
    final isHighlighted = query.isNotEmpty && name != '—' && name.toLowerCase().contains(query);
    final isCompetitorPaid = _isAthletePaid(competitor);

    return Material(
      color: isWinner
          ? Colors.green.withValues(alpha: 0.12)
          : (isHighlighted ? primary.withValues(alpha: 0.22) : Colors.transparent),
      shape: isHighlighted
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: BorderSide(color: primary, width: 1.5),
            )
          : null,
      child: InkWell(
        onTap: canMark && !isBusy
            ? () => onSetWinner(matchId, isWinner ? null : id)
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              if (name != '—') ...[
                avatarBuilder(name, competitor?['photoUrl']?.toString(), size: 34, radius: 9),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isWinner
                        ? Colors.green.shade200
                        : (isHighlighted ? primary : (canMark ? Colors.white : Colors.white38)),
                    fontSize: 11,
                    fontWeight: (isWinner || isHighlighted) ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
              if (competitor != null && !isCompetitorPaid)
                Tooltip(
                  message: 'Atleta com pagamento pendente',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                    margin: const EdgeInsets.only(right: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBBF24).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFFFBBF24), width: 1),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.warning_amber_rounded, size: 10, color: Color(0xFFFBBF24)),
                        SizedBox(width: 2),
                        Text(
                          'FALTA PAGAR',
                          style: TextStyle(color: Color(0xFFFBBF24), fontSize: 7.5, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              if (isHighlighted)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(Icons.person_pin_circle, size: 14, color: primary),
                ),
              if (isWinner)
                Icon(Icons.emoji_events, size: 13, color: isFinal ? const Color(0xFFFFC107) : Colors.green.shade300),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChampionBox extends StatelessWidget {
  final Map<String, dynamic>? champion;
  final Color primary;
  final Widget Function(String name, String? photoUrl, {double size, double radius}) avatarBuilder;
  final String? highlightQuery;

  const _ChampionBox({
    required this.champion,
    required this.primary,
    required this.avatarBuilder,
    this.highlightQuery,
  });

  @override
  Widget build(BuildContext context) {
    if (champion == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.centerLeft,
        child: Text('Aguardando final', style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 10)),
      );
    }
    final name = champion!['name']?.toString() ?? 'Campeão';
    final query = highlightQuery?.trim().toLowerCase() ?? '';
    final isHighlighted = query.isNotEmpty && name.toLowerCase().contains(query);
    final isChampionPaid = _isAthletePaid(champion);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isHighlighted
            ? primary.withValues(alpha: 0.25)
            : const Color(0xFFFFC107).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isHighlighted ? primary : const Color(0xFFFFC107).withValues(alpha: 0.4),
          width: isHighlighted ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: [
          avatarBuilder(name, champion!['photoUrl']?.toString(), size: 40, radius: 10),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('CAMPEÃO', style: TextStyle(color: Color(0xFFFFC107), fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 1)),
                    if (!isChampionPaid) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBBF24).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const Text('FALTA PAGAR', style: TextStyle(color: Color(0xFFFBBF24), fontSize: 7, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ],
                ),
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          if (isHighlighted)
            Icon(Icons.person_pin_circle, size: 16, color: primary),
        ],
      ),
    );
  }
}

void _showAthleteSearchPickerSheet({
  required BuildContext context,
  required String slotLabel,
  required String? currentSelectedId,
  required List<Map<String, dynamic>> availableSameDivision,
  required List<Map<String, dynamic>> otherAthletes,
  required List<Map<String, dynamic>> lockedAthletes,
  required Map<String, String> lockReasons,
  required Map<String, List<Map<String, String>>>? athleteAssignedDivisions,
  required Color primary,
  required Widget Function(String name, String? photoUrl, {double size, double radius}) avatarBuilder,
  required void Function(String? registrationId) onSelect,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF12141A),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) {
      return _AthleteSearchPickerSheet(
        slotLabel: slotLabel,
        currentSelectedId: currentSelectedId,
        availableSameDivision: availableSameDivision,
        otherAthletes: otherAthletes,
        lockedAthletes: lockedAthletes,
        lockReasons: lockReasons,
        athleteAssignedDivisions: athleteAssignedDivisions,
        primary: primary,
        avatarBuilder: avatarBuilder,
        onSelect: onSelect,
      );
    },
  );
}

class _AthleteSearchPickerSheet extends StatefulWidget {
  final String slotLabel;
  final String? currentSelectedId;
  final List<Map<String, dynamic>> availableSameDivision;
  final List<Map<String, dynamic>> otherAthletes;
  final List<Map<String, dynamic>> lockedAthletes;
  final Map<String, String> lockReasons;
  final Map<String, List<Map<String, String>>>? athleteAssignedDivisions;
  final Color primary;
  final Widget Function(String name, String? photoUrl, {double size, double radius}) avatarBuilder;
  final void Function(String? registrationId) onSelect;

  const _AthleteSearchPickerSheet({
    required this.slotLabel,
    required this.currentSelectedId,
    required this.availableSameDivision,
    required this.otherAthletes,
    required this.lockedAthletes,
    required this.lockReasons,
    required this.athleteAssignedDivisions,
    required this.primary,
    required this.avatarBuilder,
    required this.onSelect,
  });

  @override
  State<_AthleteSearchPickerSheet> createState() => _AthleteSearchPickerSheetState();
}

class _AthleteSearchPickerSheetState extends State<_AthleteSearchPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matches(Map<String, dynamic> a, String q) {
    if (q.isEmpty) return true;
    final name = (a['name'] ?? '').toString().toLowerCase();
    final belt = (a['belt'] ?? '').toString().toLowerCase();
    final academy = (a['academy'] ?? '').toString().toLowerCase();
    final weight = (a['weight'] ?? '').toString().toLowerCase();
    final modality = (a['modality'] ?? '').toString().toLowerCase();
    return name.contains(q) || belt.contains(q) || academy.contains(q) || weight.contains(q) || modality.contains(q);
  }

  Color _getBeltColor(String belt) {
    final b = belt.toLowerCase().trim();
    if (b.contains('branca')) return Colors.white;
    if (b.contains('cinza')) return Colors.blueGrey.shade300;
    if (b.contains('amarela')) return Colors.amber;
    if (b.contains('laranja')) return Colors.orange;
    if (b.contains('verde')) return Colors.green;
    if (b.contains('azul')) return Colors.blue.shade400;
    if (b.contains('roxa')) return Colors.purpleAccent;
    if (b.contains('marrom')) return Colors.brown.shade400;
    if (b.contains('preta')) return Colors.grey.shade900;
    return Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filteredSame = widget.availableSameDivision.where((a) => _matches(a, q)).toList();
    final filteredOther = widget.otherAthletes.where((a) => _matches(a, q)).toList();
    final filteredLocked = widget.lockedAthletes.where((a) => _matches(a, q)).toList();
    final totalCount = filteredSame.length + filteredOther.length + filteredLocked.length;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        maxWidth: 640,
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 8, bottom: 6),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Selecionar Atleta — ${widget.slotLabel}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Regra ativa: 1 chave por modalidade inscrita (GI = 1 chave • GI + NO-GI = 2 chaves)',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white54, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Fechar',
                ),
              ],
            ),
          ),

          // Campo de busca
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              autofocus: true,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF1E222D),
                prefixIcon: Icon(Icons.search, color: widget.primary, size: 18),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.white54, size: 16),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                hintText: 'Buscar atleta por nome, faixa, academia...',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: widget.primary, width: 1.5),
                ),
              ),
              onChanged: (val) => setState(() => _query = val),
            ),
          ),

          const SizedBox(height: 10),

          // Opção de desocupar / deixar vazio
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: InkWell(
              onTap: () {
                widget.onSelect(null);
                Navigator.of(context).pop();
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(Icons.person_off_outlined, color: Colors.white54, size: 16),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        '— Deixar esta vaga vazia (remover atleta) —',
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    ),
                    if (widget.currentSelectedId == null)
                      Icon(Icons.check_circle, color: widget.primary, size: 16),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Lista de Atletas
          Expanded(
            child: totalCount == 0
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.search_off, size: 40, color: Colors.white.withValues(alpha: 0.2)),
                          const SizedBox(height: 10),
                          Text(
                            _query.isEmpty
                                ? 'Nenhum atleta disponível para esta chave.'
                                : 'Nenhum atleta encontrado para "$_query".',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    children: [
                      // Seção 1: Mesma divisão
                      if (filteredSame.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.2), width: 0.6),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                '🥋 MESMA FAIXA / DIVISÃO (DISPONÍVEIS)',
                                style: TextStyle(
                                  color: Color(0xFFF59E0B),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              Text(
                                '${filteredSame.length} atleta(s)',
                                style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 9.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...filteredSame.map((a) => _buildAthleteItem(a, isSame: true)),
                        const SizedBox(height: 14),
                      ],

                      // Seção 2: Outras divisões/faixas
                      if (filteredOther.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF38BDF8).withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.2), width: 0.6),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                '⚡ OUTRAS FAIXAS / CHAVES (DISPONÍVEIS P/ FECHAR LUTA)',
                                style: TextStyle(
                                  color: Color(0xFF38BDF8),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              Text(
                                '${filteredOther.length} atleta(s)',
                                style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 9.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...filteredOther.map((a) => _buildAthleteItem(a, isSame: false)),
                        const SizedBox(height: 14),
                      ],

                      // Seção 3: Bloqueados por limite de chaveamento / modalidade
                      if (filteredLocked.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.25), width: 0.6),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                '🔒 JÁ CHAVEADOS / LIMITE DE MODALIDADE ATINGIDO',
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              Text(
                                '${filteredLocked.length} bloqueado(s)',
                                style: const TextStyle(color: Colors.redAccent, fontSize: 9.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...filteredLocked.map(
                          (a) => _buildAthleteItem(
                            a,
                            isSame: false,
                            lockReason: widget.lockReasons[a['registrationId']?.toString() ?? ''],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildAthleteItem(Map<String, dynamic> a, {required bool isSame, String? lockReason}) {
    final regId = a['registrationId'] as String?;
    final name = (a['name'] ?? 'Atleta').toString();
    final photoUrl = a['photoUrl']?.toString();
    final academy = (a['academy'] ?? '').toString().trim();
    final belt = (a['belt'] ?? '').toString().trim();
    final weight = (a['weight'] ?? '').toString().trim();
    final rawModality = (a['modality'] ?? '').toString().trim();
    final modalityLabel = rawModality.isEmpty ? 'GI' : rawModality;
    final allowedCount = _extractAllowedModalityBuckets(rawModality).length;
    final currentAssignedCount = (widget.athleteAssignedDivisions?[regId ?? ''] ?? const []).length;
    final gender = (a['gender'] ?? '').toString().trim().toLowerCase();
    final genderTag = gender.isNotEmpty ? (gender.contains('fem') ? 'Feminino' : 'Masculino') : '';
    final isSelected = widget.currentSelectedId == regId;
    final isLocked = lockReason != null && lockReason.isNotEmpty;
    final isPaid = _isAthletePaid(a);
    final beltColor = _getBeltColor(belt);

    return Opacity(
      opacity: isLocked ? 0.58 : 1.0,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? widget.primary.withValues(alpha: 0.14)
              : const Color(0xFF161922),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? widget.primary
                : (isLocked ? Colors.redAccent.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.08)),
            width: isSelected ? 1.5 : 0.8,
          ),
        ),
        child: InkWell(
          onTap: () {
            if (isLocked) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('🔒 $name: $lockReason. Remova da outra chave se quiser movê-lo.'),
                  backgroundColor: Colors.red.shade900,
                ),
              );
              return;
            }
            widget.onSelect(regId);
            Navigator.of(context).pop();
          },
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                widget.avatarBuilder(name, photoUrl, size: 36, radius: 8),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isSelected ? widget.primary : Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4), width: 0.6),
                            ),
                            child: Text(
                              '$modalityLabel ($currentAssignedCount/$allowedCount)',
                              style: const TextStyle(
                                color: Color(0xFF34D399),
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (genderTag.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: genderTag == 'Feminino' ? Colors.pink.withValues(alpha: 0.15) : Colors.blue.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                genderTag == 'Feminino' ? '♀ Fem' : '♂ Masc',
                                style: TextStyle(
                                  color: genderTag == 'Feminino' ? Colors.pink.shade300 : Colors.blue.shade300,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (belt.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: Colors.black45,
                                borderRadius: BorderRadius.circular(3),
                                border: Border.all(color: beltColor, width: 0.8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(color: beltColor, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    belt,
                                    style: TextStyle(color: beltColor, fontSize: 8.5, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (weight.isNotEmpty) ...[
                            Text(
                              weight,
                              style: const TextStyle(color: Colors.white70, fontSize: 9.5),
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (academy.isNotEmpty) ...[
                            Expanded(
                              child: Text(
                                academy,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 9.5),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (isLocked) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.lock_outline, size: 10, color: Colors.redAccent),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  lockReason,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.redAccent, fontSize: 8.5, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else if (!isPaid) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFBBF24).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.warning_amber_rounded, size: 10, color: Color(0xFFFBBF24)),
                              SizedBox(width: 3),
                              Text(
                                'PAGAMENTO PENDENTE',
                                style: TextStyle(color: Color(0xFFFBBF24), fontSize: 8, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isSelected)
                  Icon(Icons.check_circle, color: widget.primary, size: 20)
                else if (isLocked)
                  const Icon(Icons.lock_outline, color: Colors.redAccent, size: 18)
                else
                  Icon(Icons.add_circle_outline, color: Colors.white.withValues(alpha: 0.3), size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
