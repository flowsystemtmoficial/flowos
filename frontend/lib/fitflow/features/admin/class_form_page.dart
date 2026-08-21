import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/auth/auth_provider.dart';
import '../../../../core/widgets/flow_app_bar_title.dart';
import 'modality_form_page.dart';
import 'package:go_router/go_router.dart';

class ClassFormPage extends ConsumerStatefulWidget {
  final Map<String, dynamic>? category; // Null if creating new

  const ClassFormPage({super.key, this.category});

  @override
  ConsumerState<ClassFormPage> createState() => _ClassFormPageState();
}

class _ClassFormPageState extends ConsumerState<ClassFormPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _monthlyAmountController;
  late final TextEditingController _scheduleController;
  late final TextEditingController _startTimeController;
  late final TextEditingController _endTimeController;
  late final TextEditingController _maxStudentsController;

  bool _isActive = true;
  bool _isLoading = true;
  String? _error;
  int _currentStep = 0;

  List<String> _ctModalities = [];
  List<String> _selectedModalities = [];
  List<dynamic> _instructors = [];
  String? _selectedInstructorId;
  List<dynamic> _plans = [];
  String? _selectedPlanId;

  List<String> _selectedTargetAudience = [];
  List<String> _selectedGender = [];
  String? _selectedLevel;
  String? _selectedTarget;
  String? _selectedIconType;

  final Map<int, String> _daysOfWeek = {
    1: 'Seg',
    2: 'Ter',
    3: 'Qua',
    4: 'Qui',
    5: 'Sex',
    6: 'Sáb',
    0: 'Dom',
  };
  List<int> _selectedDays = [];

  final List<String> _targetAudienceOptions = ['Infantil', 'Juvenil', 'Adulto', 'Terceira Idade'];
  final List<String> _genderOptions = ['Misto', 'Masculino', 'Feminino'];
  final List<String> _levelOptions = ['Todos os Níveis', 'Iniciante', 'Intermediário', 'Avançado'];
  final List<String> _targetOptions = ['Geral', 'Recreativo', 'Competição', 'Fitness'];
  final List<Map<String, dynamic>> _iconTypeOptions = [
    {'key': 'karate', 'label': 'Artes Marciais', 'icon': Icons.sports_mma},
    {'key': 'boxing', 'label': 'Boxe', 'icon': Icons.sports_kabaddi},
    {'key': 'wrestling', 'label': 'Luta / Grappling', 'icon': Icons.fitness_center},
    {'key': 'gym', 'label': 'Funcional / Musculação', 'icon': Icons.sports_gymnastics},
  ];

  String _computeDynamicName() {
    final List<String> parts = [];

    // Modalities
    if (_selectedModalities.isNotEmpty) {
      parts.add(_selectedModalities.join(' / '));
    } else {
      parts.add('Turma');
    }

    // Audience / Gender / Level / Target details
    final List<String> details = [];
    if (_selectedTargetAudience.isNotEmpty) {
      details.add(_selectedTargetAudience.join('/'));
    }
    if (_selectedGender.isNotEmpty && !_selectedGender.contains('Misto')) {
      details.add(_selectedGender.join('/'));
    }
    if (_selectedLevel != null && _selectedLevel != 'Todos os Níveis' && _selectedLevel!.isNotEmpty) {
      details.add(_selectedLevel!);
    }
    if (_selectedTarget != null && _selectedTarget != 'Geral' && _selectedTarget!.isNotEmpty) {
      details.add(_selectedTarget!);
    }

    if (details.isNotEmpty) {
      parts.add('(${details.join(' - ')})');
    }

    // Time
    final startTime = _startTimeController.text.trim();
    if (startTime.isNotEmpty) {
      parts.add('- $startTime');
    }

    return parts.join(' ');
  }

  void _updateDynamicName() {
    final generated = _computeDynamicName();
    _nameController.text = generated;
  }

  @override
  void initState() {
    super.initState();

    final c = widget.category;
    _monthlyAmountController = TextEditingController(text: c?['monthlyAmount']?.toString() ?? '0');
    _scheduleController = TextEditingController(text: c?['schedule'] ?? '');
    _startTimeController = TextEditingController(text: c?['startTime'] ?? '08:00');
    _endTimeController = TextEditingController(text: c?['endTime'] ?? '09:00');
    _maxStudentsController = TextEditingController(text: c?['maxStudents']?.toString() ?? '');

    _isActive = c?['active'] ?? true;
    _selectedDays = List<int>.from(c?['days']?.map((e) => e is double ? e.toInt() : e as int) ?? []);
    _selectedModalities = List<String>.from(c?['modalities'] ?? []);
    _selectedInstructorId = c?['instructorId'] ?? c?['instructorMemberId'];
    _selectedPlanId = c?['planId'];

    _selectedTargetAudience = List<String>.from(c?['targetAudience'] ?? []);
    _selectedGender = List<String>.from(c?['gender'] ?? []);
    _selectedLevel = c?['level'];
    _selectedTarget = c?['target'];
    _selectedIconType = c?['iconType'];

    final initialName = c?['categoryName'] ?? c?['name'] ?? '';
    _nameController = TextEditingController(text: initialName.isEmpty ? _computeDynamicName() : initialName);

    _loadInitialData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _monthlyAmountController.dispose();
    _scheduleController.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    _maxStudentsController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);

    try {
      if (!mounted) return;
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      // Get CT for modalities list
      final ctData = await client.query('cts:getMyCT', {
        'token': token,
      });
      final List<String> mods = List<String>.from(ctData?['modalities'] ?? []);

      // Get active instructors
      final instructorsData = await client.query('members:listActiveByCT', {
        'token': token,
      });

      // Get CT plans
      final plansData = await client.query('plans:getPlans', {
        'token': token,
      });

      setState(() {
        _ctModalities = mods;
        _plans = (plansData as List<dynamic>?) ?? [];
        if (_selectedPlanId != null && !_plans.any((p) => p['_id'] == _selectedPlanId)) {
          _selectedPlanId = null;
        }

        final rawInstructors = (instructorsData as List<dynamic>?) ?? [];

        // Garantir que não haja IDs duplicados para evitar erro no Dropdown
        final seen = <String>{};
        _instructors = rawInstructors.where((i) => i['_id'] != null && seen.add(i['_id'].toString())).toList();

        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _selectTime(TextEditingController controller) async {
    TimeOfDay initialTime = const TimeOfDay(hour: 19, minute: 0);
    if (controller.text.contains(':')) {
      final parts = controller.text.split(':');
      if (parts.length == 2) {
        final hour = int.tryParse(parts[0]);
        final minute = int.tryParse(parts[1]);
        if (hour != null && minute != null) {
          initialTime = TimeOfDay(hour: hour, minute: minute);
        }
      }
    }

    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF00F0FF),
              onPrimary: Colors.black,
              surface: Color(0xFF0B0C10),
              onSurface: Colors.white,
            ),
            dialogTheme: const DialogThemeData(backgroundColor: Color(0xFF0B0C10)),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      final formattedHour = picked.hour.toString().padLeft(2, '0');
      final formattedMinute = picked.minute.toString().padLeft(2, '0');
      setState(() {
        controller.text = '$formattedHour:$formattedMinute';
        _updateDynamicName();
      });
    }
  }

  Future<void> _addNewModality() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const ModalityFormPage()),
    );

    if (result == true && mounted) {
      try {
        final authProvider = ref.read(authNotifierProvider.notifier);
        final token = await authProvider.authService.getToken();
        final client = authProvider.authService.client;
        if (token != null) {
          final ctData = await client.query('cts:getMyCT', {'token': token});
          final List<String> mods = List<String>.from(ctData?['modalities'] ?? []);
          setState(() {
            _ctModalities = mods;
            if (mods.isNotEmpty && !_selectedModalities.contains(mods.last)) {
              _selectedModalities.add(mods.last);
            }
            _updateDynamicName();
          });
        }
      } catch (_) {}
    }
  }

  Future<void> _saveCategory() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      if (!mounted) return;
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final amount = double.tryParse(_monthlyAmountController.text) ?? 0.0;

      String scheduleText = _scheduleController.text.trim();
      if (scheduleText.isEmpty && _selectedDays.isNotEmpty) {
        scheduleText = _selectedDays.map((d) => _daysOfWeek[d]).whereType<String>().join(', ');
      }

      final dynamicName = _computeDynamicName();
      _nameController.text = dynamicName;

      final Map<String, dynamic> args = {
        'token': token,
        'name': dynamicName,
        'monthlyAmount': amount,
        'schedule': scheduleText,
        'startTime': _startTimeController.text.trim(),
        'endTime': _endTimeController.text.trim(),
        'time': _startTimeController.text.trim(),
        'days': _selectedDays,
        'modalities': _selectedModalities,
      };

      final maxStudents = int.tryParse(_maxStudentsController.text.trim());
      if (maxStudents != null) {
        args['maxStudents'] = maxStudents;
      }
      if (_selectedTargetAudience.isNotEmpty) {
        args['targetAudience'] = _selectedTargetAudience;
      }
      if (_selectedGender.isNotEmpty) {
        args['gender'] = _selectedGender;
      }
      if (_selectedLevel != null && _selectedLevel!.isNotEmpty) {
        args['level'] = _selectedLevel;
      }
      if (_selectedTarget != null && _selectedTarget!.isNotEmpty) {
        args['target'] = _selectedTarget;
      }
      if (_selectedIconType != null && _selectedIconType!.isNotEmpty) {
        args['iconType'] = _selectedIconType;
      }

      if (_selectedInstructorId != null && _selectedInstructorId!.isNotEmpty) {
        args['instructorId'] = _selectedInstructorId;
      }

      if (_selectedPlanId != null && _selectedPlanId!.isNotEmpty) {
        args['planId'] = _selectedPlanId;
      } else if (widget.category != null) {
        args['planId'] = null;
      }

      if (widget.category == null) {
        // Create Category
        await client.mutation('categories:createCategory', args);
      } else {
        // Edit Category
        args['id'] = widget.category!['categoryId'] ?? widget.category!['_id'];
        args['active'] = _isActive;
        await client.mutation('categories:updateCategory', args);
      }

      if (mounted) {
        context.pop(true);
      }
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteCategory() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0B0C10),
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

      final categoryId = widget.category!['categoryId'] ?? widget.category!['_id'];

      await client.mutation('categories:deleteCategory', {
        'token': token,
        'id': categoryId,
      });

      if (mounted) {
        context.pop(true);
      }
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.category != null;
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
          title: isEdit ? 'Editar Turma' : 'Nova Turma', 
          icon: Icons.calendar_month_outlined,
          gradientColors: const [Color(0xFF00F0FF), Color(0xFF0083B0)],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (isEdit)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: _deleteCategory,
            ),
        ],
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                        strokeWidth: 3,
                      ),
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Processando...',
                      style: TextStyle(color: Colors.white54, fontSize: 14),
                    ),
                  ],
                ),
              )
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20.0, topPadding, 20.0, 40.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildStepper(),
                      const SizedBox(height: 24),
                      if (_error != null) ...[
                        _buildErrorBanner(),
                        const SizedBox(height: 20),
                      ],
                      
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: _currentStep == 0
                            ? _buildStep1Content()
                            : _currentStep == 1
                                ? _buildStep2Content()
                                : _buildStep3Content(),
                      ),

                      _buildNavigationButtons(isEdit),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  // Neon Glowing Custom Stepper
  Widget _buildStepper() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.015),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
      ),
      child: Row(
        children: [
          _buildStepIndicator(0, 'Cronograma', Icons.access_time_outlined),
          _buildStepConnector(0),
          _buildStepIndicator(1, 'Aulas', Icons.fitness_center_outlined),
          _buildStepConnector(1),
          _buildStepIndicator(2, 'Perfil', Icons.palette_outlined),
        ],
      ),
    );
  }

  Widget _buildStepIndicator(int index, String label, IconData icon) {
    final isActive = _currentStep == index;
    final isCompleted = _currentStep > index;
    final color = isActive
        ? const Color(0xFF00F0FF)
        : (isCompleted ? const Color(0xFF10B981) : Colors.white38);

    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive
                  ? const Color(0xFF00F0FF).withValues(alpha: 0.1)
                  : Colors.transparent,
              border: Border.all(
                color: color,
                width: isActive ? 2.5 : 1.5,
              ),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.25),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              isCompleted ? Icons.check_rounded : icon,
              color: isActive ? const Color(0xFF00F0FF) : (isCompleted ? const Color(0xFF10B981) : Colors.white54),
              size: 16,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: isActive ? Colors.white : Colors.white38,
              fontSize: 10,
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepConnector(int index) {
    final isCompleted = _currentStep > index;
    return Container(
      width: 24,
      height: 1.5,
      color: isCompleted ? const Color(0xFF10B981) : Colors.white10,
    );
  }

  Widget _buildErrorBanner() {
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

  Widget _buildStep1Content() {
    return Column(
      key: const ValueKey(0),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader('DIAS DA SEMANA'),
        const SizedBox(height: 12),
        _buildGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Selecione os dias em que a turma terá aulas:',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _daysOfWeek.entries.map((entry) {
                  final isSelected = _selectedDays.contains(entry.key);
                  return ChoiceChip(
                    label: Text(entry.value),
                    selected: isSelected,
                    selectedColor: const Color(0xFF00F0FF),
                    backgroundColor: Colors.white.withValues(alpha: 0.05),
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : Colors.white54,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    side: BorderSide(color: isSelected ? Colors.transparent : Colors.white.withValues(alpha: 0.1)),
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _selectedDays.add(entry.key);
                        } else {
                          _selectedDays.remove(entry.key);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _buildSectionHeader('HORÁRIOS DA TURMA'),
        const SizedBox(height: 12),
        _buildGlassCard(
          child: Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _startTimeController,
                  readOnly: true,
                  onTap: () => _selectTime(_startTimeController),
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  decoration: _inputDecoration('Início', Icons.access_time),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TextFormField(
                  controller: _endTimeController,
                  readOnly: true,
                  onTap: () => _selectTime(_endTimeController),
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  decoration: _inputDecoration('Fim', Icons.access_time_filled),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _buildSectionHeader('VAGAS'),
        const SizedBox(height: 12),
        _buildGlassCard(
          child: TextFormField(
            controller: _maxStudentsController,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            decoration: _inputDecoration('Limite de Vagas (Vazio = Ilimitado)', Icons.groups_outlined),
          ),
        ),
      ],
    );
  }

  Widget _buildStep2Content() {
    return Column(
      key: const ValueKey(1),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader('PROFESSOR & PLANO'),
        const SizedBox(height: 12),
        _buildGlassCard(
          child: Column(
            children: [
              DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: (_selectedPlanId != null && _plans.any((p) => p['_id'] == _selectedPlanId))
                    ? _selectedPlanId
                    : null,
                dropdownColor: const Color(0xFF121214),
                style: const TextStyle(color: Colors.white, fontSize: 15),
                decoration: _inputDecoration('Plano Vinculado', Icons.card_membership_rounded),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Sem Plano (Valor Avulso)', overflow: TextOverflow.ellipsis),
                  ),
                  ..._plans.map((plan) {
                    final amount = (plan['amount'] as num?)?.toDouble() ?? 0.0;
                    return DropdownMenuItem<String?>(
                      value: plan['_id'],
                      child: Text(
                        '${plan['name'] ?? 'Plano'} (R\$ ${amount.toStringAsFixed(2)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }),
                ],
                onChanged: (val) {
                  setState(() {
                    _selectedPlanId = val;
                    if (val != null) {
                      final plan = _plans.firstWhere((p) => p['_id'] == val, orElse: () => null);
                      if (plan != null && plan['amount'] != null) {
                        final amt = (plan['amount'] as num).toDouble();
                        _monthlyAmountController.text = amt.toStringAsFixed(2);
                      }
                    }
                  });
                },
                icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white54),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: (_selectedInstructorId != null && _instructors.any((i) => i['_id'] == _selectedInstructorId))
                    ? _selectedInstructorId
                    : null,
                dropdownColor: const Color(0xFF121214),
                style: const TextStyle(color: Colors.white, fontSize: 15),
                decoration: _inputDecoration('Instrutor Responsável', Icons.person_outline),
                items: [
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('Sem Instrutor', overflow: TextOverflow.ellipsis),
                  ),
                  ..._instructors.map((instructor) {
                    return DropdownMenuItem<String>(
                      value: instructor['_id'],
                      child: Text(instructor['name'] ?? 'Sem Nome', overflow: TextOverflow.ellipsis),
                    );
                  }),
                ],
                onChanged: (val) => setState(() => _selectedInstructorId = val),
                icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white54),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _buildSectionHeader('MODALIDADES DA TURMA'),
        const SizedBox(height: 12),
        _buildGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Modalidades Associadas', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12)),
                  IconButton(
                    onPressed: _addNewModality,
                    icon: const Icon(Icons.add_circle_outline, color: Color(0xFF00F0FF), size: 22),
                    tooltip: 'Nova Modalidade',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_ctModalities.isEmpty)
                const Text('Nenhuma modalidade cadastrada.', style: TextStyle(color: Colors.white30, fontSize: 12))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _ctModalities.map((mod) {
                    final isSelected = _selectedModalities.contains(mod);
                    return FilterChip(
                      label: Text(mod),
                      selected: isSelected,
                      selectedColor: const Color(0xFF00F0FF),
                      checkmarkColor: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.05),
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : Colors.white54,
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      side: BorderSide(color: isSelected ? Colors.transparent : Colors.white.withValues(alpha: 0.1)),
                      onSelected: (val) {
                        setState(() {
                          if (val) {
                            _selectedModalities.add(mod);
                          } else {
                            _selectedModalities.remove(mod);
                          }
                          _updateDynamicName();
                        });
                      },
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _buildSectionHeader('NOME DA TURMA'),
        const SizedBox(height: 12),
        _buildGlassCard(
          child: TextFormField(
            controller: _nameController,
            readOnly: true,
            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
            decoration: _inputDecoration('Nome da Turma (Gerado Automático)', Icons.auto_awesome),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3Content() {
    final isEdit = widget.category != null;
    return Column(
      key: const ValueKey(2),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader('PERFIL DA TURMA'),
        const SizedBox(height: 12),
        _buildGlassCard(
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _selectedLevel,
                  dropdownColor: const Color(0xFF121214),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: _inputDecoration('Nível', Icons.bar_chart),
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: Text('Não especificado', overflow: TextOverflow.ellipsis),
                    ),
                    ..._levelOptions.map((lvl) => DropdownMenuItem<String>(
                          value: lvl,
                          child: Text(lvl, overflow: TextOverflow.ellipsis),
                        )),
                  ],
                  onChanged: (val) => setState(() {
                    _selectedLevel = val;
                    _updateDynamicName();
                  }),
                  icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white54),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _selectedTarget,
                  dropdownColor: const Color(0xFF121214),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: _inputDecoration('Foco / Perfil', Icons.track_changes),
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: Text('Não especificado', overflow: TextOverflow.ellipsis),
                    ),
                    ..._targetOptions.map((tgt) => DropdownMenuItem<String>(
                          value: tgt,
                          child: Text(tgt, overflow: TextOverflow.ellipsis),
                        )),
                  ],
                  onChanged: (val) => setState(() {
                    _selectedTarget = val;
                    _updateDynamicName();
                  }),
                  icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white54),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _buildSectionHeader('PÚBLICO-ALVO'),
        const SizedBox(height: 12),
        _buildGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Idade recomendada:', style: TextStyle(color: Colors.white54, fontSize: 12)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _targetAudienceOptions.map((aud) {
                  final isSelected = _selectedTargetAudience.contains(aud);
                  return FilterChip(
                    label: Text(aud),
                    selected: isSelected,
                    selectedColor: const Color(0xFF00F0FF),
                    checkmarkColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.05),
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : Colors.white54,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    side: BorderSide(color: isSelected ? Colors.transparent : Colors.white.withValues(alpha: 0.1)),
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _selectedTargetAudience.add(aud);
                        } else {
                          _selectedTargetAudience.remove(aud);
                        }
                        _updateDynamicName();
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              const Text('Restrição de Gênero:', style: TextStyle(color: Colors.white54, fontSize: 12)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _genderOptions.map((g) {
                  final isSelected = _selectedGender.contains(g);
                  return FilterChip(
                    label: Text(g),
                    selected: isSelected,
                    selectedColor: const Color(0xFF00F0FF),
                    checkmarkColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.05),
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : Colors.white54,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    side: BorderSide(color: isSelected ? Colors.transparent : Colors.white.withValues(alpha: 0.1)),
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _selectedGender.add(g);
                        } else {
                          _selectedGender.remove(g);
                        }
                        _updateDynamicName();
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _buildSectionHeader('ESTILO DA TURMA (ÍCONE)'),
        const SizedBox(height: 12),
        _buildGlassCard(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _iconTypeOptions.map((opt) {
              final isSelected = _selectedIconType == opt['key'];
              return ChoiceChip(
                avatar: Icon(opt['icon'] as IconData, size: 16, color: isSelected ? Colors.white : Colors.white54),
                label: Text(opt['label'] as String),
                selected: isSelected,
                selectedColor: const Color(0xFF00F0FF),
                backgroundColor: Colors.white.withValues(alpha: 0.05),
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : Colors.white54,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                side: BorderSide(color: isSelected ? Colors.transparent : Colors.white.withValues(alpha: 0.1)),
                onSelected: (val) {
                  setState(() {
                    _selectedIconType = val ? (opt['key'] as String) : null;
                  });
                },
              );
            }).toList(),
          ),
        ),
        if (isEdit) ...[
          const SizedBox(height: 24),
          _buildSectionHeader('CONFIGURAÇÕES'),
          const SizedBox(height: 12),
          _buildGlassCard(
            child: Material(
              color: Colors.transparent,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Turma Ativa', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                subtitle: const Text('Permitir chamadas e check-ins', style: TextStyle(color: Colors.white54, fontSize: 12)),
                value: _isActive,
                activeThumbColor: const Color(0xFF00F0FF),
                activeTrackColor: const Color(0xFF00F0FF).withValues(alpha: 0.2),
                inactiveThumbColor: Colors.white54,
                inactiveTrackColor: Colors.white10,
                onChanged: (val) => setState(() => _isActive = val),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNavigationButtons(bool isEdit) {
    return Column(
      children: [
        const SizedBox(height: 32),
        Row(
          children: [
            if (_currentStep > 0) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    setState(() {
                      _currentStep--;
                      _error = null;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    side: BorderSide(color: const Color(0xFF00F0FF).withValues(alpha: 0.5)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    foregroundColor: const Color(0xFF00F0FF),
                  ),
                  child: const Text('Anterior', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00F0FF), Color(0xFF0083B0)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: () {
                    if (_currentStep < 2) {
                      if (_currentStep == 0) {
                        if (_selectedDays.isEmpty) {
                          setState(() {
                            _error = 'Selecione pelo menos um dia da semana';
                          });
                          return;
                        }
                      } else if (_currentStep == 1) {
                        if (_selectedModalities.isEmpty) {
                          setState(() {
                            _error = 'Selecione pelo menos uma modalidade';
                          });
                          return;
                        }
                      }
                      setState(() {
                        _currentStep++;
                        _error = null;
                      });
                    } else {
                      _saveCategory();
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                    _currentStep == 2 
                        ? (isEdit ? 'Salvar Alterações' : 'Criar Turma')
                        : 'Próximo',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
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
      prefixIcon: Icon(icon, color: Colors.white54, size: 20),
      labelText: label,
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
      floatingLabelStyle: const TextStyle(color: Color(0xFF00F0FF), fontSize: 14),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.02),
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF00F0FF), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.redAccent.withValues(alpha: 0.5)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }
}
