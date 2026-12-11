import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:io';

import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/core/theme/flow_theme.dart';
import 'package:flow_os/core/theme/flow_background.dart';
import 'package:flow_os/core/widgets/flow_header.dart';
import 'package:flow_os/core/network/convex_client.dart';
import '../../members/data/member_service.dart';
import 'package:flow_os/core/utils/url_helper.dart';

class BarberCommissionsScreen extends ConsumerStatefulWidget {
  const BarberCommissionsScreen({super.key});

  @override
  ConsumerState<BarberCommissionsScreen> createState() => _BarberCommissionsScreenState();
}

class _BarberCommissionsScreenState extends ConsumerState<BarberCommissionsScreen> {
  Future<void> _updateCommission(Member barber, int newPercentage) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('api:updateMember', {
        'id': barber.id,
        'name': barber.name,
        'email': barber.email,
        'phone': barber.phone,
        'role': barber.role,
        'photoUrl': barber.photoUrl,
        'commissionPercentage': newPercentage,
      });
      // Refresh list
      ref.invalidate(membersProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Comissão atualizada com sucesso!'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showEditDialog(Member barber) {
    int currentPercent = barber.commissionPercentage ?? 50;
    double sliderValue = currentPercent.toDouble();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1F2833),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Comissão do Barbeiro', style: TextStyle(color: Colors.white)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    barber.name,
                    style: const TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    '${sliderValue.toInt()}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Slider(
                    value: sliderValue,
                    min: 0,
                    max: 100,
                    divisions: 100,
                    activeColor: FlowTheme.accentCyan,
                    inactiveColor: Colors.grey[800],
                    onChanged: (val) {
                      setStateDialog(() {
                        sliderValue = val;
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: FlowTheme.accentCyan,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _updateCommission(barber, sliderValue.toInt());
                  },
                  child: const Text('Salvar', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(membersProvider);
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
      appBar: const FlowHeader(
        title: "Comissões",
        icon: Icons.percent,
      ),
      body: SafeArea(
        child: membersAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Erro: $err', style: const TextStyle(color: Colors.red))),
          data: (members) {
            final barbers = members.where((m) => m.role.toLowerCase() == 'barbeiro').toList();

            if (barbers.isEmpty) {
              return const Center(
                child: Text('Nenhum barbeiro encontrado.', style: TextStyle(color: Colors.grey)),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: barbers.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final barber = barbers[index];
                final percent = barber.commissionPercentage ?? 50;

                return InkWell(
                  onTap: () => _showEditDialog(barber),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF09090B),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF1F2937)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: primaryColor.withValues(alpha: 0.2),
                            image: barber.photoUrl != null
                                ? DecorationImage(
                                    image: (barber.photoUrl!.startsWith('http') || barber.photoUrl!.startsWith('data:'))
                                        ? NetworkImage(normalizeUrl(barber.photoUrl!)) as ImageProvider
                                        : FileImage(File(barber.photoUrl!)),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: barber.photoUrl == null
                              ? Icon(Icons.person, size: 24, color: primaryColor)
                              : null,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                barber.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Toque para alterar a comissão',
                                style: TextStyle(
                                  color: Colors.grey[500],
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: primaryColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$percent%',
                            style: TextStyle(
                              color: primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    ));
  }
}
