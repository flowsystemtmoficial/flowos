import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/flow_theme.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/network/convex_client.dart';
import '../domain/tracking_provider.dart';

class GuardianVehiclesScreen extends ConsumerStatefulWidget {
  const GuardianVehiclesScreen({super.key});

  @override
  ConsumerState<GuardianVehiclesScreen> createState() => _GuardianVehiclesScreenState();
}

class _GuardianVehiclesScreenState extends ConsumerState<GuardianVehiclesScreen> {
  @override
  Widget build(BuildContext context) {
    final trackersAsync = ref.watch(trackingStreamProvider);
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: FlowTheme.backgroundDark,
      extendBodyBehindAppBar: true,
      appBar: const FlowHeader(
        title: 'VEÍCULOS',
        icon: Icons.directions_car,
      ),
      body: Stack(
        children: [
          // Background Glows
          Positioned(
            top: -150,
            left: -50,
            child: Container(
              width: 350,
              height: 350,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF00E5FF).withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            right: -50,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF10B981).withValues(alpha: 0.04),
              ),
            ),
          ),

          SafeArea(
            child: trackersAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: Color(0xFF00E5FF)),
              ),
              error: (err, stack) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.wifi_off_rounded, color: Colors.redAccent, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      'Erro ao carregar frota:\n$err',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 16),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () => ref.invalidate(trackingStreamProvider),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tentar Novamente'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00E5FF),
                        foregroundColor: Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
              data: (trackers) {
                return Column(
                  children: [
                    const SizedBox(height: 20),
                    // Lista de Veículos
                    Expanded(
                      child: trackers.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.directions_car_filled_outlined,
                                      color: Colors.white.withValues(alpha: 0.15), size: 80),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Nenhum veículo encontrado.',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 16),
                                  ),
                                ],
                              ),
                            )
                          : isDesktop
                              ? Center(
                                  child: Container(
                                    constraints: const BoxConstraints(maxWidth: 1200),
                                    child: GridView.builder(
                                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 80),
                                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        crossAxisSpacing: 20,
                                        mainAxisSpacing: 20,
                                        mainAxisExtent: 290,
                                      ),
                                      itemCount: trackers.length,
                                      itemBuilder: (context, index) {
                                        return _VehicleCard(tracker: trackers[index]);
                                      },
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 80),
                                  itemCount: trackers.length,
                                  itemBuilder: (context, index) {
                                    return _VehicleCard(tracker: trackers[index]);
                                  },
                                ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CARD DE VEÍCULO DETALHADO E ANIMADO
// ─────────────────────────────────────────────────────────────────────────────
class _VehicleCard extends ConsumerWidget {
  final TrackerModel tracker;

  const _VehicleCard({required this.tracker});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = tracker;
    final isOnline = t.status != 'offline' && t.status != 'no_signal';
    final imagePath = t.imageUrl ?? 'assets/MOTOS/broz2016.png';
    
    // Identificação visual de moto vs carro
    final isMoto = t.vehicleModel.toLowerCase().contains('moto') ||
        t.brand.toLowerCase().contains('moto') ||
        t.model.toLowerCase().contains('crf') ||
        t.model.toLowerCase().contains('cg') ||
        t.model.toLowerCase().contains('honda cb');
    final vehicleIcon = isMoto ? Icons.motorcycle_rounded : Icons.directions_car_rounded;

    // Definição das cores neon baseadas no status de conexão
    final Color statusColor = isOnline ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    final statusText = isOnline ? 'Conectada' : 'Desconectada';

    return Center(
      child: Container(
        width: 320,
        height: 220,
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: const Color(0xFF16161C), // Fundo escuro do Command Center
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 15,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              // Clique no card para abrir o mapa
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      ref.read(selectedTrackerIdProvider.notifier).state = t.id;
                      context.push('/map');
                    },
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),

              // Conteúdo textual alinhado à esquerda
              IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: SizedBox(
                    width: 155, // Limita a largura dos textos para evitar sobrepor a moto
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1.5),
                              ),
                              child: Center(
                                child: Icon(vehicleIcon, size: 14, color: Colors.white),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    t.brand,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    t.vehicleModel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: Colors.white.withValues(alpha: 0.6),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Placa Mercosul estilizada
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE5E7EB),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.black26, width: 0.8),
                          ),
                          child: Text(
                            t.plate,
                            style: GoogleFonts.shareTechMono(
                              color: Colors.black,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        // Status Conexão
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              statusText,
                              style: GoogleFonts.inter(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Imagem do Veículo flutuando no canto inferior direito
              IgnorePointer(
                child: Positioned(
                  bottom: -15,
                  right: -15,
                  child: imagePath.startsWith('http')
                      ? Image.network(
                          imagePath,
                          height: 145,
                          width: 190,
                          fit: BoxFit.contain,
                        )
                      : Image.asset(
                          imagePath,
                          height: 145,
                          width: 190,
                          fit: BoxFit.contain,
                        ),
                ),
              ),

              // Botão de Configurações (Edição) no canto inferior esquerdo
              Positioned(
                bottom: 12,
                left: 12,
                child: Material(
                  color: Colors.white.withValues(alpha: 0.05),
                  shape: const CircleBorder(),
                  child: IconButton(
                    onPressed: () => _showEditVehicleBottomSheet(context, ref, t),
                    icon: const Icon(Icons.settings_rounded, color: Colors.white70, size: 16),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(8),
                    tooltip: 'Editar Cadastro',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditVehicleBottomSheet(BuildContext context, WidgetRef ref, TrackerModel t) {
    if (t.vehicleId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Este rastreador não possui veículo vinculado no momento.'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    final plateController = TextEditingController(text: t.plate);
    final brandController = TextEditingController(text: t.brand);
    final modelController = TextEditingController(text: t.vehicleModel);
    final yearController = TextEditingController(text: t.year?.toString() ?? '');
    final colorController = TextEditingController(text: t.color ?? '');
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1F2833),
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
                            'id': t.vehicleId,
                            'plate': plateController.text.trim().toUpperCase(),
                            'brand': brandController.text.trim(),
                            'model': modelController.text.trim(),
                            'year': int.tryParse(yearController.text.trim()) ?? t.year,
                            'color': colorController.text.trim(),
                          });

                          if (context.mounted) {
                            Navigator.pop(context);
                            ref.invalidate(trackingStreamProvider);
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
