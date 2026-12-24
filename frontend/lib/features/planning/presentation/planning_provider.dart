import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/auth/auth_service.dart';
import '../data/culture_identity.dart';

const _uuid = Uuid();

// --- Models ---
class PlanningSubItem {
  final String id;
  final String title;
  final bool isCompleted;

  PlanningSubItem({
    required this.id,
    required this.title,
    this.isCompleted = false,
  });

  PlanningSubItem copyWith({String? title, bool? isCompleted}) {
    return PlanningSubItem(
      id: id,
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isCompleted': isCompleted,
      };

  factory PlanningSubItem.fromJson(Map<String, dynamic> json) => PlanningSubItem(
        id: json['id'],
        title: json['title'],
        isCompleted: json['isCompleted'] ?? false,
      );
}

class PlanningItem {
  final String id;
  final String title;
  final String description;
  final String execution;
  final String cycle; // 'estrategico', 'anual', 'trimestral', 'mensal'
  
  // Novos campos para agrupamento e tipos de meta
  final String type; // 'group' ou 'objective'
  final String? parentId;
  final String goalType; // 'boolean' ou 'numeric'
  final double? goalTarget;
  final double? goalCurrent;

  final List<PlanningSubItem> subItems;

  PlanningItem({
    required this.id,
    required this.title,
    this.description = '',
    this.execution = '',
    required this.cycle,
    this.type = 'objective',
    this.parentId,
    this.goalType = 'boolean',
    this.goalTarget,
    this.goalCurrent,
    this.subItems = const [],
  });

  PlanningItem copyWith({
    String? title, 
    String? description, 
    String? execution, 
    String? cycle, 
    String? type,
    String? parentId,
    String? goalType,
    double? goalTarget,
    double? goalCurrent,
    List<PlanningSubItem>? subItems
  }) {
    return PlanningItem(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      execution: execution ?? this.execution,
      cycle: cycle ?? this.cycle,
      type: type ?? this.type,
      parentId: parentId ?? this.parentId,
      goalType: goalType ?? this.goalType,
      goalTarget: goalTarget ?? this.goalTarget,
      goalCurrent: goalCurrent ?? this.goalCurrent,
      subItems: subItems ?? this.subItems,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'execution': execution,
        'cycle': cycle,
        'type': type,
        'parentId': parentId,
        'goalType': goalType,
        'goalTarget': goalTarget,
        'goalCurrent': goalCurrent,
        'subItems': subItems.map((e) => e.toJson()).toList(),
      };

  factory PlanningItem.fromJson(Map<String, dynamic> json) => PlanningItem(
        id: json['id'],
        title: json['title'],
        description: json['description'] ?? '',
        execution: json['execution'] ?? '',
        cycle: json['cycle'],
        type: json['type'] ?? 'objective',
        parentId: json['parentId'],
        goalType: json['goalType'] ?? 'boolean',
        goalTarget: json['goalTarget'] != null ? (json['goalTarget'] as num).toDouble() : null,
        goalCurrent: json['goalCurrent'] != null ? (json['goalCurrent'] as num).toDouble() : null,
        subItems: (json['subItems'] as List?)
                ?.map((e) => PlanningSubItem.fromJson(e))
                .toList() ??
            [],
      );
}

// --- Project Model ---
class PlanningProject {
  final String id;
  final String title;
  final String description;
  final String status;
  final String cycleId;

  PlanningProject({
    required this.id,
    required this.title,
    this.description = '',
    this.status = 'pendente',
    required this.cycleId,
  });

  PlanningProject copyWith({
    String? title,
    String? description,
    String? status,
  }) {
    return PlanningProject(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      status: status ?? this.status,
      cycleId: cycleId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'status': status,
        'cycleId': cycleId,
      };

  factory PlanningProject.fromJson(Map<String, dynamic> json) => PlanningProject(
        id: json['id'],
        title: json['title'],
        description: json['description'] ?? '',
        status: json['status'] ?? 'pendente',
        cycleId: json['cycleId'],
      );
}

// --- State Class ---
class PlanningState {
  final List<PlanningItem> items;
  final List<PlanningProject> projects;
  final String purpose;
  final String vision;
  final String pillars;

  /// Demais campos da identidade, por [CultureField.name].
  final Map<String, String> identity;

  /// Só há salvamento depois de uma carga bem-sucedida (senão o vazio apagaria o servidor).
  final bool loaded;
  final String? error;

  PlanningState({
    required this.items,
    this.projects = const [],
    this.purpose = '',
    this.vision = '',
    this.pillars = '',
    this.identity = const {},
    this.loaded = false,
    this.error,
  });

  String culture(CultureField field) => switch (field) {
        CultureField.purpose => purpose,
        CultureField.vision => vision,
        CultureField.pillars => pillars,
        _ => identity[field.name] ?? '',
      };

  PlanningState copyWith({
    List<PlanningItem>? items,
    List<PlanningProject>? projects,
    String? purpose,
    String? vision,
    String? pillars,
    Map<String, String>? identity,
    bool? loaded,
    String? error,
  }) {
    return PlanningState(
      items: items ?? this.items,
      projects: projects ?? this.projects,
      purpose: purpose ?? this.purpose,
      vision: vision ?? this.vision,
      pillars: pillars ?? this.pillars,
      identity: identity ?? this.identity,
      loaded: loaded ?? this.loaded,
      error: error,
    );
  }

  Map<String, dynamic> toJson() => {
        'items': items.map((e) => e.toJson()).toList(),
        'projects': projects.map((e) => e.toJson()).toList(),
        'purpose': purpose,
        'vision': vision,
        'pillars': pillars,
        'identity': identity,
      };

  factory PlanningState.fromJson(Map<String, dynamic> json) => PlanningState(
        items: (json['items'] as List?)
                ?.map((e) => PlanningItem.fromJson(e))
                .toList() ??
            [],
        projects: (json['projects'] as List?)
                ?.map((e) => PlanningProject.fromJson(e))
                .toList() ??
            [],
        purpose: json['purpose'] ?? '',
        vision: json['vision'] ?? '',
        pillars: json['pillars'] ?? '',
        identity: {
          for (final e in ((json['identity'] as Map?) ?? const {}).entries) '${e.key}': '${e.value ?? ''}',
        },
      );
}

// --- Provider & StateNotifier ---

final planningProvider = StateNotifierProvider<PlanningNotifier, PlanningState>((ref) {
  // Recarrega ao entrar ou sair da conta.
  ref.watch(authTokenProvider.select((token) => token != null));
  return PlanningNotifier();
});

class PlanningNotifier extends StateNotifier<PlanningState> {
  PlanningNotifier() : super(PlanningState(items: [])) {
    _loadData();
  }

  String get _apiUrl {
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
        return '/api/planning';
      }
    }
    return 'https://api.fgaos.com.br/api/planning';
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (AuthNotifier.currentToken != null) 'Authorization': 'Bearer ${AuthNotifier.currentToken}',
      };

  String _failure(String action, [int? status]) => switch (status) {
        401 => 'Sessão expirada: entre de novo para $action o planejamento.',
        403 => 'Esta conta não tem acesso ao planejamento.',
        _ => 'Não foi possível $action o planejamento. Verifique a conexão.',
      };

  Future<void> _loadData() async {
    try {
      final response = await http.get(Uri.parse(_apiUrl), headers: _headers);
      if (!mounted) return;
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['status'] == 'ok' && decoded['data'] != null) {
          state = PlanningState.fromJson(decoded['data']).copyWith(loaded: true);
          return;
        }
      }
      state = state.copyWith(error: _failure('carregar', response.statusCode));
    } catch (e) {
      debugPrint('[PlanningNotifier] Erro ao carregar dados do servidor: $e');
      if (mounted) state = state.copyWith(error: _failure('carregar'));
    }
  }

  Future<void> _saveData(PlanningState newState) async {
    if (!state.loaded) {
      state = state.copyWith(error: 'O planejamento ainda não carregou; nada foi salvo.');
      return;
    }
    state = newState;
    try {
      final response = await http.post(
        Uri.parse(_apiUrl),
        headers: _headers,
        body: jsonEncode(newState.toJson()),
      );
      if (response.statusCode != 200 && mounted) {
        state = state.copyWith(error: _failure('salvar', response.statusCode));
      }
    } catch (e) {
      debugPrint('[PlanningNotifier] Erro ao salvar dados no servidor: $e');
      if (mounted) state = state.copyWith(error: _failure('salvar'));
    }
  }

  /// Carrega de novo ou, se já carregou, reenvia o que está na tela.
  Future<void> retry() => state.loaded ? _saveData(state.copyWith()) : _loadData();

  void updateCulture(Map<CultureField, String> changes) {
    if (changes.isEmpty) return;
    final identity = {...state.identity};
    for (final e in changes.entries) {
      if (e.key != CultureField.purpose && e.key != CultureField.vision && e.key != CultureField.pillars) {
        identity[e.key.name] = e.value;
      }
    }
    _saveData(state.copyWith(
      purpose: changes[CultureField.purpose],
      vision: changes[CultureField.vision],
      pillars: changes[CultureField.pillars],
      identity: identity,
    ));
  }

  void addGroup(String cycle, String title, {String description = ''}) {
    final newItem = PlanningItem(
      id: _uuid.v4(),
      title: title,
      description: description,
      cycle: cycle,
      type: 'group',
    );
    _saveData(state.copyWith(items: [...state.items, newItem]));
  }

  void addObjective(String cycle, String title, {
    String description = '', 
    String execution = '', 
    String? parentId,
    String goalType = 'boolean',
    double? goalTarget,
  }) {
    final newItem = PlanningItem(
      id: _uuid.v4(),
      title: title,
      description: description,
      execution: execution,
      cycle: cycle,
      type: 'objective',
      parentId: parentId,
      goalType: goalType,
      goalTarget: goalTarget,
      goalCurrent: goalType == 'numeric' ? 0.0 : null,
    );
    _saveData(state.copyWith(items: [...state.items, newItem]));
  }

  void updateObjective(String id, String newTitle, {String? description, String? execution}) {
    final newItems = state.items.map((item) {
      if (item.id == id) {
        return item.copyWith(
          title: newTitle,
          description: description ?? item.description,
          execution: execution ?? item.execution,
        );
      }
      return item;
    }).toList();
    _saveData(state.copyWith(items: newItems));
  }

  void updateGoalProgress(String id, double current) {
    final newItems = state.items.map((item) {
      if (item.id == id && item.goalType == 'numeric') {
        return item.copyWith(goalCurrent: current);
      }
      return item;
    }).toList();
    _saveData(state.copyWith(items: newItems));
  }

  void removeObjective(String id) {
    // Se for grupo, remove o grupo e seus filhos
    final newItems = state.items.where((item) => item.id != id && item.parentId != id).toList();
    _saveData(state.copyWith(items: newItems));
  }

  // --- Project Methods ---
  void addProject(String cycleId, String title, String description) {
    final newProject = PlanningProject(
      id: _uuid.v4(),
      title: title,
      description: description,
      cycleId: cycleId,
    );
    _saveData(state.copyWith(projects: [...state.projects, newProject]));
  }

  void updateProjectStatus(String id, String status) {
    final newProjects = state.projects.map((p) {
      if (p.id == id) return p.copyWith(status: status);
      return p;
    }).toList();
    _saveData(state.copyWith(projects: newProjects));
  }

  void removeProject(String id) {
    final newProjects = state.projects.where((p) => p.id != id).toList();
    _saveData(state.copyWith(projects: newProjects));
  }

  // --- SubItems Methods ---
  void addSubItem(String objectiveId, String title) {
    final newItems = state.items.map((item) {
      if (item.id == objectiveId) {
        final newSub = PlanningSubItem(id: _uuid.v4(), title: title);
        return item.copyWith(subItems: [...item.subItems, newSub]);
      }
      return item;
    }).toList();
    _saveData(state.copyWith(items: newItems));
  }

  void toggleSubItem(String objectiveId, String subItemId) {
    final newItems = state.items.map((item) {
      if (item.id == objectiveId) {
        final newSubs = item.subItems.map((sub) {
          if (sub.id == subItemId) {
            return sub.copyWith(isCompleted: !sub.isCompleted);
          }
          return sub;
        }).toList();
        return item.copyWith(subItems: newSubs);
      }
      return item;
    }).toList();
    _saveData(state.copyWith(items: newItems));
  }

  void removeSubItem(String objectiveId, String subItemId) {
    final newItems = state.items.map((item) {
      if (item.id == objectiveId) {
        final newSubs = item.subItems.where((sub) => sub.id != subItemId).toList();
        return item.copyWith(subItems: newSubs);
      }
      return item;
    }).toList();
    _saveData(state.copyWith(items: newItems));
  }
}
