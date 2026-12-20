import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/convex_client.dart';

typedef MentorRow = Map<String, dynamic>;
const mentorFocusLabels = {
  'geral': 'Visão geral',
  'business': 'Business',
  'financeiro': 'Financeiro',
  'metas': 'Metas',
  'execucao': 'Execução',
  'conhecimento': 'Segundo Cérebro',
  'bemestar': 'Bem-estar',
  'revisao': 'Revisão',
};
final mentorRepositoryProvider = Provider(
  (ref) => MentorRepository(ref.watch(convexClientProvider)),
);

class MentorRepository {
  final ConvexClient client;
  MentorRepository(this.client);
  Future<MentorRow> status() async => Map<String, dynamic>.from(
    await client.query('ai:triforceMentorStatus', {}),
  );
  Future<MentorRow> analytics({int days = 30}) async => Map<String, dynamic>.from(
    await client.query('ai:triforceMentorAnalytics', {'days': days}),
  );
  Future<MentorRow> dossieSupremo() async => Map<String, dynamic>.from(
    await client.query('ai:triforceDossieSupremo', {}),
  );
  Future<List<MentorRow>> sessions() async =>
      (await client.query('ai:triforceMentorSessions', {}) as List)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
  Future<MentorRow> messages(String id, {String? before}) async =>
      Map<String, dynamic>.from(
        await client.query('ai:triforceMentorMessages', {
          'sessionId': id,
          'before': ?before,
        }),
      );
  Future<MentorRow> create(String title, String focus) async =>
      Map<String, dynamic>.from(
        await client.mutation('ai:triforceMentorCreate', {
          'title': title,
          'focus': focus,
        }),
      );
  Future<void> removeMessages(List<String> ids) async =>
      client.mutation('ai:triforceMentorDeleteMessages', {'ids': ids});
  Future<void> remove(String id) async =>
      client.mutation('ai:triforceMentorDelete', {'sessionId': id});
  Future<void> askResearch(
    String id,
    String question,
    String requestId,
    String topic, {
    String focus = 'geral',
    String? infraKey,
    bool deepMode = false,
    List<Map<String, dynamic>>? attachments,
  }) async => client.action('ai:triforceMentorAsk', {
    'sessionId': id,
    'question': question,
    'requestId': requestId,
    'researchTopic': topic,
    'focus': focus,
    if (infraKey != null && infraKey.isNotEmpty) 'infraKey': infraKey,
    'deepMode': deepMode,
    if (attachments != null && attachments.isNotEmpty)
      'attachments': attachments,
  });
  Future<void> ask(
    String id,
    String question,
    String requestId, {
    String focus = 'geral',
    String? infraKey,
    bool deepMode = false,
    List<Map<String, dynamic>>? attachments,
  }) async => client.action('ai:triforceMentorAsk', {
    'sessionId': id,
    'question': question,
    'requestId': requestId,
    'focus': focus,
    if (infraKey != null && infraKey.isNotEmpty) 'infraKey': infraKey,
    'deepMode': deepMode,
    if (attachments != null && attachments.isNotEmpty)
      'attachments': attachments,
  });

  Future<void> askStream(
    String id,
    String question,
    String requestId, {
    String? researchTopic,
    String focus = 'geral',
    String? infraKey,
    bool deepMode = false,
    List<Map<String, dynamic>>? attachments,
    required void Function(String partialText) onDelta,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_jwt_token') ?? '';
    final base = client.url.isEmpty ? 'https://api.fgaos.com.br' : client.url;
    final uri = Uri.parse('$base/api/mentor/stream');
    final body = jsonEncode({
      'sessionId': id,
      'question': question,
      'requestId': requestId,
      if (researchTopic != null && researchTopic.isNotEmpty)
        'researchTopic': researchTopic,
      'focus': focus,
      if (infraKey != null && infraKey.isNotEmpty) 'infraKey': infraKey,
      'deepMode': deepMode,
      if (attachments != null && attachments.isNotEmpty)
        'attachments': attachments,
    });

    final httpClient = http.Client();
    var receivedAny = false;
    // Erro informado pelo servidor: o pedido já foi registrado com este requestId, então reenviar
    // pelo caminho sem stream só devolveria 409 ("já foi recebida") e esconderia a causa real.
    var serverReportedError = false;
    try {
      final req = http.Request('POST', uri)
        ..headers['Content-Type'] = 'application/json'
        ..headers['Accept'] = 'text/event-stream'
        ..body = body;
      if (token.isNotEmpty) {
        req.headers['Authorization'] = 'Bearer $token';
      }
      final streamed = await httpClient.send(req);
      if (streamed.statusCode != 200) {
        throw Exception('Stream HTTP ${streamed.statusCode}');
      }
      var buffer = '';
      await for (final chunk in streamed.stream.transform(utf8.decoder)) {
        buffer += chunk;
        while (buffer.contains('\n')) {
          final idx = buffer.indexOf('\n');
          final line = buffer.substring(0, idx).trim();
          buffer = buffer.substring(idx + 1);
          if (!line.startsWith('data:')) continue;
          final rawJson = line.substring(5).trim();
          if (rawJson.isEmpty) continue;
          final evt = jsonDecode(rawJson);
          if (evt is! Map) continue;
          final type = evt['type']?.toString();
          if (type == 'delta') {
            final text = evt['text']?.toString() ?? '';
            if (text.isNotEmpty) {
              receivedAny = true;
              onDelta(text);
            }
          } else if (type == 'error') {
            serverReportedError = true;
            throw Exception(evt['error']?.toString() ?? 'Erro no streaming.');
          }
        }
      }
    } catch (e) {
      if (receivedAny || serverReportedError) rethrow;
      if (researchTopic != null && researchTopic.isNotEmpty) {
        await askResearch(
          id,
          question,
          requestId,
          researchTopic,
          focus: focus,
          infraKey: infraKey,
          deepMode: deepMode,
          attachments: attachments,
        );
      } else {
        await ask(
          id,
          question,
          requestId,
          focus: focus,
          infraKey: infraKey,
          deepMode: deepMode,
          attachments: attachments,
        );
      }
    } finally {
      httpClient.close();
    }
  }
}
