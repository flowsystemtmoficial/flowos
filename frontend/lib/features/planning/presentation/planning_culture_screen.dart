import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/widgets/flow_header.dart';
import 'planning_provider.dart';

class PlanningCultureScreen extends ConsumerWidget {
  final bool embeddedInTriforce;
  const PlanningCultureScreen({super.key, this.embeddedInTriforce = false});

  void _showEditModal(BuildContext context, WidgetRef ref, String title, String currentVal, String fieldType) {
    final tc = TextEditingController(text: currentVal);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF16161C).withOpacity(0.9),
                border: Border(
                  top: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                  top: 24,
                  left: 24,
                  right: 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: tc,
                      maxLines: 5,
                      minLines: 2,
                      autofocus: true,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Escreva aqui...',
                        hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF00E5FF)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00E5FF),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          if (fieldType == 'purpose') {
                            ref.read(planningProvider.notifier).updateCulture(purpose: tc.text.trim());
                          } else if (fieldType == 'vision') {
                            ref.read(planningProvider.notifier).updateCulture(vision: tc.text.trim());
                          } else if (fieldType == 'pillars') {
                            ref.read(planningProvider.notifier).updateCulture(pillars: tc.text.trim());
                          }
                          Navigator.pop(ctx);
                        },
                        child: Text(
                          'SALVAR ALTERAÇÕES',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cultureState = ref.watch(planningProvider);
    const accentColor = Color(0xFF00E5FF);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: 'Cultura & Propósito',
        icon: Icons.favorite_rounded,
        automaticallyImplyLeading: !embeddedInTriforce,
        leading: embeddedInTriforce
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                onPressed: () => context.pop(),
              ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Identidade da Empresa',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'A fundação estratégica do FGA Group. Onde tudo começa.',
              style: GoogleFonts.inter(
                color: Colors.white54,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 32),
            
            // CARD 1: Por que a FGA existe?
            _buildCultureCard(
              context: context,
              title: 'Por que a FGA existe?',
              subtitle: 'A nossa missão fundamental e o propósito que nos move todos os dias.',
              content: cultureState.purpose,
              placeholder: 'Ex: Para democratizar o acesso a soluções de inteligência de negócios...',
              onEdit: () => _showEditModal(
                context,
                ref,
                'Por que a FGA existe?',
                cultureState.purpose,
                'purpose',
              ),
              accentColor: accentColor,
            ),
            const SizedBox(height: 24),
            
            // CARD 2: Onde estaremos?
            _buildCultureCard(
              context: context,
              title: 'Onde estaremos?',
              subtitle: 'A visão de futuro. O destino de sucesso que estamos construindo juntos.',
              content: cultureState.vision,
              placeholder: 'Ex: Ser referência nacional em soluções corporativas integradas até 2028...',
              onEdit: () => _showEditModal(
                context,
                ref,
                'Onde estaremos?',
                cultureState.vision,
                'vision',
              ),
              accentColor: accentColor,
            ),
            const SizedBox(height: 24),
            
            // CARD 3: Quais são os nossos pilares?
            _buildCultureCard(
              context: context,
              title: 'Quais são os pilares da FGA?',
              subtitle: 'Nossos valores inegociáveis e princípios norteadores.',
              content: cultureState.pillars,
              placeholder: 'Ex: 1. Transparência, 2. Foco no Cliente, 3. Inovação...',
              onEdit: () => _showEditModal(
                context,
                ref,
                'Quais são os pilares da FGA?',
                cultureState.pillars,
                'pillars',
              ),
              accentColor: accentColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCultureCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String content,
    required String placeholder,
    required VoidCallback onEdit,
    required Color accentColor,
  }) {
    final hasContent = content.trim().isNotEmpty;
    
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF16161C).withOpacity(0.85),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withOpacity(0.06),
              width: 1.0,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.edit_note_rounded, color: accentColor, size: 28),
                      onPressed: onEdit,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: GoogleFonts.inter(
                    color: Colors.white38,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 20),
                GestureDetector(
                  onTap: onEdit,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.02),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.05),
                      ),
                    ),
                    child: Text(
                      hasContent ? content : placeholder,
                      style: GoogleFonts.inter(
                        color: hasContent ? Colors.white.withOpacity(0.9) : Colors.white30,
                        fontSize: 14,
                        fontStyle: hasContent ? FontStyle.normal : FontStyle.italic,
                        height: 1.4,
                      ),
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
}
