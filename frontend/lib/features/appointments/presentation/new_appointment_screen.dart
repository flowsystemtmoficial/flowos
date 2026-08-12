import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/flow_theme.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/network/convex_client.dart';
import '../../services/data/service_service.dart';
import '../../members/data/member_service.dart';
import '../data/appointment_service.dart';
import '../../../../core/utils/url_helper.dart';

class NewAppointmentScreen extends ConsumerStatefulWidget {
  final bool isRetroactive;
  final String? initialBarber;
  final String? initialTime;
  final String? initialDate;

  const NewAppointmentScreen({
    super.key,
    this.isRetroactive = false,
    this.initialBarber,
    this.initialTime,
    this.initialDate,
  });

  @override
  ConsumerState<NewAppointmentScreen> createState() => _NewAppointmentScreenState();
}

class _NewAppointmentScreenState extends ConsumerState<NewAppointmentScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  
  ServiceModel? _selectedService;
  Member? _selectedBarber;
  DateTime _selectedDate = DateTime.now();
  late DateTime _currentDisplayMonth;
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
    
    if (widget.initialDate != null) {
      try {
        _selectedDate = DateTime.parse(widget.initialDate!);
      } catch (e) {
        print("Erro ao parsear initialDate: $e");
      }
    }
    if (widget.initialTime != null) {
      _selectedTime = widget.initialTime;
    }
    _currentDisplayMonth = DateTime(_selectedDate.year, _selectedDate.month);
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
      
      ref.invalidate(appointmentsProvider);
      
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



  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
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
                autofocus: false,
                style: GoogleFonts.inter(
                  color: Colors.white, 
                  fontSize: 16, 
                  fontWeight: FontWeight.w500
                ),
                cursorColor: FlowTheme.accentCyan,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: 'Nome do cliente...',
                  hintStyle: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.3)),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.05),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08), width: 1),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: FlowTheme.accentCyan, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                style: GoogleFonts.inter(
                  color: Colors.white, 
                  fontSize: 16, 
                  fontWeight: FontWeight.w500
                ),
                cursorColor: FlowTheme.accentCyan,
                decoration: InputDecoration(
                  hintText: 'Telefone (Opcional)',
                  hintStyle: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.3)),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.05),
                  prefixIcon: Icon(CupertinoIcons.phone, color: Colors.white.withValues(alpha: 0.5), size: 20),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08), width: 1),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: FlowTheme.accentCyan, width: 1.5),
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
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: Colors.white.withValues(alpha: 0.05),
                    disabledForegroundColor: Colors.white.withValues(alpha: 0.3),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                    elevation: _canConfirm ? 4 : 0,
                    shadowColor: FlowTheme.accentCyan.withValues(alpha: 0.5),
                  ),
                  child: _isLoading 
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                      : Text(
                    widget.isRetroactive ? 'Salvar Histórico' : 'Confirmar Agendamento',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    ));
  }

  Widget _buildPlaceholderImage() {
    return Container(
      color: const Color(0xFF1F2937),
      child: const Center(
        child: Icon(
          Icons.content_cut,
          color: Colors.white24,
          size: 40,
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
      error: (error, _) => const Text(
        "Erro ao carregar serviços.",
        style: TextStyle(color: Colors.redAccent),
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

        return SizedBox(
          height: 220,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: activeServices.length,
            separatorBuilder: (context, index) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              final service = activeServices[index];
              final isSelected = _selectedService?.id == service.id;
              
              return GestureDetector(
                onTap: () => setState(() => _selectedService = service),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 260,
                  decoration: BoxDecoration(
                    color: FlowTheme.surface, // Cartão sempre tem cor de fundo
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected 
                          ? FlowTheme.accentCyan 
                          : Colors.white.withValues(alpha: 0.05),
                      width: isSelected ? 2 : 1,
                    ),
                    boxShadow: isSelected ? [
                      BoxShadow(
                        color: FlowTheme.accentCyan.withValues(alpha: 0.2),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ] : [],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                          child: service.photoUrl != null && service.photoUrl!.isNotEmpty
                              ? Image.network(
                                  service.photoUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => _buildPlaceholderImage(),
                                )
                              : _buildPlaceholderImage(),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                service.name,
                                style: TextStyle(
                                  color: isSelected ? FlowTheme.accentCyan : FlowTheme.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              service.formattedPrice,
                              style: TextStyle(
                                color: isSelected ? FlowTheme.accentCyan : FlowTheme.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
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
        final barbers = members.where((m) => m.role == 'barbeiro' || m.role == 'admin' || m.role == 'barber_admin').toList();

        if (barbers.isEmpty) {
          return const Text(
            "Nenhum barbeiro cadastrado.",
            style: TextStyle(color: FlowTheme.textSecondary),
          );
        }

        // Pré-seleciona por nome se vier por parâmetro e ainda não houver seleção
        if (_selectedBarber == null && widget.initialBarber != null) {
          final initial = barbers.firstWhere(
            (b) => b.name.toLowerCase() == widget.initialBarber!.toLowerCase(),
            orElse: () => barbers.first,
          );
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() => _selectedBarber = initial);
            }
          });
        }

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: barbers.map((barber) {
              final isSelected = _selectedBarber?.id == barber.id;
              return GestureDetector(
                onTap: () => setState(() => _selectedBarber = barber),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(right: 12),
                  width: 95,
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? FlowTheme.accentCyan : const Color(0xFF1E1E1E),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Avatar circular
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.1),
                          image: barber.photoUrl != null && barber.photoUrl!.isNotEmpty
                              ? DecorationImage(
                                  image: NetworkImage(normalizeUrl(barber.photoUrl!)),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: barber.photoUrl == null || barber.photoUrl!.isEmpty
                            ? Icon(Icons.person, color: isSelected ? Colors.black54 : Colors.white54, size: 28)
                            : null,
                      ),
                      const SizedBox(height: 12),
                      // Nome do barbeiro
                      Text(
                        barber.name.split(' ').first, // Mostra só o primeiro nome
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: isSelected ? Colors.black : Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Subtítulo
                      Text(
                        'Especialista', // Equivalente ao "3 yrs exp" do design
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: isSelected ? Colors.black87 : Colors.white54,
                          fontWeight: FontWeight.normal,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildDatePicker() {
    final months = ['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'];
    final weekdays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    
    final firstDay = DateTime(_currentDisplayMonth.year, _currentDisplayMonth.month, 1);
    final lastDay = DateTime(_currentDisplayMonth.year, _currentDisplayMonth.month + 1, 0);
    
    int prevMonthDays = firstDay.weekday == 7 ? 0 : firstDay.weekday;
    
    List<DateTime> days = [];
    for (int i = 0; i < prevMonthDays; i++) {
      days.add(firstDay.subtract(Duration(days: prevMonthDays - i)));
    }
    for (int i = 1; i <= lastDay.day; i++) {
      days.add(DateTime(_currentDisplayMonth.year, _currentDisplayMonth.month, i));
    }
    
    int remainingCells = 42 - days.length;
    for (int i = 1; i <= remainingCells; i++) {
      days.add(lastDay.add(Duration(days: i)));
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: FlowTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${months[_currentDisplayMonth.month - 1]} ${_currentDisplayMonth.year}',
                style: const TextStyle(
                  color: FlowTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _currentDisplayMonth = DateTime(_currentDisplayMonth.year, _currentDisplayMonth.month - 1);
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                      child: const Icon(Icons.chevron_left, color: FlowTheme.textSecondary, size: 20),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _currentDisplayMonth = DateTime(_currentDisplayMonth.year, _currentDisplayMonth.month + 1);
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                      child: const Icon(Icons.chevron_right, color: FlowTheme.textSecondary, size: 20),
                    ),
                  ),
                ],
              )
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: weekdays.map((w) => Expanded(
              child: Center(
                child: Text(
                  w, 
                  style: const TextStyle(
                    color: FlowTheme.textSecondary, 
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            )).toList(),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: days.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 1,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemBuilder: (context, index) {
              final date = days[index];
              final isCurrentMonth = date.month == _currentDisplayMonth.month;
              final isSelected = date.day == _selectedDate.day && 
                                 date.month == _selectedDate.month &&
                                 date.year == _selectedDate.year;
                                 
              final now = DateTime.now();
              final isBeforeToday = !widget.isRetroactive && 
                  date.isBefore(DateTime(now.year, now.month, now.day));

              return GestureDetector(
                onTap: isBeforeToday ? null : () {
                  setState(() {
                    _selectedDate = date;
                    _selectedTime = null; 
                  });
                },
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected 
                        ? const Color(0xFFA855F7) // Purple matching the image
                        : (isCurrentMonth ? Colors.white.withValues(alpha: 0.03) : Colors.transparent),
                  ),
                  child: Center(
                    child: Text(
                      '${date.day}',
                      style: TextStyle(
                        color: isSelected 
                            ? Colors.white 
                            : (isBeforeToday 
                                ? Colors.white24 
                                : (isCurrentMonth ? FlowTheme.textPrimary : Colors.white24)),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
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
        childAspectRatio: 2.2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: available.length,
      itemBuilder: (context, index) {
        final time = available[index];
        final isSelected = _selectedTime == time;
        
        // Formata para 12h visualmente caso necessário, ou mantém 24h.
        // Como o app é em português, 24h (09:00, 14:00) é o padrão esperado.
        
        return GestureDetector(
          onTap: () => setState(() => _selectedTime = time),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? FlowTheme.accentCyan : const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              time,
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white60,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 14,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0),
      child: Text(
        title.toUpperCase(),
        style: GoogleFonts.inter(
          color: FlowTheme.accentCyan,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.5,
        ),
      ),
    );
  }
}
