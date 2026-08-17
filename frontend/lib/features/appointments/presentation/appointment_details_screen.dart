import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/widgets/glass_container.dart';
import '../data/appointment_service.dart';

class AppointmentDetailsScreen extends ConsumerWidget {
  final Map<String, dynamic> appointment;

  const AppointmentDetailsScreen({
    super.key,
    required this.appointment,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    final duration = appointment['durationMinutes'] as int? ?? 30;
    final isConfirmed = appointment['status'] == 'Confirmado';
    final statusColor = isConfirmed ? const Color(0xFF00FFB2) : const Color(0xFFFFB200);

    final screenWidth = MediaQuery.of(context).size.width;
    final bool isWeb = screenWidth >= 600;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'Detalhes do Agendamento',
          icon: Icons.event,
          automaticallyImplyLeading: true,
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isWeb ? 540 : double.infinity,
                ),
                child: GlassContainer(
                  borderRadius: BorderRadius.circular(24),
                  mobileWebBgColor: const Color(0xFF16161C),
                  nativeBgColor: const Color(0xFF16161C).withValues(alpha: 0.85),
                  blurSigma: 12.0,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Cabeçalho Interno do Card
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: statusColor.withValues(alpha: 0.15),
                            child: Icon(
                              isConfirmed ? Icons.check_circle_outline : Icons.pending_outlined,
                              color: statusColor,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  appointment['client'] as String? ?? 'Sem Nome',
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: -0.5,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Código: #${appointment['id']?.toString().substring(0, 8) ?? 'N/A'}',
                                  style: GoogleFonts.inter(
                                    color: Colors.white38,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                      const SizedBox(height: 20),

                      // Detalhes em Linha
                      _buildDetailRow(
                        Icons.content_cut,
                        'Serviço',
                        appointment['service'] as String? ?? '',
                        primaryColor,
                      ),
                      const SizedBox(height: 16),
                      _buildDetailRow(
                        Icons.person,
                        'Profissional',
                        appointment['barber'] as String? ?? '',
                        primaryColor,
                      ),
                      const SizedBox(height: 16),
                      _buildDetailRow(
                        Icons.access_time,
                        'Horário',
                        '${appointment['time']} (${duration} min)',
                        primaryColor,
                      ),
                      const SizedBox(height: 16),
                      _buildDetailRow(
                        Icons.attach_money,
                        'Valor',
                        appointment['price'] as String? ?? '',
                        primaryColor,
                      ),
                      const SizedBox(height: 16),
                      _buildDetailRow(
                        Icons.info_outline,
                        'Status',
                        appointment['status'] as String? ?? '',
                        statusColor,
                      ),

                      const SizedBox(height: 32),

                      // Botões de Ação
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                if (appointment['id'] != null) ...[
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: () async {
                                      try {
                                        await cancelAppointment(ref, appointment['id'] as String);
                                        if (context.mounted) {
                                          context.pop();
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(
                                              content: Text('Agendamento cancelado com sucesso.'),
                                            ),
                                          );
                                        }
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Erro ao cancelar: $e')),
                                          );
                                        }
                                      }
                                    },
                                    child: Text(
                                      'Cancelar',
                                      style: GoogleFonts.inter(
                                        color: Colors.redAccent,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryColor,
                                    foregroundColor: Colors.black,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () => context.pop(),
                                  child: Text(
                                    'Confirmar',
                                    style: GoogleFonts.inter(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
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

  Widget _buildDetailRow(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  color: Colors.white38,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
