import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../tracking/domain/tracking_provider.dart';
import '../../tracking/presentation/guardian_commands_screen.dart' show RadarProgressIndicator, smsTemplates, SmsTemplate;
import '../../../core/widgets/touch_scale_effect.dart';

class FlowOSProductUserDetailScreen extends ConsumerStatefulWidget {
  final String productId;
  final int userId;
  final Map<String, dynamic>? userData;

  const FlowOSProductUserDetailScreen({
    super.key,
    required this.productId,
    required this.userId,
    this.userData,
  });

  @override
  ConsumerState<FlowOSProductUserDetailScreen> createState() => _FlowOSProductUserDetailScreenState();
}

class _FlowOSProductUserDetailScreenState extends ConsumerState<FlowOSProductUserDetailScreen> {
  GoogleMapController? _mapController;
  bool _isSending = false;
  bool _isFollowing = true;
  LatLng? _lastKnownPosition;
  final Set<Marker> _markers = {};
  String? _planStr = 'AgendaOsPlan.allAccess';
  Map<String, dynamic>? _userData;
  String? _orgId;
  String? _businessType;
  String? _fitPlatformPlan;
  String? _fitflowUserId;
  List<String>? _fitAdminModules;
  bool _fitAdminModulesCustom = false;
  List<dynamic> _fitInvoices = [];
  bool _isLoadingFitInvoices = false;

  static const Map<String, String> _fitPlanLabels = {
    'basico': 'Starter (Básico)',
    'growth': 'Growth',
    'pro': 'Pro',
    'white-label': 'Elite (White-label)',
  };

  static const Map<String, String> _fitAdminModuleLabels = {
    'members': 'Membros',
    'classes': 'Turmas',
    'events': 'Eventos',
    'finance': 'Financeiro',
    'store': 'Loja',
    'whatsapp': 'Automação (WhatsApp)',
    'tutorials': 'Tutoriais',
    'site': 'Site',
    'sponsors': 'Patrocinadores',
    'metrics': 'Métricas',
    'share': 'Compartilhar',
    'notifications': 'Notificações',
    'profile': 'Perfil',
  };

  @override
  void initState() {
    super.initState();
    _userData = widget.userData;
    _loadUserPlan();
    _loadUserOrganization();
  }

  Future<void> _loadUserOrganization() async {
    final email = widget.userData?['email'] as String?;
    if (email != null) {
      try {
        final convex = ref.read(convexClientProvider);
        final isFitflow = widget.userData?['app'] == 'fitflow';
        final queryName = isFitflow ? 'api:getFitflowUserOrganizationAdmin' : 'api:getUserOrganizationAdmin';
        final orgVal = await convex.query(queryName, {'email': email});
        if (mounted) {
          if (orgVal != null) {
            final orgMap = orgVal as Map<String, dynamic>;
            setState(() {
              _orgId = orgMap['id']?.toString();
              _businessType = orgMap['businessType']?.toString();
              if (isFitflow) {
                _fitPlatformPlan = orgMap['platformPlan']?.toString();
                _fitflowUserId = orgMap['fitflowUserId']?.toString();
                _fitAdminModules = (orgMap['adminModules'] as List<dynamic>?)?.map((e) => e.toString()).toList();
                _fitAdminModulesCustom = orgMap['adminModulesCustom'] == true;
              }
            });
            if (isFitflow && _orgId != null) {
              _loadFitflowInvoices(_orgId!);
            }
          } else {
            setState(() {
              _orgId = null;
              _businessType = null;
              _fitPlatformPlan = null;
              _fitflowUserId = null;
              _fitAdminModules = null;
              _fitAdminModulesCustom = false;
            });
          }
        }
      } catch (e) {
        debugPrint('Erro ao buscar organização do usuário: $e');
      }
    }
  }

  Future<void> _loadFitflowInvoices(String organizationId) async {
    setState(() => _isLoadingFitInvoices = true);
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('api:getFitflowOrganizationInvoices', {'organizationId': organizationId});
      if (mounted && result != null) {
        setState(() => _fitInvoices = List<dynamic>.from(result));
      }
    } catch (e) {
      debugPrint('Erro ao buscar histórico de faturamento do FitFlow: $e');
    } finally {
      if (mounted) setState(() => _isLoadingFitInvoices = false);
    }
  }

  Future<void> _loadUserPlan() async {
    final email = widget.userData?['email'] as String?;
    if (email != null) {
      try {
        final convex = ref.read(convexClientProvider);
        final planVal = await convex.query('api:getUserPlan', {'email': email});
        if (mounted && planVal != null) {
          setState(() {
            _planStr = planVal as String;
          });
          final prefs = await SharedPreferences.getInstance();
          final planKey = 'agenda_os_active_plan_${email.toLowerCase().trim()}';
          await prefs.setString(planKey, planVal as String);
        }
      } catch (_) {
        final prefs = await SharedPreferences.getInstance();
        final planKey = 'agenda_os_active_plan_${email.toLowerCase().trim()}';
        if (mounted) {
          setState(() {
            _planStr = prefs.getString(planKey) ?? 'AgendaOsPlan.allAccess';
          });
        }
      }
    }
  }

  Future<void> _showChangePlanDialog(String email) async {
    final prefs = await SharedPreferences.getInstance();
    final planKey = 'agenda_os_active_plan_${email.toLowerCase().trim()}';
    
    if (!mounted) return;
    
    final selectedPlan = await showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: AlertDialog(
            backgroundColor: const Color(0xFF16161C),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Colors.white10),
            ),
            title: const Row(
              children: [
                Icon(Icons.star_outline_rounded, color: Color(0xFF00F0FF), size: 28),
                SizedBox(width: 10),
                Text('Gerenciar Plano', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selecione o plano da Agenda OS para o usuário $email:',
                  style: const TextStyle(color: FlowTheme.textSecondary, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 20),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Plano Básico (Agendamentos)', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Limita o acesso apenas à agenda de agendamentos.', style: TextStyle(color: FlowTheme.textSecondary, fontSize: 11)),
                  leading: Radio<String>(
                    value: 'AgendaOsPlan.appointmentsOnly',
                    groupValue: _planStr,
                    activeColor: const Color(0xFF00F0FF),
                    onChanged: (value) => Navigator.pop(context, value),
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Plano Premium (Acesso Total)', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Acesso total a todas as funcionalidades do aplicativo.', style: TextStyle(color: FlowTheme.textSecondary, fontSize: 11)),
                  leading: Radio<String>(
                    value: 'AgendaOsPlan.allAccess',
                    groupValue: _planStr,
                    activeColor: const Color(0xFF00F0FF),
                    onChanged: (value) => Navigator.pop(context, value),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary)),
              ),
            ],
          ),
        );
      },
    );

    if (selectedPlan != null && mounted) {
      setState(() {
        _isSending = true;
      });
      try {
        final convex = ref.read(convexClientProvider);
        await convex.mutation('api:updateUserPlan', {
          'email': email,
          'plan': selectedPlan,
        });

        await prefs.setString(planKey, selectedPlan);
        ref.invalidate(userContextProvider);

        setState(() {
          _planStr = selectedPlan;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Plano da Agenda OS atualizado com sucesso no servidor!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao atualizar plano no servidor: $e'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isSending = false;
          });
        }
      }
    }
  }

  Future<void> _resetUserAccount(String email) async {
    setState(() {
      _isSending = true;
    });
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('api:resetUserAccount', {
        'email': email,
      });

      // Recarrega o plano e os estados locais
      await _loadUserPlan();
      await _loadUserOrganization();
      ref.invalidate(userContextProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Conta da Agenda OS resetada com sucesso! O usuário foi redefinido para o Onboarding.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao resetar conta: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  Future<void> _showResetAccountConfirmation(String email) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: AlertDialog(
            backgroundColor: const Color(0xFF16161C),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Colors.white10),
            ),
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 28),
                SizedBox(width: 10),
                Text(
                  'Confirmar Reset de Conta',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ],
            ),
            content: const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Atenção! Esta ação é definitiva para os dados da Agenda OS.',
                  style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600, height: 1.4),
                ),
                SizedBox(height: 12),
                Text(
                  'Será excluída permanentemente a organização, todos os agendamentos, equipe, serviços e dados financeiros vinculados a ela.\n\n'
                  'O usuário será redefinido para o Onboarding na próxima inicialização do app.',
                  style: TextStyle(color: FlowTheme.textSecondary, fontSize: 13, height: 1.5),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary)),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Resetar Conta', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed == true && mounted) {
      await _resetUserAccount(email);
    }
  }

  Future<void> _updateUserSegment(String orgId, String newSegment) async {
    setState(() {
      _isSending = true;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final isFitflow = widget.userData?['app'] == 'fitflow';
      if (isFitflow) {
        await convex.mutation('api:updateFitflowOrganizationBusinessType', {
          'organizationId': orgId,
          'businessType': newSegment,
        });
      } else {
        await convex.mutation('api:updateOrganizationBusinessType', {
          'organizationId': orgId,
          'businessType': newSegment,
        });
      }

      setState(() {
        _businessType = newSegment;
      });

      await _loadUserOrganization();
      ref.invalidate(userContextProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Segmento atualizado com sucesso!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao atualizar segmento: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  Future<void> _showChangeSegmentDialog(String orgId, String currentSegment) async {
    String selectedSegment = currentSegment;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: AlertDialog(
                backgroundColor: const Color(0xFF16161C),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: Colors.white10),
                ),
                title: const Row(
                  children: [
                    Icon(Icons.category_rounded, color: Color(0xFF00F0FF), size: 28),
                    SizedBox(width: 10),
                    Text(
                      'Alterar Segmento do Negócio',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: widget.userData?['app'] == 'fitflow'
                      ? [
                          RadioListTile<String>(
                            title: const Text('Academia Geral (FitFlow)', style: TextStyle(color: Colors.white)),
                            value: 'academia',
                            groupValue: selectedSegment,
                            activeColor: const Color(0xFF00F0FF),
                            onChanged: (val) {
                              if (val != null) {
                                setDialogState(() {
                                  selectedSegment = val;
                                });
                              }
                            },
                          ),
                          RadioListTile<String>(
                            title: const Text('Artes Marciais / CT (FightFlow)', style: TextStyle(color: Colors.white)),
                            value: 'martial_arts',
                            groupValue: selectedSegment,
                            activeColor: const Color(0xFF00F0FF),
                            onChanged: (val) {
                              if (val != null) {
                                setDialogState(() {
                                  selectedSegment = val;
                                });
                              }
                            },
                          ),
                        ]
                      : [
                          RadioListTile<String>(
                            title: const Text('Barbearia (BarberFlow)', style: TextStyle(color: Colors.white)),
                            value: 'barber',
                            groupValue: selectedSegment,
                            activeColor: const Color(0xFF00F0FF),
                            onChanged: (val) {
                              if (val != null) {
                                setDialogState(() {
                                  selectedSegment = val;
                                });
                              }
                            },
                          ),
                          RadioListTile<String>(
                            title: const Text('Estúdio de Tatuagem (TattooFlow)', style: TextStyle(color: Colors.white)),
                            value: 'tattoo',
                            groupValue: selectedSegment,
                            activeColor: const Color(0xFF00F0FF),
                            onChanged: (val) {
                              if (val != null) {
                                setDialogState(() {
                                  selectedSegment = val;
                                });
                              }
                            },
                          ),
                        ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary)),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00F0FF),
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Confirmar', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (confirmed == true && mounted && selectedSegment != currentSegment) {
      await _updateUserSegment(orgId, selectedSegment);
    }
  }

  Future<void> _updateFitflowPlan(String organizationId, String newPlan) async {
    setState(() => _isSending = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('api:updateFitflowOrganizationPlan', {
        'organizationId': organizationId,
        'plan': newPlan,
      });
      setState(() => _fitPlatformPlan = newPlan);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Plano atualizado com sucesso!'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar plano: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _showChangeFitflowPlanDialog(String organizationId, String currentPlan) async {
    String selectedPlan = _fitPlanLabels.containsKey(currentPlan) ? currentPlan : 'basico';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: AlertDialog(
            backgroundColor: const Color(0xFF16161C),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Colors.white10),
            ),
            title: const Row(
              children: [
                Icon(Icons.workspace_premium_rounded, color: Color(0xFF00F0FF), size: 28),
                SizedBox(width: 10),
                Text('Alterar Plano (FitFlow)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: _fitPlanLabels.entries
                  .map((entry) => RadioListTile<String>(
                        title: Text(entry.value, style: const TextStyle(color: Colors.white)),
                        value: entry.key,
                        groupValue: selectedPlan,
                        activeColor: const Color(0xFF00F0FF),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedPlan = val);
                        },
                      ))
                  .toList(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary)),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00F0FF),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Confirmar', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true && mounted && selectedPlan != currentPlan) {
      await _updateFitflowPlan(organizationId, selectedPlan);
    }
  }

  Future<void> _updateFitflowAdminModules({List<String>? modules, bool useDefault = false}) async {
    if (_fitflowUserId == null) return;
    setState(() => _isSending = true);
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.mutation('api:updateFitflowUserAdminModules', {
        'userId': _fitflowUserId,
        'modules': modules,
        'useDefault': useDefault,
      });
      final resultMap = result as Map<String, dynamic>?;
      setState(() {
        _fitAdminModules = (resultMap?['adminModules'] as List<dynamic>?)?.map((e) => e.toString()).toList();
        _fitAdminModulesCustom = resultMap?['adminModulesCustom'] == true;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Módulos atualizados com sucesso!'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar módulos: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _showManageFitflowModulesDialog() async {
    bool customMode = _fitAdminModulesCustom;
    final Set<String> selectedModules = Set<String>.from(_fitAdminModules ?? const []);

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: AlertDialog(
            backgroundColor: const Color(0xFF16161C),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Colors.white10),
            ),
            title: const Row(
              children: [
                Icon(Icons.dashboard_customize_rounded, color: Color(0xFF00F0FF), size: 26),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Módulos do Command Center',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 380,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Acesso personalizado', style: TextStyle(color: Colors.white, fontSize: 13)),
                      subtitle: const Text(
                        'Desligado = acesso padrão pela função do usuário',
                        style: TextStyle(color: Colors.white38, fontSize: 11),
                      ),
                      activeColor: const Color(0xFF00F0FF),
                      value: customMode,
                      onChanged: (val) => setDialogState(() => customMode = val),
                    ),
                    if (customMode) ...[
                      const Divider(color: Colors.white10),
                      const Text(
                        'Nenhum módulo selecionado libera acesso total. Selecione ao menos 1 para restringir.',
                        style: TextStyle(color: Colors.white38, fontSize: 11),
                      ),
                      const SizedBox(height: 8),
                      ..._fitAdminModuleLabels.entries.map((entry) => CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: const Color(0xFF00F0FF),
                            title: Text(entry.value, style: const TextStyle(color: Colors.white, fontSize: 13)),
                            value: selectedModules.contains(entry.key),
                            onChanged: (checked) => setDialogState(() {
                              if (checked == true) {
                                selectedModules.add(entry.key);
                              } else {
                                selectedModules.remove(entry.key);
                              }
                            }),
                          )),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary)),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, {'custom': customMode, 'modules': selectedModules.toList()}),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00F0FF),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Salvar', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );

    if (result == null || !mounted) return;
    final bool custom = result['custom'] == true;
    if (!custom) {
      await _updateFitflowAdminModules(useDefault: true);
    } else {
      await _updateFitflowAdminModules(modules: List<String>.from(result['modules'] as List));
    }
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  void _updateMarkers(TrackerModel tracker) {
    final pos = LatLng(tracker.latitude, tracker.longitude);
    _lastKnownPosition = pos;

    _markers.clear();
    _markers.add(
      Marker(
        markerId: MarkerId(tracker.id),
        position: pos,
        infoWindow: InfoWindow(
          title: '${tracker.brand} ${tracker.vehicleModel}',
          snippet: tracker.plate,
        ),
        icon: BitmapDescriptor.defaultMarkerWithHue(
          tracker.status == 'online' ? BitmapDescriptor.hueCyan : BitmapDescriptor.hueRed
        ),
      ),
    );

    if (_isFollowing && _mapController != null) {
      _mapController!.animateCamera(CameraUpdate.newLatLng(pos));
    }
  }

  Future<void> _showSmsDialog(TrackerModel tracker, String commandType, String label) async {
    final TextEditingController chipController = TextEditingController(text: tracker.simCard ?? '');
    int selectedIndex = 0; // Default: J16

    String getCommandForType(SmsTemplate t, String type) {
      if (type == 'block_engine') return t.blockCommand;
      if (type == 'unblock_engine') return t.unblockCommand;
      if (type.contains('status') || type == 'custom') return t.statusCommand;
      if (type == 'reset_device') return t.resetCommand;
      return 'RELAY,1#';
    }

    final TextEditingController commandController = TextEditingController(
      text: getCommandForType(smsTemplates[selectedIndex], commandType),
    );

    await showDialog(
      context: context,
      builder: (ctx) {
        bool isSending = false;
        return StatefulBuilder(
          builder: (context, setModalState) => AlertDialog(
            backgroundColor: const Color(0xFF0B0C10).withOpacity(0.95),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: const BorderSide(color: Colors.white10, width: 1.5),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00F0FF).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.sms_outlined, color: Color(0xFF00F0FF), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Comando SMS ($label)', 
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'O comando será enviado como mensagem de texto SMS para o chip do rastreador.',
                    style: TextStyle(color: FlowTheme.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Número do Chip:',
                    style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: chipController,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Ex: +55 85 99999-9999',
                      hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.03),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Colors.white10),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF00F0FF), width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Modelo do Rastreador:',
                    style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.03),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: selectedIndex,
                        dropdownColor: const Color(0xFF0B0C10),
                        isExpanded: true,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        items: List.generate(
                          smsTemplates.length,
                          (index) => DropdownMenuItem(
                            value: index,
                            child: Text(smsTemplates[index].label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() {
                              selectedIndex = val;
                              commandController.text = getCommandForType(smsTemplates[selectedIndex], commandType);
                            });
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Texto da Mensagem (Comando):',
                    style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: commandController,
                    style: const TextStyle(color: Colors.white, fontFamily: 'monospace', fontSize: 14),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.03),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Colors.white10),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF00F0FF), width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary, fontWeight: FontWeight.bold)),
              ),
              // Enviar via Celular (Manual)
              TextButton.icon(
                onPressed: isSending
                    ? null
                    : () async {
                        final phone = chipController.text.trim();
                        final text = commandController.text.trim();
                        if (phone.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Insira o número do chip para enviar.'), backgroundColor: Colors.orange),
                          );
                          return;
                        }
                        Navigator.pop(ctx);

                        final Uri smsUri = Uri.parse('sms:$phone?body=${Uri.encodeComponent(text)}');
                        try {
                          await launchUrl(smsUri);
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Não foi possível abrir o app de SMS: $e'), backgroundColor: FlowTheme.errorRed),
                            );
                          }
                        }
                      },
                icon: const Icon(Icons.phone_android_rounded, size: 14, color: Colors.white70),
                label: const Text('Enviar Manual', style: TextStyle(color: Colors.white70, fontSize: 12)),
              ),
              // Enviar via Servidor (Automático)
              TouchScaleEffect(
                onTap: isSending
                    ? null
                    : () async {
                        final phone = chipController.text.trim();
                        final text = commandController.text.trim();
                        if (phone.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Insira o número do chip para enviar.'), backgroundColor: Colors.orange),
                          );
                          return;
                        }

                        setModalState(() => isSending = true);
                        try {
                          final convex = ref.read(convexClientProvider);
                          await convex.mutation('gt_sms:sendCommand', {
                            'trackerId': tracker.id,
                            'text': text,
                          });

                          if (context.mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Comando SMS enviado automaticamente pelo servidor!'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Erro no envio automático: $e\nVocê pode tentar enviar de forma manual pelo celular.'),
                                backgroundColor: Colors.redAccent,
                                duration: const Duration(seconds: 8),
                              ),
                            );
                          }
                        } finally {
                          setModalState(() => isSending = false);
                        }
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: isSending ? Colors.grey : const Color(0xFF00F0FF),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      if (!isSending)
                        BoxShadow(
                          color: const Color(0xFF00F0FF).withOpacity(0.2),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      isSending
                          ? const SizedBox(
                              height: 14,
                              width: 14,
                              child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded, color: Colors.black, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        isSending ? 'Enviando...' : 'Enviar Automático',
                        style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showGprsProgressDialog(
    TrackerModel tracker, 
    String type, 
    String label, 
    Map<String, dynamic> args
  ) async {
    String step = 'sending'; // 'sending' -> 'waiting' -> 'success' | 'failed' | 'timeout'
    String message = 'Enviando comando para o servidor...';
    String? errorDetail;
    final List<String> logs = [
      '> CONECTANDO AO SERVIDOR SENTINELA...',
      '> ENVIANDO COMANDO VIA PORTA TCP GPRS...',
    ];

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          Future<void> executeAndMonitor() async {
            try {
              final convex = ref.read(convexClientProvider);
              final dynamic result = await convex.mutation('gt_commands:send', args);

              if (result == null || result is! String) {
                setModalState(() {
                  step = 'failed';
                  message = 'Erro ao registrar comando.';
                  logs.add('> ERRO: REGISTRO FALHOU NO CONVEX.');
                });
                return;
              }

              final String commandId = result;
              setModalState(() {
                step = 'waiting';
                message = 'Aguardando resposta do veículo via internet...';
                logs.add('> SUCESSO: COMANDO ENVIADO.');
                logs.add('> ID: ${commandId.substring(0, math.min(10, commandId.length))}...');
                logs.add('> AGUARDANDO CONFIRMAÇÃO DO APARELHO...');
              });

              int seconds = 0;
              bool finished = false;

              while (seconds < 15 && !finished && dialogCtx.mounted) {
                await Future.delayed(const Duration(seconds: 1));
                seconds++;

                final cmdData = await convex.query('gt_commands:get', {'id': commandId});
                if (cmdData != null && cmdData is Map) {
                  final status = cmdData['status'] as String? ?? 'pending';
                  final errorMsg = cmdData['errorMessage'] as String?;

                  if (status == 'confirmed') {
                    finished = true;
                    setModalState(() {
                      step = 'success';
                      message = '✅ Comando executado!';
                      logs.add('> STATUS: CONFIRMADO');
                      logs.add('> OPERAÇÃO CONCLUÍDA COM SUCESSO!');
                    });

                    Future.delayed(const Duration(milliseconds: 1800), () {
                      if (dialogCtx.mounted) {
                        Navigator.pop(dialogCtx);
                      }
                    });
                  } else if (status == 'failed') {
                    finished = true;
                    setModalState(() {
                      step = 'failed';
                      message = '❌ O comando falhou no rastreador.';
                      errorDetail = errorMsg ?? 'Erro desconhecido do aparelho.';
                      logs.add('> STATUS: FALHA');
                      logs.add('> ERRO NO RASTREADOR.');
                    });
                  } else {
                    setModalState(() {
                      logs.add('> PINGING VEHICLE... AGUARDANDO (${15 - seconds}s)');
                    });
                  }
                }
              }

              if (!finished && seconds >= 15) {
                setModalState(() {
                  step = 'timeout';
                  message = '⚠️ Sem resposta do veículo.';
                  errorDetail = 'O sinal de internet do rastreador pode estar fraco ou o aparelho em repouso.';
                  logs.add('> TIMEOUT: SEM RESPOSTA.');
                });
              }
            } catch (e) {
              setModalState(() {
                step = 'failed';
                message = 'Erro de rede ou execução.';
                errorDetail = e.toString();
                logs.add('> ERRO EXCEPCIONAL DE REDE.');
              });
            }
          }

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (step == 'sending') {
              step = 'sending_in_flight';
              executeAndMonitor();
            }
          });

          Color accentColor = const Color(0xFF00F0FF);
          if (step == 'success') {
            accentColor = Colors.greenAccent;
          } else if (step == 'failed') {
            accentColor = FlowTheme.errorRed;
          } else if (step == 'timeout') {
            accentColor = Colors.amberAccent;
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF0B0C10).withOpacity(0.95),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: BorderSide(color: accentColor.withOpacity(0.25), width: 2),
            ),
            content: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (step == 'sending' || step == 'sending_in_flight' || step == 'waiting')
                    RadarProgressIndicator(color: accentColor, size: 100)
                  else if (step == 'success')
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.greenAccent.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check_circle_outline_rounded, color: Colors.greenAccent, size: 56),
                    )
                  else if (step == 'failed')
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: FlowTheme.errorRed.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.error_outline_rounded, color: FlowTheme.errorRed, size: 56),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.amberAccent.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.hourglass_empty_rounded, color: Colors.amberAccent, size: 56),
                    ),
                  const SizedBox(height: 20),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  if (errorDetail != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorDetail!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: FlowTheme.textSecondary, fontSize: 11),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    width: double.maxFinite,
                    height: 100,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: SingleChildScrollView(
                      reverse: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: logs.map((log) => Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(
                            log,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              color: log.contains('ERRO') || log.contains('FALHA') 
                                  ? FlowTheme.errorRed 
                                  : (log.contains('SUCESSO') || log.contains('CONFIRMADO') ? Colors.greenAccent : const Color(0xFF00F0FF)),
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (step == 'failed' || step == 'timeout') ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(dialogCtx),
                            child: const Text('Fechar', style: TextStyle(color: FlowTheme.textSecondary, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF00F0FF),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            onPressed: () {
                              Navigator.pop(dialogCtx);
                              _showSmsDialog(tracker, type, label);
                            },
                            icon: const Icon(Icons.sms_rounded, color: Colors.black, size: 14),
                            label: const Text('Via SMS', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 11)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _sendCommand(TrackerModel tracker, {
    required String type, 
    required String label, 
    String? payload,
    bool requireConfirm = true,
  }) async {
    if (tracker.status != 'online') {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF0B0C10).withOpacity(0.95),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: Colors.amber, width: 1.5),
          ),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.amber),
              SizedBox(width: 10),
              Text('Veículo Offline', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(
            'O veículo ${tracker.plate} está desconectado da internet (offline).\n\nComandos via internet provavelmente NÃO funcionarão agora.',
            style: const TextStyle(color: FlowTheme.textSecondary, fontSize: 13),
          ),
          actions: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, 'cancel'),
                  child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary, fontWeight: FontWeight.bold)),
                ),
                TouchScaleEffect(
                  onTap: () => Navigator.pop(ctx, 'sms'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF00F0FF).withOpacity(0.3)),
                    ),
                    child: const Text(
                      'Enviar via SMS',
                      style: TextStyle(color: Color(0xFF00F0FF), fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ),
                TouchScaleEffect(
                  onTap: () => Navigator.pop(ctx, 'gprs'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: FlowTheme.errorRed,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: FlowTheme.errorRed.withOpacity(0.25),
                          blurRadius: 8,
                        )
                      ]
                    ),
                    child: const Text(
                      'Tentar GPRS',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

      if (choice == null || choice == 'cancel') return;
      if (choice == 'sms') {
        await _showSmsDialog(tracker, type, label);
        return;
      }
    } else if (requireConfirm) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF0B0C10).withOpacity(0.95),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: Colors.white10, width: 1.5),
          ),
          title: Text('Confirmar $label', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          content: Text(
            'Como deseja enviar o comando de $label para o veículo ${tracker.plate}?',
            style: const TextStyle(color: FlowTheme.textSecondary, fontSize: 13),
          ),
          actions: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, 'cancel'),
                  child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary, fontWeight: FontWeight.bold)),
                ),
                TouchScaleEffect(
                  onTap: () => Navigator.pop(ctx, 'sms'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF00F0FF).withOpacity(0.3)),
                    ),
                    child: const Text(
                      'Enviar via SMS',
                      style: TextStyle(color: Color(0xFF00F0FF), fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ),
                TouchScaleEffect(
                  onTap: () => Navigator.pop(ctx, 'gprs'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: type == 'block_engine' ? FlowTheme.errorRed : const Color(0xFF00F0FF),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: (type == 'block_engine' ? FlowTheme.errorRed : const Color(0xFF00F0FF)).withOpacity(0.25),
                          blurRadius: 8,
                        )
                      ]
                    ),
                    child: Text(
                      type == 'block_engine' ? 'Bloquear GPRS' : 'Desbloquear GPRS',
                      style: TextStyle(
                        color: type == 'block_engine' ? Colors.white : Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

      if (choice == null || choice == 'cancel') return;
      if (choice == 'sms') {
        await _showSmsDialog(tracker, type, label);
        return;
      }
    }

    final Map<String, dynamic> args = {
      'trackerId': tracker.id,
      'commandType': type,
      'notes': 'Enviado via Painel Admin',
    };

    if (payload != null) {
      args['payload'] = payload;
    }

    setState(() => _isSending = true);
    try {
      await _showGprsProgressDialog(tracker, type, label, args);
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final username = _userData?['username'] ?? 'Usuário';
    final email = _userData?['email'] ?? '';
    final role = _userData?['role'] ?? 'Cliente';
    final photoUrl = _userData?['photo_url'];
    final active = _userData?['active'] ?? true;
    final extraApps = (_userData?['extra_apps'] as List<dynamic>?) ?? [];
    final hasBarberAccess = widget.productId == 'barberflow' || 
                            _userData?['app'] == 'barberflow' || 
                            _userData?['app'] == 'barber' ||
                            extraApps.any((ea) => ea['app'] == 'barberflow' || ea['app'] == 'barber');



    // Monitora a stream de rastreadores para encontrar o do usuário
    final trackersAsync = ref.watch(trackingStreamProvider);
    TrackerModel? userTracker;

    if (trackersAsync.valueOrNull != null && email.isNotEmpty) {
      try {
        userTracker = trackersAsync.value!.firstWhere(
          (t) => t.clientEmail == email,
          orElse: () => trackersAsync.value!.firstWhere(
            (t) => t.clientEmail.toLowerCase() == email.toLowerCase(),
            orElse: () => trackersAsync.value!.firstWhere(
              (t) => t.plate.toLowerCase() == email.toLowerCase(),
              orElse: () => throw Exception('Rastreador não encontrado'),
            ),
          ),
        );
      } catch (_) {
        userTracker = null;
      }
    }

    // Se o tracker for atualizado e tiver coordenadas, atualiza marcadores e centraliza se o "Seguir" estiver ativado
    if (userTracker != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _updateMarkers(userTracker!);
        }
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFF06070D),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => context.pop(true), // Returns true to list if we updated/deleted something
        ),
        title: const FlowAppBarTitle(
          title: 'Detalhes',
          icon: Icons.person_outline,
          gradientColors: [Color(0xFF00F0FF), Color(0xFF0083B0)],
        ),
        actions: [
          if (_userData != null) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: Colors.white70),
              onPressed: () async {
                final updatedUser = await context.pushNamed<Map<String, dynamic>>(
                  'admin_product_user_edit',
                  pathParameters: {
                    'id': widget.productId,
                    'userId': widget.userId.toString(),
                  },
                  extra: _userData,
                );
                if (updatedUser != null && mounted) {
                  setState(() {
                    _userData = updatedUser;
                  });
                  if (widget.productId == 'barberflow') {
                    _loadUserPlan();
                  }
                }
              },
              tooltip: 'Editar Usuário',
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: () => _confirmDeleteUser(_userData!['id'], _userData!['email']),
              tooltip: 'Excluir Usuário',
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- CARD DO PERFIL (GLASSMORPHISM) ---
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.02),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withOpacity(0.06), width: 1.5),
                  ),
                  child: Row(
                    children: [
                      // Avatar
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFF00F0FF).withOpacity(0.3), width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF00F0FF).withOpacity(0.1),
                              blurRadius: 12,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          backgroundColor: const Color(0xFF161A22),
                          backgroundImage: photoUrl != null && photoUrl.toString().isNotEmpty
                              ? NetworkImage(normalizeUrl(photoUrl))
                              : null,
                          child: photoUrl == null || photoUrl.toString().isEmpty
                              ? Text(
                                  username.isNotEmpty ? username[0].toUpperCase() : 'U',
                                  style: const TextStyle(color: Color(0xFF00F0FF), fontSize: 28, fontWeight: FontWeight.bold),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Dados do Perfil
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              username,
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              email,
                              style: const TextStyle(color: FlowTheme.textSecondary, fontSize: 13),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.purple.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.purple.withValues(alpha: 0.4)),
                                  ),
                                  child: Text(
                                    role.replaceAll('tracker_user', 'Cliente GPS').toUpperCase(),
                                    style: const TextStyle(color: Colors.purpleAccent, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: active ? Colors.green.withValues(alpha: 0.2) : Colors.red.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: active ? Colors.green.withValues(alpha: 0.4) : Colors.red.withValues(alpha: 0.4)),
                                  ),
                                  child: Text(
                                    active ? 'ATIVO' : 'INATIVO',
                                    style: TextStyle(color: active ? Colors.greenAccent : Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold),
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
            ),
            const SizedBox(height: 24),
            // --- DETALHES DE ACESSO ---
            const Text(
              'ACESSOS E ASSINATURA',
              style: TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.02),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withOpacity(0.06), width: 1.5),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_userData?['organization_slug'] != null && _userData!['organization_slug'].toString().isNotEmpty) ...[
                        _buildDetailRow(
                          icon: Icons.business_rounded,
                          label: 'Organização',
                          value: _userData!['organization_slug'].toString(),
                          color: const Color(0xFF00F0FF),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (hasBarberAccess && _planStr != null) ...[
                        Row(
                          children: [
                            Expanded(
                              child: _buildDetailRow(
                                icon: Icons.star_rounded,
                                label: 'Plano Ativo (Agenda OS)',
                                value: _planStr == 'AgendaOsPlan.appointmentsOnly' ? 'Básico (Agendamentos)' : 'Premium (Acesso Total)',
                                color: _planStr == 'AgendaOsPlan.appointmentsOnly' ? const Color(0xFF3B82F6) : const Color(0xFFA855F7),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.change_circle_outlined, color: Color(0xFF00F0FF)),
                              onPressed: () => _showChangePlanDialog(email),
                              tooltip: 'Alterar Plano',
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _buildDetailRow(
                                icon: Icons.refresh_rounded,
                                label: 'Resetar Conta (Agenda OS)',
                                value: 'Limpar organização e redefinir para o Onboarding',
                                color: Colors.redAccent,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_forever_rounded, color: Colors.redAccent),
                              onPressed: _isSending ? null : () => _showResetAccountConfirmation(email),
                              tooltip: 'Resetar Workspace',
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (_orgId != null && _businessType != null) ...[
                        Row(
                          children: [
                            Expanded(
                              child: _buildDetailRow(
                                icon: Icons.category_rounded,
                                label: widget.userData?['app'] == 'fitflow' ? 'Segmento (FitFlow)' : 'Segmento (Agenda OS)',
                                value: widget.userData?['app'] == 'fitflow'
                                    ? (_businessType == 'martial_arts' ? 'Artes Marciais / CT (FightFlow)' : 'Academia Geral (FitFlow)')
                                    : (_businessType == 'tattoo' ? 'Estúdio de Tatuagem (TattooFlow)' : 'Barbearia (BarberFlow)'),
                                color: const Color(0xFF10B981),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.change_circle_outlined, color: Color(0xFF00F0FF)),
                              onPressed: () => _showChangeSegmentDialog(_orgId!, _businessType!),
                              tooltip: 'Alterar Segmento',
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (widget.userData?['app'] == 'fitflow' && _orgId != null) ...[
                        if (_fitPlatformPlan != null) ...[
                          Row(
                            children: [
                              Expanded(
                                child: _buildDetailRow(
                                  icon: Icons.workspace_premium_rounded,
                                  label: 'Plano (FitFlow)',
                                  value: _fitPlanLabels[_fitPlatformPlan] ?? _fitPlatformPlan!,
                                  color: const Color(0xFFA855F7),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.change_circle_outlined, color: Color(0xFF00F0FF)),
                                onPressed: () => _showChangeFitflowPlanDialog(_orgId!, _fitPlatformPlan!),
                                tooltip: 'Alterar Plano',
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (_fitflowUserId != null) ...[
                          Row(
                            children: [
                              Expanded(
                                child: _buildDetailRow(
                                  icon: Icons.dashboard_customize_rounded,
                                  label: 'Módulos do Command Center',
                                  value: !_fitAdminModulesCustom
                                      ? 'Padrão (por função)'
                                      : (_fitAdminModules == null || _fitAdminModules!.isEmpty)
                                          ? 'Acesso total (personalizado)'
                                          : _fitAdminModules!.map((m) => _fitAdminModuleLabels[m] ?? m).join(', '),
                                  color: const Color(0xFF00F0FF),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.tune_rounded, color: Color(0xFF00F0FF)),
                                onPressed: _showManageFitflowModulesDialog,
                                tooltip: 'Gerenciar Módulos',
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                        ],
                      ],
                      const Text(
                        'Acessos Extras:',
                        style: TextStyle(color: FlowTheme.textSecondary, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      (() {
                        final extraApps = (_userData?['extra_apps'] as List<dynamic>?) ?? [];

                        if (extraApps.isEmpty) {
                          return const Text(
                            'Nenhum acesso extra configurado.',
                            style: TextStyle(color: Colors.white38, fontSize: 12, fontStyle: FontStyle.italic),
                          );
                        }
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: extraApps.map((ea) {
                            final eaApp = (ea['app'] ?? '') as String;
                            Color chipColor;
                            IconData chipIcon;
                            String chipLabel;
                            switch (eaApp) {
                              case 'barberflow':
                                chipColor = const Color(0xFF3B82F6);
                                chipIcon = Icons.content_cut_rounded;
                                chipLabel = 'BarberFlow';
                                break;
                              case 'grillflow':
                                chipColor = const Color(0xFFEC4899);
                                chipIcon = Icons.restaurant_rounded;
                                chipLabel = 'GrillFlow';
                                break;
                              case 'tracker':
                                chipColor = const Color(0xFF10B981);
                                chipIcon = Icons.gps_fixed_rounded;
                                chipLabel = 'Guardian';
                                break;
                              case 'fitflow':
                                chipColor = const Color(0xFF00F0FF);
                                chipIcon = Icons.fitness_center_rounded;
                                chipLabel = 'FitFlow';
                                break;
                              case 'flowos':
                                chipColor = const Color(0xFFA855F7);
                                chipIcon = Icons.hub_rounded;
                                chipLabel = 'FGA OS';
                                break;
                              default:
                                chipColor = Colors.white38;
                                chipIcon = Icons.apps_rounded;
                                chipLabel = eaApp;
                            }
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: chipColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: chipColor.withOpacity(0.3), width: 1),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(chipIcon, size: 12, color: chipColor),
                                  const SizedBox(width: 6),
                                  Text(
                                    chipLabel,
                                    style: TextStyle(color: chipColor, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        );
                      })(),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // --- HISTÓRICO DE FATURAMENTO (FITFLOW) ---
            if (widget.userData?['app'] == 'fitflow') ...[
              const Text(
                'HISTÓRICO DE FATURAMENTO (FITFLOW)',
                style: TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1),
              ),
              const SizedBox(height: 12),
              _buildFitflowInvoicesCard(),
              const SizedBox(height: 24),
            ],

            // --- SEÇÃO DE RASTREAMENTO E CONTROLE ---
            if (widget.productId == 'guardian' || widget.productId == 'tracker') ...[
              const Text(
                'VEÍCULO E RASTREAMENTO',
                style: TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1),
              ),
              const SizedBox(height: 12),

              trackersAsync.when(
                data: (trackers) {
                  if (userTracker == null) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        color: Colors.white.withOpacity(0.02),
                        child: const Center(
                          child: Column(
                            children: [
                              Icon(Icons.motorcycle_outlined, color: Colors.white24, size: 48),
                              SizedBox(height: 12),
                              Text(
                                'Nenhum rastreador/veículo vinculado a este usuário.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: FlowTheme.textSecondary, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  final tracker = userTracker;
                  final isBlocked = tracker.isBlocked;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Card de Status do Veículo
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.01),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withOpacity(0.04)),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.motorcycle,
                                    color: tracker.status == 'online' ? const Color(0xFF00F0FF) : Colors.white24,
                                    size: 32,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${tracker.brand} ${tracker.vehicleModel}',
                                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          'Placa: ${tracker.plate} | IMEI: ${tracker.imei}',
                                          style: const TextStyle(color: FlowTheme.textSecondary, fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: tracker.status == 'online' ? Colors.cyan.withOpacity(0.2) : Colors.grey.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: tracker.status == 'online' ? Colors.cyan : Colors.grey),
                                    ),
                                    child: Text(
                                      tracker.status.toUpperCase(),
                                      style: TextStyle(
                                        color: tracker.status == 'online' ? const Color(0xFF00F0FF) : Colors.white60,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(color: Colors.white10, height: 24),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceAround,
                                children: [
                                  _buildVehicleStat(
                                    icon: Icons.key_rounded,
                                    value: tracker.ignition ? 'Ligada' : 'Desligada',
                                    label: 'Ignição',
                                    color: tracker.ignition ? Colors.greenAccent : Colors.white24,
                                  ),
                                  _buildVehicleStat(
                                    icon: Icons.battery_charging_full_rounded,
                                    value: tracker.batteryLevel != null ? '${tracker.batteryLevel}%' : '--',
                                    label: 'Bateria',
                                    color: tracker.batteryLevel != null && tracker.batteryLevel! > 20 ? Colors.cyanAccent : Colors.orangeAccent,
                                  ),
                                  _buildVehicleStat(
                                    icon: isBlocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                                    value: isBlocked ? 'Bloqueado' : 'Liberado',
                                    label: 'Status Motor',
                                    color: isBlocked ? FlowTheme.errorRed : Colors.greenAccent,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Mapa do Google Maps
                      Container(
                        height: 300,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.white.withOpacity(0.08), width: 1.5),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Stack(
                            children: [
                              GoogleMap(
                                initialCameraPosition: CameraPosition(
                                  target: LatLng(tracker.latitude, tracker.longitude),
                                  zoom: 16,
                                ),
                                markers: _markers,
                                mapType: MapType.hybrid,
                                myLocationButtonEnabled: false,
                                trafficEnabled: false,
                                onMapCreated: (controller) {
                                  _mapController = controller;
                                },
                              ),
                              // Botão Seguir Veículo
                              Positioned(
                                top: 12,
                                right: 12,
                                child: FloatingActionButton.small(
                                  backgroundColor: const Color(0xFF0F111A).withOpacity(0.85),
                                  onPressed: () {
                                    setState(() => _isFollowing = !_isFollowing);
                                    if (_isFollowing && _lastKnownPosition != null && _mapController != null) {
                                      _mapController!.animateCamera(CameraUpdate.newLatLng(_lastKnownPosition!));
                                    }
                                  },
                                  child: Icon(
                                    _isFollowing ? Icons.gps_fixed : Icons.gps_not_fixed,
                                    color: _isFollowing ? const Color(0xFF00F0FF) : Colors.white60,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Botões de Comando
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isBlocked ? const Color(0xFF1C1E26) : FlowTheme.errorRed.withOpacity(0.85),
                                disabledBackgroundColor: Colors.white10,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                side: BorderSide(
                                  color: isBlocked ? Colors.white10 : FlowTheme.errorRed.withOpacity(0.5),
                                  width: 1.5,
                                ),
                              ),
                              onPressed: _isSending
                                  ? null
                                  : () => _sendCommand(tracker, type: 'block_engine', label: 'Bloqueio do Motor'),
                              icon: Icon(Icons.lock_rounded, color: isBlocked ? Colors.white24 : Colors.white, size: 20),
                              label: const Text(
                                'BLOQUEAR',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: !isBlocked ? const Color(0xFF1C1E26) : const Color(0xFF00F0FF).withOpacity(0.85),
                                disabledBackgroundColor: Colors.white10,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                side: BorderSide(
                                  color: !isBlocked ? Colors.white10 : const Color(0xFF00F0FF).withOpacity(0.5),
                                  width: 1.5,
                                ),
                              ),
                              onPressed: _isSending
                                  ? null
                                  : () => _sendCommand(tracker, type: 'unblock_engine', label: 'Desbloqueio do Motor'),
                              icon: Icon(
                                Icons.lock_open_rounded,
                                color: !isBlocked ? Colors.white24 : Colors.black,
                                size: 20,
                              ),
                              label: Text(
                                'DESBLOQUEAR',
                                style: TextStyle(
                                  color: !isBlocked ? Colors.white24 : Colors.black,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
                  ),
                ),
                error: (err, stack) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Erro ao carregar telemetria: $err',
                      style: const TextStyle(color: FlowTheme.errorRed),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildVehicleStat({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: const TextStyle(color: FlowTheme.textSecondary, fontSize: 11),
        ),
      ],
    );
  }



  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(color: FlowTheme.textSecondary, fontSize: 11),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFitflowInvoicesCard() {
    if (_isLoadingFitInvoices) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator(color: Color(0xFF00F0FF))),
      );
    }

    if (_fitInvoices.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.02),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withOpacity(0.06), width: 1.5),
            ),
            child: const Center(
              child: Text(
                'Nenhuma fatura encontrada para esta organização.',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ),
          ),
        ),
      );
    }

    double totalPaidCents = 0;
    for (final raw in _fitInvoices) {
      final inv = Map<String, dynamic>.from(raw as Map);
      if (inv['status'] == 'paid') {
        totalPaidCents += (inv['amountCents'] as num?)?.toDouble() ?? 0;
      }
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.02),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.06), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total recebido: R\$ ${(totalPaidCents / 100).toStringAsFixed(2)}  •  ${_fitInvoices.length} fatura(s)',
                style: const TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              ..._fitInvoices.map((raw) => _buildFitInvoiceRow(Map<String, dynamic>.from(raw as Map))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFitInvoiceRow(Map<String, dynamic> invoice) {
    final String status = invoice['status'] as String? ?? 'pending';
    final double amount = ((invoice['amountCents'] as num?)?.toDouble() ?? 0) / 100.0;
    final String description = invoice['description']?.toString() ?? 'Fatura FitFlow';
    final int? createdAtMs = (invoice['createdAt'] as num?)?.toInt();
    final int? paidAtMs = (invoice['paidAt'] as num?)?.toInt();

    Color statusColor;
    IconData statusIcon;
    String statusLabel;
    switch (status) {
      case 'paid':
        statusColor = const Color(0xFF34D399);
        statusIcon = Icons.check_circle_rounded;
        statusLabel = 'PAGO';
        break;
      case 'failed':
        statusColor = const Color(0xFFF87171);
        statusIcon = Icons.error_rounded;
        statusLabel = 'FALHOU';
        break;
      case 'expired':
        statusColor = const Color(0xFFF87171);
        statusIcon = Icons.timer_off_rounded;
        statusLabel = 'EXPIRADO';
        break;
      default:
        statusColor = const Color(0xFFFBBF24);
        statusIcon = Icons.hourglass_top_rounded;
        statusLabel = 'PENDENTE';
    }

    String dateLabel = 'Data indisponível';
    if (paidAtMs != null) {
      dateLabel = 'Pago em ${_formatFitDate(paidAtMs)}';
    } else if (createdAtMs != null) {
      dateLabel = 'Gerada em ${_formatFitDate(createdAtMs)}';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statusColor.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: statusColor.withOpacity(0.12), shape: BoxShape.circle),
            child: Icon(statusIcon, color: statusColor, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(description, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(dateLabel, style: const TextStyle(color: Colors.white38, fontSize: 11)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('R\$ ${amount.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: statusColor.withOpacity(0.12), borderRadius: BorderRadius.circular(6)),
                child: Text(statusLabel, style: TextStyle(color: statusColor, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatFitDate(int timestampMs) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  void _confirmDeleteUser(int id, String email) {
    showDialog(
      context: context,
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: AlertDialog(
            backgroundColor: const Color(0xFF16161C),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Colors.white10),
            ),
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 28),
                SizedBox(width: 10),
                Text('Confirmar Exclusão', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
            content: Text(
              'Tem certeza de que deseja excluir permanentemente o usuário "$email"? Esta ação também removerá os dados vinculados deste usuário nas tabelas específicas do aplicativo.',
              style: const TextStyle(color: FlowTheme.textSecondary, fontSize: 14, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary)),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _deleteUser(id);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Excluir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _deleteUser(int id) async {
    setState(() {
      _isSending = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      
      final authService = ref.read(authServiceProvider);
      await authService.deleteUser(token: token, id: id);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Usuário excluído com sucesso!')),
        );
        context.pop(true); // Pop back returning true to refresh the parent list
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir usuário: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

}

