import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/network/convex_client.dart';

class GuardianVehiclesScreen extends ConsumerStatefulWidget {
  const GuardianVehiclesScreen({super.key});

  @override
  ConsumerState<GuardianVehiclesScreen> createState() => _GuardianVehiclesScreenState();
}

class _GuardianVehiclesScreenState extends ConsumerState<GuardianVehiclesScreen> {
  List<dynamic> _vehicles = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchVehicles();
  }

  Future<void> _fetchVehicles() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_vehicles:list', {});
      if (mounted) {
        setState(() {
          _vehicles = result as List<dynamic>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlowTheme.background,
      extendBodyBehindAppBar: true,
      appBar: const FlowHeader(
        title: 'VEÍCULOS',
        icon: Icons.directions_car,
      ),
      body: Stack(
        children: [
          // Background Glow
          Positioned(
            top: -150,
            left: -50,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF00E5FF).withOpacity(0.08),
              ),
            ),
          ),
          
          SafeArea(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF00E5FF)))
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
                            const SizedBox(height: 16),
                            Text(
                              'Erro ao carregar veículos:\n$_error',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: _fetchVehicles,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF00E5FF),
                              ),
                              child: const Text('Tentar Novamente', style: TextStyle(color: Colors.black)),
                            ),
                          ],
                        ),
                      )
                    : _vehicles.isEmpty
                        ? const Center(
                            child: Text(
                              'Nenhum veículo encontrado.',
                              style: TextStyle(color: Colors.white70),
                            ),
                          )
                        : RefreshIndicator(
                            color: const Color(0xFF00E5FF),
                            backgroundColor: const Color(0xFF0B0C10),
                            onRefresh: _fetchVehicles,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                              itemCount: _vehicles.length,
                              itemBuilder: (context, index) {
                                return _buildVehicleCard(_vehicles[index]);
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildVehicleCard(dynamic vehicle) {
    final plate = vehicle['plate'] ?? 'Sem Placa';
    final brand = vehicle['brand'] ?? 'Desconhecida';
    final model = vehicle['model'] ?? 'Desconhecido';
    final year = vehicle['year']?.toString() ?? 'N/A';
    final color = vehicle['color'] ?? 'N/A';
    final status = vehicle['status'] ?? 'inactive';

    final isActive = status == 'active';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF0B0C10).withOpacity(0.8),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00E5FF).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.directions_car, color: Color(0xFF00E5FF), size: 24),
                        ),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              plate,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$brand $model',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.7),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isActive ? Colors.green.withOpacity(0.1) : Colors.redAccent.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: isActive ? Colors.green.withOpacity(0.3) : Colors.redAccent.withOpacity(0.3)),
                      ),
                      child: Text(
                        isActive ? 'ATIVO' : 'INATIVO',
                        style: TextStyle(
                          color: isActive ? Colors.green : Colors.redAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(color: Colors.white10, height: 1),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildVehicleInfo('Ano', year),
                    _buildVehicleInfo('Cor', color),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _showEditVehicleBottomSheet(vehicle),
                    icon: const Icon(Icons.edit, size: 16, color: Color(0xFF00E5FF)),
                    label: const Text('EDITAR INFORMAÇÕES', style: TextStyle(color: Color(0xFF00E5FF), fontSize: 12, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: const Color(0xFF00E5FF).withOpacity(0.5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVehicleInfo(String label, String value) {
    return Column(
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(color: Colors.white30, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  void _showEditVehicleBottomSheet(dynamic vehicle) {
    final plateController = TextEditingController(text: vehicle['plate']);
    final brandController = TextEditingController(text: vehicle['brand']);
    final modelController = TextEditingController(text: vehicle['model']);
    final yearController = TextEditingController(text: vehicle['year']?.toString());
    final colorController = TextEditingController(text: vehicle['color']);
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1F2833), // surfaceColor
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 24,
                right: 24,
                top: 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Editar Veículo',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    _buildModalTextField(plateController, 'Placa', Icons.calendar_view_day),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _buildModalTextField(brandController, 'Marca', Icons.branding_watermark)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildModalTextField(modelController, 'Modelo', Icons.directions_car)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _buildModalTextField(yearController, 'Ano', Icons.calendar_today, keyboardType: TextInputType.number)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildModalTextField(colorController, 'Cor', Icons.color_lens)),
                      ],
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton(
                      onPressed: isSaving ? null : () async {
                        if (plateController.text.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('A Placa é obrigatória.')),
                          );
                          return;
                        }

                        setModalState(() => isSaving = true);
                        try {
                          final convex = ref.read(convexClientProvider);
                          await convex.mutation('gt_vehicles:updateByClient', {
                            'id': vehicle['_id'],
                            'plate': plateController.text.trim().toUpperCase(),
                            'brand': brandController.text.trim(),
                            'model': modelController.text.trim(),
                            'year': int.tryParse(yearController.text.trim()) ?? vehicle['year'],
                            'color': colorController.text.trim(),
                          });

                          if (context.mounted) {
                            Navigator.pop(context);
                            _fetchVehicles(); // Recarrega a lista
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Veículo atualizado com sucesso!'), backgroundColor: Colors.green),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Erro ao atualizar: $e'), backgroundColor: Colors.redAccent),
                            );
                          }
                        } finally {
                          setModalState(() => isSaving = false);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00E5FF),
                        foregroundColor: Colors.black,
                        disabledBackgroundColor: Colors.grey,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: isSaving 
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                        : const Text('Salvar Alterações', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            );
          }
        );
      },
    );
  }

  Widget _buildModalTextField(TextEditingController controller, String label, IconData icon, {TextInputType? keyboardType}) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.white),
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54),
        prefixIcon: Icon(icon, color: Colors.white54),
        filled: true,
        fillColor: const Color(0xFF0B0C10),
        enabledBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.white24),
          borderRadius: BorderRadius.circular(12),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Color(0xFF00E5FF)),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
