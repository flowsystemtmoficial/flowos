import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/network/convex_client.dart';

class AdminSystemConfigScreen extends ConsumerStatefulWidget {
  const AdminSystemConfigScreen({super.key});

  @override
  ConsumerState<AdminSystemConfigScreen> createState() => _AdminSystemConfigScreenState();
}

class _AdminSystemConfigScreenState extends ConsumerState<AdminSystemConfigScreen> {
  bool _isLoading = true;
  List<dynamic> _configs = [];

  @override
  void initState() {
    super.initState();
    _fetchConfigs();
  }

  Future<void> _fetchConfigs() async {
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('system:getConfigs', {});
      setState(() {
        _configs = result as List<dynamic>;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar configurações: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _runManualSeed() async {
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('system:manualSeed', {});
      await _fetchConfigs();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Banco mestre inicializado com sucesso!'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao inicializar: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlowTheme.background,
      appBar: FlowHeader(
        title: 'SISTEMA MASTER',
        icon: Icons.admin_panel_settings,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white54),
            onPressed: _fetchConfigs,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF007788)))
          : _configs.isEmpty
              ? _buildEmptySeedState()
              : ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: _configs.length,
                  itemBuilder: (context, index) {
                    final config = _configs[index];
                    return _buildConfigCard(config);
                  },
                ),
    );
  }

  Widget _buildEmptySeedState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.storage_rounded, size: 64, color: Colors.white24),
          const SizedBox(height: 16),
          const Text('Banco mestre não inicializado', style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _runManualSeed,
            icon: const Icon(Icons.auto_fix_high),
            label: const Text('Inicializar Configurações'),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF007788), foregroundColor: Colors.black),
          ),
        ],
      ),
    );
  }

  Widget _buildConfigCard(dynamic config) {
    final eco = config['ecosystem'] as String;
    final color = eco.contains('tracker') ? const Color(0xFF00E5FF) : (eco.contains('barber') ? Colors.purpleAccent : Colors.orangeAccent);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: FlowTheme.surface.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.hub_outlined, color: color, size: 20),
              const SizedBox(width: 10),
              Text(
                eco.replaceAll('_', ' ').toUpperCase(),
                style: TextStyle(color: color, fontWeight: FontWeight.w900, letterSpacing: 1),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.edit, color: Colors.white54, size: 20),
                onPressed: () => _showEditDialog(config),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildInfoRow('Convex URL', config['convexUrl']),
          if (config['googleMapsKey'] != null)
            _buildInfoRow('Google Maps', '•••• •••• ${config['googleMapsKey'].toString().characters.takeLast(4)}'),
          const SizedBox(height: 8),
          Text(
            config['notes'] ?? 'Sem notas',
            style: const TextStyle(color: Colors.white24, fontSize: 11, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
          Text(value ?? 'Não configurado', style: const TextStyle(color: Colors.white, fontSize: 13)),
        ],
      ),
    );
  }

  void _showEditDialog(dynamic config) {
    final urlController = TextEditingController(text: config['convexUrl']);
    final mapsController = TextEditingController(text: config['googleMapsKey']);
    final notesController = TextEditingController(text: config['notes']);
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: FlowTheme.surface,
          title: Text('Editar ${config['ecosystem']}', style: const TextStyle(color: Colors.white)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildTextField(urlController, 'Convex URL'),
                const SizedBox(height: 12),
                _buildTextField(mapsController, 'Google Maps Key'),
                const SizedBox(height: 12),
                _buildTextField(notesController, 'Notas/Descrição'),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar', style: TextStyle(color: Colors.white54))),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                setModalState(() => isSaving = true);
                try {
                  final convex = ref.read(convexClientProvider);
                  await convex.mutation('system:updateConfig', {
                    'id': config['_id'],
                    'convexUrl': urlController.text.trim(),
                    'googleMapsKey': mapsController.text.trim(),
                    'notes': notesController.text.trim(),
                  });
                  Navigator.pop(ctx);
                  _fetchConfigs();
                } catch (e) {
                  setModalState(() => isSaving = false);
                }
              },
              child: isSaving ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white38),
        enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.white12)),
      ),
    );
  }
}
