import 'package:flutter/material.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:go_router/go_router.dart';
import "../../../core/widgets/flow_app_bar_title.dart";
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/flow_theme.dart';
import '../../../core/network/convex_client.dart';
import '../../services/data/service_service.dart';
import '../../members/data/member_service.dart';

class NewAppointmentScreen extends ConsumerStatefulWidget {
  final bool isRetroactive;
  const NewAppointmentScreen({Key? key, this.isRetroactive = false}) : super(key: key);

  @override
  ConsumerState<NewAppointmentScreen> createState() => _NewAppointmentScreenState();
}

class _NewAppointmentScreenState extends ConsumerState<NewAppointmentScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  
  ServiceModel? _selectedService;
  Member? _selectedBarber;
  DateTime _selectedDate = DateTime.now();
  String? _selectedTime;
  
  bool _isLoading = false;

  final List<String> _allTimes = [
    '09:00', '09:30', '10:00', '10:30', '11:00', '11:30',
    '13:00', '13:30', '14:00', '14:30', '15:00', '15:30', 
    '16:00', '16:30', '17:00', '17:30', '18:00', '18:30', '19:00'
  ];

  List<String> get _availableTimes {
    final now = DateTime.now();
    final isToday = _selectedDate.day == now.day && 
                    _selectedDate.month == now.month && 
                    _selectedDate.year == now.year;
                    
    if (!isToday || widget.isRetroactive) return _allTimes;
    
    return _allTimes.where((t) {
      final parts = t.split(':');
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      return hour > now.hour || (hour == now.hour && minute > now.minute);
    }).toList();
  }

  bool get _canConfirm => 
      _nameController.text.trim().isNotEmpty && 
      _selectedService != null && 
      _selectedBarber != null &&
      _selectedTime != null && 
      !_isLoading;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _createAppointment() async {
    setState(() => _isLoading = true);

    try {
      final convex = ref.read(convexClientProvider);
      
      // Chamada real ao banco de dados Convex
      await convex.mutation('api:createAppointment', {
        'customerName': _nameController.text.trim(),
        'customerPhone': _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
        'service': _selectedService!.name,
        'barber': _selectedBarber!.name,
        'time': _selectedTime!,
        'date': _selectedDate.toIso8601String(),
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Agendamento salvo na nuvem com sucesso!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.pop(); // Volta para a tela anterior
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar agendamento: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getWeekday(int weekday) {
    switch (weekday) {
      case 1: return "SEG";
      case 2: return "TER";
      case 3: return "QUA";
      case 4: return "QUI";
      case 5: return "SEX";
      case 6: return "SAB";
      case 7: return "DOM";
      default: return "";
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlowTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: FlowTheme.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: FlowAppBarTitle(
          title: widget.isRetroactive ? 'Corte Realizado' : 'Novo Agendamento',
          icon: Icons.calendar_today,
          gradientColors: const [Colors.purpleAccent, Colors.deepPurple],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // === SEÇÃO 1: CLIENTE ===
              _buildSectionTitle('Cliente'),
              const SizedBox(height: 12),
              TextField(
                controller: _nameController,
                autofocus: false, // Alterado para false para não abrir o teclado logo de cara
                style: const TextStyle(
                  color: FlowTheme.textPrimary, 
                  fontSize: 18, 
                  fontWeight: FontWeight.w600
                ),
                cursorColor: FlowTheme.accentCyan,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: 'Nome do cliente...',
                  hintStyle: TextStyle(color: FlowTheme.textSecondary.withOpacity(0.4)),
                  filled: true,
                  fillColor: FlowTheme.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: FlowTheme.accentCyan, width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                style: const TextStyle(
                  color: FlowTheme.textPrimary, 
                  fontSize: 16, 
                  fontWeight: FontWeight.w500
                ),
                cursorColor: FlowTheme.accentCyan,
                decoration: InputDecoration(
                  hintText: 'Telefone (Opcional)',
                  hintStyle: TextStyle(color: FlowTheme.textSecondary.withOpacity(0.4)),
                  filled: true,
                  fillColor: FlowTheme.surface,
                  prefixIcon: Icon(Icons.phone_outlined, color: FlowTheme.textSecondary),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: FlowTheme.accentCyan, width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 36),

              // === SEÇÃO 2: SERVIÇO ===
              _buildSectionTitle('Serviço'),
              const SizedBox(height: 16),
              _buildServicesSelector(),
              
              const SizedBox(height: 36),

              // === SEÇÃO 3: BARBEIRO ===
              _buildSectionTitle('Barbeiro'),
              const SizedBox(height: 16),
              _buildBarbersSelector(),

              const SizedBox(height: 36),

              // === SEÇÃO 4: DATA ===
              _buildSectionTitle('Data do Agendamento'),
              const SizedBox(height: 16),
              _buildDatePicker(),

              const SizedBox(height: 36),

              // === SEÇÃO 5: HORÁRIO ===
              _buildSectionTitle('Horários Disponíveis'),
              const SizedBox(height: 16),
              _buildTimesSelector(),

              const SizedBox(height: 48),

              // === BOTÃO DE CONFIRMAR LIVRE ===
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _canConfirm ? _createAppointment : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: FlowTheme.accentCyan,
                    foregroundColor: FlowTheme.background,
                    disabledBackgroundColor: FlowTheme.surfaceHighlight,
                    disabledForegroundColor: FlowTheme.textSecondary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: _canConfirm ? 4 : 0,
                  ),
                  child: _isLoading 
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: FlowTheme.background, strokeWidth: 2))
                      : Text(
                    widget.isRetroactive ? 'Salvar Histórico' : 'Confirmar Agendamento',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServicesSelector() {
    final servicesAsync = ref.watch(servicesProvider);

    return servicesAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: CircularProgressIndicator(color: FlowTheme.accentCyan),
        ),
      ),
      error: (error, _) => Text(
        "Erro ao carregar serviços.",
        style: const TextStyle(color: Colors.redAccent),
      ),
      data: (services) {
        if (services.isEmpty) {
          return const Text(
            "Nenhum serviço cadastrado na barbearia.",
            style: TextStyle(color: FlowTheme.textSecondary),
          );
        }

        // Apenas serviços ativos
        final activeServices = services.where((s) => s.active).toList();

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: activeServices.map((service) {
            final isSelected = _selectedService?.id == service.id;
            return GestureDetector(
              onTap: () => setState(() => _selectedService = service),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected 
                      ? FlowTheme.accentCyan.withOpacity(0.1) 
                      : FlowTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected 
                        ? FlowTheme.accentCyan 
                        : Colors.white.withOpacity(0.05),
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Text(
                  "${service.name} (${service.formattedPrice})",
                  style: TextStyle(
                    color: isSelected ? FlowTheme.accentCyan : FlowTheme.textPrimary,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildBarbersSelector() {
    final membersAsync = ref.watch(membersProvider);

    return membersAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: CircularProgressIndicator(color: FlowTheme.accentCyan),
        ),
      ),
      error: (error, _) => Text(
        "Erro ao carregar barbeiros.",
        style: const TextStyle(color: Colors.redAccent),
      ),
      data: (members) {
        final barbers = members.where((m) => m.role == 'barbeiro').toList();

        if (barbers.isEmpty) {
          return const Text(
            "Nenhum barbeiro cadastrado.",
            style: TextStyle(color: FlowTheme.textSecondary),
          );
        }

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: barbers.map((barber) {
            final isSelected = _selectedBarber?.id == barber.id;
            return GestureDetector(
              onTap: () => setState(() => _selectedBarber = barber),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected 
                      ? FlowTheme.accentCyan.withOpacity(0.1) 
                      : FlowTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected 
                        ? FlowTheme.accentCyan 
                        : Colors.white.withOpacity(0.05),
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.person,
                      size: 18,
                      color: isSelected ? FlowTheme.accentCyan : FlowTheme.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      barber.name,
                      style: TextStyle(
                        color: isSelected ? FlowTheme.accentCyan : FlowTheme.textPrimary,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildDatePicker() {
    return SizedBox(
      height: 85,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: 30, // Próximos 30 dias
        itemBuilder: (context, index) {
          final date = widget.isRetroactive 
              ? DateTime.now().subtract(Duration(days: 29 - index))
              : DateTime.now().add(Duration(days: index));
          final isSelected = date.day == _selectedDate.day && date.month == _selectedDate.month;
          final weekday = _getWeekday(date.weekday);
          final day = date.day.toString();
          
          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedDate = date;
                _selectedTime = null; // reseta o horário ao trocar o dia
              });
            },
            child: Container(
              width: 65,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: isSelected ? FlowTheme.accentCyan.withOpacity(0.15) : const Color(0xFF09090B),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? FlowTheme.accentCyan : const Color(0xFF1F2937),
                  width: 1.5,
                ),
                boxShadow: isSelected ? [
                  BoxShadow(
                    color: FlowTheme.accentCyan.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ] : [],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    weekday,
                    style: TextStyle(
                      color: isSelected ? FlowTheme.accentCyan : Colors.white54,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    day,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTimesSelector() {
    final available = _availableTimes;

    if (available.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: FlowTheme.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          "Não há mais horários disponíveis para esta data.",
          style: TextStyle(color: FlowTheme.textSecondary),
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        childAspectRatio: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: available.length,
      itemBuilder: (context, index) {
        final time = available[index];
        final isSelected = _selectedTime == time;
        return GestureDetector(
          onTap: () => setState(() => _selectedTime = time),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? FlowTheme.accentCyan : FlowTheme.surface,
              borderRadius: BorderRadius.circular(8),
              boxShadow: isSelected ? [
                BoxShadow(
                  color: FlowTheme.accentCyan.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                )
              ] : [],
            ),
            child: Text(
              time,
              style: TextStyle(
                color: isSelected ? FlowTheme.background : FlowTheme.textSecondary,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        color: FlowTheme.textSecondary,
        fontSize: 13,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
      ),
    );
  }
}
