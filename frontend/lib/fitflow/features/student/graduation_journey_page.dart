import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';

/// Faixa e graus do próprio aluno, como registrados pela academia (`members:getMe`).
class GraduationJourneyPage extends ConsumerStatefulWidget {
  const GraduationJourneyPage({super.key});

  @override
  ConsumerState<GraduationJourneyPage> createState() => _GraduationJourneyPageState();
}

class _GraduationJourneyPageState extends ConsumerState<GraduationJourneyPage> {
  late Future<Map<String, dynamic>> _member = _load();

  Future<Map<String, dynamic>> _load() async {
    final auth = ref.read(authNotifierProvider.notifier).authService;
    final token = await auth.getToken();
    if (token == null) throw Exception('Sessão expirada.');
    final data = await auth.client.query('members:getMe', {'token': token});
    final member = data is Map ? data['member'] : null;
    return member is Map ? Map<String, dynamic>.from(member) : <String, dynamic>{};
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Minha graduação', style: TextStyle(fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _member,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _message(
              'Não foi possível carregar',
              'Confira sua conexão e tente de novo.',
              action: TextButton(
                onPressed: () => setState(() {
                  _member = _load();
                }),
                child: const Text('Tentar novamente'),
              ),
            );
          }
          final belt = snapshot.data?['belt']?.toString().trim() ?? '';
          if (belt.isEmpty) {
            return _message(
              'Faixa ainda não registrada',
              'Peça ao seu professor para registrar a sua graduação no cadastro.',
            );
          }
          final degrees = int.tryParse(snapshot.data?['beltDegrees']?.toString() ?? '') ?? 0;
          return _message(
            belt,
            degrees == 0 ? 'Sem graus registrados.' : '$degrees ${degrees == 1 ? 'grau' : 'graus'}',
          );
        },
      ),
    );
  }

  Widget _message(String title, String text, {Widget? action}) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.military_tech_outlined, size: 72, color: ClientConfig.primaryColor),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 14, height: 1.5),
            ),
            if (action != null) ...[const SizedBox(height: 16), action],
          ],
        ),
      ),
    );
  }
}
