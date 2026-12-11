import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';

class Capsula {
  final String id, titulo, abertura;
  final bool disponivel, aberta, temVideo;
  Capsula.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      titulo = j['titulo'] as String,
      abertura = j['abertura'] as String,
      disponivel = j['disponivel'] == true,
      aberta = j['aberta_em'] != null,
      temVideo = j['tem_video'] == true;
}

class CapsulasRepository {
  final ConvexClient client;
  CapsulasRepository(this.client);
  Future<List<Capsula>> listar() async {
    final rows = await client.query('alinhamento:listCapsulas', {}) as List;
    return rows
        .map((r) => Capsula.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  Future<void> criar(Map<String, dynamic> data) async {
    await client.mutation('alinhamento:createCapsula', data);
  }

  Future<Map<String, dynamic>> abrir(String id) async =>
      Map<String, dynamic>.from(
        await client.mutation('alinhamento:openCapsula', {'id': id}) as Map,
      );
}

final capsulasRepositoryProvider = Provider(
  (ref) => CapsulasRepository(ref.watch(convexClientProvider)),
);
final capsulasProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(capsulasRepositoryProvider).listar(),
);
