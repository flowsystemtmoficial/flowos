import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'package:url_launcher/url_launcher.dart';
import 'guardian_commands_screen.dart' show smsTemplates, SmsTemplate, RadarProgressIndicator;

class GuardianTrackerDetailsScreen extends ConsumerStatefulWidget {
  final String trackerId;
  final Map<String, dynamic>? initialTrackerData;

  const GuardianTrackerDetailsScreen({
    super.key,
    required this.trackerId,
    this.initialTrackerData,
  });

  @override
  ConsumerState<GuardianTrackerDetailsScreen> createState() => _GuardianTrackerDetailsScreenState();
}

class _GuardianTrackerDetailsScreenState extends ConsumerState<GuardianTrackerDetailsScreen> {
  Map<String, dynamic>? _tracker;
  List<dynamic> _clients = [];
  bool _isLoadingTracker = true;
  String? _trackerError;

  StreamSubscription? _trackersSubscription;
  StreamSubscription? _clientsSubscription;

  // Controllers para vinculação de veículo
  final _plateController = TextEditingController();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _yearController = TextEditingController();
  final _linkFormKey = GlobalKey<FormState>();
  String? _selectedClientId;

  bool _isSavingLink = false;
  bool _isUnlinking = false;
  bool _isDeleting = false;
  bool _isSending = false;
  bool _isLoadingClientVehicle = false;
  Map<String, dynamic>? _existingClientVehicle;

  @override
  void initState() {
    super.initState();
    if (widget.initialTrackerData != null) {
      _tracker = widget.initialTrackerData;
      _isLoadingTracker = false;
    }
    _setupStreams();
  }

  @override
  void dispose() {
    _trackersSubscription?.cancel();
    _clientsSubscription?.cancel();
    _plateController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  void _setupStreams() {
    final convex = ref.read(convexClientProvider);

    // Monitora lista de rastreadores para manter dados reativos
    _trackersSubscription = convex.watchQuery('gt_trackers:list', {}).listen(
      (result) {
        if (mounted) {
          final list = result as List<dynamic>;
          final found = list.firstWhere(
            (t) => t['_id'] == widget.trackerId || t['id'] == widget.trackerId,
            orElse: () => null,
          );
          setState(() {
            _tracker = found;
            _isLoadingTracker = false;
            _trackerError = null;
          });

          // Se o tracker foi deletado do banco enquanto o usuário olhava os detalhes
          if (found == null && !_isDeleting) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Este rastreador não existe mais.')),
            );
            context.pop();
          }
        }
      },
      onError: (e) {
        if (mounted) {
          setState(() {
            _trackerError = e.toString();
            _isLoadingTracker = false;
          });
        }
      },
    );

    // Carrega clientes para o dropdown de vinculação
    _clientsSubscription = convex.watchQuery('gt_clients:list', {}).listen(
      (result) {
        if (mounted) {
          setState(() {
            _clients = result as List<dynamic>;
          });
        }
      },
    );
  }

  Future<void> _loadClientVehicle(String clientId) async {
    setState(() => _isLoadingClientVehicle = true);
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_vehicles:list', {'clientId': clientId});
      final vehicles = result as List<dynamic>;
      if (vehicles.isNotEmpty && mounted) {
        final vehicle = vehicles.first as Map<String, dynamic>;
        setState(() {
          _existingClientVehicle = vehicle;
          _plateController.text = vehicle['plate']?.toString() ?? '';
          _brandController.text = vehicle['brand']?.toString() ?? '';
          _modelController.text = vehicle['model']?.toString() ?? '';
          _yearController.text = (vehicle['year'] ?? '').toString();
        });
      }
    } catch (e) {
      // Silencioso — cliente pode não ter veículo ainda
    } finally {
      if (mounted) setState(() => _isLoadingClientVehicle = false);
    }
  }

  Future<void> _linkVehicle() async {
    if (!_linkFormKey.currentState!.validate() || _selectedClientId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione um cliente e preencha todos os campos do veículo.')),
      );
      return;
    }

    setState(() => _isSavingLink = true);
    try {
      final convex = ref.read(convexClientProvider);

      // Se o cliente já tem veículo cadastrado, apenas vincula o rastreador a ele
      if (_existingClientVehicle != null) {
        final vehicleId = _existingClientVehicle!['_id'] ?? _existingClientVehicle!['id'];
        await convex.mutation('gt_vehicles:updateByClient', {
          'id': vehicleId,
          'plate': _plateController.text.trim().toUpperCase(),
          'brand': _brandController.text.trim(),
          'model': _modelController.text.trim(),
          'year': int.tryParse(_yearController.text.trim()) ?? DateTime.now().year,
          'color': _existingClientVehicle!['color'] ?? '',
          'imageUrl': _existingClientVehicle!['imageUrl'],
        });
        // Vincula o tracker ao veículo existente
        await convex.mutation('gt_trackers:linkVehicle', {
          'id': widget.trackerId,
          'vehicleId': vehicleId,
        });
      } else {
        await convex.mutation('gt_vehicles:create', {
          'plate': _plateController.text.trim().toUpperCase(),
          'brand': _brandController.text.trim(),
          'model': _modelController.text.trim(),
          'year': int.tryParse(_yearController.text.trim()) ?? DateTime.now().year,
          'vehicleType': 'motorcycle',
          'clientId': _selectedClientId,
          'trackerId': widget.trackerId,
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Veículo vinculado com sucesso!'), backgroundColor: Colors.green),
        );
        // Limpar campos
        _plateController.clear();
        _brandController.clear();
        _modelController.clear();
        _yearController.clear();
        _selectedClientId = null;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao vincular veículo: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingLink = false);
      }
    }
  }

  Future<void> _unlinkVehicle() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Desvincular Veículo', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Tem certeza que deseja desvincular o veículo atual deste rastreador?\n\nO equipamento voltará a ficar disponível em estoque.',
          style: TextStyle(color: Color(0xFFC5C6C7)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Color(0xFFC5C6C7))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Desvincular', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isUnlinking = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_trackers:unlinkVehicle', {'id': widget.trackerId});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Veículo desvinculado com sucesso.'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao desvincular: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUnlinking = false);
      }
    }
  }

  void _showEditVehicleDialog(Map<dynamic, dynamic> vehicle) {
    const accentColor = Color(0xFF00E5FF);
    final editFormKey = GlobalKey<FormState>();
    final plateController = TextEditingController(text: vehicle['plate']?.toString() ?? '');
    final brandController = TextEditingController(text: vehicle['brand']?.toString() ?? '');
    final modelController = TextEditingController(text: vehicle['model']?.toString() ?? '');
    final yearController = TextEditingController(text: (vehicle['year'] ?? DateTime.now().year).toString());
    final colorController = TextEditingController(text: vehicle['color']?.toString() ?? '');
    String? currentVehicleImageUrl = vehicle['imageUrl'] as String?;
    
    bool isSavingEdit = false;
    bool isUploadingEditImage = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E1E26),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Editar Informações do Veículo', style: TextStyle(color: Colors.white)),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Form(
                    key: editFormKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Image Upload / Preview section
                        Center(
                          child: Stack(
                            children: [
                              Container(
                                width: 100,
                                height: 100,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.02),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: accentColor.withOpacity(0.3),
                                    width: 1.5,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: isUploadingEditImage
                                      ? const Center(
                                          child: CircularProgressIndicator(color: accentColor),
                                        )
                                      : currentVehicleImageUrl != null && currentVehicleImageUrl!.isNotEmpty
                                          ? Image.network(
                                              normalizeUrl(currentVehicleImageUrl!),
                                              fit: BoxFit.contain,
                                              errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image, color: FlowTheme.textSecondary),
                                            )
                                          : const Center(
                                              child: Icon(Icons.motorcycle_rounded, color: FlowTheme.textSecondary, size: 36),
                                            ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Material(
                                  color: accentColor,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    onTap: isUploadingEditImage
                                        ? null
                                        : () async {
                                            setDialogState(() {
                                              isUploadingEditImage = true;
                                            });
                                            try {
                                              final picker = ImagePicker();
                                              final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                                              if (image == null) {
                                                setDialogState(() {
                                                  isUploadingEditImage = false;
                                                });
                                                return;
                                              }
                                              final bytes = await image.readAsBytes();
                                              final prefs = await SharedPreferences.getInstance();
                                              final token = prefs.getString('auth_jwt_token') ?? '';
                                              final authService = ref.read(authServiceProvider);
                                              final uploadedUrl = await authService.uploadFile(
                                                token: token,
                                                fileBytes: bytes,
                                                filename: image.name,
                                              );
                                              setDialogState(() {
                                                currentVehicleImageUrl = uploadedUrl;
                                                isUploadingEditImage = false;
                                              });
                                            } catch (e) {
                                              setDialogState(() {
                                                isUploadingEditImage = false;
                                              });
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(content: Text('Erro ao carregar imagem: $e'), backgroundColor: Colors.redAccent),
                                                );
                                              }
                                            }
                                          },
                                    customBorder: const CircleBorder(),
                                    child: const Padding(
                                      padding: EdgeInsets.all(6.0),
                                      child: Icon(Icons.camera_alt_rounded, size: 16, color: Colors.black),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        
                        // Plate Field
                        TextFormField(
                          controller: plateController,
                          style: const TextStyle(color: Colors.white),
                          textCapitalization: TextCapitalization.characters,
                          decoration: _getDialogInputDecoration('Placa', Icons.pin),
                          validator: (value) => value == null || value.trim().isEmpty ? 'Insira a placa' : null,
                        ),
                        const SizedBox(height: 12),
                        
                        // Brand Field
                        TextFormField(
                          controller: brandController,
                          style: const TextStyle(color: Colors.white),
                          decoration: _getDialogInputDecoration('Marca', Icons.branding_watermark_rounded),
                          validator: (value) => value == null || value.trim().isEmpty ? 'Insira a marca' : null,
                        ),
                        const SizedBox(height: 12),
                        
                        // Model Field
                        TextFormField(
                          controller: modelController,
                          style: const TextStyle(color: Colors.white),
                          decoration: _getDialogInputDecoration('Modelo', Icons.motorcycle_rounded),
                          validator: (value) => value == null || value.trim().isEmpty ? 'Insira o modelo' : null,
                        ),
                        const SizedBox(height: 12),
                        
                        // Year Field
                        TextFormField(
                          controller: yearController,
                          style: const TextStyle(color: Colors.white),
                          keyboardType: TextInputType.number,
                          decoration: _getDialogInputDecoration('Ano de Fabricação', Icons.calendar_today_rounded),
                          validator: (value) => value == null || int.tryParse(value) == null ? 'Insira um ano válido' : null,
                        ),
                        const SizedBox(height: 12),
                        
                        // Color Field
                        TextFormField(
                          controller: colorController,
                          style: const TextStyle(color: Colors.white),
                          decoration: _getDialogInputDecoration('Cor', Icons.palette_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSavingEdit ? null : () => Navigator.pop(context),
                  child: const Text('Cancelar', style: TextStyle(color: Color(0xFFC5C6C7))),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: accentColor),
                  onPressed: isSavingEdit || isUploadingEditImage
                      ? null
                      : () async {
                          if (!editFormKey.currentState!.validate()) return;
                          
                          setDialogState(() {
                            isSavingEdit = true;
                          });
                          
                          try {
                            final convex = ref.read(convexClientProvider);
                            await convex.mutation('gt_vehicles:updateByClient', {
                              'id': vehicle['_id'] ?? vehicle['id'],
                              'plate': plateController.text.trim().toUpperCase(),
                              'brand': brandController.text.trim(),
                              'model': modelController.text.trim(),
                              'year': int.parse(yearController.text.trim()),
                              'color': colorController.text.trim(),
                              'imageUrl': currentVehicleImageUrl,
                            });
                            
                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Veículo atualizado com sucesso!'), backgroundColor: Colors.green),
                              );
                            }
                          } catch (e) {
                            setDialogState(() {
                              isSavingEdit = false;
                            });
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Erro ao atualizar veículo: $e'), backgroundColor: Colors.redAccent),
                              );
                            }
                          }
                        },
                  child: isSavingEdit
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                      : const Text('Salvar', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  InputDecoration _getDialogInputDecoration(String label, IconData icon) {
    const accentColor = Color(0xFF00E5FF);
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: FlowTheme.textSecondary, fontSize: 13),
      prefixIcon: Icon(icon, color: FlowTheme.textSecondary, size: 18),
      filled: true,
      fillColor: Colors.white.withOpacity(0.03),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: accentColor, width: 1.0),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.0),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }

  Future<void> _deleteTracker() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Excluir Equipamento', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text(
          'Tem certeza que deseja excluir permanentemente este rastreador do sistema?\n\nEsta ação não poderá ser desfeita.',
          style: TextStyle(color: Color(0xFFC5C6C7)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Color(0xFFC5C6C7))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar Exclusão', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isDeleting = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_trackers:remove', {'id': widget.trackerId});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rastreador excluído com sucesso.'), backgroundColor: Colors.green),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color accentColor = Color(0xFF00E5FF);
    const Color surfaceColor = Color(0xFF16161C);

    if (_isLoadingTracker && _tracker == null) {
      return const FlowBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(child: CircularProgressIndicator(color: accentColor)),
        ),
      );
    }

    if (_trackerError != null && _tracker == null) {
      return FlowBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: FlowHeader(
            title: 'ERRO',
            icon: Icons.error_outline,
            automaticallyImplyLeading: true,
          ),
          body: Center(
            child: Text(
              'Erro ao carregar detalhes:\n$_trackerError',
              style: const TextStyle(color: Colors.redAccent),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final tracker = _tracker!;
    final vehicle = tracker['vehicle'];
    final hasVehicle = vehicle != null;
    final status = tracker['status'] ?? 'inactive';

    Color statusColor;
    String statusText;
    if (hasVehicle || status == 'online') {
      statusColor = const Color(0xFF10B981); // Verde Esmeralda
      statusText = 'Ativo / Monitorando';
    } else if (status == 'offline' || status == 'no_signal') {
      statusColor = Colors.redAccent;
      statusText = 'Desconectado / Sem Sinal';
    } else {
      statusColor = Colors.orange;
      statusText = 'Em Estoque / Inativo';
    }

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'DETALHES DO RASTREADOR',
          icon: Icons.shield,
          automaticallyImplyLeading: true,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
          actions: [
            // Botão Comandos
            IconButton(
              icon: const Icon(Icons.settings_remote, color: accentColor),
              tooltip: 'Enviar Comandos',
              onPressed: () {
                context.pushNamed('tracker_commands', queryParameters: {'trackerId': tracker['_id'].toString()});
              },
            ),
            // Botão Editar
            IconButton(
              icon: const Icon(Icons.edit, color: Colors.white70),
              tooltip: 'Editar Rastreador',
              onPressed: () {
                context.pushNamed(
                  'admin_tracker_edit',
                  pathParameters: {'id': tracker['_id'].toString()},
                  extra: Map<String, dynamic>.from(tracker),
                );
              },
            ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // CARD 1: Detalhes do Hardware (Rastreador)
                _buildSectionTitle('Equipamento (Hardware)'),
                const SizedBox(height: 12),
                _buildGlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 16,
                        runSpacing: 12,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'IMEI DO DISPOSITIVO',
                                style: GoogleFonts.inter(
                                  color: Colors.white54,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${tracker['imei']}',
                                    style: GoogleFonts.shareTechMono(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.copy, size: 16, color: accentColor),
                                    constraints: const BoxConstraints(),
                                    padding: EdgeInsets.zero,
                                    tooltip: 'Copiar IMEI',
                                    onPressed: () {
                                      Clipboard.setData(ClipboardData(text: tracker['imei'].toString()));
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('IMEI copiado para área de transferência.')),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                          // Status Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _PulseIndicator(color: statusColor),
                                const SizedBox(width: 8),
                                Text(
                                  statusText,
                                  style: GoogleFonts.inter(
                                    color: statusColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16.0),
                        child: Divider(color: Colors.white12, height: 1),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: _buildInfoColumn(
                              label: 'NÚMERO DO SIM CARD',
                              value: tracker['simCard'] ?? 'Não informado',
                              icon: Icons.sim_card_rounded,
                            ),
                          ),
                          Expanded(
                            child: _buildInfoColumn(
                              label: 'MODELO DO DEVICE',
                              value: tracker['model'] ?? 'Genérico',
                              icon: Icons.device_hub_rounded,
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16.0),
                        child: Divider(color: Colors.white12, height: 1),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  _showSmsDialog(tracker, 'config_server', 'Configurar Servidor');
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accentColor,
                                  foregroundColor: Colors.black,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  elevation: 2,
                                  padding: EdgeInsets.zero,
                                ),
                                icon: const Icon(Icons.dns_rounded, size: 16, color: Colors.black),
                                label: Text(
                                  'Configurar Servidor',
                                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 11),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  _showSmsDialog(tracker, 'config_apn', 'Configurar APN');
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF00FF88),
                                  foregroundColor: Colors.black,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  elevation: 2,
                                  padding: EdgeInsets.zero,
                                ),
                                icon: const Icon(Icons.settings_input_antenna_rounded, size: 16, color: Colors.black),
                                label: Text(
                                  'Configurar APN',
                                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 11),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16.0),
                        child: Divider(color: Colors.white12, height: 1),
                      ),
                      // ── Ciclo de Vida do Rastreador ──────────────────────
                      Text(
                        'STATUS DO EQUIPAMENTO',
                        style: GoogleFonts.inter(
                          color: Colors.white54,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _LifecycleSelector(
                        trackerId: tracker['_id'].toString(),
                        currentStatus: tracker['lifecycleStatus']?.toString() ?? tracker['lifecycle_status']?.toString() ?? 'instalado',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // CARD 2: Veículo Conectado e Cliente
                if (hasVehicle) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildSectionTitle('Veículo Vinculado'),
                      TextButton.icon(
                        onPressed: () => _showEditVehicleDialog(vehicle),
                        icon: const Icon(Icons.edit_rounded, size: 16, color: accentColor),
                        label: Text(
                          'Editar Veículo',
                          style: GoogleFonts.inter(
                            color: accentColor,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildGlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            // Placa Mercosul Estilizada
                            _buildMercosulPlate(vehicle['plate'] ?? 'SEM PLACA'),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${vehicle['brand'] ?? ''} ${vehicle['model'] ?? ''}'.toUpperCase(),
                                    style: GoogleFonts.inter(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Ano de Fabricação: ${vehicle['year'] ?? 'N/A'}',
                                    style: GoogleFonts.inter(
                                      color: Colors.white60,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (vehicle['client'] != null) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20.0),
                            child: Divider(color: Colors.white12, height: 1),
                          ),
                          Text(
                            'PROPRIETÁRIO / CLIENTE',
                            style: GoogleFonts.inter(
                              color: accentColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: Colors.white10,
                                radius: 20,
                                child: Text(
                                  (vehicle['client']['name'] as String? ?? 'U').substring(0, 1).toUpperCase(),
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${vehicle['client']['name'] ?? 'Cliente sem nome'}',
                                      style: GoogleFonts.inter(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'CPF/CNPJ: ${vehicle['client']['document'] ?? 'Não informado'}',
                                      style: GoogleFonts.inter(
                                        color: Colors.white60,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: _buildContactRow(Icons.email_outlined, vehicle['client']['email'] ?? 'N/A'),
                              ),
                              Expanded(
                                child: _buildContactRow(Icons.phone_android_outlined, vehicle['client']['phone'] ?? 'N/A'),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 24),
                        // Botão de desvincular
                        SizedBox(
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: _isUnlinking ? null : _unlinkVehicle,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.redAccent.withValues(alpha: 0.15),
                              foregroundColor: Colors.redAccent,
                              side: const BorderSide(color: Colors.redAccent, width: 1.0),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: _isUnlinking
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(color: Colors.redAccent, strokeWidth: 2),
                                  )
                                : const Icon(Icons.link_off, size: 18),
                            label: Text(
                              'Desvincular do Veículo',
                              style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // CARD 3: Formulário de Vinculação (Se não houver veículo)
                  _buildSectionTitle('Instalar em Veículo'),
                  const SizedBox(height: 12),
                  _buildGlassCard(
                    child: Form(
                      key: _linkFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.link, color: accentColor, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                'Equipamento disponível em estoque',
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Preencha as informações do veículo e selecione um cliente para ativar o monitoramento.',
                            style: GoogleFonts.inter(
                              color: Colors.white60,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Dropdown de Clientes
                          Text(
                            'PROPRIETÁRIO / CLIENTE',
                            style: GoogleFonts.inter(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: Colors.black26,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _selectedClientId,
                                dropdownColor: surfaceColor,
                                hint: Text('Selecione um cliente', style: GoogleFonts.inter(color: Colors.white30, fontSize: 13)),
                                isExpanded: true,
                                style: GoogleFonts.inter(color: Colors.white, fontSize: 14),
                                items: _clients.map((client) {
                                  return DropdownMenuItem<String>(
                                    value: client['_id'] as String,
                                    child: Text('${client['name']} (${client['document']})'),
                                  );
                                }).toList(),
                                 onChanged: (val) async {
                                    setState(() {
                                      _selectedClientId = val;
                                      _existingClientVehicle = null;
                                      _plateController.clear();
                                      _brandController.clear();
                                      _modelController.clear();
                                      _yearController.clear();
                                    });
                                    if (val != null) {
                                      await _loadClientVehicle(val);
                                    }
                                  },
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Loading indicator ao buscar veículo do cliente
                          if (_isLoadingClientVehicle)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 12),
                              child: Row(
                                children: [
                                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: accentColor, strokeWidth: 2)),
                                  SizedBox(width: 10),
                                  Text('Buscando veículo cadastrado...', style: TextStyle(color: Colors.white54, fontSize: 12)),
                                ],
                              ),
                            ),

                          // Banner quando veículo existente foi encontrado
                          if (_existingClientVehicle != null && !_isLoadingClientVehicle)
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: accentColor.withValues(alpha: 0.3)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.check_circle_outline, color: accentColor, size: 16),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Veículo já cadastrado encontrado. Campos pré-preenchidos.',
                                      style: GoogleFonts.inter(color: accentColor, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Placa
                          _buildFormTextField(
                            controller: _plateController,
                            label: 'Placa do Veículo',
                            hint: 'Ex: ABC1D23',
                            icon: Icons.calendar_view_day,
                            textCapitalization: TextCapitalization.characters,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) return 'Insira a placa.';
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),

                          // Marca / Modelo
                          Row(
                            children: [
                              Expanded(
                                child: _buildFormTextField(
                                  controller: _brandController,
                                  label: 'Marca',
                                  hint: 'Ex: Honda',
                                  icon: Icons.branding_watermark_outlined,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) return 'Informe a marca.';
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildFormTextField(
                                  controller: _modelController,
                                  label: 'Modelo',
                                  hint: 'Ex: CG 160',
                                  icon: Icons.motorcycle_rounded,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) return 'Informe o modelo.';
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Ano
                          _buildFormTextField(
                            controller: _yearController,
                            label: 'Ano de Fabricação',
                            hint: 'Ex: 2024',
                            icon: Icons.calendar_today,
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) return 'Informe o ano.';
                              final year = int.tryParse(value);
                              if (year == null || year < 1900 || year > DateTime.now().year + 2) {
                                return 'Ano inválido.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 24),

                          // Botão Vincular
                          SizedBox(
                            height: 50,
                            child: ElevatedButton(
                              onPressed: _isSavingLink ? null : _linkVehicle,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accentColor,
                                foregroundColor: Colors.black,
                                disabledBackgroundColor: Colors.grey.withValues(alpha: 0.3),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: _isSavingLink
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                                    )
                                  : Text(
                                      'Vincular Equipamento',
                                      style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 32),

                // OTIMIZAÇÃO DE DADOS (FRANQUIA 20 MB)
                _buildSectionTitle('Otimização de Dados'),
                const SizedBox(height: 12),
                _buildGlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'FRANQUIA DE DADOS (20 MB)',
                        style: TextStyle(color: accentColor, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.5),
                      ),
                      const SizedBox(height: 12),
                      TouchScaleEffect(
                        onTap: _isSending ? null : () => _sendEconomyCombo(tracker),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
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
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Excluir Equipamento (Só se não estiver vinculado)
                if (!hasVehicle)
                  TouchScaleEffect(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.2)),
                      ),
                      child: ListTile(
                        onTap: _isDeleting ? null : _deleteTracker,
                        leading: _isDeleting
                            ? const CircularProgressIndicator(color: Colors.redAccent)
                            : const Icon(Icons.delete_forever, color: Colors.redAccent),
                        title: Text(
                          'Excluir Equipamento',
                          style: GoogleFonts.inter(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        subtitle: Text(
                          'Remover este rastreador permanentemente do sistema.',
                          style: GoogleFonts.inter(color: Colors.white38, fontSize: 11),
                        ),
                        trailing: const Icon(Icons.chevron_right, color: Colors.redAccent),
                      ),
                    ),
                  ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Edição migrada para tela dedicada: GuardianEditTrackerScreen

  Future<void> _showSmsDialog(Map<String, dynamic> tracker, String commandType, String label) async {
    final TextEditingController chipController = TextEditingController(text: tracker['simCard']?.toString() ?? '');
    int selectedIndex = 0; // Default: J16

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
                    style: TextStyle(color: Colors.white60, fontSize: 12),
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
                child: const Text('Cancelar', style: TextStyle(color: Colors.white60, fontWeight: FontWeight.bold)),
              ),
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
                              SnackBar(content: Text('Não foi possível abrir o app de SMS: $e'), backgroundColor: Colors.redAccent),
                            );
                          }
                        }
                      },
                icon: const Icon(Icons.phone_android_rounded, size: 14, color: Colors.white70),
                label: const Text('Enviar Manual', style: TextStyle(color: Colors.white70, fontSize: 12)),
              ),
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
                            'trackerId': tracker['_id'].toString(),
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
                      const Text(
                        'Enviar Auto',
                        style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12),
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

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0),
      child: Text(
        title,
        style: GoogleFonts.inter(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildGlassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF16161C).withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildInfoColumn({required String label, required String value, required IconData icon}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: Colors.white38),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.inter(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.inter(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildContactRow(IconData icon, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.white54),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildMercosulPlate(String plate) {
    return Container(
      width: 130,
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.black, width: 2.5),
      ),
      child: Column(
        children: [
          // Faixa Azul do Mercosul
          Container(
            height: 12,
            color: const Color(0xFF0033A0),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Icon(Icons.circle, color: Colors.white, size: 4), // Simula logo Mercosul
                Text(
                  'BRASIL',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 7.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(width: 4), // Simula bandeira
              ],
            ),
          ),
          // Placa
          Expanded(
            child: Center(
              child: Text(
                plate,
                style: GoogleFonts.shareTechMono(
                  color: Colors.black,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? Function(String?)? validator,
  }) {
    const Color accentColor = Color(0xFF00E5FF);
    const Color textSecondary = Color(0xFFC5C6C7);

    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.inter(color: textSecondary, fontSize: 12),
        hintText: hint,
        hintStyle: GoogleFonts.inter(color: Colors.white24, fontSize: 12),
        prefixIcon: Icon(icon, color: textSecondary, size: 16),
        filled: true,
        fillColor: Colors.black26,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
          borderRadius: BorderRadius.circular(12),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: accentColor, width: 1.2),
          borderRadius: BorderRadius.circular(12),
        ),
        errorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.0),
          borderRadius: BorderRadius.circular(12),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.2),
          borderRadius: BorderRadius.circular(12),
        ),
        errorStyle: GoogleFonts.inter(color: Colors.redAccent, fontSize: 10),
      ),
    );
  }

  String _getPayloadForTracker(Map<String, dynamic> tracker, String type) {
    final normalizedModel = (tracker['model'] ?? '').toString().toLowerCase();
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

  Future<void> _showGprsComboProgressDialog(
    Map<String, dynamic> tracker,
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
              if (type == 'interval_eco' || type == 'interval_normal' || type == 'interval_fast') {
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
                  'trackerId': widget.trackerId,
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

                bool finished = false;
                int seconds = 0;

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

  Future<void> _sendEconomyCombo(Map<String, dynamic> tracker) async {
    final status = tracker['status'] ?? 'inactive';
    if (status != 'online') {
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
}

// Indicador pulsante do status
class _PulseIndicator extends StatefulWidget {
  final Color color;
  const _PulseIndicator({required this.color});

  @override
  State<_PulseIndicator> createState() => _PulseIndicatorState();
}

class _PulseIndicatorState extends State<_PulseIndicator> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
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
        return Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.4 + (_controller.value * 0.4)),
                blurRadius: 3 + (_controller.value * 6),
                spreadRadius: 1 + (_controller.value * 2),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LifecycleSelector extends ConsumerWidget {
  final String trackerId;
  final String currentStatus;

  const _LifecycleSelector({
    required this.trackerId,
    required this.currentStatus,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const Color estoqueColor = Color(0xFFFFB300); // Laranja / Amber
    const Color configuradoColor = Color(0xFF00E5FF); // Ciano / Accent
    const Color instaladoColor = Color(0xFF00FF88); // Verde

    Widget buildOption({
      required String status,
      required String label,
      required IconData icon,
      required Color color,
    }) {
      final isSelected = currentStatus == status;
      return Expanded(
        child: TouchScaleEffect(
          onTap: () async {
            if (isSelected) return;
            try {
              final convex = ref.read(convexClientProvider);
              await convex.mutation('gt_trackers:setLifecycleStatus', {
                'id': trackerId,
                'lifecycleStatus': status,
              });
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Status atualizado para: ${label.toUpperCase()}'),
                    backgroundColor: color.withValues(alpha: 0.8),
                  ),
                );
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Erro ao atualizar status: $e'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
              }
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              color: isSelected ? color.withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? color : Colors.white.withValues(alpha: 0.08),
                width: isSelected ? 1.5 : 1.0,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.2),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ]
                  : [],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected ? color : Colors.white38,
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    color: isSelected ? Colors.white : Colors.white38,
                    fontSize: 10,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        buildOption(
          status: 'estoque',
          label: 'Estoque',
          icon: Icons.inventory_2_outlined,
          color: estoqueColor,
        ),
        const SizedBox(width: 8),
        buildOption(
          status: 'configurado',
          label: 'Configurado',
          icon: Icons.done_all_rounded,
          color: configuradoColor,
        ),
        const SizedBox(width: 8),
        buildOption(
          status: 'instalado',
          label: 'Instalado',
          icon: Icons.minor_crash_rounded,
          color: instaladoColor,
        ),
      ],
    );
  }
}

