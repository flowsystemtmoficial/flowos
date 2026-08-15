import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';

class GuardianEditTrackerScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> tracker;

  const GuardianEditTrackerScreen({
    super.key,
    required this.tracker,
  });

  @override
  ConsumerState<GuardianEditTrackerScreen> createState() => _GuardianEditTrackerScreenState();
}

class _GuardianEditTrackerScreenState extends ConsumerState<GuardianEditTrackerScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _imeiController;
  late final TextEditingController _simController;
  late final TextEditingController _modelController;
  
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _imeiController = TextEditingController(text: widget.tracker['imei']?.toString() ?? '');
    _simController = TextEditingController(text: widget.tracker['simCard']?.toString() ?? '');
    _modelController = TextEditingController(text: widget.tracker['model']?.toString() ?? '');
  }

  @override
  void dispose() {
    _imeiController.dispose();
    _simController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  Future<void> _updateTracker() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_trackers:update', {
        'id': widget.tracker['_id'].toString(),
        'imei': _imeiController.text.trim(),
        'simCard': _simController.text.trim(),
        'model': _modelController.text.trim().isEmpty ? 'Genérico' : _modelController.text.trim(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Equipamento atualizado com sucesso!'),
            backgroundColor: Colors.green,
          ),
        );
        context.pop(true); // Retorna true para sinalizar que atualizou os dados
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao atualizar rastreador: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color accentColor = Color(0xFF00E5FF); // Ciano neon
    const Color surfaceColor = Color(0xFF16161C);

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'EDITAR EQUIPAMENTO',
          icon: Icons.edit_note_rounded,
          automaticallyImplyLeading: true,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Card Glassmorphism
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                          child: Container(
                            padding: const EdgeInsets.all(28.0),
                            decoration: BoxDecoration(
                              color: surfaceColor.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.06),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.25),
                                  blurRadius: 20,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Alterar Cadastro do Rastreador',
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Atualize as informações técnicas abaixo para ajustar o hardware do rastreador.',
                                  style: GoogleFonts.inter(
                                    color: Colors.white.withValues(alpha: 0.6),
                                    fontSize: 12,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 28),

                                // Campo IMEI (Limitado a 15 dígitos e apenas números)
                                _buildTextField(
                                  controller: _imeiController,
                                  label: 'IMEI do Equipamento',
                                  hint: 'Ex: 867689065633044',
                                  icon: Icons.fingerprint_rounded,
                                  keyboardType: TextInputType.number,
                                  maxLength: 15,
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Por favor, insira o IMEI.';
                                    }
                                    if (value.trim().length != 15) {
                                      return 'O IMEI deve ter exatamente 15 dígitos.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 20),

                                // Campo SIM Card
                                _buildTextField(
                                  controller: _simController,
                                  label: 'Número do Chip (SIM Card)',
                                  hint: 'Ex: +55 85 99999-9999',
                                  icon: Icons.sim_card_rounded,
                                  keyboardType: TextInputType.phone,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Por favor, insira o número do Chip.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 20),

                                // Campo Modelo
                                _buildTextField(
                                  controller: _modelController,
                                  label: 'Modelo do Rastreador',
                                  hint: 'Ex: J16, Coban 303, Genérico',
                                  icon: Icons.device_hub_rounded,
                                  keyboardType: TextInputType.text,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Por favor, insira o modelo do rastreador.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 32),

                                // Botão de Ação
                                SizedBox(
                                  width: double.infinity,
                                  height: 54,
                                  child: ElevatedButton(
                                    onPressed: _isSaving ? null : _updateTracker,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: accentColor,
                                      foregroundColor: Colors.black,
                                      disabledBackgroundColor: Colors.grey.withValues(alpha: 0.3),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      elevation: 8,
                                      shadowColor: accentColor.withValues(alpha: 0.3),
                                    ),
                                    child: _isSaving
                                        ? const SizedBox(
                                            height: 24,
                                            width: 24,
                                            child: CircularProgressIndicator(
                                              color: Colors.black,
                                              strokeWidth: 2.5,
                                            ),
                                          )
                                        : Text(
                                            'Salvar Equipamento',
                                            style: GoogleFonts.inter(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.2,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    const Color accentColor = Color(0xFF00E5FF);
    const Color textSecondary = Color(0xFFC5C6C7);

    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      maxLength: maxLength,
      inputFormatters: inputFormatters,
      style: GoogleFonts.inter(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.inter(color: textSecondary, fontSize: 13),
        hintText: hint,
        hintStyle: GoogleFonts.inter(color: Colors.white30, fontSize: 13),
        prefixIcon: Icon(icon, color: textSecondary, size: 20),
        filled: true,
        fillColor: Colors.black.withValues(alpha: 0.25),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        counterText: '', // Oculta o contador de caracteres do maxLength padrão do Flutter para uma UI limpa
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
          borderRadius: BorderRadius.circular(14),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: accentColor, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        errorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.0),
          borderRadius: BorderRadius.circular(14),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        errorStyle: GoogleFonts.inter(color: Colors.redAccent, fontSize: 11),
      ),
    );
  }
}
