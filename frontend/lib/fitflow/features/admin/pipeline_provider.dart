import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/auth/auth_provider.dart';

/// Modelo de Lead / Oportunidade no Pipeline Comercial
class PipelineLead {
  final String id;
  String name;
  String phone;
  String modality;
  String origin; // WhatsApp, Instagram, Google, Indicação, etc.
  double estimatedValue; // Valor mensal estimado do plano
  String stageId; // new, qualifying, trial, proposal, won, lost
  String? trialDate;
  String? notes;
  DateTime createdAt;

  PipelineLead({
    required this.id,
    required this.name,
    required this.phone,
    required this.modality,
    required this.origin,
    required this.estimatedValue,
    required this.stageId,
    this.trialDate,
    this.notes,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'modality': modality,
    'origin': origin,
    'estimatedValue': estimatedValue,
    'stageId': stageId,
    'trialDate': trialDate,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PipelineLead.fromJson(Map<String, dynamic> json) => PipelineLead(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? 'Lead',
    phone: json['phone']?.toString() ?? '',
    modality: json['modality']?.toString() ?? 'Jiu-Jitsu',
    origin: json['origin']?.toString() ?? 'WhatsApp',
    estimatedValue: (json['estimatedValue'] as num?)?.toDouble() ?? 199.0,
    stageId: json['stageId']?.toString() ?? 'new',
    trialDate: json['trialDate']?.toString(),
    notes: json['notes']?.toString(),
    createdAt: json['createdAt'] != null
        ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
        : DateTime.now(),
  );

  PipelineLead copyWith({
    String? name,
    String? phone,
    String? modality,
    String? origin,
    double? estimatedValue,
    String? stageId,
    String? trialDate,
    String? notes,
  }) {
    return PipelineLead(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      modality: modality ?? this.modality,
      origin: origin ?? this.origin,
      estimatedValue: estimatedValue ?? this.estimatedValue,
      stageId: stageId ?? this.stageId,
      trialDate: trialDate ?? this.trialDate,
      notes: notes ?? this.notes,
      createdAt: createdAt,
    );
  }
}

/// Etapas estratégicas do Funil de Matrículas
class PipelineStage {
  final String id;
  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;

  const PipelineStage({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
  });
}

const List<PipelineStage> kPipelineStages = [
  PipelineStage(
    id: 'new',
    title: 'Novos Contatos',
    subtitle: 'Chegaram via WhatsApp / Ads',
    color: Color(0xFF06B6D4), // Ciano
    icon: Icons.inbox_rounded,
  ),
  PipelineStage(
    id: 'qualifying',
    title: 'Em Atendimento',
    subtitle: 'Entendendo objetivo e modalidade',
    color: Color(0xFF8B5CF6), // Roxo FitFlow
    icon: Icons.chat_bubble_outline_rounded,
  ),
  PipelineStage(
    id: 'trial',
    title: 'Aula Experimental',
    subtitle: 'Data e horário agendados',
    color: Color(0xFFF59E0B), // Âmbar
    icon: Icons.sports_martial_arts_rounded,
  ),
  PipelineStage(
    id: 'proposal',
    title: 'Negociação / Proposta',
    subtitle: 'Treinou e avaliando plano',
    color: Color(0xFF6366F1), // Índigo
    icon: Icons.description_outlined,
  ),
  PipelineStage(
    id: 'won',
    title: 'Matrícula Fechada 🏆',
    subtitle: 'Aluno ativo com acesso liberado',
    color: Color(0xFF10B981), // Verde
    icon: Icons.verified_rounded,
  ),
  PipelineStage(
    id: 'lost',
    title: 'Remarketing / Perda',
    subtitle: 'Desistência temporária',
    color: Color(0xFFEF4444), // Vermelho
    icon: Icons.highlight_off_rounded,
  ),
];

class PipelineNotifier extends StateNotifier<List<PipelineLead>> {
  final Ref ref;
  PipelineNotifier(this.ref) : super([]) {
    loadLeads();
  }

  static const _storageKey = 'fitflow_pipeline_leads_v2';

  Future<void> loadLeads() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final List list = jsonDecode(raw);
        final loaded = list.map((e) => PipelineLead.fromJson(e as Map<String, dynamic>)).toList();
        if (loaded.isNotEmpty) {
          state = loaded;
          _syncBackendConversations();
          return;
        }
      }
    } catch (_) {}

    // Fallback inicial enriquecido
    state = _getSeedLeads();
    _saveToPrefs();
    _syncBackendConversations();
  }

  List<PipelineLead> _getSeedLeads() {
    return [
      PipelineLead(
        id: 'lead_seed_1',
        name: 'Roberto Tuji',
        phone: '11987654321',
        modality: 'Jiu-Jitsu',
        origin: 'WhatsApp',
        estimatedValue: 199.0,
        stageId: 'qualifying',
        notes: 'Quer focar em perda de peso e defesa pessoal no horário das 19h.',
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
      PipelineLead(
        id: 'lead_seed_2',
        name: 'Giovani John',
        phone: '11999887766',
        modality: 'Muay Thai',
        origin: 'Instagram',
        estimatedValue: 180.0,
        stageId: 'trial',
        trialDate: 'Hoje às 19:30',
        notes: 'Confirmou presença na experimental de hoje com o professor Lucas.',
        createdAt: DateTime.now().subtract(const Duration(hours: 12)),
      ),
      PipelineLead(
        id: 'lead_seed_3',
        name: 'Lucas Vieira',
        phone: '11988882211',
        modality: 'Jiu-Jitsu',
        origin: 'Indicação',
        estimatedValue: 220.0,
        stageId: 'won',
        notes: 'Matrícula semestral paga no PIX!',
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
      ),
      PipelineLead(
        id: 'lead_seed_4',
        name: 'Camila Santos',
        phone: '11977773344',
        modality: 'Boxe',
        origin: 'WhatsApp',
        estimatedValue: 160.0,
        stageId: 'new',
        notes: 'Mandou mensagem perguntando sobre horário de sábado.',
        createdAt: DateTime.now().subtract(const Duration(hours: 4)),
      ),
      PipelineLead(
        id: 'lead_seed_5',
        name: 'Marcos Vinicius',
        phone: '11966664455',
        modality: 'Jiu-Jitsu',
        origin: 'Google',
        estimatedValue: 199.0,
        stageId: 'proposal',
        notes: 'Fez experimental ontem, adorou o tatame. Enviado link do plano Anual.',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
      PipelineLead(
        id: 'lead_seed_6',
        name: 'Felipe Alcantara',
        phone: '11955556677',
        modality: 'Muay Thai',
        origin: 'Instagram',
        estimatedValue: 180.0,
        stageId: 'trial',
        trialDate: 'Amanhã às 18:00',
        notes: 'Primeira vez praticando artes marciais.',
        createdAt: DateTime.now().subtract(const Duration(hours: 8)),
      ),
      PipelineLead(
        id: 'lead_seed_7',
        name: 'Juliana Costa',
        phone: '11944448899',
        modality: 'Cross Training',
        origin: 'WhatsApp',
        estimatedValue: 170.0,
        stageId: 'won',
        notes: 'Aluno com plano trimestral ativo.',
        createdAt: DateTime.now().subtract(const Duration(days: 5)),
      ),
      PipelineLead(
        id: 'lead_seed_8',
        name: 'André Ramos',
        phone: '11933331122',
        modality: 'Jiu-Jitsu',
        origin: 'Indicação',
        estimatedValue: 199.0,
        stageId: 'lost',
        notes: 'Sem disponibilidade de horário no momento. Fazer contato no próximo mês.',
        createdAt: DateTime.now().subtract(const Duration(days: 10)),
      ),
    ];
  }

  Future<void> _syncBackendConversations() async {
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) return;
      final client = auth.authService.client;

      final remoteList = await client.query('communications:listConversations', {'token': token});
      if (remoteList is List && remoteList.isNotEmpty) {
        final existingNames = state.map((e) => e.name.toLowerCase().trim()).toSet();
        final existingPhones = state.map((e) => e.phone.replaceAll(RegExp(r'\D'), '')).where((p) => p.isNotEmpty).toSet();

        final List<PipelineLead> toAdd = [];
        for (var i = 0; i < remoteList.length; i++) {
          final c = Map<String, dynamic>.from(remoteList[i]);
          final phone = '${c['remoteJid'] ?? ''}'.split('@').first.replaceAll(RegExp(r'\D'), '');
          final name = (c['memberName'] ?? c['contactName'] ?? (phone.isNotEmpty ? 'Contato $phone' : 'Lead WhatsApp')).toString().trim();

          if (existingNames.contains(name.toLowerCase()) || (phone.isNotEmpty && existingPhones.contains(phone))) {
            continue;
          }

          String stage = 'new';
          if (c['serviceStatus'] == 'new_interest') {
            stage = 'new';
          } else if (c['serviceStatus'] == 'waiting_team' || c['mode'] == 'human') {
            stage = 'qualifying';
          } else if (c['serviceStatus'] == 'resolved') {
            stage = 'won';
          }

          toAdd.add(PipelineLead(
            id: 'backend_${c['id'] ?? i}',
            name: name,
            phone: phone,
            modality: 'Artes Marciais',
            origin: 'WhatsApp',
            estimatedValue: 199.0,
            stageId: stage,
            notes: (c['lastBody'] ?? 'Iniciou contato via WhatsApp oficial').toString(),
          ));
        }

        if (toAdd.isNotEmpty) {
          state = [...toAdd, ...state];
          _saveToPrefs();
        }
      }
    } catch (_) {}
  }

  Future<void> addLead(PipelineLead lead) async {
    state = [lead, ...state];
    await _saveToPrefs();
  }

  Future<void> moveLeadStage(String leadId, String newStageId) async {
    state = state.map((lead) {
      if (lead.id == leadId) {
        return lead.copyWith(stageId: newStageId);
      }
      return lead;
    }).toList();
    await _saveToPrefs();
  }

  Future<void> updateLead(PipelineLead updatedLead) async {
    state = state.map((lead) {
      if (lead.id == updatedLead.id) {
        return updatedLead;
      }
      return lead;
    }).toList();
    await _saveToPrefs();
  }

  Future<void> removeLead(String leadId) async {
    state = state.where((l) => l.id != leadId).toList();
    await _saveToPrefs();
  }

  Future<void> _saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = state.map((e) => e.toJson()).toList();
      await prefs.setString(_storageKey, jsonEncode(jsonList));
    } catch (_) {}
  }
}

final pipelineLeadsProvider = StateNotifierProvider<PipelineNotifier, List<PipelineLead>>((ref) {
  return PipelineNotifier(ref);
});
