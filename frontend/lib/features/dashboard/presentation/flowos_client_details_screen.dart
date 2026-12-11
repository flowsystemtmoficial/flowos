import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';

class FlowOSClientDetailsScreen extends ConsumerWidget {
  final Map<String, dynamic> clientData;

  const FlowOSClientDetailsScreen({
    super.key,
    required this.clientData,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Color accentColor = clientData['color'] as Color? ?? const Color(0xFF007788);
    final String appType = clientData['appType'] ?? 'Desconhecido';
    final Map<String, dynamic>? rawData = clientData['raw'] as Map<String, dynamic>?;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      appBar: FlowHeader(
        title: 'DETALHES DO CLIENTE',
        icon: Icons.person,
        automaticallyImplyLeading: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F2833),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accentColor.withValues(alpha: 0.3), width: 1),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: accentColor.withValues(alpha: 0.2),
                      child: Icon(clientData['icon'] as IconData? ?? Icons.person, size: 32, color: accentColor),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            clientData['name'] ?? 'Sem Nome',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            clientData['email'] ?? 'Sem E-mail',
                            style: const TextStyle(color: Colors.white70, fontSize: 14),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              appType,
                              style: TextStyle(color: accentColor, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Informações Específicas
              const Text(
                'DADOS DO SISTEMA',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              if (rawData != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2833),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: _buildInfoRows(rawData, accentColor),
                  ),
                )
              else
                const Text("Nenhum dado bruto encontrado.", style: TextStyle(color: Colors.white70)),

              const SizedBox(height: 32),

              // Botões de Ação
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Edição em desenvolvimento.')),
                        );
                      },
                      icon: const Icon(Icons.edit, color: Colors.white),
                      label: const Text('EDITAR', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accentColor,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  if (rawData != null && (rawData['_id'] != null || rawData['id'] != null)) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final String cid = rawData['_id'] ?? rawData['id'];
                          _confirmDelete(context, ref, cid, appType);
                        },
                        icon: const Icon(Icons.delete_forever, color: Colors.white),
                        label: const Text('EXCLUIR', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref, String clientId, String appType) {
    showDialog(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1F2833),
          title: const Text('Confirmar Exclusão', style: TextStyle(color: Colors.white)),
          content: const Text(
            'Tem certeza de que deseja excluir este cliente? Todos os vínculos com veículos serão removidos.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(ctx).pop(); // fecha modal de confirmacao
                try {
                  final convex = ref.read(convexClientProvider);
                  
                  if (appType == 'GrillFlow') {
                    await convex.mutation('grill:removeOrganization', {'id': clientId});
                  } else {
                    await convex.mutation('gt_clients:remove', {'id': clientId});
                  }
                  
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Cliente excluído com sucesso!'),
                        backgroundColor: Colors.green,
                      ),
                    );
                    context.pop(); // volta para o dashboard
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Erro ao excluir: $e'),
                        backgroundColor: Colors.redAccent,
                      ),
                    );
                  }
                }
              },
              child: const Text('Excluir', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _buildInfoRows(Map<String, dynamic> rawData, Color accentColor) {
    List<Widget> rows = [];
    
    // Filtra chaves internas do Convex
    final filteredKeys = rawData.keys.where((k) => !k.startsWith('_')).toList();

    for (int i = 0; i < filteredKeys.length; i++) {
      final key = filteredKeys[i];
      final value = rawData[key];

      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  key.toUpperCase(),
                  style: const TextStyle(color: Colors.white54, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  value?.toString() ?? 'N/A',
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ),
      );

      // Divisor
      if (i < filteredKeys.length - 1) {
        rows.add(const Divider(color: Colors.white10, height: 1));
      }
    }

    return rows;
  }
}
