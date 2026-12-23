import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

// WhatsApp da imobiliária no CRM (servidor/src/imobgrowth/whatsapp.js).

class ImobWaStatus {
  final bool available;
  final String state; // open | connecting | disconnected…
  final bool autoLead;

  ImobWaStatus.fromJson(Map<String, dynamic> j)
      : available = j['available'] == true,
        state = '${j['state'] ?? 'disconnected'}',
        autoLead = j['autoLead'] != false;

  bool get connected => state == 'open';
}

class ImobWaMessage {
  final bool fromMe;
  final String text;
  final String status;
  final DateTime? at;

  ImobWaMessage.fromJson(Map<String, dynamic> j)
      : fromMe = j['direction'] == 'out',
        text = switch (j['kind']) {
          'audio' => '🎤 Áudio (ouça no celular)',
          'attachment' => '📎 Anexo ${j['body'] ?? ''}'.trim(),
          _ => '${j['body'] ?? ''}',
        },
        status = '${j['status'] ?? ''}',
        at = j['at'] is num ? DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()) : DateTime.tryParse('${j['at'] ?? ''}')?.toLocal();
}

class ImobChat {
  final bool connected;
  final List<ImobWaMessage> messages;
  /// Por que não dá para responder por aqui (null = pode).
  final String? blocked;

  ImobChat.fromJson(Map<String, dynamic> j)
      : connected = j['connected'] == true,
        messages = [
          for (final e in (j['messages'] as List? ?? const [])) ImobWaMessage.fromJson(Map<String, dynamic>.from(e as Map)),
        ],
        blocked = j['blocked'] as String?;
}

class ImobWhatsappRepository {
  final ConvexClient _client;
  final String? tenantSlug;
  ImobWhatsappRepository(this._client, this.tenantSlug);

  Map<String, dynamic> _args([Map<String, dynamic> data = const {}]) => {...data, 'tenantSlug': ?tenantSlug};

  Future<ImobWaStatus> status() async =>
      ImobWaStatus.fromJson(Map<String, dynamic>.from(await _client.query('imob:getWhatsapp', _args()) as Map));

  /// Devolve o QR Code em base64 (null quando já está conectado).
  Future<String?> connect({bool replace = false}) async {
    final res = await _client.mutation('imob:connectWhatsapp', _args({'replace': replace}));
    return (res as Map)['base64'] as String?;
  }

  Future<void> disconnect() => _client.mutation('imob:disconnectWhatsapp', _args());

  Future<void> setAutoLead(bool enabled) => _client.mutation('imob:setWhatsappAutoLead', _args({'enabled': enabled}));

  Future<ImobChat> chat(String leadId) async => ImobChat.fromJson(
      Map<String, dynamic>.from(await _client.query('imob:listLeadMessages', _args({'leadId': leadId})) as Map));

  Future<void> send(String leadId, String text) => _client.mutation('imob:sendLeadMessage', _args({'leadId': leadId, 'text': text}));
}

final imobWhatsappRepositoryProvider = Provider<ImobWhatsappRepository>(
    (ref) => ImobWhatsappRepository(ref.watch(convexClientProvider), ref.watch(imobActingTenantSlugProvider)));

final imobWaStatusProvider =
    FutureProvider.autoDispose<ImobWaStatus>((ref) => ref.watch(imobWhatsappRepositoryProvider).status());

final imobChatProvider = FutureProvider.autoDispose.family<ImobChat, String>(
    (ref, leadId) => ref.watch(imobWhatsappRepositoryProvider).chat(leadId));
