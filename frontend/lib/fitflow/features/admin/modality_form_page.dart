import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/config/client_config.dart';
import 'package:flow_os/core/widgets/flow_app_bar_title.dart';
import 'package:go_router/go_router.dart';

class ModalityFormPage extends ConsumerStatefulWidget {
  const ModalityFormPage({super.key});

  @override
  ConsumerState<ModalityFormPage> createState() => _ModalityFormPageState();
}

class _ModalityFormPageState extends ConsumerState<ModalityFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  
  bool _isLoading = false;
  String? _error;
  
  String? _selectedModality;
  bool _isCustomModality = false;

  final List<String> _systemModalities = [
    'Jiu-Jitsu',
    'Muay Thai',
    'Boxe',
    'MMA',
    'Judô',
    'Karatê',
    'Capoeira',
    'Taekwondo',
    'Kickboxing',
    'Musculação',
    'Crossfit',
    'Funcional',
    'Pilates',
    'Yoga'
  ];

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() {
      if (_isCustomModality) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveModality() async {
    String finalName = '';
    
    if (_isCustomModality) {
      if (!_formKey.currentState!.validate()) return;
      finalName = _nameController.text.trim();
    } else {
      if (_selectedModality == null) {
        setState(() {
          _error = 'Selecione uma modalidade ou escolha "Outra" para digitar.';
        });
        return;
      }
      finalName = _selectedModality!;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      // First, get current modalities to append the new one
      final ctData = await client.query('cts:getMyCT', {'token': token});
      final List<String> currentMods = List<String>.from(ctData?['modalities'] ?? []);

      if (currentMods.any((m) => m.toLowerCase() == finalName.toLowerCase())) {
        throw Exception('Esta modalidade já está cadastrada na sua academia.');
      }

      final updatedModalities = [...currentMods, finalName];

      await client.mutation('cts:updateCT', {
        'token': token,
        'modalities': updatedModalities,
      });

      if (mounted) {
        context.pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top + kToolbarHeight + 20.0;

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: FlowAppBarTitle(
          title: 'Nova Modalidade',
          icon: Icons.sports_martial_arts_outlined,
          gradientColors: [ClientConfig.primaryColor, ClientConfig.secondaryColor],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
                ),
              )
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20.0, topPadding, 20.0, 40.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) ...[
                        _buildErrorCard(),
                        const SizedBox(height: 20),
                      ],

                      _buildSectionHeader('SELECIONE UMA MODALIDADE'),
                      const SizedBox(height: 16),
                      
                      _buildModalitiesGrid(),
                      
                      AnimatedSize(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        child: _isCustomModality
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const SizedBox(height: 24),
                                  _buildSectionHeader('DIGITE A NOVA MODALIDADE'),
                                  const SizedBox(height: 12),
                                  _buildGlassCard(
                                    child: TextFormField(
                                      controller: _nameController,
                                      style: const TextStyle(color: Colors.white, fontSize: 15),
                                      decoration: _inputDecoration('Nome da Modalidade', Icons.sports_martial_arts_outlined),
                                      validator: (v) => v == null || v.trim().isEmpty ? 'Informe o nome da modalidade' : null,
                                      autofocus: true,
                                    ),
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                      
                      const SizedBox(height: 24),
                      _buildCoverPreview(),
                      
                      const SizedBox(height: 40),
                      _buildSubmitButton(),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildModalitiesGrid() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        ..._systemModalities.map((modality) {
          final isSelected = _selectedModality == modality && !_isCustomModality;
          return _buildModalityChip(
            label: modality,
            isSelected: isSelected,
            onTap: () {
              setState(() {
                _selectedModality = modality;
                _isCustomModality = false;
              });
            },
          );
        }),
        _buildModalityChip(
          label: 'Outra (Personalizada)',
          isSelected: _isCustomModality,
          icon: Icons.edit_note_rounded,
          onTap: () {
            setState(() {
              _isCustomModality = true;
              _selectedModality = null;
            });
          },
        ),
      ],
    );
  }

  Widget _buildModalityChip({
    required String label,
    required bool isSelected,
    IconData? icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? ClientConfig.primaryColor.withValues(alpha: 0.15)
              : const Color(0xFF09090B).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? ClientConfig.primaryColor
                : const Color(0xFF1F2937),
            width: 1.5,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: ClientConfig.primaryColor.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  )
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, color: isSelected ? ClientConfig.primaryColor : Colors.white54, size: 16),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.white70,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _error!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildGlassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          padding: const EdgeInsets.all(20.0),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      prefixIcon: Icon(icon, color: ClientConfig.primaryColor.withValues(alpha: 0.7), size: 20),
      labelText: label,
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
      floatingLabelStyle: TextStyle(color: ClientConfig.primaryColor, fontSize: 14),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: ClientConfig.primaryColor),
      ),
      filled: false,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
    );
  }

  Widget _buildSubmitButton() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [ClientConfig.primaryColor, ClientConfig.secondaryColor],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        boxShadow: [
          BoxShadow(
            color: ClientConfig.primaryColor.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _saveModality,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: const Text(
          'Adicionar Modalidade',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 0.5),
        ),
      ),
    );
  }

  Widget _buildCoverPreview() {
    final name = _isCustomModality ? _nameController.text.trim() : (_selectedModality ?? '');
    if (name.isEmpty) return const SizedBox.shrink();

    String? assetPath;
    List<Color> gradientColors = [const Color(0xFF1F2937), const Color(0xFF111827), const Color(0xFF000000)];
    IconData icon = Icons.sports_martial_arts;
    final normalized = name.toLowerCase();

    if (normalized.contains('jiu-jitsu') || normalized.contains('jiujitsu')) {
      assetPath = 'assets/capas/fitflow/jiujitsu.jpeg';
      gradientColors = [const Color(0xFF3B0764), const Color(0xFF1D0434), const Color(0xFF000000)];
      icon = Icons.sports_martial_arts;
    } else if (normalized.contains('muay thai') || normalized.contains('muaythai')) {
      assetPath = 'assets/capas/fitflow/muaythai.jpeg';
      gradientColors = [const Color(0xFF7F1D1D), const Color(0xFF450A0A), const Color(0xFF000000)];
      icon = Icons.sports_kabaddi;
    } else if (normalized.contains('boxe')) {
      assetPath = 'assets/capas/fitflow/boxe.jpeg';
      gradientColors = [const Color(0xFF1E293B), const Color(0xFF0F172A), const Color(0xFF000000)];
      icon = Icons.sports_mma;
    } else if (normalized.contains('mma')) {
      assetPath = 'assets/capas/fitflow/mma.jpeg';
      gradientColors = [const Color(0xFF064E3B), const Color(0xFF022C22), const Color(0xFF000000)];
      icon = Icons.sports_mma_outlined;
    } else if (normalized.contains('kickboxing') || normalized.contains('kick boxing')) {
      assetPath = 'assets/capas/kickboxing.jpeg';
      gradientColors = [const Color(0xFF7C2D12), const Color(0xFF431407), const Color(0xFF000000)];
      icon = Icons.sports_martial_arts_outlined;
    } else if (normalized.contains('musculação') || normalized.contains('musculacao') || normalized.contains('funcional')) {
      gradientColors = [const Color(0xFF374151), const Color(0xFF1F2937), const Color(0xFF000000)];
      icon = Icons.fitness_center;
    }

    final hasCover = assetPath != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader(hasCover ? 'PRÉ-VISUALIZAÇÃO DA CAPA' : 'CAPA CONCEITUAL DO SISTEMA'),
        const SizedBox(height: 12),
        Container(
          height: 150,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: hasCover 
                  ? ClientConfig.primaryColor.withValues(alpha: 0.25)
                  : const Color(0xFF1F2937),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: hasCover
                    ? ClientConfig.primaryColor.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.3),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(23),
            child: Stack(
              children: [
                // Background Cover or Gradient
                Positioned.fill(
                  child: hasCover
                      ? Image.asset(
                          assetPath,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: gradientColors,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: gradientColors,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                        ),
                ),

                // Diagonal lines texture (native paint)
                Positioned.fill(
                  child: CustomPaint(
                    painter: SportPreviewTexturePainter(),
                  ),
                ),

                // Giant Icon Watermark
                Positioned(
                  right: -15,
                  bottom: -15,
                  child: Transform.rotate(
                    angle: -0.15,
                    child: Icon(
                      icon,
                      size: 110,
                      color: Colors.white.withValues(alpha: 0.04),
                    ),
                  ),
                ),

                // Overlay linear shadow
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.1),
                          Colors.black.withValues(alpha: 0.4),
                          Colors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                ),

                // Info Text
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            hasCover ? Icons.image_rounded : Icons.gradient_rounded,
                            color: ClientConfig.primaryColor,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            hasCover ? 'Capa personalizada ativa' : 'Capa dinâmica baseada no tema',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class SportPreviewTexturePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    for (double i = -50; i < size.width + 50; i += 32) {
      canvas.drawLine(
        Offset(i, 0),
        Offset(i - 45, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
