import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';

typedef ContentFilter = ({
  String? status,
  String? contentType,
  String? search,
});

class BusinessContent {
  final String id;
  final String title;
  final String objective;
  final String visualIdea;
  final String readyText;
  final String callToAction;
  final String status;
  final String contentType;
  final List<Map<String, dynamic>> attachments;
  final int revision;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const BusinessContent({
    required this.id,
    required this.title,
    this.objective = '',
    this.visualIdea = '',
    this.readyText = '',
    this.callToAction = '',
    this.status = 'a_fazer',
    this.contentType = 'imagem',
    this.attachments = const [],
    this.revision = 1,
    this.createdAt,
    this.updatedAt,
  });

  factory BusinessContent.fromJson(Map<dynamic, dynamic> json) {
    List<Map<String, dynamic>> parseAttachments(dynamic raw) {
      if (raw is List) {
        return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return const [];
    }

    DateTime? parseDate(dynamic d) {
      if (d == null) return null;
      try {
        return DateTime.tryParse('$d');
      } catch (_) {
        return null;
      }
    }

    return BusinessContent(
      id: '${json['id'] ?? ''}',
      title: '${json['title'] ?? ''}',
      objective: '${json['objective'] ?? ''}',
      visualIdea: '${json['visual_idea'] ?? ''}',
      readyText: '${json['ready_text'] ?? ''}',
      callToAction: '${json['call_to_action'] ?? ''}',
      status: '${json['status'] ?? 'a_fazer'}',
      contentType: '${json['content_type'] ?? 'imagem'}',
      attachments: parseAttachments(json['attachments_json'] ?? json['attachments']),
      revision: int.tryParse('${json['revision']}') ?? 1,
      createdAt: parseDate(json['created_at']),
      updatedAt: parseDate(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'objective': objective,
        'visual_idea': visualIdea,
        'ready_text': readyText,
        'call_to_action': callToAction,
        'status': status,
        'content_type': contentType,
        'attachments': attachments,
        'revision': revision,
      };

  bool get isVideo => contentType == 'video';
  bool get isImage => contentType == 'imagem';

  String get statusLabel {
    switch (status) {
      case 'pronto':
        return 'Pronto';
      case 'publicado':
        return 'Publicado';
      case 'arquivado':
        return 'Arquivado';
      case 'a_fazer':
      default:
        return 'A Fazer';
    }
  }
}

class BusinessContentRepository {
  final ConvexClient client;
  const BusinessContentRepository(this.client);

  Future<({List<BusinessContent> contents, Map<String, dynamic> summary})> list([ContentFilter? filter]) async {
    final args = <String, dynamic>{
      if (filter?.status != null && filter!.status != 'todos') 'status': filter.status,
      if (filter?.contentType != null && filter!.contentType != 'todos') 'content_type': filter.contentType,
      if (filter?.search != null && filter!.search!.trim().isNotEmpty) 'search': filter.search!.trim(),
    };

    final raw = await client.query('alinhamento:listBusinessContents', args);
    final map = Map<String, dynamic>.from(raw as Map);
    final list = (map['contents'] as List? ?? [])
        .map((e) => BusinessContent.fromJson(e as Map))
        .toList();
    final summary = Map<String, dynamic>.from(map['summary'] as Map? ?? {});

    return (contents: list, summary: summary);
  }

  Future<BusinessContent> get(String id) async {
    final raw = await client.query('alinhamento:getBusinessContent', {'id': id});
    return BusinessContent.fromJson(raw as Map);
  }

  Future<void> save(Map<String, dynamic> payload) async {
    await client.mutation('alinhamento:saveBusinessContent', payload);
  }

  Future<void> remove(String id) async {
    await client.mutation('alinhamento:removeBusinessContent', {'id': id});
  }
}

final businessContentRepositoryProvider = Provider<BusinessContentRepository>((ref) {
  final client = ref.watch(convexClientProvider);
  return BusinessContentRepository(client);
});

final businessContentsProvider = FutureProvider.autoDispose
    .family<({List<BusinessContent> contents, Map<String, dynamic> summary}), ContentFilter?>((ref, filter) async {
  final repo = ref.watch(businessContentRepositoryProvider);
  return repo.list(filter);
});

