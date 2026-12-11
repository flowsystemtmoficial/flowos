import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher_string.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/widgets/pdf_preview_page.dart';
import '../../public/bjj_scoreboard_telao_page.dart';
import '../utils/event_bracket_pdf_export.dart';
import 'bracket_tree_view.dart';

class AdminEventBracketSection extends ConsumerStatefulWidget {
  final String eventId;
  final Color primary;
  final String? eventTitle;

  const AdminEventBracketSection({
    super.key,
    required this.eventId,
    required this.primary,
    this.eventTitle,
  });

  @override
  ConsumerState<AdminEventBracketSection> createState() => _AdminEventBracketSectionState();
}

class _AdminEventBracketSectionState extends ConsumerState<AdminEventBracketSection> {
  bool _isLoading = true;
  bool _isBusy = false;
  bool _isExportingAll = false;
  String? _error;
  List<dynamic> _divisions = [];
  final Map<String, Map<String, dynamic>?> _brackets = {};
  final Map<String, GlobalKey> _repaintKeys = {};
  final Set<String> _sharingKeys = {};
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _ageInputController = TextEditingController();
  final TextEditingController _weightInputController = TextEditingController();
  String _searchQuery = '';
  String _simulatedAgeText = '';
  String _simulatedWeightText = '';
  bool _includeNearbyWeights = false;
  String _selectedCategory = 'Todas';
  String _selectedGender = 'Todos'; // 'Todos', 'Masculino', 'Feminino'
  String _selectedAgeType = 'Todas'; // 'Todas', 'Adulto', 'Master', 'Infantil/Kids'
  String _selectedBelt = 'Todas'; // 'Todas', 'Branca', 'Azul', etc.
  String _selectedWeight = 'Todos'; // 'Todos', 'Galo', 'Pena', etc.
  String _selectedStatusFilter = 'all'; // 'all', 'closed_paid', 'closed_pending', 'open', 'any_pending', 'multi_bracket'
  bool _doubleBronzeForFourPlus = false; // se chaves com 4+ atletas premiam 2 bronzes (3º lugares nas semifinais)

  bool _isAthleteCancelled(Map<String, dynamic>? a) {
    if (a == null) return false;
    final status = (a['status'] ?? a['reg_status'] ?? '').toString().toLowerCase().trim();
    final payStatus = (a['paymentStatus'] ?? a['payment_status'] ?? '').toString().toLowerCase().trim();
    if (['cancelled', 'canceled', 'cancelado', 'cancelada', 'waitlist'].contains(status)) {
      return true;
    }
    if (['cancelled', 'canceled', 'cancelado', 'cancelada'].contains(payStatus) &&
        a['isPaid'] != true &&
        !['paid', 'confirmed', 'checked_in'].contains(status)) {
      return true;
    }
    return false;
  }

  List<Map<String, dynamic>> get _allEventAthletes {
    final list = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final div in _divisions) {
      final athList = div['athletes'] as List<dynamic>? ?? [];
      for (final a in athList) {
        if (a is Map<String, dynamic>) {
          if (_isAthleteCancelled(a)) continue;
          final id = a['registrationId'] as String?;
          if (id != null && !seen.contains(id)) {
            seen.add(id);
            list.add(a);
          }
        }
      }
    }
    return list;
  }

  Map<String, Map<String, dynamic>> get _athleteByIdMap {
    final map = <String, Map<String, dynamic>>{};
    for (final a in _allEventAthletes) {
      final id = a['registrationId']?.toString();
      if (id != null && id.isNotEmpty) {
        map[id] = a;
      }
    }
    return map;
  }

  bool _isAthleteUnpaid(Map<String, dynamic> a) {
    if (_isAthleteCancelled(a)) return false;
    if (a['isPaid'] == true) return false;
    if (a['isPaid'] == false) return true;
    final st = (a['paymentStatus'] ?? a['payment_status'] ?? a['status'] ?? '').toString().toLowerCase();
    if (st == 'paid' || st == 'pago' || st == 'confirmed') return false;
    if (st == 'pending' || st == 'pendente') return true;
    return false;
  }

  List<Map<String, dynamic>> _getAssignedCompetitors(dynamic division) {
    final key = division['divisionKey'] as String? ?? '';
    final data = _brackets[key];
    final bracket = data?['bracket'] as Map<String, dynamic>?;
    final rounds = bracket?['rounds'] as List<dynamic>? ?? [];
    if (rounds.isEmpty) return [];

    final byId = _athleteByIdMap;
    final seen = <String>{};
    final result = <Map<String, dynamic>>[];

    for (final r in rounds) {
      final matches = r['matches'] as List<dynamic>? ?? [];
      for (final m in matches) {
        for (final slotKey in const ['competitorA', 'competitorB']) {
          final comp = m[slotKey] as Map<String, dynamic>?;
          if (comp == null || _isAthleteCancelled(comp)) continue;
          final id = (comp['id'] ?? comp['registrationId'])?.toString();
          if (id == null || id.isEmpty || seen.contains(id)) continue;
          final full = byId[id];
          final merged = full != null ? {...comp, ...full} : comp;
          if (_isAthleteCancelled(merged)) continue;
          seen.add(id);
          result.add(merged);
        }
      }
    }
    return result;
  }

  List<Map<String, dynamic>> _getEffectiveDivisionAthletes(dynamic division) {
    final assigned = _getAssignedCompetitors(division);
    if (assigned.isNotEmpty) return assigned;
    return (division['athletes'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .where((a) => !_isAthleteCancelled(a))
        .toList();
  }

  bool _isBracketClosed(dynamic division) {
    return _getAssignedCompetitors(division).length >= 2;
  }

  bool _isBracketClosedPaid(dynamic division) {
    final assigned = _getAssignedCompetitors(division);
    if (assigned.length < 2) return false;
    return assigned.every((a) => !_isAthleteUnpaid(a));
  }

  bool _isBracketClosedPending(dynamic division) {
    final assigned = _getAssignedCompetitors(division);
    if (assigned.length < 2) return false;
    return assigned.any(_isAthleteUnpaid);
  }

  bool _isBracketFinished(dynamic division) {
    final key = division['divisionKey'] as String? ?? '';
    final data = _brackets[key];
    final bracket = data?['bracket'] as Map<String, dynamic>?;
    final rounds = bracket?['rounds'] as List<dynamic>? ?? [];
    if (rounds.isEmpty) return false;
    final lastMatches = rounds.last['matches'] as List<dynamic>? ?? [];
    if (lastMatches.isEmpty) return false;
    final winnerId = (lastMatches.first as Map<String, dynamic>?)?['winnerId']?.toString();
    return winnerId != null && winnerId.isNotEmpty;
  }

  int _countMatchedFightsInDivision(dynamic division) {
    final key = division['divisionKey'] as String? ?? '';
    final data = _brackets[key];
    final bracket = data?['bracket'] as Map<String, dynamic>?;
    final rounds = bracket?['rounds'] as List<dynamic>? ?? [];
    var count = 0;
    for (final r in rounds) {
      final matches = r['matches'] as List<dynamic>? ?? [];
      for (final m in matches) {
        final compA = m['competitorA'] as Map<String, dynamic>?;
        final compB = m['competitorB'] as Map<String, dynamic>?;
        if (_isAthleteCancelled(compA) || _isAthleteCancelled(compB)) continue;
        final idA = (compA?['id'] ?? compA?['registrationId'])?.toString() ?? '';
        final idB = (compB?['id'] ?? compB?['registrationId'])?.toString() ?? '';
        if (idA.isNotEmpty && idB.isNotEmpty) {
          count++;
        }
      }
    }
    return count;
  }

  Map<String, List<String>> _getMultiBracketAthletesMap() {
    final map = <String, List<String>>{};
    for (final div in _divisions) {
      final label = (div['divisionLabel'] ?? div['divisionKey'] ?? '').toString();
      final assigned = _getAssignedCompetitors(div);
      for (final a in assigned) {
        final id = (a['registrationId'] ?? a['id'])?.toString();
        if (id != null && id.isNotEmpty) {
          map.putIfAbsent(id, () => []).add(label);
        }
      }
    }
    map.removeWhere((_, labels) => labels.length < 2);
    return map;
  }

  String _getDivisionModalityBucket(String divisionKeyOrLabel) {
    final raw = divisionKeyOrLabel.toUpperCase().trim();
    final firstPart = raw.split('|').first.trim();
    if (firstPart.contains('ABSOLUTO') || raw.contains('ABSOLUTO')) return 'ABSOLUTO';
    if (firstPart.contains('NO-GI') || firstPart.contains('NOGI') || raw.startsWith('NO-GI')) return 'NO-GI';
    return 'GI';
  }

  Map<String, List<Map<String, String>>> _getAthleteAssignedDivisionsMap() {
    final map = <String, List<Map<String, String>>>{};
    for (final div in _divisions) {
      final divKey = (div['divisionKey'] ?? '').toString();
      final label = EventBracketPdfExport.cleanDivisionLabel(div);
      final bucket = _getDivisionModalityBucket(divKey.isNotEmpty ? divKey : label);
      final assigned = _getAssignedCompetitors(div);
      for (final a in assigned) {
        final id = (a['registrationId'] ?? a['id'])?.toString();
        if (id != null && id.isNotEmpty) {
          map.putIfAbsent(id, () => []).add({
            'divisionKey': divKey,
            'divisionLabel': label,
            'bucket': bucket,
          });
        }
      }
    }
    return map;
  }

  String _getDivisionCategory(dynamic division) {
    final key = (division['divisionKey'] as String? ?? '').toUpperCase();
    final label = (division['divisionLabel'] as String? ?? '').toUpperCase();

    // 1. Absoluto sempre tem precedência máxima
    if (key.contains('ABSOLUTO') || label.contains('ABSOLUTO')) {
      return 'Absoluto';
    }

    // 2. Kids / Infantil
    final parts = (division['divisionKey'] as String? ?? '').split('|');
    final modality = parts.isNotEmpty ? parts[0].toUpperCase().trim() : '';
    final belt = parts.length > 2 ? parts[2].toLowerCase().trim() : '';
    final ageGroup = parts.length > 4 ? parts[4].toLowerCase().trim() : '';

    final isKidsBelt = ['cinza', 'amarela', 'laranja', 'verde'].any((b) => belt.contains(b));
    final isKidsAge = ['infantil', 'kids', 'anos', 'mirim'].any((k) => ageGroup.contains(k)) ||
        (ageGroup.contains('juvenil') && !ageGroup.contains('adulto'));

    if (modality == 'KIDS' ||
        isKidsBelt ||
        isKidsAge ||
        label.contains('KIDS') ||
        label.contains('INFANTIL') ||
        label.contains('ANOS')) {
      return 'KIDS';
    }

    // 3. NO-GI (Sem Kimono)
    if (modality.contains('NO-GI') ||
        modality.contains('NOGI') ||
        key.startsWith('NO-GI') ||
        label.contains('NO-GI') ||
        label.contains('NOGI')) {
      return 'NO-GI';
    }

    // 4. GI (Kimono)
    if (modality.contains('GI') || key.startsWith('GI') || label.contains('GI')) {
      return 'GI';
    }

    return 'Outros';
  }

  IconData _getCategoryIcon(String cat) {
    switch (cat) {
      case 'GI':
        return Icons.sports_martial_arts;
      case 'NO-GI':
        return Icons.fitness_center;
      case 'KIDS':
        return Icons.child_care;
      case 'Absoluto':
        return Icons.emoji_events;
      case 'Outros':
        return Icons.category_outlined;
      case 'Todas':
      default:
        return Icons.grid_view_rounded;
    }
  }

  int _countCategory(String cat) {
    if (cat == 'Todas') return _divisions.length;
    return _divisions.where((d) => _getDivisionCategory(d) == cat).length;
  }

  List<String> _getAvailableCategories() {
    final list = <String>['Todas', 'GI', 'NO-GI', 'KIDS', 'Absoluto'];
    if (_divisions.any((d) => _getDivisionCategory(d) == 'Outros')) {
      list.add('Outros');
    }
    return list;
  }

  Widget _buildCategoryTabs(List<String> categories) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: categories.map((cat) {
          final isSelected = _selectedCategory == cat;
          final count = _countCategory(cat);
          final icon = _getCategoryIcon(cat);

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () => setState(() => _selectedCategory = cat),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? widget.primary.withValues(alpha: 0.16)
                      : Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? widget.primary : Colors.white.withValues(alpha: 0.08),
                    width: isSelected ? 1.5 : 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: widget.primary.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 15,
                      color: isSelected ? widget.primary : Colors.white54,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      cat,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.white70,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? widget.primary
                            : Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          color: isSelected ? Colors.black : Colors.white60,
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  String _getDivisionGender(dynamic division) {
    final key = division['divisionKey'] as String? ?? '';
    final parts = key.split('|');
    if (parts.length >= 2) {
      final g = parts[1].trim();
      if (g.isNotEmpty) return g;
    }
    final label = (division['divisionLabel'] as String? ?? '').toLowerCase();
    if (label.contains('feminino') || label.contains('fem')) return 'Feminino';
    return 'Masculino';
  }

  String _getDivisionBelt(dynamic division) {
    final key = division['divisionKey'] as String? ?? '';
    final parts = key.split('|');
    if (parts.length >= 3) {
      final b = parts[2].trim();
      if (b.isNotEmpty) return b;
    }
    return 'Sem faixa';
  }

  String _getDivisionWeight(dynamic division) {
    final key = division['divisionKey'] as String? ?? '';
    final parts = key.split('|');
    if (parts.length >= 4) {
      final w = parts[3].trim();
      if (w.isNotEmpty) return w;
    }
    return 'Sem peso';
  }

  String _getDivisionAgeGroup(dynamic division) {
    final key = division['divisionKey'] as String? ?? '';
    final parts = key.split('|');
    if (parts.length >= 5) {
      final a = parts[4].trim();
      if (a.isNotEmpty) return a;
    }
    return 'Adulto';
  }

  bool _isDivisionAdult(dynamic division) {
    final age = _getDivisionAgeGroup(division).toLowerCase();
    return age.contains('adulto') && !age.contains('master') && !age.contains('infantil') && !age.contains('kids');
  }

  Color _getBeltColor(String belt) {
    final b = belt.toLowerCase().trim();
    if (b.contains('branca')) return Colors.white;
    if (b.contains('cinza')) return Colors.grey.shade400;
    if (b.contains('amarela')) return Colors.yellow.shade600;
    if (b.contains('laranja')) return Colors.orange.shade600;
    if (b.contains('verde')) return Colors.green.shade600;
    if (b.contains('azul')) return Colors.blue.shade600;
    if (b.contains('roxa')) return Colors.purple.shade400;
    if (b.contains('marrom')) return Colors.brown.shade400;
    if (b.contains('preta')) return Colors.black;
    return Colors.white54;
  }

  List<String> _getAvailableBelts([List<dynamic>? subset]) {
    const order = ['Branca', 'Cinza', 'Amarela', 'Laranja', 'Verde', 'Azul', 'Roxa', 'Marrom', 'Preta'];
    final list = subset ?? _divisions;
    final belts = <String>{...order};
    for (final d in list) {
      final b = _getDivisionBelt(d);
      if (b.isNotEmpty && b != 'Sem faixa') belts.add(b);
    }
    final sorted = belts.toList()..sort((a, b) {
      final idxA = order.indexOf(a);
      final idxB = order.indexOf(b);
      if (idxA != -1 && idxB != -1) return idxA.compareTo(idxB);
      if (idxA != -1) return -1;
      if (idxB != -1) return 1;
      return a.compareTo(b);
    });
    return ['Todas', ...sorted];
  }

  List<String> _getAvailableWeights([List<dynamic>? subset]) {
    const order = [
      'Galo', 'Pluma', 'Pena', 'Leve', 'Médio', 'Meio-Pesado',
      'Pesado', 'Super-Pesado', 'Pesadíssimo', 'Absoluto',
    ];
    final list = subset ?? _divisions;
    final weights = <String>{...order};
    for (final d in list) {
      final w = _getDivisionWeight(d);
      if (w.isNotEmpty && w != 'Sem peso') weights.add(w);
    }
    final sorted = weights.toList()..sort((a, b) {
      final idxA = order.indexOf(a);
      final idxB = order.indexOf(b);
      if (idxA != -1 && idxB != -1) return idxA.compareTo(idxB);
      if (idxA != -1) return -1;
      if (idxB != -1) return 1;
      return a.compareTo(b);
    });
    return ['Todos', ...sorted];
  }

  int _countBelt(String belt, [List<dynamic>? subset]) {
    final list = subset ?? _divisions;
    if (belt == 'Todas') return list.length;
    return list.where((d) => _getDivisionBelt(d).toLowerCase() == belt.toLowerCase()).length;
  }

  int _countWeight(String weight, [List<dynamic>? subset]) {
    final list = subset ?? _divisions;
    if (weight == 'Todos') return list.length;
    return list.where((d) => _getDivisionWeight(d).toLowerCase() == weight.toLowerCase()).length;
  }

  int? get _parsedAgeYears {
    final cleaned = _simulatedAgeText.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return null;
    final val = int.tryParse(cleaned);
    if (val == null || val <= 0 || val > 99) return null;
    return val;
  }

  double? get _parsedWeightKg {
    final cleaned = _simulatedWeightText.replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), '');
    if (cleaned.isEmpty) return null;
    final val = double.tryParse(cleaned);
    if (val == null || val <= 0 || val > 250) return null;
    return val;
  }

  double? _parseAthleteKg(dynamic rawWeight) {
    final raw = (rawWeight ?? '').toString().trim();
    if (raw.isEmpty) return null;
    final cleaned = raw.replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), '');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  int? _calculateAthleteAge(dynamic birthDateRaw) {
    final raw = (birthDateRaw ?? '').toString().trim();
    if (raw.isEmpty) return null;
    final birth = DateTime.tryParse(raw);
    if (birth == null) return null;
    final now = DateTime.now();
    var age = now.year - birth.year;
    if (now.month < birth.month || (now.month == birth.month && now.day < birth.day)) {
      age -= 1;
    }
    return age > 0 && age < 100 ? age : null;
  }

  String _resolveAgeGroupFromYears(int age) {
    if (age <= 5) return '4-5 anos';
    if (age <= 7) return '6-7 anos';
    if (age <= 9) return '8-9 anos';
    if (age <= 11) return '10-11 anos';
    if (age <= 13) return '12-13 anos';
    if (age <= 15) return '14-15 anos';
    if (age <= 17) return 'Juvenil (16-17 anos)';
    if (age <= 29) return 'Adulto';
    if (age <= 35) return 'Master 1-3 (30-35)';
    if (age <= 40) return 'Master 4 (36-40)';
    return 'Master 5 (41+)';
  }

  String _resolveStandardWeightClass(double kg) {
    if (kg <= 57.5) return 'Galo';
    if (kg <= 64.0) return 'Pluma';
    if (kg <= 70.0) return 'Pena';
    if (kg <= 76.0) return 'Leve';
    if (kg <= 82.3) return 'Médio';
    if (kg <= 88.3) return 'Meio-Pesado';
    if (kg <= 94.3) return 'Pesado';
    if (kg <= 100.5) return 'Super-Pesado';
    return 'Pesadíssimo';
  }

  String _resolveFemaleCbjjWeightClass(double kg, {bool isJuvenil = false}) {
    if (isJuvenil) {
      if (kg <= 44.3) return 'Galo';
      if (kg <= 49.3) return 'Pluma';
      if (kg <= 52.5) return 'Pena';
      if (kg <= 56.5) return 'Leve';
      if (kg <= 60.5) return 'Médio';
      if (kg <= 65.0) return 'Meio-Pesado';
      if (kg <= 69.0) return 'Pesado';
      return 'Super-Pesado';
    }
    if (kg <= 48.5) return 'Galo';
    if (kg <= 53.5) return 'Pluma';
    if (kg <= 58.5) return 'Pena';
    if (kg <= 64.0) return 'Leve';
    if (kg <= 69.0) return 'Médio';
    if (kg <= 74.0) return 'Meio-Pesado';
    if (kg <= 79.3) return 'Pesado';
    return 'Super-Pesado';
  }

  List<String> _resolveTargetWeightClasses(double kg, {String? gender, int? age}) {
    final result = <String>{};
    final std = _resolveStandardWeightClass(kg);
    result.add(std);
    final g = (gender ?? _selectedGender).toLowerCase();
    final isJuvenil = age != null && age >= 16 && age <= 17;
    if (g == 'feminino' || g == 'todos') {
      result.add(_resolveFemaleCbjjWeightClass(kg, isJuvenil: isJuvenil));
    }
    return result.toList();
  }

  List<String> _getAdjacentWeightClasses(List<String> baseClasses) {
    const order = [
      'Galo', 'Pluma', 'Pena', 'Leve', 'Médio', 'Meio-Pesado',
      'Pesado', 'Super-Pesado', 'Pesadíssimo',
    ];
    final adj = <String>{};
    for (final c in baseClasses) {
      final idx = order.indexWhere((w) => w.toLowerCase() == c.toLowerCase());
      if (idx != -1) {
        if (idx > 0) adj.add(order[idx - 1]);
        if (idx < order.length - 1) adj.add(order[idx + 1]);
      }
    }
    adj.removeWhere((w) => baseClasses.any((b) => b.toLowerCase() == w.toLowerCase()));
    return adj.toList();
  }

  bool _divisionMatchesSimulatedAge(dynamic division, int age, {bool allowCompatible = false}) {
    final divAge = _getDivisionAgeGroup(division).toLowerCase();
    if (divAge == 'absoluto') return true;
    final targetGroup = _resolveAgeGroupFromYears(age).toLowerCase();
    if (divAge == targetGroup) return true;

    if (age >= 18 && age <= 29) {
      final isAdult = divAge.contains('adulto') && !divAge.contains('master') && !divAge.contains('infantil') && !divAge.contains('kids');
      if (isAdult) return true;
      if (allowCompatible && divAge.contains('master')) return true;
      return false;
    }
    if (age >= 30) {
      if (divAge.contains('master')) return true;
      if (allowCompatible && divAge.contains('adulto')) return true;
      return false;
    }
    if (age == 16 || age == 17) {
      if (divAge.contains('juvenil')) return true;
      if (allowCompatible && (divAge.contains('adulto') || divAge.contains('14-15'))) return true;
      return false;
    }
    // Kids <= 15
    final isKidsDiv = _getDivisionCategory(division) == 'KIDS' ||
        ['infantil', 'kids', 'anos', 'mirim'].any((k) => divAge.contains(k));
    if (!isKidsDiv) return false;
    if (divAge == 'infantil' || divAge == 'kids') return true;
    if (allowCompatible) return true;
    return divAge == targetGroup;
  }

  bool _divisionMatchesSimulatedWeight(dynamic division, double kg, {bool includeNearby = false}) {
    final divWeight = _getDivisionWeight(division);
    if (divWeight.toLowerCase() == 'absoluto') return true;
    final divGender = _getDivisionGender(division);
    final targets = _resolveTargetWeightClasses(kg, gender: divGender, age: _parsedAgeYears);
    if (targets.any((t) => t.toLowerCase() == divWeight.toLowerCase())) {
      return true;
    }

    final effAthletes = _getEffectiveDivisionAthletes(division);
    final allDivAthletes = (division['athletes'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .where((a) => !_isAthleteCancelled(a))
        .toList();
    final pool = <Map<String, dynamic>>[...effAthletes, ...allDivAthletes];

    // Verifica se há atleta com peso em kg próximo na divisão
    final tolerance = includeNearby ? 7.0 : 2.5;
    for (final a in pool) {
      final aKg = _parseAthleteKg(a['weight']);
      if (aKg != null && (aKg - kg).abs() <= tolerance) {
        return true;
      }
    }

    if (includeNearby) {
      final adj = _getAdjacentWeightClasses(targets);
      if (adj.any((t) => t.toLowerCase() == divWeight.toLowerCase())) {
        return true;
      }
    }
    return false;
  }

  bool _divisionMatchesFilters(dynamic division) {
    // 1. Categoria (Modalidade)
    if (_selectedCategory != 'Todas' && _getDivisionCategory(division) != _selectedCategory) {
      return false;
    }

    // 2. Sexo (Masculino / Feminino)
    if (_selectedGender != 'Todos') {
      final g = _getDivisionGender(division);
      if (g.toLowerCase() != _selectedGender.toLowerCase()) return false;
    }

    // 3. Idade / Se é Adulto
    if (_selectedAgeType != 'Todas') {
      final age = _getDivisionAgeGroup(division).toLowerCase();
      if (_selectedAgeType == 'Adulto') {
        if (!age.contains('adulto') || age.contains('master') || age.contains('infantil') || age.contains('kids')) {
          return false;
        }
      } else if (_selectedAgeType == 'Master') {
        if (!age.contains('master')) return false;
      } else if (_selectedAgeType == 'Infantil/Kids') {
        final isKids = _getDivisionCategory(division) == 'KIDS' ||
            ['infantil', 'kids', 'anos', 'mirim'].any((k) => age.contains(k));
        if (!isKids) return false;
      }
    }

    // 3b. Idade em anos (Simulador "Tem Luta?")
    final simAge = _parsedAgeYears;
    if (simAge != null) {
      if (!_divisionMatchesSimulatedAge(division, simAge, allowCompatible: _includeNearbyWeights)) {
        return false;
      }
    }

    // 4. Faixas
    if (_selectedBelt != 'Todas') {
      final b = _getDivisionBelt(division);
      if (b.toLowerCase() != _selectedBelt.toLowerCase()) return false;
    }

    // 5. Categorias (Peso)
    if (_selectedWeight != 'Todos') {
      final w = _getDivisionWeight(division);
      if (w.toLowerCase() != _selectedWeight.toLowerCase()) return false;
    }

    // 5b. Peso em kg (Simulador "Tem Luta?")
    final simKg = _parsedWeightKg;
    if (simKg != null) {
      if (!_divisionMatchesSimulatedWeight(division, simKg, includeNearby: _includeNearbyWeights)) {
        return false;
      }
    }

    // 6. Filtro rápido pelos Cards de Resumo (Status da Chave / Pagamento)
    if (_selectedStatusFilter != 'all') {
      switch (_selectedStatusFilter) {
        case 'closed_paid':
          if (!_isBracketClosedPaid(division)) return false;
          break;
        case 'closed_pending':
          if (!_isBracketClosedPending(division)) return false;
          break;
        case 'open':
          if (_isBracketClosed(division)) return false;
          break;
        case 'any_pending':
          final eff = _getEffectiveDivisionAthletes(division);
          final divAth = (division['athletes'] as List<dynamic>? ?? [])
              .whereType<Map<String, dynamic>>()
              .toList();
          final hasUnpaid = eff.any(_isAthleteUnpaid) || divAth.any(_isAthleteUnpaid);
          if (!hasUnpaid) return false;
          break;
        case 'multi_bracket':
          final multiMap = _getMultiBracketAthletesMap();
          final assigned = _getAssignedCompetitors(division);
          final hasMulti = assigned.any((a) {
            final id = (a['registrationId'] ?? a['id'])?.toString();
            return id != null && multiMap.containsKey(id);
          });
          if (!hasMulti) return false;
          break;
      }
    }

    return true;
  }

  bool get _hasActiveSubFilters =>
      _selectedGender != 'Todos' ||
      _selectedAgeType != 'Todas' ||
      _selectedBelt != 'Todas' ||
      _selectedWeight != 'Todos' ||
      _selectedStatusFilter != 'all' ||
      _simulatedAgeText.isNotEmpty ||
      _simulatedWeightText.isNotEmpty ||
      _includeNearbyWeights;

  void _clearSubFilters() {
    _ageInputController.clear();
    _weightInputController.clear();
    setState(() {
      _selectedGender = 'Todos';
      _selectedAgeType = 'Todas';
      _selectedBelt = 'Todas';
      _selectedWeight = 'Todos';
      _selectedStatusFilter = 'all';
      _simulatedAgeText = '';
      _simulatedWeightText = '';
      _includeNearbyWeights = false;
    });
  }

  Widget _buildSummaryCardsSection(List<dynamic> divisionsScope) {
    final totalDivisions = divisionsScope.length;
    var closedPaidDivisions = 0;
    var closedPaidAthletesCount = 0;
    var closedPendingDivisions = 0;
    var closedPendingUnpaidAthletesCount = 0;
    var closedAllUnpaidDivisions = 0;
    var closed2Count = 0;
    var closed3Count = 0;
    var closed4PlusCount = 0;
    var openDivisions = 0;
    var soloDivisions = 0;
    var unmountedDivisions = 0;
    var totalMatchedFights = 0;
    var finishedDivisions = 0;
    var anyPendingDivisions = 0;

    final uniqueAthletesById = <String, Map<String, dynamic>>{};
    final multiMap = _getMultiBracketAthletesMap();
    final multiAthleteIdsInScope = <String>{};
    var multiBracketDivisions = 0;

    // Conjuntos para identificar atletas que já estão em alguma chave fechada (2+ atletas)
    final closedAthleteIdsAll = <String>{};
    final closedModalityAthleteKeys = <String>{};
    for (final d in _divisions) {
      final assignedAll = _getAssignedCompetitors(d);
      if (assignedAll.length >= 2) {
        final mod = _getDivisionCategory(d);
        for (final a in assignedAll) {
          final id = (a['registrationId'] ?? a['id'])?.toString();
          if (id != null && id.isNotEmpty) {
            closedAthleteIdsAll.add(id);
            closedModalityAthleteKeys.add('$mod|$id');
          }
        }
      }
    }

    final seenUnmatchedModalityKeys = <String>{};
    var unmatchedTotalEntries = 0;
    var unmatchedPaidEntries = 0;

    for (final div in divisionsScope) {
      final assigned = _getAssignedCompetitors(div);
      final divAthletes = (div['athletes'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .where((a) => !_isAthleteCancelled(a))
          .toList();

      for (final a in [...divAthletes, ...assigned]) {
        final id = (a['registrationId'] ?? a['id'])?.toString();
        if (id != null && id.isNotEmpty) {
          uniqueAthletesById[id] = a;
        }
      }

      totalMatchedFights += _countMatchedFightsInDivision(div);
      if (_isBracketFinished(div)) finishedDivisions++;

      final hasAnyUnpaid = assigned.any(_isAthleteUnpaid) || divAthletes.any(_isAthleteUnpaid);
      if (hasAnyUnpaid) anyPendingDivisions++;

      var divHasMulti = false;
      for (final a in assigned) {
        final id = (a['registrationId'] ?? a['id'])?.toString();
        if (id != null && multiMap.containsKey(id)) {
          divHasMulti = true;
          multiAthleteIdsInScope.add(id);
        }
      }
      if (divHasMulti) multiBracketDivisions++;

      if (assigned.length >= 2) {
        if (assigned.length == 2) {
          closed2Count++;
        } else if (assigned.length == 3) {
          closed3Count++;
        } else {
          closed4PlusCount++;
        }
        final unpaidInAssigned = assigned.where(_isAthleteUnpaid).length;
        if (unpaidInAssigned == 0) {
          closedPaidDivisions++;
          closedPaidAthletesCount += assigned.length;
        } else {
          closedPendingDivisions++;
          closedPendingUnpaidAthletesCount += unpaidInAssigned;
          if (unpaidInAssigned == assigned.length) {
            closedAllUnpaidDivisions++;
          }
        }
      } else {
        openDivisions++;
        final effectiveList = assigned.isNotEmpty ? assigned : divAthletes;
        final effectiveCount = effectiveList.length;
        if (effectiveCount == 1) {
          soloDivisions++;
        } else {
          unmountedDivisions++;
        }

        final mod = _getDivisionCategory(div);
        for (final a in effectiveList) {
          final id = (a['registrationId'] ?? a['id'])?.toString();
          if (id == null || id.isEmpty) continue;
          final modKey = '$mod|$id';
          // Se o atleta já foi puxado para lutar em outra chave fechada desta modalidade, não conta duplicado
          if (closedModalityAthleteKeys.contains(modKey) || closedAthleteIdsAll.contains(id)) {
            continue;
          }
          if (seenUnmatchedModalityKeys.add(modKey)) {
            unmatchedTotalEntries++;
            if (!_isAthleteUnpaid(a)) {
              unmatchedPaidEntries++;
            }
          }
        }
      }
    }

    final totalClosedDivisions = closedPaidDivisions + closedPendingDivisions;
    final totalUniqueAthletes = uniqueAthletesById.length;
    final unpaidUniqueAthletes = uniqueAthletesById.values.where(_isAthleteUnpaid).length;
    final paidUniqueAthletes = totalUniqueAthletes - unpaidUniqueAthletes;
    final closedPaidPct = totalDivisions > 0 ? ((closedPaidDivisions / totalDivisions) * 100).round() : 0;

    // Cálculo de Medalhas — 3 Cenários
    final bronzePer4Plus = _doubleBronzeForFourPlus ? 2 : 1;

    // 1) Cenário Atual: Somente chaves já fechadas hoje
    final goldClosed = totalClosedDivisions;
    final silverClosed = totalClosedDivisions;
    final bronzeClosed = closed3Count + (closed4PlusCount * bronzePer4Plus);
    final totalMedalsClosed = goldClosed + silverClosed + bronzeClosed;

    // 2) Cenário Confirmados (Somente Atletas Pagos, casando as lutas dos pagos sem adversário)
    final extraPaidBrackets = (unmatchedPaidEntries / 2).ceil();
    final extraPaidBronzes = unmatchedPaidEntries >= 3
        ? (unmatchedPaidEntries / (_doubleBronzeForFourPlus ? 3.5 : 4.5)).ceil()
        : 0;
    final activeClosedWithPaid = (totalClosedDivisions - closedAllUnpaidDivisions).clamp(0, totalClosedDivisions);
    final goldPaidScenario = activeClosedWithPaid + extraPaidBrackets;
    final silverPaidScenario = goldPaidScenario;
    final bronzePaidScenario = bronzeClosed + extraPaidBronzes;
    final totalMedalsPaidScenario = goldPaidScenario + silverPaidScenario + bronzePaidScenario;

    // 3) Cenário Recomendado p/ Compra (Todos os inscritos casando lutas + margem de segurança)
    final extraAllBrackets = (unmatchedTotalEntries / 2).ceil();
    final baseTotalBrackets = totalClosedDivisions + extraAllBrackets;
    final extraAllBronzes = unmatchedTotalEntries >= 2
        ? (unmatchedTotalEntries / (_doubleBronzeForFourPlus ? 3.2 : 4.0)).ceil()
        : 0;
    final safetyMarginGoldSilver = baseTotalBrackets > 0
        ? ((baseTotalBrackets * 0.08).ceil().clamp(2, 8))
        : 0;
    final safetyMarginBronze = baseTotalBrackets > 0
        ? ((baseTotalBrackets * 0.06).ceil().clamp(2, 6))
        : 0;
    final goldRecommended = baseTotalBrackets + safetyMarginGoldSilver;
    final silverRecommended = baseTotalBrackets + safetyMarginGoldSilver;
    final bronzeRecommended = bronzeClosed + extraAllBronzes + safetyMarginBronze;
    final totalMedalsRecommended = goldRecommended + silverRecommended + bronzeRecommended;
    final woGoldTotal = totalClosedDivisions + unmatchedTotalEntries;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final cols = maxW >= 960
            ? 3
            : maxW >= 540
                ? 2
                : 1;
        final spacing = 10.0;
        final cardWidth = cols == 1 ? maxW : (maxW - spacing * (cols - 1)) / cols;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                _buildMetricCard(
                  width: cardWidth,
                  statusKey: 'closed_paid',
                  title: 'Chaves Fechadas • Pagas',
                  value: '$closedPaidDivisions',
                  badge: '$closedPaidPct% do total',
                  subtitle: '$closedPaidAthletesCount atleta(s) c/ pagamento confirmado',
                  icon: Icons.verified_rounded,
                  color: const Color(0xFF10B981),
                ),
                _buildMetricCard(
                  width: cardWidth,
                  statusKey: 'closed_pending',
                  title: 'Chaves Fechadas • Pendentes',
                  value: '$closedPendingDivisions',
                  badge: '$closedPendingUnpaidAthletesCount atleta(s) pend.',
                  subtitle: 'Chaves já fechadas mas c/ pgto pendente',
                  icon: Icons.warning_amber_rounded,
                  color: const Color(0xFFFBBF24),
                ),
                _buildMetricCard(
                  width: cardWidth,
                  statusKey: 'open',
                  title: 'Aguardando Fechar Luta',
                  value: '$openDivisions',
                  badge: '$soloDivisions c/ 1 atleta',
                  subtitle: '$soloDivisions sem adversário • $unmountedDivisions p/ escalar',
                  icon: Icons.person_search_rounded,
                  color: const Color(0xFF38BDF8),
                ),
                _buildMetricCard(
                  width: cardWidth,
                  statusKey: 'all',
                  title: 'Progresso de Chaveamento',
                  value: '$totalClosedDivisions / $totalDivisions',
                  badge: '$totalMatchedFights lutas',
                  subtitle: '$totalMatchedFights confronto(s) casado(s) • $finishedDivisions c/ campeão',
                  icon: Icons.emoji_events_outlined,
                  color: widget.primary,
                ),
                _buildMetricCard(
                  width: cardWidth,
                  statusKey: 'any_pending',
                  title: 'Pagamentos de Atletas',
                  value: '$paidUniqueAthletes / $totalUniqueAthletes',
                  badge: '$unpaidUniqueAthletes pendente(s)',
                  subtitle: '$paidUniqueAthletes pago(s) • $anyPendingDivisions chave(s) c/ pendência',
                  icon: Icons.payments_outlined,
                  color: const Color(0xFF60A5FA),
                ),
                _buildMetricCard(
                  width: cardWidth,
                  statusKey: 'multi_bracket',
                  title: 'Atletas em 2+ Chaves',
                  value: '${multiAthleteIdsInScope.length}',
                  badge: '$multiBracketDivisions chave(s)',
                  subtitle: 'Atletas casados em outra chave ou Absoluto',
                  icon: Icons.swap_horiz_rounded,
                  color: const Color(0xFFA855F7),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildMedalRecommendationPanel(
              cardWidth: cardWidth,
              spacing: spacing,
              totalUniqueAthletes: totalUniqueAthletes,
              paidUniqueAthletes: paidUniqueAthletes,
              unpaidUniqueAthletes: unpaidUniqueAthletes,
              totalClosedDivisions: totalClosedDivisions,
              closed2Count: closed2Count,
              closed3Count: closed3Count,
              closed4PlusCount: closed4PlusCount,
              unmatchedTotalEntries: unmatchedTotalEntries,
              unmatchedPaidEntries: unmatchedPaidEntries,
              goldClosed: goldClosed,
              silverClosed: silverClosed,
              bronzeClosed: bronzeClosed,
              totalMedalsClosed: totalMedalsClosed,
              goldPaidScenario: goldPaidScenario,
              silverPaidScenario: silverPaidScenario,
              bronzePaidScenario: bronzePaidScenario,
              totalMedalsPaidScenario: totalMedalsPaidScenario,
              goldRecommended: goldRecommended,
              silverRecommended: silverRecommended,
              bronzeRecommended: bronzeRecommended,
              totalMedalsRecommended: totalMedalsRecommended,
              woGoldTotal: woGoldTotal,
            ),
            if (_selectedStatusFilter != 'all') ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: widget.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: widget.primary.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.filter_list_rounded, size: 16, color: widget.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Exibindo: ${_statusFilterLabel(_selectedStatusFilter)}',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(() => _selectedStatusFilter = 'all'),
                      icon: const Icon(Icons.close, size: 14, color: Colors.orange),
                      label: const Text(
                        'Mostrar todas',
                        style: TextStyle(color: Colors.orange, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildMedalRecommendationPanel({
    required double cardWidth,
    required double spacing,
    required int totalUniqueAthletes,
    required int paidUniqueAthletes,
    required int unpaidUniqueAthletes,
    required int totalClosedDivisions,
    required int closed2Count,
    required int closed3Count,
    required int closed4PlusCount,
    required int unmatchedTotalEntries,
    required int unmatchedPaidEntries,
    required int goldClosed,
    required int silverClosed,
    required int bronzeClosed,
    required int totalMedalsClosed,
    required int goldPaidScenario,
    required int silverPaidScenario,
    required int bronzePaidScenario,
    required int totalMedalsPaidScenario,
    required int goldRecommended,
    required int silverRecommended,
    required int bronzeRecommended,
    required int totalMedalsRecommended,
    required int woGoldTotal,
  }) {
    final scopeLabel = _selectedCategory == 'Todas' ? 'Todas as Categorias' : _selectedCategory;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.military_tech_rounded, size: 17, color: Color(0xFFFBBF24)),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Flexible(
                              child: Text(
                                'INDICAÇÃO DE COMPRA DE MEDALHAS',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Color(0xFFFBBF24),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.07),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                scopeLabel,
                                style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Cálculo automático por Ouro, Prata e Bronze ($totalClosedDivisions chave(s) fechada(s) • $unmatchedTotalEntries atleta(s) aguardando luta)',
                          style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  InkWell(
                    onTap: () => setState(() => _doubleBronzeForFourPlus = !_doubleBronzeForFourPlus),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: _doubleBronzeForFourPlus
                            ? const Color(0xFFD97706).withValues(alpha: 0.2)
                            : Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _doubleBronzeForFourPlus
                              ? const Color(0xFFFBBF24)
                              : Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _doubleBronzeForFourPlus ? Icons.looks_two_rounded : Icons.looks_one_rounded,
                            size: 14,
                            color: _doubleBronzeForFourPlus ? const Color(0xFFFBBF24) : Colors.white60,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _doubleBronzeForFourPlus ? '2 Bronzes (4+ atletas)' : '1 Bronze por chave',
                            style: TextStyle(
                              color: _doubleBronzeForFourPlus ? const Color(0xFFFBBF24) : Colors.white70,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _copyMedalSummaryToClipboard(
                      totalUniqueAthletes: totalUniqueAthletes,
                      paidUniqueAthletes: paidUniqueAthletes,
                      unpaidUniqueAthletes: unpaidUniqueAthletes,
                      totalClosedDivisions: totalClosedDivisions,
                      closed2Count: closed2Count,
                      closed3Count: closed3Count,
                      closed4PlusCount: closed4PlusCount,
                      unmatchedTotalEntries: unmatchedTotalEntries,
                      unmatchedPaidEntries: unmatchedPaidEntries,
                      goldClosed: goldClosed,
                      silverClosed: silverClosed,
                      bronzeClosed: bronzeClosed,
                      totalMedalsClosed: totalMedalsClosed,
                      goldPaidScenario: goldPaidScenario,
                      silverPaidScenario: silverPaidScenario,
                      bronzePaidScenario: bronzePaidScenario,
                      totalMedalsPaidScenario: totalMedalsPaidScenario,
                      goldRecommended: goldRecommended,
                      silverRecommended: silverRecommended,
                      bronzeRecommended: bronzeRecommended,
                      totalMedalsRecommended: totalMedalsRecommended,
                      woGoldTotal: woGoldTotal,
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 13, color: Color(0xFF25D366)),
                    label: const Text(
                      'Copiar Pedido (WhatsApp)',
                      style: TextStyle(color: Color(0xFF25D366), fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFF25D366).withValues(alpha: 0.1),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: const Color(0xFF25D366).withValues(alpha: 0.3)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (ctx, innerConstraints) {
              final innerMaxW = innerConstraints.maxWidth;
              final innerCols = innerMaxW >= 900
                  ? 3
                  : innerMaxW >= 520
                      ? 2
                      : 1;
              final innerCardW = innerCols == 1
                  ? innerMaxW
                  : (innerMaxW - spacing * (innerCols - 1)) / innerCols;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  _buildMedalScenarioCard(
                    width: innerCardW,
                    title: '1. Só Chaves Já Fechadas',
                    badge: '$totalClosedDivisions chave(s) hoje',
                    totalMedals: totalMedalsClosed,
                    gold: goldClosed,
                    silver: silverClosed,
                    bronze: bronzeClosed,
                    subtitle: '$closed2Count de 2 atletas • $closed3Count de 3 • $closed4PlusCount de 4+ atletas',
                    color: const Color(0xFF38BDF8),
                    icon: Icons.check_circle_outline_rounded,
                  ),
                  _buildMedalScenarioCard(
                    width: innerCardW,
                    title: '2. Projeção Atletas Pagos',
                    badge: '$paidUniqueAthletes pago(s)',
                    totalMedals: totalMedalsPaidScenario,
                    gold: goldPaidScenario,
                    silver: silverPaidScenario,
                    bronze: bronzePaidScenario,
                    subtitle: 'Chaves ativas + casando os $unmatchedPaidEntries pago(s) sem adversário',
                    color: const Color(0xFF10B981),
                    icon: Icons.verified_user_outlined,
                  ),
                  _buildMedalScenarioCard(
                    width: innerCardW,
                    title: '3. Recomendado p/ Compra',
                    badge: 'IDEAL + MARGEM',
                    totalMedals: totalMedalsRecommended,
                    gold: goldRecommended,
                    silver: silverRecommended,
                    bronze: bronzeRecommended,
                    subtitle:
                        'Todos os $totalUniqueAthletes inscritos casados + reserva (ou $woGoldTotal Ouros c/ W.O.)',
                    color: const Color(0xFFFBBF24),
                    icon: Icons.workspace_premium_rounded,
                    isHighlighted: true,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMedalScenarioCard({
    required double width,
    required String title,
    required String badge,
    required int totalMedals,
    required int gold,
    required int silver,
    required int bronze,
    required String subtitle,
    required Color color,
    required IconData icon,
    bool isHighlighted = false,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isHighlighted
            ? color.withValues(alpha: 0.11)
            : Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isHighlighted ? color.withValues(alpha: 0.65) : color.withValues(alpha: 0.25),
          width: isHighlighted ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: color.withValues(alpha: 0.35)),
                ),
                child: Text(
                  badge,
                  style: TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$totalMedals',
                style: TextStyle(
                  color: isHighlighted ? color : Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'medalhas no total',
                style: TextStyle(
                  color: isHighlighted ? color.withValues(alpha: 0.85) : Colors.white60,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _medalCountPill(label: '🥇 $gold Ouro', color: const Color(0xFFFBBF24)),
              _medalCountPill(label: '🥈 $silver Prata', color: const Color(0xFFCBD5E1)),
              _medalCountPill(label: '🥉 $bronze Bronze', color: const Color(0xFFD97706)),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white54, fontSize: 10.5),
          ),
        ],
      ),
    );
  }

  Widget _medalCountPill({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Future<void> _copyMedalSummaryToClipboard({
    required int totalUniqueAthletes,
    required int paidUniqueAthletes,
    required int unpaidUniqueAthletes,
    required int totalClosedDivisions,
    required int closed2Count,
    required int closed3Count,
    required int closed4PlusCount,
    required int unmatchedTotalEntries,
    required int unmatchedPaidEntries,
    required int goldClosed,
    required int silverClosed,
    required int bronzeClosed,
    required int totalMedalsClosed,
    required int goldPaidScenario,
    required int silverPaidScenario,
    required int bronzePaidScenario,
    required int totalMedalsPaidScenario,
    required int goldRecommended,
    required int silverRecommended,
    required int bronzeRecommended,
    required int totalMedalsRecommended,
    required int woGoldTotal,
  }) async {
    final eventTitle = (widget.eventTitle ?? 'EVENTO').toUpperCase();
    final scope = _selectedCategory == 'Todas' ? '' : ' ($_selectedCategory)';
    final text = '''📊 *RESUMO DE MEDALHAS — $eventTitle$scope*

👥 *Inscritos ativos:* $totalUniqueAthletes atletas ($paidUniqueAthletes pagos / $unpaidUniqueAthletes pendentes)

⚔️ *Situação das Chaves Hoje:*
• *$totalClosedDivisions chaves já fechadas com luta* ($closed2Count finais diretas, $closed3Count chaves de 3 atletas e $closed4PlusCount chaves de 4+ atletas)
• *$unmatchedTotalEntries atletas ainda sem adversário definido* ($unmatchedPaidEntries pagos) que ainda podem ter lutas casadas.

🏅 *QUANTIDADE DE MEDALHAS PARA COMPRAR:*

1️⃣ *Se contar SÓ as $totalClosedDivisions chaves já fechadas hoje:*
🥇 $goldClosed Ouro | 🥈 $silverClosed Prata | 🥉 $bronzeClosed Bronze (*Total: $totalMedalsClosed medalhas*)

2️⃣ *Projeção Atletas Pagos (casando lutas dos $paidUniqueAthletes pagos):*
🥇 $goldPaidScenario Ouro | 🥈 $silverPaidScenario Prata | 🥉 $bronzePaidScenario Bronze (*Total: $totalMedalsPaidScenario medalhas*)

3️⃣ *RECOMENDADO P/ COMPRA (Todos os $totalUniqueAthletes inscritos casando lutas + margem de segurança):*
🥇 *$goldRecommended Ouro*
🥈 *$silverRecommended Prata*
🥉 *$bronzeRecommended Bronze*
📦 *Total seguro para compra: $totalMedalsRecommended medalhas*
_(Obs: se premiar W.O. individual sem casar os atletas sozinhos: $woGoldTotal Ouros)_''';

    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Resumo de compra de medalhas copiado para a área de transferência!'),
        backgroundColor: Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _statusFilterLabel(String key) {
    switch (key) {
      case 'closed_paid':
        return 'Somente Chaves Fechadas com Pagamento Pago';
      case 'closed_pending':
        return 'Somente Chaves Fechadas com Pagamento Pendente';
      case 'open':
        return 'Somente Chaves Aguardando Fechar Luta (1 atleta / abertas)';
      case 'any_pending':
        return 'Todas as Chaves com Algum Atleta Pendente';
      case 'multi_bracket':
        return 'Chaves com Atletas Escalados em 2+ Chaves';
      default:
        return 'Todas as Chaves';
    }
  }

  Widget _buildMetricCard({
    required double width,
    required String statusKey,
    required String title,
    required String value,
    required String badge,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    final isSelected = _selectedStatusFilter == statusKey && statusKey != 'all';
    return InkWell(
      onTap: () {
        setState(() {
          if (statusKey == 'all') {
            _selectedStatusFilter = 'all';
          } else {
            _selectedStatusFilter = _selectedStatusFilter == statusKey ? 'all' : statusKey;
          }
        });
      },
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: width,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? color : color.withValues(alpha: 0.25),
            width: isSelected ? 1.6 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.2),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 17, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: color.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    Color? selectedColor,
  }) {
    final color = selectedColor ?? widget.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : Colors.white.withValues(alpha: 0.08),
            width: isSelected ? 1.2 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white60,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildDropdownFilter({
    required String label,
    required IconData icon,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    required Widget Function(String item) itemBuilder,
  }) {
    final isFiltered = value != 'Todas' && value != 'Todos';
    final safeValue = items.contains(value) ? value : (items.isNotEmpty ? items.first : value);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: isFiltered ? widget.primary.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isFiltered ? widget.primary.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: isFiltered ? widget.primary : Colors.white38),
          const SizedBox(width: 6),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: safeValue,
              dropdownColor: const Color(0xFF1C1D24),
              borderRadius: BorderRadius.circular(10),
              isDense: true,
              icon: Icon(Icons.arrow_drop_down, size: 18, color: isFiltered ? widget.primary : Colors.white54),
              onChanged: onChanged,
              items: items.map((item) {
                return DropdownMenuItem<String>(
                  value: item,
                  child: itemBuilder(item),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubFilterBar(List<String> availableBelts, List<String> availableWeights) {
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Linha de Sexo e Idade (se é adulto)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text(
                  'SEXO:',
                  style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.1),
                ),
                const SizedBox(width: 6),
                _filterChip(
                  label: 'Todos',
                  isSelected: _selectedGender == 'Todos',
                  onTap: () => setState(() => _selectedGender = 'Todos'),
                ),
                const SizedBox(width: 4),
                _filterChip(
                  label: '♂ Masc',
                  isSelected: _selectedGender == 'Masculino',
                  selectedColor: const Color(0xFF38BDF8),
                  onTap: () => setState(() => _selectedGender = 'Masculino'),
                ),
                const SizedBox(width: 4),
                _filterChip(
                  label: '♀ Fem',
                  isSelected: _selectedGender == 'Feminino',
                  selectedColor: const Color(0xFFEC4899),
                  onTap: () => setState(() => _selectedGender = 'Feminino'),
                ),

                const SizedBox(width: 12),
                Container(width: 1, height: 16, color: Colors.white12),
                const SizedBox(width: 12),

                const Text(
                  'IDADE:',
                  style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.1),
                ),
                const SizedBox(width: 6),
                _filterChip(
                  label: 'Todas',
                  isSelected: _selectedAgeType == 'Todas',
                  onTap: () => setState(() => _selectedAgeType = 'Todas'),
                ),
                const SizedBox(width: 4),
                _filterChip(
                  label: 'Adulto',
                  isSelected: _selectedAgeType == 'Adulto',
                  selectedColor: widget.primary,
                  onTap: () => setState(() => _selectedAgeType = 'Adulto'),
                ),
                const SizedBox(width: 4),
                _filterChip(
                  label: 'Master',
                  isSelected: _selectedAgeType == 'Master',
                  selectedColor: const Color(0xFFF59E0B),
                  onTap: () => setState(() => _selectedAgeType = 'Master'),
                ),
                const SizedBox(width: 4),
                _filterChip(
                  label: 'Kids/Infantil',
                  isSelected: _selectedAgeType == 'Infantil/Kids',
                  selectedColor: const Color(0xFF10B981),
                  onTap: () => setState(() => _selectedAgeType = 'Infantil/Kids'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 2. Linha de Dropdowns: Faixa & Categoria de Peso + Simulador por Idade/Peso (kg)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildDropdownFilter(
                label: 'Faixa',
                icon: Icons.sports_martial_arts_outlined,
                value: _selectedBelt,
                items: availableBelts,
                onChanged: (val) => setState(() => _selectedBelt = val ?? 'Todas'),
                itemBuilder: (b) {
                  if (b == 'Todas') return const Text('Todas as faixas', style: TextStyle(color: Colors.white, fontSize: 12));
                  final dotColor = _getBeltColor(b);
                  final cnt = _countBelt(b);
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Faixa $b',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                      if (cnt > 0) ...[
                        const SizedBox(width: 4),
                        Text(
                          '($cnt)',
                          style: TextStyle(color: widget.primary, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ],
                  );
                },
              ),

              _buildDropdownFilter(
                label: 'Peso',
                icon: Icons.scale_outlined,
                value: _selectedWeight,
                items: availableWeights,
                onChanged: (val) => setState(() => _selectedWeight = val ?? 'Todos'),
                itemBuilder: (w) {
                  final cnt = _countWeight(w);
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        w == 'Todos' ? 'Todos os pesos' : w,
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                      if (w != 'Todos' && cnt > 0) ...[
                        const SizedBox(width: 4),
                        Text(
                          '($cnt)',
                          style: TextStyle(color: widget.primary, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ],
                  );
                },
              ),

              _buildQuickNumericFilterBox(
                controller: _ageInputController,
                valueText: _simulatedAgeText,
                icon: Icons.cake_outlined,
                hint: 'Idade (ex: 22)',
                suffix: 'anos',
                width: 145,
                resolvedBadge: _parsedAgeYears != null ? _resolveAgeGroupFromYears(_parsedAgeYears!) : null,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (val) => setState(() => _simulatedAgeText = val.trim()),
                onClear: () {
                  _ageInputController.clear();
                  setState(() => _simulatedAgeText = '');
                },
              ),

              _buildQuickNumericFilterBox(
                controller: _weightInputController,
                valueText: _simulatedWeightText,
                icon: Icons.monitor_weight_outlined,
                hint: 'Peso kg (ex: 68)',
                suffix: 'kg',
                width: 155,
                resolvedBadge: _parsedWeightKg != null
                    ? _resolveTargetWeightClasses(_parsedWeightKg!, gender: _selectedGender, age: _parsedAgeYears).join(' / ')
                    : null,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                onChanged: (val) => setState(() => _simulatedWeightText = val.trim()),
                onClear: () {
                  _weightInputController.clear();
                  setState(() => _simulatedWeightText = '');
                },
              ),

              if (_parsedAgeYears != null || _parsedWeightKg != null)
                _filterChip(
                  label: _includeNearbyWeights ? '✓ Incluindo chaves próximas (±7kg)' : '+ Mostrar chaves próximas (±7kg)',
                  isSelected: _includeNearbyWeights,
                  selectedColor: const Color(0xFF38BDF8),
                  onTap: () => setState(() => _includeNearbyWeights = !_includeNearbyWeights),
                ),

              if (_hasActiveSubFilters)
                TextButton.icon(
                  onPressed: _clearSubFilters,
                  icon: const Icon(Icons.close, size: 14, color: Colors.orange),
                  label: const Text(
                    'Limpar filtros',
                    style: TextStyle(color: Colors.orange, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickNumericFilterBox({
    required TextEditingController controller,
    required String valueText,
    required IconData icon,
    required String hint,
    required String suffix,
    required double width,
    required String? resolvedBadge,
    required List<TextInputFormatter> inputFormatters,
    required ValueChanged<String> onChanged,
    required VoidCallback onClear,
  }) {
    final isFilled = valueText.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: isFilled ? widget.primary.withValues(alpha: 0.14) : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isFilled ? widget.primary.withValues(alpha: 0.65) : Colors.white.withValues(alpha: 0.08),
          width: isFilled ? 1.2 : 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: isFilled ? widget.primary : Colors.white38),
          const SizedBox(width: 6),
          SizedBox(
            width: isFilled ? 62 : 98,
            child: TextField(
              controller: controller,
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: inputFormatters,
              onChanged: onChanged,
              decoration: InputDecoration(
                isDense: true,
                hintText: hint,
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 11.5, fontWeight: FontWeight.normal),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
              ),
            ),
          ),
          if (isFilled) ...[
            Text(
              suffix,
              style: const TextStyle(color: Colors.white60, fontSize: 11),
            ),
            if (resolvedBadge != null && resolvedBadge.isNotEmpty) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: widget.primary.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  resolvedBadge,
                  style: TextStyle(color: widget.primary, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
            const SizedBox(width: 4),
            InkWell(
              onTap: onClear,
              child: const Icon(Icons.close, size: 14, color: Colors.white54),
            ),
          ],
        ],
      ),
    );
  }

  bool get _shouldShowMatchFinderPanel =>
      _parsedAgeYears != null ||
      _parsedWeightKg != null ||
      (_selectedBelt != 'Todas' && (_selectedWeight != 'Todos' || _selectedGender != 'Todos'));

  Widget _buildMatchFinderPanel(List<dynamic> categoryScope) {
    if (!_shouldShowMatchFinderPanel) return const SizedBox.shrink();

    final simAge = _parsedAgeYears;
    final simKg = _parsedWeightKg;
    final resolvedAgeGroup = simAge != null
        ? _resolveAgeGroupFromYears(simAge)
        : (_selectedAgeType != 'Todas' ? _selectedAgeType : null);
    final resolvedWeightClasses = simKg != null
        ? _resolveTargetWeightClasses(simKg, gender: _selectedGender, age: simAge)
        : (_selectedWeight != 'Todos' ? <String>[_selectedWeight] : <String>[]);
    final adjacentWeightClasses = resolvedWeightClasses.isNotEmpty
        ? _getAdjacentWeightClasses(resolvedWeightClasses)
        : <String>[];

    const beltOrder = ['Branca', 'Cinza', 'Amarela', 'Laranja', 'Verde', 'Azul', 'Roxa', 'Marrom', 'Preta'];

    final exactCandidates = <Map<String, dynamic>>[];
    final nearbyCandidates = <Map<String, dynamic>>[];
    final seenExactKeys = <String>{};
    final seenNearbyKeys = <String>{};

    for (final div in categoryScope) {
      final divKey = (div['divisionKey'] ?? '').toString();
      final divLabel = (div['divisionLabel'] ?? divKey).toString();
      final divCat = _getDivisionCategory(div);
      if (divCat == 'Absoluto' && _selectedCategory != 'Absoluto') continue;

      final divGender = _getDivisionGender(div);
      if (_selectedGender != 'Todos' && divGender.toLowerCase() != _selectedGender.toLowerCase()) {
        continue;
      }

      final divBelt = _getDivisionBelt(div);
      final divWeight = _getDivisionWeight(div);
      final divAgeGroup = _getDivisionAgeGroup(div);

      final assigned = _getAssignedCompetitors(div);
      final isSoloDiv = assigned.length == 1 || (assigned.isEmpty && ((div['athletes'] as List?)?.length ?? 0) == 1);
      final isClosedDiv = assigned.length >= 2;

      final effAthletes = _getEffectiveDivisionAthletes(div);
      final rawAthletes = (div['athletes'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .where((a) => !_isAthleteCancelled(a))
          .toList();

      final poolById = <String, Map<String, dynamic>>{};
      for (final a in [...rawAthletes, ...effAthletes]) {
        final id = (a['registrationId'] ?? a['id'])?.toString() ?? '';
        if (id.isNotEmpty) poolById[id] = a;
      }

      for (final a in poolById.values) {
        final regId = (a['registrationId'] ?? a['id'])?.toString() ?? '';
        final dedupKey = '$regId|$divCat';
        final athBelt = (a['belt']?.toString().trim().isNotEmpty == true)
            ? a['belt'].toString().trim()
            : divBelt;
        final athKg = _parseAthleteKg(a['weight']);
        final athAge = _calculateAthleteAge(a['birthDate']);
        final kgDiff = (simKg != null && athKg != null) ? (athKg - simKg) : null;

        // 1. Checagem de Faixa
        var beltExact = true;
        var beltNearby = false;
        if (_selectedBelt != 'Todas') {
          beltExact = athBelt.toLowerCase() == _selectedBelt.toLowerCase() ||
              divBelt.toLowerCase() == _selectedBelt.toLowerCase();
          if (!beltExact) {
            final idxSel = beltOrder.indexWhere((b) => b.toLowerCase() == _selectedBelt.toLowerCase());
            final idxAth = beltOrder.indexWhere((b) => b.toLowerCase() == athBelt.toLowerCase());
            if (idxSel != -1 && idxAth != -1 && (idxSel - idxAth).abs() == 1) {
              beltNearby = true;
            }
          }
        }

        // 2. Checagem de Idade
        var ageExact = true;
        var ageNearby = false;
        if (simAge != null) {
          ageExact = _divisionMatchesSimulatedAge(div, simAge, allowCompatible: false);
          if (!ageExact) {
            ageNearby = _divisionMatchesSimulatedAge(div, simAge, allowCompatible: true) ||
                (athAge != null && (athAge - simAge).abs() <= 3);
          }
        } else if (_selectedAgeType != 'Todas') {
          final ageLower = divAgeGroup.toLowerCase();
          if (_selectedAgeType == 'Adulto') {
            ageExact = ageLower.contains('adulto') && !ageLower.contains('master') && !ageLower.contains('kids');
            ageNearby = ageLower.contains('master') || ageLower.contains('juvenil');
          } else if (_selectedAgeType == 'Master') {
            ageExact = ageLower.contains('master');
            ageNearby = ageLower.contains('adulto');
          } else if (_selectedAgeType == 'Infantil/Kids') {
            ageExact = divCat == 'KIDS' || ['infantil', 'kids', 'anos', 'mirim'].any((k) => ageLower.contains(k));
          }
        }

        // 3. Checagem de Peso
        var weightExact = true;
        var weightNearby = false;
        if (simKg != null) {
          final targetsForGender = _resolveTargetWeightClasses(simKg, gender: divGender, age: simAge);
          final inTargetClass = targetsForGender.any((t) => t.toLowerCase() == divWeight.toLowerCase());
          final veryCloseKg = kgDiff != null && kgDiff.abs() <= 2.5;
          weightExact = inTargetClass || veryCloseKg;
          if (!weightExact) {
            final adjForGender = _getAdjacentWeightClasses(targetsForGender);
            final inAdjClass = adjForGender.any((t) => t.toLowerCase() == divWeight.toLowerCase());
            final closeKg = kgDiff != null && kgDiff.abs() <= 8.0;
            weightNearby = inAdjClass || closeKg;
          }
        } else if (_selectedWeight != 'Todos') {
          weightExact = divWeight.toLowerCase() == _selectedWeight.toLowerCase();
          if (!weightExact) {
            weightNearby = adjacentWeightClasses.any((w) => w.toLowerCase() == divWeight.toLowerCase());
          }
        }

        final candidateInfo = <String, dynamic>{
          'athlete': a,
          'division': div,
          'divisionKey': divKey,
          'divisionLabel': divLabel,
          'divisionCategory': divCat,
          'gender': divGender,
          'belt': athBelt,
          'weightClass': divWeight,
          'ageGroup': divAgeGroup,
          'athleteKg': athKg,
          'athleteAge': athAge,
          'kgDiff': kgDiff,
          'isSolo': isSoloDiv,
          'isClosed': isClosedDiv,
          'assignedCount': assigned.length,
          'isPaid': !_isAthleteUnpaid(a),
          'beltExact': beltExact,
          'ageExact': ageExact,
          'weightExact': weightExact,
        };

        if (beltExact && ageExact && weightExact) {
          if (seenExactKeys.add(dedupKey)) {
            exactCandidates.add(candidateInfo);
          }
        } else if ((beltExact && ageExact && weightNearby) ||
            (beltExact && ageNearby && (weightExact || weightNearby)) ||
            (beltNearby && ageExact && weightExact)) {
          if (!seenExactKeys.contains(dedupKey) && seenNearbyKeys.add(dedupKey)) {
            final reasons = <String>[];
            if (!weightExact && athKg != null && simKg != null) {
              final sign = kgDiff! >= 0 ? '+' : '';
              reasons.add('Peso próx.: ${athKg.toStringAsFixed(athKg.truncateToDouble() == athKg ? 0 : 1)}kg ($sign${kgDiff.toStringAsFixed(1)}kg)');
            } else if (!weightExact) {
              reasons.add('Cat. vizinha ($divWeight)');
            }
            if (!ageExact) {
              reasons.add('Idade: $divAgeGroup');
            }
            if (!beltExact) {
              reasons.add('Faixa vizinha ($athBelt)');
            }
            candidateInfo['nearbyReason'] = reasons.join(' • ');
            nearbyCandidates.add(candidateInfo);
          }
        }
      }
    }

    int compareCandidates(Map<String, dynamic> a, Map<String, dynamic> b) {
      final soloA = a['isSolo'] == true ? 0 : 1;
      final soloB = b['isSolo'] == true ? 0 : 1;
      if (soloA != soloB) return soloA.compareTo(soloB);
      final diffA = (a['kgDiff'] as double?)?.abs() ?? 999.0;
      final diffB = (b['kgDiff'] as double?)?.abs() ?? 999.0;
      return diffA.compareTo(diffB);
    }

    exactCandidates.sort(compareCandidates);
    nearbyCandidates.sort(compareCandidates);

    final soloExactCount = exactCandidates.where((c) => c['isSolo'] == true).length;
    final profileParts = <String>[];
    if (_selectedGender != 'Todos') profileParts.add(_selectedGender);
    if (_selectedBelt != 'Todas') profileParts.add('Faixa $_selectedBelt');
    if (simAge != null) {
      profileParts.add('$simAge anos ($resolvedAgeGroup)');
    } else if (_selectedAgeType != 'Todas') {
      profileParts.add(_selectedAgeType);
    }
    if (simKg != null) {
      final kgStr = simKg.truncateToDouble() == simKg ? simKg.toInt().toString() : simKg.toString();
      profileParts.add('$kgStr kg (${resolvedWeightClasses.join(' / ')})');
    } else if (_selectedWeight != 'Todos') {
      profileParts.add('Peso $_selectedWeight');
    }

    final hasExact = exactCandidates.isNotEmpty;
    final statusColor = hasExact
        ? const Color(0xFF10B981)
        : (nearbyCandidates.isNotEmpty ? const Color(0xFFF59E0B) : Colors.redAccent);

    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statusColor.withValues(alpha: 0.35), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  hasExact
                      ? Icons.check_circle_outline_rounded
                      : (nearbyCandidates.isNotEmpty ? Icons.person_search_rounded : Icons.search_off_rounded),
                  size: 18,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          hasExact
                              ? 'TEM LUTA! ${exactCandidates.length} atleta(s) na categoria exata'
                              : (nearbyCandidates.isNotEmpty
                                  ? 'Sem atleta na categoria exata • ${nearbyCandidates.length} opção(ões) próxima(s) p/ casar'
                                  : 'Nenhum atleta compatível encontrado para este perfil'),
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (soloExactCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF38BDF8).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.5)),
                            ),
                            child: Text(
                              '🔥 $soloExactCount sem adversário (pronto p/ fechar luta!)',
                              style: const TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Perfil consultado: ${profileParts.join(' • ')}',
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (exactCandidates.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              '🥋 ADVERSÁRIOS NA MESMA CATEGORIA / PESO:',
              style: TextStyle(
                color: Color(0xFF10B981),
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: exactCandidates.map((c) => _buildCandidateChipCard(c, isExact: true)).toList(),
            ),
          ],
          if (nearbyCandidates.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '⚡ OPÇÕES PRÓXIMAS P/ CASAR LUTA (PESO / CATEGORIA VIZINHA):',
                    style: TextStyle(
                      color: Color(0xFFFBBF24),
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                if (!_includeNearbyWeights && (simKg != null || simAge != null))
                  TextButton.icon(
                    onPressed: () => setState(() => _includeNearbyWeights = true),
                    icon: const Icon(Icons.visibility_outlined, size: 13, color: Color(0xFF38BDF8)),
                    label: const Text(
                      'Mostrar chaves próximas abaixo',
                      style: TextStyle(color: Color(0xFF38BDF8), fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: nearbyCandidates.take(8).map((c) => _buildCandidateChipCard(c, isExact: false)).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCandidateChipCard(Map<String, dynamic> c, {required bool isExact}) {
    final a = c['athlete'] as Map<String, dynamic>;
    final name = (a['name'] ?? 'Atleta').toString();
    final academy = (a['academy'] ?? '').toString().trim();
    final photoUrl = a['photoUrl']?.toString();
    final gender = (c['gender'] ?? '').toString();
    final belt = (c['belt'] ?? '').toString();
    final weightClass = (c['weightClass'] ?? '').toString();
    final ageGroup = (c['ageGroup'] ?? '').toString();
    final divCat = (c['divisionCategory'] ?? '').toString();
    final athKg = c['athleteKg'] as double?;
    final athAge = c['athleteAge'] as int?;
    final kgDiff = c['kgDiff'] as double?;
    final isSolo = c['isSolo'] == true;
    final isClosed = c['isClosed'] == true;
    final isPaid = c['isPaid'] == true;
    final nearbyReason = c['nearbyReason'] as String?;
    final beltColor = _getBeltColor(belt);

    final kgText = athKg != null
        ? '${athKg.toStringAsFixed(athKg.truncateToDouble() == athKg ? 0 : 1)} kg'
        : weightClass;
    String? diffText;
    if (kgDiff != null) {
      if (kgDiff.abs() < 0.5) {
        diffText = 'mesmo peso';
      } else {
        final sign = kgDiff > 0 ? '+' : '';
        diffText = '$sign${kgDiff.toStringAsFixed(kgDiff.truncateToDouble() == kgDiff ? 0 : 1)} kg';
      }
    }

    return InkWell(
      onTap: () {
        _searchController.text = name;
        setState(() {
          if (!isExact) _includeNearbyWeights = true;
          _searchQuery = name;
        });
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minWidth: 250, maxWidth: 340),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF14161D),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSolo
                ? const Color(0xFF38BDF8).withValues(alpha: 0.65)
                : (isExact ? const Color(0xFF10B981).withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.12)),
            width: isSolo ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _athleteAvatar(name, photoUrl, size: 36, radius: 8),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: isSolo
                              ? const Color(0xFF38BDF8).withValues(alpha: 0.18)
                              : (isClosed
                                  ? const Color(0xFF10B981).withValues(alpha: 0.15)
                                  : Colors.orange.withValues(alpha: 0.18)),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isSolo
                              ? '⚡ SEM ADVERSÁRIO'
                              : (isClosed ? '⚔️ JÁ CASADO' : '⏳ P/ ESCALAR'),
                          style: TextStyle(
                            color: isSolo
                                ? const Color(0xFF38BDF8)
                                : (isClosed ? const Color(0xFF10B981) : Colors.orangeAccent),
                            fontSize: 8.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 5,
                    runSpacing: 3,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '$divCat • ${gender == 'Feminino' ? '♀ Fem' : '♂ Masc'}',
                        style: TextStyle(
                          color: gender == 'Feminino' ? const Color(0xFFF472B6) : const Color(0xFF38BDF8),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Row(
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
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      Text(
                        '• $kgText ($weightClass)',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                      if (diffText != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                          decoration: BoxDecoration(
                            color: widget.primary.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            diffText,
                            style: TextStyle(color: widget.primary, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      Text(
                        '• ${athAge != null ? '${athAge}a ($ageGroup)' : ageGroup}',
                        style: const TextStyle(color: Colors.white70, fontSize: 10),
                      ),
                    ],
                  ),
                  if (nearbyReason != null && nearbyReason.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      nearbyReason,
                      style: const TextStyle(color: Color(0xFFFBBF24), fontSize: 9.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                  if (academy.isNotEmpty || !isPaid) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (academy.isNotEmpty)
                          Flexible(
                            child: Text(
                              academy,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white38, fontSize: 9.5),
                            ),
                          ),
                        if (!isPaid) ...[
                          if (academy.isNotEmpty) const SizedBox(width: 6),
                          const Text(
                            '⚠️ Pgto Pendente',
                            style: TextStyle(color: Color(0xFFFBBF24), fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _divisionBadge({
    required String label,
    IconData? icon,
    Color? dotColor,
    Color color = Colors.white70,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
          ] else if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _ageInputController.dispose();
    _weightInputController.dispose();
    super.dispose();
  }

  bool _divisionMatchesAthlete(dynamic division, String query) {
    if (query.trim().isEmpty) return true;
    final q = query.trim().toLowerCase();

    final divLabel = (division['divisionLabel'] ?? division['divisionKey'] ?? '').toString().toLowerCase();
    if (divLabel.contains(q)) return true;

    final athletes = division['athletes'] as List<dynamic>? ?? [];
    for (final a in athletes) {
      if (a is Map<String, dynamic> && _isAthleteCancelled(a)) continue;
      final name = (a['name'] ?? '').toString().toLowerCase();
      final academy = (a['academy'] ?? '').toString().toLowerCase();
      final weight = (a['weight'] ?? '').toString().toLowerCase();
      final belt = (a['belt'] ?? '').toString().toLowerCase();
      if (name.contains(q) || academy.contains(q) || '${weight}kg'.contains(q) || belt.contains(q)) {
        return true;
      }
    }

    final key = division['divisionKey'] as String?;
    if (key != null) {
      final bracketData = _brackets[key];
      final bracket = bracketData?['bracket'] as Map<String, dynamic>?;
      final rounds = bracket?['rounds'] as List<dynamic>? ?? [];
      for (final r in rounds) {
        final matches = r['matches'] as List<dynamic>? ?? [];
        for (final m in matches) {
          final compA = m['competitorA'] as Map<String, dynamic>?;
          final compB = m['competitorB'] as Map<String, dynamic>?;
          final nameA = _isAthleteCancelled(compA) ? '' : (compA?['name'] ?? '').toString().toLowerCase();
          final nameB = _isAthleteCancelled(compB) ? '' : (compB?['name'] ?? '').toString().toLowerCase();
          if (nameA.contains(q) || nameB.contains(q)) return true;
        }
      }
    }

    return false;
  }

  List<String> _matchingAthletesInDivision(dynamic division, String query) {
    if (query.trim().isEmpty) return [];
    final q = query.trim().toLowerCase();
    final matches = <String>{};

    final athletes = division['athletes'] as List<dynamic>? ?? [];
    for (final a in athletes) {
      if (a is Map<String, dynamic> && _isAthleteCancelled(a)) continue;
      final name = (a['name'] ?? '').toString().trim();
      if (name.toLowerCase().contains(q)) matches.add(name);
    }

    final key = division['divisionKey'] as String?;
    if (key != null) {
      final bracketData = _brackets[key];
      final bracket = bracketData?['bracket'] as Map<String, dynamic>?;
      final rounds = bracket?['rounds'] as List<dynamic>? ?? [];
      for (final r in rounds) {
        final rMatches = r['matches'] as List<dynamic>? ?? [];
        for (final m in rMatches) {
          final compA = m['competitorA'] as Map<String, dynamic>?;
          final compB = m['competitorB'] as Map<String, dynamic>?;
          final nameA = _isAthleteCancelled(compA) ? '' : (compA?['name'] ?? '').toString().trim();
          final nameB = _isAthleteCancelled(compB) ? '' : (compB?['name'] ?? '').toString().trim();
          if (nameA.isNotEmpty && nameA.toLowerCase().contains(q)) matches.add(nameA);
          if (nameB.isNotEmpty && nameB.toLowerCase().contains(q)) matches.add(nameB);
        }
      }
    }

    return matches.toList();
  }

  GlobalKey _repaintKeyFor(String divisionKey) => _repaintKeys.putIfAbsent(divisionKey, () => GlobalKey());

  Future<void> _loadAll() async {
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
      setState(() => _divisions = divisions);

      for (final division in divisions) {
        final key = division['divisionKey'] as String?;
        final count = division['athleteCount'] as int? ?? (division['athletes'] as List?)?.length ?? 0;
        if (key != null) await _ensureBracket(client, token, key, count);
      }

      if (!mounted) return;
      setState(() => _isLoading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // Toda divisão ganha um template vazio na hora,
  // para a chave já aparecer pronta pra preenchimento manual (sem sorteio
  // automático e sem bloquear por "< 2 atletas").
  Future<void> _ensureBracket(dynamic client, String token, String divisionKey, [int? athleteCount]) async {
    try {
      var data = await client.query('events:getBracket', {
        'token': token,
        'eventId': widget.eventId,
        'divisionKey': divisionKey,
      }) as Map<String, dynamic>?;

      final rounds = (data?['bracket'] as Map<String, dynamic>?)?['rounds'] as List<dynamic>? ?? [];
      final round0Matches = (rounds.isNotEmpty ? (rounds[0]['matches'] as List<dynamic>? ?? []) : []);
      final currentSlots = round0Matches.length * 2;

      // Se a chave não existe, ou se tem mais atletas do que as vagas da 1ª rodada (ex: 3 atletas mas só 2 vagas)
      final needsResize = athleteCount != null && athleteCount > currentSlots && currentSlots > 0;

      if (data == null || rounds.isEmpty || needsResize) {
        await client.mutation('events:generateBracket', {
          'token': token,
          'eventId': widget.eventId,
          'divisionKey': divisionKey,
          if (athleteCount != null && athleteCount > 2) 'desiredSize': athleteCount >= 3 ? 4 : 2,
        });
        data = await client.query('events:getBracket', {
          'token': token,
          'eventId': widget.eventId,
          'divisionKey': divisionKey,
        }) as Map<String, dynamic>?;
      } else {
        // Limpa automaticamente qualquer atleta cancelado que tenha ficado preso na chave
        var purgedCancelled = false;
        for (final m in round0Matches) {
          final matchId = m['matchId']?.toString();
          if (matchId == null) continue;
          final compA = m['competitorA'] as Map<String, dynamic>?;
          final compB = m['competitorB'] as Map<String, dynamic>?;
          if (_isAthleteCancelled(compA)) {
            await client.mutation('events:setMatchCompetitor', {
              'token': token,
              'eventId': widget.eventId,
              'divisionKey': divisionKey,
              'matchId': matchId,
              'slot': 'A',
              'registrationId': null,
            });
            purgedCancelled = true;
          }
          if (_isAthleteCancelled(compB)) {
            await client.mutation('events:setMatchCompetitor', {
              'token': token,
              'eventId': widget.eventId,
              'divisionKey': divisionKey,
              'matchId': matchId,
              'slot': 'B',
              'registrationId': null,
            });
            purgedCancelled = true;
          }
        }
        if (purgedCancelled) {
          data = await client.query('events:getBracket', {
            'token': token,
            'eventId': widget.eventId,
            'divisionKey': divisionKey,
          }) as Map<String, dynamic>?;
        }
      }

      if (!mounted) return;
      setState(() => _brackets[divisionKey] = data);
    } catch (e) {
      if (!mounted) return;
      setState(() => _brackets[divisionKey] = null);
    }
  }

  Future<void> _ensureBracketForce(String divisionKey, {int? desiredSize}) async {
    setState(() => _isBusy = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('events:generateBracket', {
        'token': token,
        'eventId': widget.eventId,
        'divisionKey': divisionKey,
        if (desiredSize != null) 'desiredSize': desiredSize,
      });
      final data = await client.query('events:getBracket', {
        'token': token,
        'eventId': widget.eventId,
        'divisionKey': divisionKey,
      }) as Map<String, dynamic>?;

      if (!mounted) return;
      setState(() => _brackets[divisionKey] = data);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(desiredSize != null
              ? 'Chave ajustada para $desiredSize vagas!'
              : 'Chave gerada com sucesso!'),
          backgroundColor: Colors.green.shade800,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao gerar chave: ${e.toString().replaceAll('Exception: ', '')}'),
          backgroundColor: Colors.red.shade900,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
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
      return Tooltip(
        message: 'Clique para copiar a foto de $name',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _copyOrShowAthletePhoto(name, url),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _athleteInitialBox(name, size: size, radius: radius),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return _athleteInitialBox(name, size: size, radius: radius);
                },
              ),
            ),
          ),
        ),
      );
    }
    return _athleteInitialBox(name, size: size, radius: radius);
  }

  Future<void> _copyOrShowAthletePhoto(String name, String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.greenAccent, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text('Foto de $name copiada!')),
          ],
        ),
        backgroundColor: const Color(0xFF1E293B),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: 'Ver / Baixar',
          textColor: widget.primary,
          onPressed: () => _showPhotoPreviewDialog(name, url),
        ),
      ),
    );
  }

  void _showPhotoPreviewDialog(String name, String url) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF18181B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white54, size: 20),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360, maxHeight: 360),
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(Icons.broken_image, size: 64, color: Colors.white38),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: url));
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Foto de $name copiada para a área de transferência!')),
                    );
                  },
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copiar Imagem'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.primary,
                    foregroundColor: Colors.black,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => launchUrlString(url, mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Abrir Imagem'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setWinner(String divisionKey, String matchId, String? winnerId) async {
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
        _brackets[divisionKey] = updated;
        _isBusy = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
      setState(() => _isBusy = false);
    }
  }

  Future<void> _setCompetitor(String divisionKey, String matchId, String slot, String? registrationId) async {
    setState(() => _isBusy = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final updated = await client.mutation('events:setMatchCompetitor', {
        'token': token,
        'eventId': widget.eventId,
        'divisionKey': divisionKey,
        'matchId': matchId,
        'slot': slot,
        'registrationId': registrationId,
      }) as Map<String, dynamic>?;

      if (!mounted) return;
      setState(() {
        _brackets[divisionKey] = updated;
        _isBusy = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
      setState(() => _isBusy = false);
    }
  }

  Future<bool> _confirmDelete({String? label, bool all = false}) async {
    if (all) {
      if (_divisions.isEmpty) return false;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Desfazer todas as chaves', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: const Text(
            'Isso remove todas as chaves montadas. Os resultados das lutas serão perdidos.',
            style: TextStyle(color: Colors.white70),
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

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Desfazer chave — ${label ?? 'Divisão'}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text(
          'A chave desta divisão será limpa e ficará vazia. Você poderá preenchê-la novamente.',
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

  Future<void> _deleteBracket({String? divisionKey, String? label, bool all = false}) async {
    final confirmed = await _confirmDelete(label: label, all: all);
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

      if (all) {
        _brackets.clear();
        for (final division in _divisions) {
          final key = division['divisionKey'] as String?;
          if (key != null) await _ensureBracket(client, token, key);
        }
      } else if (divisionKey != null) {
        _brackets.remove(divisionKey);
        await _ensureBracket(client, token, divisionKey);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _shareBracketImage(String divisionKey, String label) async {
    if (_sharingKeys.contains(divisionKey)) return;
    setState(() => _sharingKeys.add(divisionKey));
    try {
      final boundary = _repaintKeyFor(divisionKey).currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw Exception('Chaveamento ainda não está pronto para exportar.');

      final image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();

      final slug = label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, name: 'chaveamento_$slug.png', mimeType: 'image/png')],
          text: 'Chaveamento — $label',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
    } finally {
      if (mounted) setState(() => _sharingKeys.remove(divisionKey));
    }
  }

  Future<void> _exportAllBrackets([List<dynamic>? targetDivisions]) async {
    if (_isExportingAll) return;
    final list = targetDivisions ?? _divisions;
    if (list.isEmpty) return;

    setState(() => _isExportingAll = true);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final eventTitle = widget.eventTitle ?? 'Campeonato de Jiu-Jitsu';
      final pdfBytes = await EventBracketPdfExport.buildBracketsPdf(
        divisions: list,
        bracketsData: _brackets,
        eventTitle: eventTitle,
        categoryFilter: _selectedCategory,
      );

      final catSlug = _selectedCategory == 'Todas'
          ? 'todas'
          : _selectedCategory.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
      final fileName = 'chaves_${catSlug}_${widget.eventId}.pdf';

      if (!mounted) return;
      await PdfPreviewPage.open(
        context,
        pdfBytes: pdfBytes,
        title: 'Chaves — $eventTitle',
        filename: fileName,
      );

      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('${list.length} chave(s) exportadas em PDF com sucesso!'),
          backgroundColor: Colors.green.shade800,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Erro ao exportar chaves: ${e.toString().replaceAll('Exception: ', '')}'),
          backgroundColor: Colors.red.shade900,
        ),
      );
    } finally {
      if (mounted) setState(() => _isExportingAll = false);
    }
  }

  String _buildDivisionWhatsAppText(dynamic division) {
    final key = division['divisionKey'] as String? ?? '';
    final label = division['divisionLabel'] as String? ?? key;
    final athletes = (division['athletes'] as List<dynamic>? ?? [])
        .map((a) => a as Map<String, dynamic>)
        .toList();

    final buffer = StringBuffer();
    buffer.writeln('🥋 *${label.toUpperCase()}*');
    buffer.writeln('👥 *Atletas inscritos (${athletes.length}):*');
    for (var i = 0; i < athletes.length; i++) {
      final a = athletes[i];
      final name = a['name']?.toString() ?? 'Atleta';
      final isPaid = a['isPaid'] == true ||
          (a['paymentStatus'] != 'pending' &&
              a['payment_status'] != 'pending' &&
              a['status'] == 'paid');
      final warning = !isPaid ? ' ⚠️ *(Pagamento Pendente)*' : '';
      buffer.writeln('  ${i + 1}. $name$warning');
    }

    final data = _brackets[key];
    final bracket = data?['bracket'] as Map<String, dynamic>?;
    final rounds = bracket?['rounds'] as List<dynamic>? ?? [];

    if (rounds.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('⚔️ *Chaveamento / Lutas:*');
      for (final r in rounds) {
        final roundIdx = r['roundIndex'] ?? 0;
        final matches = r['matches'] as List<dynamic>? ?? [];
        final roundTitle = (matches.length == 1)
            ? 'FINAL'
            : (matches.length == 2 ? 'SEMIFINAIS' : 'RODADA ${roundIdx + 1}');
        buffer.writeln('• *$roundTitle:*');
        for (var mIdx = 0; mIdx < matches.length; mIdx++) {
          final m = matches[mIdx];
          final compA = m['competitorA'];
          final compB = m['competitorB'];
          final nameA = compA?['name']?.toString() ?? '—';
          final nameB = compB?['name']?.toString() ?? '—';
          final winnerId = m['winnerId'] as String?;
          final winA = winnerId != null && winnerId == compA?['id'] ? ' 🏆' : '';
          final winB = winnerId != null && winnerId == compB?['id'] ? ' 🏆' : '';
          buffer.writeln('   Luta ${mIdx + 1}: $nameA$winA  🆚  $nameB$winB');
        }
      }
    }

    return buffer.toString();
  }

  String _buildAllWhatsAppText([List<dynamic>? targetDivisions]) {
    final list = targetDivisions ?? _divisions;
    final buffer = StringBuffer();
    final catHeader = _selectedCategory == 'Todas' ? 'OFICIAL' : _selectedCategory.toUpperCase();
    buffer.writeln('🥋 *CHAVEAMENTO $catHeader — EVENTO* 🥋');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    for (final div in list) {
      buffer.writeln(_buildDivisionWhatsAppText(div));
      buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    }
    buffer.writeln('📱 *Gerado via FitFlow*');
    return buffer.toString();
  }

  Future<void> _shareWhatsAppList({dynamic division, List<dynamic>? targetDivisions}) async {
    final text = division != null
        ? _buildDivisionWhatsAppText(division)
        : _buildAllWhatsAppText(targetDivisions);

    await Clipboard.setData(ClipboardData(text: text));

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.greenAccent, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Lista copiada! Abrindo WhatsApp para compartilhar...',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        backgroundColor: Color(0xFF1E293B),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 3),
      ),
    );

    await SharePlus.instance.share(
      ShareParams(
        text: text,
      ),
    );
  }

  Future<void> _exportSingleBracketPdf(dynamic division) async {
    try {
      final label = EventBracketPdfExport.cleanDivisionLabel(division);
      final eventTitle = widget.eventTitle ?? 'Campeonato de Jiu-Jitsu';

      final pdfBytes = await EventBracketPdfExport.buildBracketsPdf(
        divisions: [division],
        bracketsData: _brackets,
        eventTitle: eventTitle,
      );

      final slug = label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
      final fileName = 'chave_$slug.pdf';

      if (!mounted) return;
      await PdfPreviewPage.open(
        context,
        pdfBytes: pdfBytes,
        title: 'Chave — $label',
        filename: fileName,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao exportar PDF: ${e.toString().replaceAll('Exception: ', '')}'),
          backgroundColor: Colors.red.shade900,
        ),
      );
    }
  }

  String _buildShortTvDisplayUrl(String matId) {
    final scheme = Uri.base.scheme;
    final origin = (scheme == 'http' || scheme == 'https')
        ? Uri.base.origin
        : 'https://openitapipoca.com.br';
    return '$origin/tatame$matId';
  }

  Future<void> _openInAppScoreboardController({
    String matId = '1',
    String? divisionKey,
  }) async {
    await showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) {
        return Dialog.fullscreen(
          backgroundColor: const Color(0xFF07080C),
          child: BjjScoreboardTelaoPage(
            eventId: widget.eventId,
            initialMatId: matId,
            initialDivisionKey: divisionKey,
            tvDisplayOnly: false,
            onCloseController: () => Navigator.of(ctx).pop(),
            onAdvanceWinnerInBracket: (divKey, matchId, winId) =>
                _setWinner(divKey, matchId, winId),
          ),
        );
      },
    );
  }

  Future<void> _openScoreboardTvOptions({String? divisionKey, String? divisionLabel}) async {
    String selectedMat = '1';
    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final tvShortUrl = _buildShortTvDisplayUrl(selectedMat);
            return AlertDialog(
              backgroundColor: const Color(0xFF14161F),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: const Color(0xFFFBBF24).withValues(alpha: 0.4)),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBBF24).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.tv_rounded, color: Color(0xFFFBBF24), size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Placar da TV + Controle pelo App',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        if (divisionLabel != null)
                          Text(
                            divisionLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Color(0xFFFBBF24), fontSize: 11.5),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 520,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '1️⃣ Escolha qual Tatame você vai controlar:',
                      style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final m in const ['1', '2', '3']) ...[
                          Expanded(
                            child: InkWell(
                              onTap: () => setModalState(() => selectedMat = m),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: selectedMat == m
                                      ? const Color(0xFFFBBF24).withValues(alpha: 0.2)
                                      : Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: selectedMat == m ? const Color(0xFFFBBF24) : Colors.white12,
                                    width: selectedMat == m ? 1.6 : 1.0,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'TATAME $m',
                                  style: TextStyle(
                                    color: selectedMat == m ? const Color(0xFFFBBF24) : Colors.white70,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (m != '3') const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      '2️⃣ Na Smart TV, digite apenas este link curto (abre 100% limpo, só visualização, sem login):',
                      style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.tv_rounded, color: Color(0xFF10B981), size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SelectableText(
                              tvShortUrl,
                              style: const TextStyle(
                                color: Color(0xFF34D399),
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () async {
                              await Clipboard.setData(ClipboardData(text: tvShortUrl));
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Link da TV copiado: $tvShortUrl'),
                                  backgroundColor: const Color(0xFF10B981),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.copy_rounded, size: 14, color: Color(0xFF34D399)),
                                  SizedBox(width: 4),
                                  Text(
                                    'Copiar',
                                    style: TextStyle(
                                      color: Color(0xFF34D399),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '3️⃣ Clique abaixo para controlar os pontos, tempo e lutas direto por aqui no App (tudo atualiza na TV do /tatame automaticamente!):',
                      style: TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Fechar', style: TextStyle(color: Colors.white54)),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    launchUrlString(tvShortUrl, webOnlyWindowName: '_blank');
                  },
                  icon: const Icon(Icons.tv_rounded, size: 15, color: Color(0xFF38BDF8)),
                  label: Text(
                    'Testar /tatame$selectedMat',
                    style: const TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: const Color(0xFF38BDF8).withValues(alpha: 0.5)),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFBBF24)),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openInAppScoreboardController(
                      matId: selectedMat,
                      divisionKey: divisionKey,
                    );
                  },
                  icon: const Icon(Icons.sports_esports_rounded, size: 18, color: Colors.black),
                  label: Text(
                    'Controlar Tatame $selectedMat pelo App',
                    style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final availableCategories = _getAvailableCategories();

    final currentCategoryDivisions = _selectedCategory == 'Todas'
        ? _divisions
        : _divisions.where((d) => _getDivisionCategory(d) == _selectedCategory).toList();

    final availableBelts = _getAvailableBelts(currentCategoryDivisions);
    final availableWeights = _getAvailableWeights(currentCategoryDivisions);

    final filteredDivisions = currentCategoryDivisions.where(_divisionMatchesFilters).toList();

    final visibleDivisions = _searchQuery.isEmpty
        ? filteredDivisions
        : filteredDivisions.where((d) => _divisionMatchesAthlete(d, _searchQuery)).toList();

    final globalMatches = _searchQuery.isNotEmpty && visibleDivisions.isEmpty
        ? _divisions.where((d) => _divisionMatchesAthlete(d, _searchQuery)).toList()
        : <dynamic>[];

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
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () => _openScoreboardTvOptions(),
                    icon: const Icon(Icons.tv_rounded, size: 15, color: Color(0xFFFBBF24)),
                    label: const Text(
                      'Placar TV (Link Público)',
                      style: TextStyle(color: Color(0xFFFBBF24), fontSize: 12, fontWeight: FontWeight.w900),
                    ),
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFFFBBF24).withValues(alpha: 0.12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: const Color(0xFFFBBF24).withValues(alpha: 0.4)),
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _isExportingAll || _isBusy
                        ? null
                        : () => _shareWhatsAppList(targetDivisions: filteredDivisions),
                    icon: const Icon(Icons.chat_outlined, size: 15, color: Color(0xFF25D366)),
                    label: Text(
                      _hasActiveSubFilters
                          ? 'WhatsApp (Filtradas)'
                          : (_selectedCategory == 'Todas' ? 'Lista WhatsApp' : 'WhatsApp ($_selectedCategory)'),
                      style: const TextStyle(color: Color(0xFF25D366), fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _isExportingAll || _isBusy
                        ? null
                        : () => _exportAllBrackets(filteredDivisions),
                    icon: _isExportingAll
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(Icons.picture_as_pdf_outlined, size: 15, color: widget.primary),
                    label: Text(
                      _isExportingAll
                          ? 'Exportando...'
                          : _hasActiveSubFilters
                              ? 'PDF (Filtradas)'
                              : (_selectedCategory == 'Todas' ? 'Todas em PDF' : 'PDF ($_selectedCategory)'),
                      style: TextStyle(color: widget.primary, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _isBusy || _isExportingAll ? null : () => _deleteBracket(all: true),
                    icon: Icon(Icons.delete_outline, size: 15, color: Colors.red.shade300),
                    label: Text('Desfazer todas', style: TextStyle(color: Colors.red.shade300, fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
          ],
        ),
        if (!_isLoading && _divisions.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildSummaryCardsSection(currentCategoryDivisions),
          const SizedBox(height: 14),
          _buildCategoryTabs(availableCategories),
          _buildSubFilterBar(availableBelts, availableWeights),
          _buildMatchFinderPanel(currentCategoryDivisions),
          Container(
            margin: const EdgeInsets.only(top: 8, bottom: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _searchQuery.isNotEmpty
                    ? widget.primary.withValues(alpha: 0.5)
                    : Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
              decoration: InputDecoration(
                hintText: _selectedCategory == 'Todas'
                    ? 'Pesquisar atleta na chave (ex: Alfonso Pinto)...'
                    : 'Pesquisar atleta em $_selectedCategory (ex: Alfonso Pinto)...',
                hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 13),
                prefixIcon: Icon(
                  Icons.search,
                  size: 20,
                  color: _searchQuery.isNotEmpty ? widget.primary : Colors.white38,
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18, color: Colors.white60),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        tooltip: 'Limpar pesquisa',
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
          ),
          if (_searchQuery.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Icon(Icons.filter_alt_outlined, size: 14, color: widget.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      visibleDivisions.isEmpty
                          ? 'Nenhuma chave encontrada em "$_selectedCategory" com o atleta "$_searchQuery"'
                          : '${visibleDivisions.length} chave(s) encontrada(s) com "$_searchQuery"',
                      style: TextStyle(
                        color: visibleDivisions.isEmpty ? Colors.orange.shade300 : widget.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Limpar filtro', style: TextStyle(color: Colors.white54, fontSize: 11)),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 6),
        if (_isLoading)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(strokeWidth: 2)))
        else if (_error != null)
          _messageCard(_error!, isError: true)
        else if (_divisions.isEmpty)
          _messageCard('Nenhum inscrito no evento para montar divisões.')
        else if (visibleDivisions.isEmpty) ...[
          if (_searchQuery.isNotEmpty && globalMatches.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: widget.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: widget.primary.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 20, color: widget.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'O atleta "$_searchQuery" foi encontrado na tela ${_getDivisionCategory(globalMatches.first)}.',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _selectedCategory = _getDivisionCategory(globalMatches.first)),
                    style: TextButton.styleFrom(
                      foregroundColor: widget.primary,
                      backgroundColor: widget.primary.withValues(alpha: 0.15),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    ),
                    child: Text('Ver em ${_getDivisionCategory(globalMatches.first)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            )
          else if (_searchQuery.isNotEmpty)
            _messageCard(
              'Nenhuma chave contém o atleta "$_searchQuery" com os filtros selecionados. Verifique a grafia ou limpe os filtros.',
            )
          else if (_hasActiveSubFilters)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                children: [
                  const Text(
                    'Nenhuma chave encontrada para os filtros selecionados.',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _clearSubFilters,
                    style: TextButton.styleFrom(
                      foregroundColor: widget.primary,
                      backgroundColor: widget.primary.withValues(alpha: 0.12),
                    ),
                    child: const Text('Limpar filtros de Sexo / Faixa / Peso', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            )
          else
            _messageCard(
              'Nenhuma chave na categoria "$_selectedCategory". Alterne para outra tela ou aba acima.',
            ),
        ] else
          for (var i = 0; i < visibleDivisions.length; i++) ...[
            if (i > 0) const SizedBox(height: 28),
            _buildDivisionBracketCard(visibleDivisions[i]),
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

  Widget _buildDivisionBracketCard(dynamic division) {
    final key = division['divisionKey'] as String? ?? '';
    final label = division['divisionLabel'] as String? ?? key;
    final athletes = (division['athletes'] as List<dynamic>? ?? [])
        .map((a) => a as Map<String, dynamic>)
        .where((a) => !_isAthleteCancelled(a))
        .toList();
    final count = athletes.length;

    final data = _brackets[key];
    final bracket = data?['bracket'] as Map<String, dynamic>? ?? {};
    final rounds = bracket['rounds'] as List<dynamic>? ?? [];
    final isSharing = _sharingKeys.contains(key);
    final matchedAthletes = _matchingAthletesInDivision(division, _searchQuery);
    final assignedCompetitors = _getAssignedCompetitors(division);

    final allDivAthletesById = <String, Map<String, dynamic>>{};
    for (final a in [...athletes, ...assignedCompetitors]) {
      final id = (a['registrationId'] ?? a['id'])?.toString();
      if (id != null && id.isNotEmpty) {
        allDivAthletesById[id] = a;
      }
    }
    final checkPool = assignedCompetitors.isNotEmpty
        ? assignedCompetitors
        : allDivAthletesById.values.toList();
    final unpaidAthletes = checkPool.where(_isAthleteUnpaid).toList();

    final isClosed = assignedCompetitors.length >= 2;
    final isClosedPaid = isClosed && unpaidAthletes.isEmpty;

    final multiMap = _getMultiBracketAthletesMap();
    final multiBracketNames = <String>[];
    for (final a in assignedCompetitors) {
      final id = (a['registrationId'] ?? a['id'])?.toString();
      if (id != null && multiMap.containsKey(id)) {
        final name = (a['name'] ?? 'Atleta').toString();
        final countDivs = multiMap[id]!.length;
        multiBracketNames.add('$name ($countDivs chaves)');
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (isClosedPaid)
                        _divisionBadge(
                          label: 'Fechada • Paga',
                          icon: Icons.verified_rounded,
                          color: const Color(0xFF10B981),
                        )
                      else if (isClosed)
                        _divisionBadge(
                          label: 'Fechada • Pgto Pendente',
                          icon: Icons.warning_amber_rounded,
                          color: const Color(0xFFFBBF24),
                        )
                      else if (assignedCompetitors.length == 1 || (assignedCompetitors.isEmpty && count == 1))
                        _divisionBadge(
                          label: 'Sem Adversário (1 Atleta)',
                          icon: Icons.person_search_rounded,
                          color: const Color(0xFF38BDF8),
                        )
                      else
                        _divisionBadge(
                          label: 'Falta Escalar',
                          icon: Icons.hourglass_top_rounded,
                          color: const Color(0xFFF97316),
                        ),
                      _divisionBadge(
                        label: _getDivisionGender(division),
                        icon: _getDivisionGender(division) == 'Feminino' ? Icons.female : Icons.male,
                        color: _getDivisionGender(division) == 'Feminino'
                            ? const Color(0xFFEC4899)
                            : const Color(0xFF38BDF8),
                      ),
                      _divisionBadge(
                        label: 'Faixa ${_getDivisionBelt(division)}',
                        dotColor: _getBeltColor(_getDivisionBelt(division)),
                      ),
                      _divisionBadge(
                        label: _getDivisionWeight(division),
                        icon: Icons.scale_outlined,
                        color: Colors.white70,
                      ),
                      _divisionBadge(
                        label: _getDivisionAgeGroup(division),
                        icon: Icons.calendar_today_outlined,
                        color: _isDivisionAdult(division) ? widget.primary : const Color(0xFFF59E0B),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    assignedCompetitors.isNotEmpty && assignedCompetitors.length != count
                        ? '$count inscrito${count == 1 ? '' : 's'} na divisão • ${assignedCompetitors.length} escalado${assignedCompetitors.length == 1 ? '' : 's'} na chave'
                        : '$count atleta${count == 1 ? '' : 's'}',
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                  if (multiBracketNames.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFA855F7).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFA855F7).withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.swap_horiz_rounded, size: 13, color: Color(0xFFA855F7)),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Em múltiplas chaves: ${multiBracketNames.join(', ')}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Color(0xFFD8B4FE), fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (matchedAthletes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: widget.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: widget.primary.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.person_pin_circle, size: 13, color: widget.primary),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Atleta: ${matchedAthletes.join(', ')}',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: widget.primary, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (unpaidAthletes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBBF24).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFFBBF24).withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.warning_amber_rounded, size: 13, color: Color(0xFFFBBF24)),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${unpaidAthletes.length} com pagamento pendente (${unpaidAthletes.map((a) => a['name']).join(', ')})',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              onPressed: () => _openScoreboardTvOptions(divisionKey: key, divisionLabel: label),
              icon: const Icon(Icons.tv_rounded, size: 18, color: Color(0xFFFBBF24)),
              tooltip: 'Abrir esta chave no Placar de TV (Link Público)',
            ),
            IconButton(
              onPressed: () => _shareWhatsAppList(division: division),
              icon: const Icon(Icons.chat_outlined, size: 18, color: Color(0xFF25D366)),
              tooltip: 'Copiar e enviar lista desta chave no WhatsApp',
            ),
            IconButton(
              onPressed: rounds.isEmpty ? null : () => _exportSingleBracketPdf(division),
              icon: Icon(Icons.picture_as_pdf_outlined, size: 18, color: widget.primary),
              tooltip: 'Exportar PDF desta chave',
            ),
            IconButton(
              onPressed: isSharing || rounds.isEmpty ? null : () => _shareBracketImage(key, label),
              icon: isSharing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.image_outlined, size: 18, color: Colors.white70),
              tooltip: 'Compartilhar chaveamento como imagem',
            ),
            PopupMenuButton<int>(
              tooltip: 'Formato / Vagas da chave',
              icon: const Icon(Icons.tune_outlined, size: 18, color: Colors.white70),
              color: const Color(0xFF1E1E1E),
              onSelected: _isBusy ? null : (size) => _ensureBracketForce(key, desiredSize: size),
              itemBuilder: (context) {
                final round0Matches = (rounds.isNotEmpty ? (rounds[0]['matches'] as List<dynamic>? ?? []) : []);
                final currentSlots = round0Matches.length * 2;
                return [
                  const PopupMenuItem(
                    enabled: false,
                    height: 26,
                    child: Text('VAGAS NA CHAVE', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                  PopupMenuItem(
                    value: 2,
                    child: Row(
                      children: [
                        Icon(Icons.check, size: 14, color: currentSlots == 2 ? widget.primary : Colors.transparent),
                        const SizedBox(width: 6),
                        const Text('2 vagas (Final direta)', style: TextStyle(color: Colors.white, fontSize: 12)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 4,
                    child: Row(
                      children: [
                        Icon(Icons.check, size: 14, color: currentSlots == 4 ? widget.primary : Colors.transparent),
                        const SizedBox(width: 6),
                        const Text('4 vagas (2 duplas / Semis + Final)', style: TextStyle(color: Colors.white, fontSize: 12)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 8,
                    child: Row(
                      children: [
                        Icon(Icons.check, size: 14, color: currentSlots == 8 ? widget.primary : Colors.transparent),
                        const SizedBox(width: 6),
                        const Text('8 vagas (4 duplas / Quartas + Semis)', style: TextStyle(color: Colors.white, fontSize: 12)),
                      ],
                    ),
                  ),
                ];
              },
            ),
            TextButton.icon(
              onPressed: _isBusy || data == null ? null : () => _deleteBracket(divisionKey: key, label: label),
              icon: Icon(Icons.delete_outline, size: 16, color: Colors.red.shade300),
              label: Text('Desfazer chave', style: TextStyle(color: Colors.red.shade300, fontSize: 11, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (rounds.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                Icon(
                  count < 2 ? Icons.info_outline : Icons.warning_amber_rounded,
                  size: 18,
                  color: count < 2 ? Colors.orange.shade300 : widget.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    count == 0
                        ? 'Nenhum atleta inscrito nesta divisão.'
                        : count == 1
                            ? 'Apenas 1 atleta nesta divisão (sem adversários). Ajuste os dados na aba Inscritos para agrupar com outros atletas ou gere a chave individual abaixo.'
                            : 'A chave desta divisão ainda não foi inicializada.',
                    style: TextStyle(
                      color: count < 2 ? Colors.orange.shade200 : Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (count >= 1) ...[
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: _isBusy ? null : () => _ensureBracketForce(key, desiredSize: count >= 3 ? 4 : 2),
                    icon: const Icon(Icons.refresh, size: 14),
                    label: const Text('Gerar chave agora', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    style: TextButton.styleFrom(
                      foregroundColor: widget.primary,
                      backgroundColor: widget.primary.withValues(alpha: 0.12),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                  ),
                ],
              ],
            ),
          )
        else ...[
          Builder(
            builder: (context) {
              final round0Matches = (rounds.isNotEmpty ? (rounds[0]['matches'] as List<dynamic>? ?? []) : []);
              final currentSlots = round0Matches.length * 2;
              final isUndersized = count > currentSlots && currentSlots > 0;

              if (!isUndersized) return const SizedBox.shrink();

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBBF24).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFBBF24).withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFFBBF24)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Divisão com $count atletas, mas a chave atual só tem $currentSlots vagas. Expanda para 4 vagas para ter a outra dupla de chave.',
                        style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _isBusy ? null : () => _ensureBracketForce(key, desiredSize: 4),
                      icon: const Icon(Icons.add_circle_outline, size: 14),
                      label: const Text('Expandir para 4 vagas (2 duplas)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B),
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: RepaintBoundary(
              key: _repaintKeyFor(key),
              child: Container(
                padding: const EdgeInsets.all(16),
                color: const Color(0xFF121212),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      EventBracketPdfExport.cleanDivisionLabel(division),
                      style: TextStyle(color: widget.primary, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                    ),
                    const SizedBox(height: 16),
                    BracketTreeView(
                      rounds: rounds,
                      athletes: athletes,
                      allAthletes: _allEventAthletes,
                      currentDivisionKey: key,
                      athleteAssignedDivisions: _getAthleteAssignedDivisionsMap(),
                      primary: widget.primary,
                      isBusy: _isBusy,
                      avatarBuilder: _athleteAvatar,
                      highlightQuery: _searchQuery.isNotEmpty ? _searchQuery : null,
                      onSetCompetitor: (matchId, slot, registrationId) => _setCompetitor(key, matchId, slot, registrationId),
                      onSetWinner: (matchId, winnerId) => _setWinner(key, matchId, winnerId),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
