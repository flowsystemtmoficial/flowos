import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';
import '../domain/tracking_provider.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import '../../../core/widgets/status_pulse_led.dart';
import '../../../core/widgets/holographic_loader.dart';

class GuardianCommandsScreen extends ConsumerStatefulWidget {
  final String? initialTrackerId;
  const GuardianCommandsScreen({super.key, this.initialTrackerId});

  @override
  ConsumerState<GuardianCommandsScreen> createState() => _GuardianCommandsScreenState();
}

class _GuardianCommandsScreenState extends ConsumerState<GuardianCommandsScreen> {
  bool _isSending = false;
  late PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentPage);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }
  String _getPayloadForTracker(TrackerModel tracker, String type) {
    final normalizedModel = tracker.model.toLowerCase();
    final SmsTemplate template;
    if (normalizedModel.contains('coban') || normalizedModel.contains('tk303') || normalizedModel.contains('gps103')) {
      template = smsTemplates[1]; // Coban Modern
    } else if (normalizedModel.contains('tk103')) {
      template = smsTemplates[2]; // Coban Old
    } else {
      template = smsTemplates[0]; // J16 / GT06 (Padrão)
    }

    if (type == 'block_engine') return template.blockCommand;
    if (type == 'unblock_engine') return template.unblockCommand;
    if (type == 'config_server') return template.configCommand;
    if (type == 'config_apn') return template.apnCommand;
    if (type.contains('status') || type == 'custom') return template.statusCommand;
    if (type == 'reset_device') return template.resetCommand;
    if (type == 'sleep_on') return template.sleepOnCommand;
    if (type == 'sleep_off') return template.sleepOffCommand;
    if (type == 'static_interval') return template.staticCommand;
    if (type == 'interval_normal') return template.intervalNormalCommand;
    if (type == 'interval_eco') return template.intervalEcoCommand;
    if (type == 'interval_fast') return template.intervalFastCommand;
    return 'RELAY,1#';
  }

  Future<void> _showSmsDialog(TrackerModel tracker, String commandType, String label) async {
    final TextEditingController chipController = TextEditingController(text: tracker.simCard ?? '');
    
    // Auto-detect template index based on model
    final normalizedModel = tracker.model.toLowerCase();
    int selectedIndex = 0;
    if (normalizedModel.contains('coban') || normalizedModel.contains('tk303') || normalizedModel.contains('gps103')) {
      selectedIndex = 1;
    } else if (normalizedModel.contains('tk103')) {
      selectedIndex = 2;
    }

    String getCommandForType(SmsTemplate t, String type) {
      if (type == 'block_engine') return t.blockCommand;
      if (type == 'unblock_engine') return t.unblockCommand;
      if (type == 'config_server') return t.configCommand;
      if (type == 'config_apn') return t.apnCommand;
      if (type.contains('status') || type == 'custom') return t.statusCommand;
      if (type == 'reset_device') return t.resetCommand;
      if (type == 'sleep_on') return t.sleepOnCommand;
      if (type == 'sleep_off') return t.sleepOffCommand;
      if (type == 'static_interval') return t.staticCommand;
      if (type == 'interval_normal') return t.intervalNormalCommand;
      if (type == 'interval_eco') return t.intervalEcoCommand;
      if (type == 'interval_fast') return t.intervalFastCommand;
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
            backgroundColor: const Color(0xFF0B0C10).withValues(alpha: 0.95),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: const BorderSide(color: Colors.white10, width: 1.5),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00F0FF).withValues(alpha: 0.1),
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
                      fillColor: Colors.white.withValues(alpha: 0.03),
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
                      color: Colors.white.withValues(alpha: 0.03),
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
                      fillColor: Colors.white.withValues(alpha: 0.03),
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
                          color: const Color(0xFF00F0FF).withValues(alpha: 0.2),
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
            backgroundColor: const Color(0xFF0B0C10).withValues(alpha: 0.95),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: BorderSide(color: accentColor.withValues(alpha: 0.25), width: 2),
            ),
            content: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Radar ou ícone de status animado
                  if (step == 'sending' || step == 'sending_in_flight' || step == 'waiting')
                    RadarProgressIndicator(color: accentColor, size: 100)
                  else if (step == 'success')
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.greenAccent.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check_circle_outline_rounded, color: Colors.greenAccent, size: 56),
                    )
                  else if (step == 'failed')
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: FlowTheme.errorRed.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.error_outline_rounded, color: FlowTheme.errorRed, size: 56),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.amberAccent.withValues(alpha: 0.1),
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
                  
                  // Console de Logs
                  Container(
                    width: double.maxFinite,
                    height: 100,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: SingleChildScrollView(
                      reverse: true, // Mantém o foco no log mais recente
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

  Future<void> _showGprsComboProgressDialog(
    TrackerModel tracker,
    List<Map<String, String>> commands,
  ) async {
    String step = 'sending'; // 'sending' -> 'waiting' -> 'success' | 'failed' | 'timeout'
    String message = 'Iniciando combo de economia...';
    String? errorDetail;
    final List<String> logs = [
      '> CONECTANDO AO SERVIDOR SENTINELA...',
      '> PREPARANDO COMBO DE 20 MB...',
    ];

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          Future<void> executeCombo() async {
            final convex = ref.read(convexClientProvider);
            int currentCmdIndex = 0;

            for (final cmd in commands) {
              final type = cmd['type']!;
              final label = cmd['label']!;
              final payload = _getPayloadForTracker(tracker, type);

              // Map type to dbType
              String dbType = type;
              if (type == 'interval_eco' || type == 'interval_eco' || type == 'interval_normal' || type == 'interval_fast') {
                dbType = 'set_interval';
              } else if (type == 'sleep_on' || type == 'sleep_off' || type == 'static_interval') {
                dbType = 'custom';
              }

              setModalState(() {
                message = '[${currentCmdIndex + 1}/${commands.length}] Enviando: $label...';
                logs.add('> ENVIANDO ${label.toUpperCase()}...');
              });

              try {
                final dynamic result = await convex.mutation('gt_commands:send', {
                  'trackerId': tracker.id,
                  'commandType': dbType,
                  'notes': 'Combo Economia 20 MB',
                  'payload': payload,
                });

                if (result == null || result is! String) {
                  setModalState(() {
                    step = 'failed';
                    message = 'Falha ao registrar comando: $label';
                    logs.add('> ERRO: FALHA AO ENVIAR $label');
                  });
                  return;
                }

                final String commandId = result;
                setModalState(() {
                  logs.add('> AGUARDANDO CONFIRMAÇÃO DO APARELHO...');
                });

                int seconds = 0;
                bool finished = false;

                while (seconds < 12 && !finished && dialogCtx.mounted) {
                  await Future.delayed(const Duration(seconds: 1));
                  seconds++;

                  final cmdData = await convex.query('gt_commands:get', {'id': commandId});
                  if (cmdData != null && cmdData is Map) {
                    final status = cmdData['status'] as String? ?? 'pending';
                    final errorMsg = cmdData['errorMessage'] as String?;

                    if (status == 'confirmed') {
                      finished = true;
                      setModalState(() {
                        logs.add('> CONFIRMADO: $label ✅');
                      });
                    } else if (status == 'failed') {
                      finished = true;
                      setModalState(() {
                        step = 'failed';
                        message = 'Falha no veículo para: $label';
                        errorDetail = errorMsg ?? 'Aparelho recusou comando.';
                        logs.add('> FALHA NO VEÍCULO PARA $label');
                      });
                      return;
                    }
                  }
                }

                if (!finished) {
                  setModalState(() {
                    step = 'timeout';
                    message = 'Sem resposta do veículo para: $label';
                    errorDetail = 'O sinal de internet do rastreador pode estar fraco.';
                    logs.add('> TIMEOUT NO COMANDO $label');
                  });
                  return;
                }

              } catch (e) {
                setModalState(() {
                  step = 'failed';
                  message = 'Erro de rede.';
                  errorDetail = e.toString();
                  logs.add('> ERRO DE REDE AO ENVIAR $label');
                });
                return;
              }

              currentCmdIndex++;
            }

            // Se chegou aqui, todos os comandos foram enviados com sucesso!
            setModalState(() {
              step = 'success';
              message = '✅ Combo de economia ativado!';
              logs.add('> COMBO CONCLUÍDO COM SUCESSO!');
            });

            Future.delayed(const Duration(milliseconds: 1800), () {
              if (dialogCtx.mounted) {
                Navigator.pop(dialogCtx);
              }
            });
          }

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (step == 'sending') {
              step = 'sending_in_flight';
              executeCombo();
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
            backgroundColor: const Color(0xFF0B0C10).withValues(alpha: 0.95),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: BorderSide(color: accentColor.withValues(alpha: 0.25), width: 2),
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
                        color: Colors.greenAccent.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check_circle_outline_rounded, color: Colors.greenAccent, size: 56),
                    )
                  else if (step == 'failed')
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: FlowTheme.errorRed.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.error_outline_rounded, color: FlowTheme.errorRed, size: 56),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.amberAccent.withValues(alpha: 0.1),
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
                  
                  // Console de Logs
                  Container(
                    width: double.maxFinite,
                    height: 120,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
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
                    TextButton(
                      onPressed: () => Navigator.pop(dialogCtx),
                      child: const Text('Fechar', style: TextStyle(color: FlowTheme.textSecondary, fontWeight: FontWeight.bold)),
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

  Future<void> _sendEconomyCombo(TrackerModel tracker) async {
    if (tracker.status != 'online') {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF0B0C10).withValues(alpha: 0.95),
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
          content: const Text(
            'O veículo está offline. Para ativar o combo de economia, por favor envie os comandos individualmente usando o botão "Via SMS" de cada função.',
            style: TextStyle(color: FlowTheme.textSecondary, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Entendido', style: TextStyle(color: Color(0xFF00F0FF), fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
      return;
    }

    final choice = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0B0C10).withValues(alpha: 0.95),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: Colors.white10, width: 1.5),
        ),
        title: const Row(
          children: [
            Icon(Icons.savings_outlined, color: Color(0xFF00F0FF)),
            SizedBox(width: 10),
            Text('Ativar Combo Economia', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text(
          'Deseja enviar a sequência de comandos para otimização de dados via GPRS?\n\n'
          '1. Modo Eco (GPS a cada 30s)\n'
          '2. Repouso Estático (10 min parado)\n'
          '3. Modo Sleep (Desliga parado)',
          style: TextStyle(color: FlowTheme.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary, fontWeight: FontWeight.bold)),
          ),
          TouchScaleEffect(
            onTap: () => Navigator.pop(ctx, true),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF00F0FF),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00F0FF).withValues(alpha: 0.25),
                    blurRadius: 8,
                  )
                ]
              ),
              child: const Text(
                'Enviar Combo GPRS',
                style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );

    if (choice != true) return;

    setState(() => _isSending = true);
    try {
      await _showGprsComboProgressDialog(tracker, [
        { 'type': 'interval_eco', 'label': 'Modo Eco (30s)' },
        { 'type': 'static_interval', 'label': 'Repouso Estático' },
        { 'type': 'sleep_on', 'label': 'Modo Sleep' },
      ]);
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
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
          backgroundColor: const Color(0xFF0B0C10).withValues(alpha: 0.95),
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
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.3)),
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
                          color: FlowTheme.errorRed.withValues(alpha: 0.25),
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
          backgroundColor: const Color(0xFF0B0C10).withValues(alpha: 0.95),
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
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.3)),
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
                          color: (type == 'block_engine' ? FlowTheme.errorRed : const Color(0xFF00F0FF)).withValues(alpha: 0.25),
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

    final resolvedPayload = payload ?? _getPayloadForTracker(tracker, type);
    
    // Map custom frontend action types to valid database CommandType enum values
    String dbType = type;
    if (type == 'interval_eco' || type == 'interval_eco' || type == 'interval_normal' || type == 'interval_fast') {
      dbType = 'set_interval';
    } else if (type == 'sleep_on' || type == 'sleep_off' || type == 'static_interval') {
      dbType = 'custom';
    }

    final Map<String, dynamic> args = {
      'trackerId': tracker.id,
      'commandType': dbType,
      'notes': 'Enviado via App Cliente',
      'payload': resolvedPayload,
    };

    setState(() => _isSending = true);
    try {
      await _showGprsProgressDialog(tracker, type, label, args);
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Widget _buildVehicleSelectorHorizontal(List<TrackerModel> trackers) {
    if (trackers.length <= 1) return const SizedBox.shrink();

    return Container(
      height: 44,
      margin: const EdgeInsets.only(top: kToolbarHeight + 36, bottom: 8),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: trackers.length,
        itemBuilder: (context, index) {
          final tracker = trackers[index];
          final isSelected = index == _currentPage;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TouchScaleEffect(
              onTap: () {
                _pageController.animateToPage(
                  index,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                );
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF00F0FF).withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.02),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected ? const Color(0xFF00F0FF).withValues(alpha: 0.45) : Colors.white.withValues(alpha: 0.06),
                    width: 1.5,
                  ),
                  boxShadow: isSelected ? [
                    BoxShadow(
                      color: const Color(0xFF00F0FF).withValues(alpha: 0.12),
                      blurRadius: 8,
                      spreadRadius: 0.5,
                    )
                  ] : null,
                ),
                child: Text(
                  tracker.plate,
                  style: TextStyle(
                    color: isSelected ? const Color(0xFF00F0FF) : Colors.white60,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trackingAsync = ref.watch(trackingStreamProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: FlowHeader(
        title: 'COMANDOS',
        icon: Icons.settings_remote,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: trackingAsync.when(
        data: (trackers) {
          final List<TrackerModel> displayTrackers;
          if (widget.initialTrackerId != null) {
            displayTrackers = trackers.where((t) => t.id == widget.initialTrackerId).toList();
          } else {
            displayTrackers = trackers;
          }

          if (displayTrackers.isEmpty) {
            return const Center(
              child: Text('Nenhum veículo disponível.', style: TextStyle(color: FlowTheme.textSecondary)),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildVehicleSelectorHorizontal(displayTrackers),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  physics: displayTrackers.length <= 1 
                      ? const NeverScrollableScrollPhysics() 
                      : const BouncingScrollPhysics(),
                  onPageChanged: (index) {
                    setState(() {
                      _currentPage = index;
                    });
                  },
                  itemCount: displayTrackers.length,
                  itemBuilder: (context, index) {
                    return SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        16, 
                        displayTrackers.length > 1 ? 8 : kToolbarHeight + 40, 
                        16, 
                        100
                      ),
                      child: _buildVehiclePanel(displayTrackers[index]),
                    );
                  },
                ),
              ),
            ],
          );
        },
        loading: () => const HolographicLoader(
          text: 'SINCRO-MÓDULO SENTINELA...',
          icon: Icons.settings_remote,
        ),
        error: (e, _) => const Center(child: Text('Erro ao carregar veículos', style: TextStyle(color: Colors.white))),
      ),
    );
  }

  IconData _getVehicleIcon(String brand, String model) {
    final combined = '$brand $model'.toLowerCase();
    if (combined.contains('moto') || 
        combined.contains('cg') || 
        combined.contains('broz') || 
        combined.contains('biz') || 
        combined.contains('pop') || 
        combined.contains('yamaha') || 
        combined.contains('honda') || 
        combined.contains('factor') || 
        combined.contains('fazer') ||
        combined.contains('titan') ||
        combined.contains('cb')) {
      return Icons.motorcycle_rounded;
    }
    if (combined.contains('caminhao') || combined.contains('caminhão') || combined.contains('scania') || combined.contains('volvo') || combined.contains('truck')) {
      return Icons.local_shipping_rounded;
    }
    return Icons.directions_car_rounded;
  }

  Widget _buildTelemetryMiniBadge({required IconData icon, required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 9, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryHUD(TrackerModel tracker) {
    final isIgnitionOn = tracker.ignition;
    final isOnline = tracker.status == 'online';
    final speed = tracker.speed;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isIgnitionOn ? const Color(0xFF00F0FF).withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.05),
          width: 1.5,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Status do Motor
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'STATUS DO MOTOR',
                style: TextStyle(color: Colors.white30, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 1),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isIgnitionOn ? Colors.greenAccent : Colors.white24,
                      boxShadow: isIgnitionOn ? [
                        BoxShadow(
                          color: Colors.greenAccent.withValues(alpha: 0.5),
                          blurRadius: 6,
                          spreadRadius: 1,
                        )
                      ] : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isIgnitionOn ? 'LIGADO' : 'DESLIGADO',
                    style: TextStyle(
                      color: isIgnitionOn ? Colors.greenAccent : Colors.white54,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Velocidade Digital
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                'VELOCIDADE ATUAL',
                style: TextStyle(color: Colors.white30, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 1),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    isOnline && isIgnitionOn ? '${speed.toInt()}' : '0',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      color: isOnline && isIgnitionOn ? const Color(0xFF00F0FF) : Colors.white24,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    'km/h',
                    style: TextStyle(
                      color: isOnline && isIgnitionOn ? const Color(0xFF00F0FF).withValues(alpha: 0.7) : Colors.white24,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCentralBlockButton(TrackerModel tracker) {
    final isBlocked = tracker.isBlocked;
    final accentColor = isBlocked ? Colors.greenAccent : const Color(0xFFFF4C4C);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 24),
      alignment: Alignment.center,
      child: Column(
        children: [
          TouchScaleEffect(
            onTap: () {
              if (isBlocked) {
                _sendCommand(tracker, type: 'unblock_engine', label: 'Desbloqueio do Motor');
              } else {
                _sendCommand(tracker, type: 'block_engine', label: 'Bloqueio do Motor');
              }
            },
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Anel Externo Neon Glow
                Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.12),
                      width: 6,
                    ),
                  ),
                ),
                // Anel Intermediário
                Container(
                  width: 98,
                  height: 98,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.3),
                      width: 1.5,
                    ),
                  ),
                ),
                // Botão Interno Preenchido
                Container(
                  width: 86,
                  height: 86,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        accentColor.withValues(alpha: 0.25),
                        accentColor.withValues(alpha: 0.08),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.2),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.7),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    isBlocked ? Icons.lock_open_rounded : Icons.power_settings_new_rounded,
                    color: accentColor,
                    size: 40,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isBlocked ? 'DESBLOQUEAR VEÍCULO' : 'BLOQUEAR VEÍCULO',
            style: TextStyle(
              color: accentColor,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isBlocked 
                ? 'O motor está bloqueado de ligar.' 
                : 'Toque para bloquear o veículo em emergência.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white30,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtherFunctionsPanel(TrackerModel tracker) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Seção de Otimização de Dados
          const Text(
            'OTIMIZAÇÃO DE DADOS (FRANQUIA 20 MB)', 
            style: TextStyle(color: Color(0xFF00F0FF), fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.5),
          ),
          const SizedBox(height: 12),
          TouchScaleEffect(
            onTap: () => _sendEconomyCombo(tracker),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF00F0FF).withValues(alpha: 0.15),
                    const Color(0xFF9D4EDD).withValues(alpha: 0.15),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: const Color(0xFF00F0FF).withValues(alpha: 0.35),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00F0FF).withValues(alpha: 0.08),
                    blurRadius: 12,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.flash_on_rounded, color: Color(0xFF00F0FF), size: 22),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ATIVAR COMBO ULTRA ECONOMIA',
                          style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Aplica Modo Eco + Estático + Sleep em 1 clique',
                          style: TextStyle(color: Colors.white60, fontSize: 9, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
                ],
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _buildModeButton(
                  label: 'MODO ECO (RECOMENDADO)',
                  sublabel: 'GPS a cada 30s',
                  icon: Icons.data_saver_on_rounded,
                  color: const Color(0xFF00F0FF),
                  onTap: () => _sendCommand(tracker, type: 'interval_eco', label: 'Modo Econômico (30s)'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildModeButton(
                  label: 'MODO NORMAL',
                  sublabel: 'GPS a cada 60s',
                  icon: Icons.eco_rounded,
                  color: Colors.greenAccent,
                  onTap: () => _sendCommand(tracker, type: 'interval_normal', label: 'Modo Normal (60s)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildModeButton(
                  label: 'PERSEGUIÇÃO (RÁPIDO)',
                  sublabel: 'GPS a cada 10s',
                  icon: Icons.bolt_rounded,
                  color: Colors.amber,
                  onTap: () => _sendCommand(tracker, type: 'interval_fast', label: 'Modo Perseguição (10s)'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildModeButton(
                  label: 'INTERVALO ESTÁTICO',
                  sublabel: 'GPS 10m se parado',
                  icon: Icons.timer_outlined,
                  color: Colors.orangeAccent,
                  onTap: () => _sendCommand(tracker, type: 'static_interval', label: 'Repouso Estático (10m)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildModeButton(
                  label: 'MODO SLEEP (VIBRAÇÃO)',
                  sublabel: 'Desliga GPRS parado',
                  icon: Icons.bedtime_rounded,
                  color: const Color(0xFF9D4EDD),
                  onTap: () => _sendCommand(tracker, type: 'sleep_on', label: 'Ativar Modo Sleep'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildModeButton(
                  label: 'DESATIVAR ECONOMIAS',
                  sublabel: 'GPRS contínuo',
                  icon: Icons.settings_rounded,
                  color: Colors.white24,
                  onTap: () => _sendCommand(tracker, type: 'sleep_off', label: 'Desativar Economias (Sleep Off)'),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Seção de Alarmes e Sensores
          const Text(
            'ALARMES E SENSORES', 
            style: TextStyle(color: Colors.white30, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.5),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildModeButton(
                  label: 'ALARME VIBRAÇÃO',
                  sublabel: 'Ativar Alerta',
                  icon: Icons.notifications_active_outlined,
                  color: const Color(0xFF9D4EDD),
                  onTap: () => _sendCommand(tracker, type: 'custom', payload: 'VIBALM,ON#', label: 'Ativar Alarme de Vibração'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildModeButton(
                  label: 'DESATIVAR ALARME',
                  sublabel: 'Silenciar sensor',
                  icon: Icons.notifications_off_outlined,
                  color: Colors.white24,
                  onTap: () => _sendCommand(tracker, type: 'custom', payload: 'VIBALM,OFF#', label: 'Desativar Alarme de Vibração'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModeButton({required String label, required String sublabel, required IconData icon, required Color color, required VoidCallback onTap}) {
    return TouchScaleEffect(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 16),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label, 
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    sublabel, 
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 8),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVehiclePanel(TrackerModel tracker) {
    final vehicleIcon = _getVehicleIcon(tracker.brand, tracker.vehicleModel);

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0B0C10).withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // HEADER: Veículo e Status
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: tracker.ignition ? const Color(0xFF00F0FF).withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: tracker.ignition ? const Color(0xFF00F0FF).withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.05),
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          vehicleIcon,
                          color: tracker.ignition ? const Color(0xFF00F0FF) : FlowTheme.textSecondary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tracker.plate, 
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1.5),
                            ),
                            Text(
                              '${tracker.brand} ${tracker.vehicleModel}'.toUpperCase(), 
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 10, fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            // Mini Chips de Telemetria (Bateria, Sinal GSM)
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (tracker.batteryLevel != null)
                                  _buildTelemetryMiniBadge(
                                    icon: Icons.battery_charging_full_rounded,
                                    text: '${tracker.batteryLevel}%',
                                    color: tracker.batteryLevel! > 20 ? Colors.greenAccent : Colors.redAccent,
                                  ),
                                if (tracker.signalStrength != null)
                                  _buildTelemetryMiniBadge(
                                    icon: Icons.signal_cellular_alt_rounded,
                                    text: '${tracker.signalStrength}/5',
                                    color: tracker.signalStrength! >= 4 ? const Color(0xFF00F0FF) : (tracker.signalStrength! >= 2 ? Colors.orangeAccent : Colors.redAccent),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _buildStatusBadge(tracker.status),
                          if (tracker.isBlocked) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: FlowTheme.errorRed.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: FlowTheme.errorRed.withValues(alpha: 0.4)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.lock_rounded, size: 10, color: FlowTheme.errorRed),
                                  SizedBox(width: 4),
                                  Text(
                                    'BLOQUEADO',
                                    style: TextStyle(color: FlowTheme.errorRed, fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1, color: Colors.white10),

                // Telemetria HUD (Ignição e Velocidade)
                const SizedBox(height: 12),
                _buildTelemetryHUD(tracker),

                // SEÇÃO 1: SEGURANÇA (BLOQUEIO CENTRAL DE BOTÃO REDONDO)
                _buildCentralBlockButton(tracker),

                const Divider(height: 1, color: Colors.white10),

                // SEÇÃO 3: MODOS E ALARMES (OUTRAS FUNÇÕES)
                _buildOtherFunctionsPanel(tracker),
                
                if (_isSending)
                  const ClipRRect(
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                    child: LinearProgressIndicator(
                      backgroundColor: Colors.transparent,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                      minHeight: 4,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final isOnline = status == 'online';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isOnline ? const Color(0xFF00F0FF).withValues(alpha: 0.08) : Colors.red.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isOnline ? const Color(0xFF00F0FF).withValues(alpha: 0.35) : Colors.red.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusPulseLed(
            color: isOnline ? const Color(0xFF00F0FF) : const Color(0xFFFF4C4C),
            size: 8,
          ),
          const SizedBox(width: 6),
          Text(
            isOnline ? 'ONLINE' : 'OFFLINE',
            style: TextStyle(color: isOnline ? const Color(0xFF00F0FF) : Colors.red, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }
}

class SmsTemplate {
  final String label;
  final String blockCommand;
  final String unblockCommand;
  final String statusCommand;
  final String resetCommand;
  final String configCommand;
  final String apnCommand;
  final String sleepOnCommand;
  final String sleepOffCommand;
  final String staticCommand;
  final String intervalNormalCommand;
  final String intervalEcoCommand;
  final String intervalFastCommand;

  const SmsTemplate({
    required this.label,
    required this.blockCommand,
    required this.unblockCommand,
    required this.statusCommand,
    required this.resetCommand,
    required this.configCommand,
    required this.apnCommand,
    required this.sleepOnCommand,
    required this.sleepOffCommand,
    required this.staticCommand,
    required this.intervalNormalCommand,
    required this.intervalEcoCommand,
    required this.intervalFastCommand,
  });
}

const List<SmsTemplate> smsTemplates = [
  SmsTemplate(
    label: 'J16 / GT06 / Concox (Padrão)',
    blockCommand: 'RELAY,1#',
    unblockCommand: 'RELAY,0#',
    statusCommand: 'STATUS#',
    resetCommand: 'REBOOT#',
    configCommand: 'SERVER,0,167.172.136.42,5000,0#',
    apnCommand: 'APN,ss.vivo.com.br,vivo,vivo#',
    sleepOnCommand: 'SLEEP,ON#',
    sleepOffCommand: 'SLEEP,OFF#',
    staticCommand: 'STATIC,600#',
    intervalNormalCommand: 'TIMER,60#',
    intervalEcoCommand: 'TIMER,30#',
    intervalFastCommand: 'TIMER,10#',
  ),
  SmsTemplate(
    label: 'Coban / GPS103 / TK303 (Moderna)',
    blockCommand: '#stopoil#123456#',
    unblockCommand: '#supplyoil#123456#',
    statusCommand: 'status123456',
    resetCommand: 'reset123456',
    configCommand: 'adminip123456 fgaos.com.br 5001',
    apnCommand: 'apn123456 ss.vivo.com.br vivo vivo',
    sleepOnCommand: 'sleep123456 on',
    sleepOffCommand: 'sleep123456 off',
    staticCommand: 'less gprs123456 on',
    intervalNormalCommand: 'fix060s000n123456',
    intervalEcoCommand: 'fix030s000n123456',
    intervalFastCommand: 'fix010s000n123456',
  ),
  SmsTemplate(
    label: 'Coban / TK103 (Antiga)',
    blockCommand: 'stop123456',
    unblockCommand: 'resume123456',
    statusCommand: 'check123456',
    resetCommand: 'reset123456',
    configCommand: 'adminip123456 fgaos.com.br 5001',
    apnCommand: 'apn123456 ss.vivo.com.br vivo vivo',
    sleepOnCommand: 'sleep123456 on',
    sleepOffCommand: 'sleep123456 off',
    staticCommand: 'less gprs123456 on',
    intervalNormalCommand: 'fix060s000n123456',
    intervalEcoCommand: 'fix030s000n123456',
    intervalFastCommand: 'fix010s000n123456',
  ),
];

// ─────────────────────────────────────────────────────────────────────────────
// Radar de Varredura Animado (CustomPainter + Controller)
// ─────────────────────────────────────────────────────────────────────────────
class RadarProgressIndicator extends StatefulWidget {
  final Color color;
  final double size;
  const RadarProgressIndicator({super.key, this.color = const Color(0xFF00F0FF), this.size = 90});

  @override
  State<RadarProgressIndicator> createState() => _RadarProgressIndicatorState();
}

class _RadarProgressIndicatorState extends State<RadarProgressIndicator> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          size: Size(widget.size, widget.size),
          painter: RadarPainter(
            angle: _controller.value * 2 * math.pi,
            color: widget.color,
          ),
        );
      },
    );
  }
}

class RadarPainter extends CustomPainter {
  final double angle;
  final Color color;

  RadarPainter({required this.angle, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Círculos concêntricos com traço fino
    final circlePaint = Paint()
      ..color = color.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(center, radius, circlePaint);
    canvas.drawCircle(center, radius * 0.66, circlePaint);
    canvas.drawCircle(center, radius * 0.33, circlePaint);

    // Eixos do radar
    canvas.drawLine(Offset(center.dx - radius, center.dy), Offset(center.dx + radius, center.dy), circlePaint);
    canvas.drawLine(Offset(center.dx, center.dy - radius), Offset(center.dx, center.dy + radius), circlePaint);

    // Fatia do gradiente do radar (varredura)
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        center: Alignment.center,
        colors: [
          color.withValues(alpha: 0.0),
          color.withValues(alpha: 0.25),
          color.withValues(alpha: 0.7),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.4, 0.95, 1.0],
        transform: GradientRotation(angle - 0.5),
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius, sweepPaint);

    // Detecção estática de alvos fictícios para ambientação
    final blipPaint = Paint()
      ..style = PaintingStyle.fill;

    // Alvo 1
    blipPaint.color = color.withValues(alpha: 0.65);
    canvas.drawCircle(center + Offset(radius * 0.45, -radius * 0.35), 2.5, blipPaint);

    // Alvo 2
    blipPaint.color = color.withValues(alpha: 0.4);
    canvas.drawCircle(center + Offset(-radius * 0.5, radius * 0.25), 3.0, blipPaint);
  }

  @override
  bool shouldRepaint(covariant RadarPainter oldDelegate) {
    return oldDelegate.angle != angle || oldDelegate.color != color;
  }
}


