import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'class_form_page.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/client_config.dart';

class ClassDetailPage extends ConsumerStatefulWidget {
  final Map<String, dynamic> category;
  final bool readOnly;

  const ClassDetailPage({
    super.key,
    required this.category,
    this.readOnly = false,
  });

  @override
  ConsumerState<ClassDetailPage> createState() => _ClassDetailPageState();
}

class _ClassDetailPageState extends ConsumerState<ClassDetailPage> {
  bool _isLoading = false;
  Map<String, dynamic>? _classData;
  String? _linkedPlanName;

  final Map<int, String> _daysOfWeek = {
    1: 'Segunda',
    2: 'Terça',
    3: 'Quarta',
    4: 'Quinta',
    5: 'Sexta',
    6: 'Sábado',
    0: 'Domingo',
  };

  @override
  void initState() {
    super.initState();
    _classData = widget.category;
    _refreshClassData();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _refreshClassData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final categoryId = _classData!['categoryId'] ?? _classData!['_id'];

      final result = await client.query('categories:listByToken', {
        'token': token,
      });

      // Try fetching plans to resolve linked plan name
      List<dynamic> plans = [];
      try {
        final plansData = await client.query('plans:getPlans', {'token': token});
        plans = plansData ?? [];
      } catch (_) {}

      if (mounted) {
        final List<dynamic> categories = result ?? [];
        final updated = categories.firstWhere(
          (c) => (c['categoryId'] ?? c['_id']) == categoryId,
          orElse: () => _classData,
        );

        String? planName;
        final planId = updated['planId'];
        if (planId != null) {
          final foundPlan = plans.firstWhere(
            (p) => (p['_id'] ?? p['id']) == planId,
            orElse: () => null,
          );
          if (foundPlan != null) {
            planName = foundPlan['name'];
          }
        }

        setState(() {
          _classData = updated;
          _linkedPlanName = planName;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _navigateToEditForm() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => ClassFormPage(category: _classData),
      ),
    );

    if (result == true) {
      unawaited(_refreshClassData());
    }
  }

  Future<void> _deleteCategory() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF16162A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Excluir Turma', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text('Deseja realmente excluir esta turma? Esta ação não pode ser desfeita.', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Excluir', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);

    try {
      if (!mounted) return;
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final categoryId = _classData!['categoryId'] ?? _classData!['_id'];

      await client.mutation('categories:deleteCategory', {
        'token': token,
        'id': categoryId,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Turma excluída com sucesso!'),
            backgroundColor: Colors.green,
          ),
        );
        context.pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = (_classData?['name'] ?? 'Turma Sem Nome').toString().replaceAll(RegExp(r'\s*-\s*\d{2}:\d{2}$'), '');
    final teacher = _classData?['teacher'] ?? 'Sem Instrutor';
    final instructorPhotoUrl = _classData?['instructorPhotoUrl'] as String?;
    final startTime = _classData?['startTime'] ?? '--:--';
    final endTime = _classData?['endTime'] ?? '--:--';
    final schedule = _classData?['schedule'] ?? 'Dias não configurados';
    final amount = (_classData?['monthlyAmount'] ?? 0.0).toDouble();
    final isActive = _classData?['active'] ?? true;
    final modalities = List<String>.from(_classData?['modalities'] ?? []);
    final days = List<int>.from(_classData?['days']?.map((e) => e is double ? e.toInt() : e as int) ?? []);

    // Registration Metadata
    final level = _classData?['level']?.toString() ?? 'Todos os Níveis';
    final target = _classData?['target']?.toString() ?? 'Livre / Geral';
    final maxStudents = _classData?['maxStudents'] != null
        ? '${_classData!['maxStudents']} vagas'
        : 'Sem limite definido';

    final targetAudienceRaw = _classData?['targetAudience'];
    final List<String> targetAudienceList = targetAudienceRaw is List
        ? List<String>.from(targetAudienceRaw)
        : (targetAudienceRaw != null ? [targetAudienceRaw.toString()] : ['Livre']);
    final targetAudienceStr = targetAudienceList.join(', ');

    final genderRaw = _classData?['gender'];
    final List<String> genderList = genderRaw is List
        ? List<String>.from(genderRaw)
        : (genderRaw != null ? [genderRaw.toString()] : ['Misto']);
    final genderStr = genderList.join(', ');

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
        title: const Text(
          'Detalhes da Turma',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 0.2),
        ),
        actions: [
          if (!widget.readOnly) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: Colors.white70),
              tooltip: 'Editar Turma',
              onPressed: _navigateToEditForm,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              tooltip: 'Excluir Turma',
              onPressed: _deleteCategory,
            ),
          ],
        ],
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? Center(child: CircularProgressIndicator(color: ClientConfig.primaryColor))
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20.0, MediaQuery.of(context).padding.top + kToolbarHeight + 20.0, 20.0, 40.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Card with Instructor Avatar
                    _buildHeaderCard(name, teacher, isActive, instructorPhotoUrl),
                    const SizedBox(height: 24),

                    // PERFIL E PÚBLICO
                    _buildSectionHeader('PERFIL E PÚBLICO-ALVO'),
                    const SizedBox(height: 12),
                    _buildGlassCard(
                      child: Column(
                        children: [
                          _buildDetailRow('Nível da Turma', level),
                          _buildDivider(),
                          _buildDetailRow('Público-Alvo', targetAudienceStr),
                          _buildDivider(),
                          _buildDetailRow('Gênero', genderStr),
                          _buildDivider(),
                          _buildDetailRow('Foco / Perfil', target),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // CAPACIDADE E VALORES
                    _buildSectionHeader('CAPACIDADE E VALORES'),
                    const SizedBox(height: 12),
                    _buildGlassCard(
                      child: Column(
                        children: [
                          _buildDetailRow('Limite de Vagas', maxStudents),
                          _buildDivider(),
                          _buildDetailRow('Plano Vinculado', _linkedPlanName ?? 'Nenhum plano selecionado'),
                          _buildDivider(),
                          _buildDetailRow('Mensalidade', 'R\$ ${amount.toStringAsFixed(2)}'),
                          _buildDivider(),
                          _buildDetailRow('Status da Turma', isActive ? 'Ativa' : 'Inativa', valueColor: isActive ? Colors.greenAccent : Colors.redAccent),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // CRONOGRAMA
                    _buildSectionHeader('CRONOGRAMA E HORÁRIOS'),
                    const SizedBox(height: 12),
                    _buildGlassCard(
                      child: Column(
                        children: [
                          _buildDetailRow('Horário de Treino', '$startTime às $endTime'),
                          _buildDivider(),
                          _buildDetailRow('Resumo dos Dias', schedule),
                          const SizedBox(height: 16),
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: Text('Dias da Semana', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _daysOfWeek.entries.map((entry) {
                              final isSelected = days.contains(entry.key);
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isSelected ? ClientConfig.primaryColor.withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected ? ClientConfig.primaryColor.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.1),
                                  ),
                                ),
                                child: Text(
                                  entry.value,
                                  style: TextStyle(
                                    color: isSelected ? Colors.white : Colors.white38,
                                    fontSize: 12,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // MODALIDADES
                    _buildSectionHeader('MODALIDADES VINCULADAS'),
                    const SizedBox(height: 12),
                    _buildGlassCard(
                      child: modalities.isEmpty
                          ? const Center(
                              child: Text(
                                'Nenhuma modalidade vinculada',
                                style: TextStyle(color: Colors.white30, fontSize: 13),
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: modalities.map((mod) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: ClientConfig.primaryColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        mod,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildHeaderCard(String name, String teacher, bool isActive, String? photoUrl) {
    Widget avatarWidget;

    if (photoUrl != null && photoUrl.isNotEmpty) {
      avatarWidget = CircleAvatar(
        radius: 36,
        backgroundColor: ClientConfig.primaryColor.withValues(alpha: 0.2),
        backgroundImage: NetworkImage(photoUrl),
      );
    } else if (teacher.isNotEmpty && teacher != 'Sem Instrutor') {
      final initial = teacher.trim().substring(0, 1).toUpperCase();
      avatarWidget = CircleAvatar(
        radius: 36,
        backgroundColor: ClientConfig.primaryColor,
        child: Text(
          initial,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 28,
          ),
        ),
      );
    } else {
      avatarWidget = Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ClientConfig.primaryColor.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.fitness_center, color: ClientConfig.primaryColor, size: 40),
      );
    }

    final iconType = _classData?['iconType'] as String?;
    final classIcon = iconType != null ? _getClassIcon(iconType) : null;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          padding: const EdgeInsets.all(24.0),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1.0),
          ),
          child: Column(
            children: [
              avatarWidget,
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (classIcon != null) ...[
                    Icon(classIcon, color: ClientConfig.primaryColor, size: 24),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Instrutor: $teacher',
                style: const TextStyle(color: Colors.white54, fontSize: 14),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isActive ? Colors.greenAccent.withValues(alpha: 0.1) : Colors.redAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isActive ? Colors.greenAccent.withValues(alpha: 0.3) : Colors.redAccent.withValues(alpha: 0.3)),
                ),
                child: Text(
                  isActive ? 'TURMA ATIVA' : 'TURMA INATIVA',
                  style: TextStyle(color: isActive ? Colors.greenAccent : Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.0),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5),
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
            border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1.0),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildDetailRow(String title, String value, {bool isMultiLine = false, Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: isMultiLine
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white54, fontSize: 13)),
                const SizedBox(height: 4),
                Text(value, style: TextStyle(color: valueColor ?? Colors.white, fontSize: 14)),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: const TextStyle(color: Colors.white54, fontSize: 13)),
                Text(value, style: TextStyle(color: valueColor ?? Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              ],
            ),
    );
  }

  Widget _buildDivider() {
    return Divider(color: Colors.white.withValues(alpha: 0.05), height: 24);
  }

  IconData _getClassIcon(String? iconType) {
    switch (iconType) {
      case 'karate':
        return Icons.sports_mma;
      case 'boxing':
        return Icons.sports_kabaddi;
      case 'wrestling':
        return Icons.fitness_center;
      case 'gym':
        return Icons.sports_gymnastics;
      default:
        return Icons.fitness_center;
    }
  }
}
