import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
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
import 'package:flow_os/core/utils/url_helper.dart';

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
  
  final List<ServiceModel> _selectedServices = [];
  Member? _selectedBarber;
  DateTime _selectedDate = DateTime.now();
  late DateTime _currentDisplayMonth;
  String? _selectedTime;
  
  bool _isLoading = false;
  final Set<String> _expandedCategories = {};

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
      _selectedServices.isNotEmpty && 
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
        'service': _selectedServices.map((s) => s.name).join(' + '),
        'barber': _selectedBarber!.name,
        'time': _selectedTime!,
        'date': formatAppointmentDate(_selectedDate),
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
              _buildGlassmorphicContainer(
                child: Column(
                  children: [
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
                        fillColor: Colors.white.withValues(alpha: 0.03),
                        prefixIcon: const Icon(CupertinoIcons.person, color: Colors.white54, size: 20),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05), width: 1),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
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
                        fillColor: Colors.white.withValues(alpha: 0.03),
                        prefixIcon: const Icon(CupertinoIcons.phone, color: Colors.white54, size: 20),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05), width: 1),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(color: FlowTheme.accentCyan, width: 1.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // === SEÇÃO 2: SERVIÇO ===
              _buildSectionTitle('Serviço (Selecione um ou mais)'),
              const SizedBox(height: 12),
              _buildGlassmorphicContainer(
                padding: 12,
                child: _buildServicesSelector(),
              ),
              const SizedBox(height: 24),

              // === SEÇÃO 3: BARBEIRO ===
              _buildSectionTitle('Barbeiro'),
              const SizedBox(height: 12),
              _buildGlassmorphicContainer(
                padding: 16,
                child: _buildBarbersSelector(),
              ),
              const SizedBox(height: 24),

              // === SEÇÃO 4: DATA ===
              _buildSectionTitle('Data do Agendamento'),
              const SizedBox(height: 12),
              kIsWeb
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 450),
                        child: _buildGlassmorphicContainer(
                          padding: 16,
                          child: _buildDatePicker(),
                        ),
                      ),
                    )
                  : _buildGlassmorphicContainer(
                      padding: 16,
                      child: _buildDatePicker(),
                    ),
              const SizedBox(height: 24),

              // === SEÇÃO 5: HORÁRIO ===
              _buildSectionTitle('Horários Disponíveis'),
              const SizedBox(height: 12),
              kIsWeb
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 450),
                        child: _buildGlassmorphicContainer(
                          padding: 16,
                          child: _buildTimesSelector(),
                        ),
                      ),
                    )
                  : _buildGlassmorphicContainer(
                      padding: 16,
                      child: _buildTimesSelector(),
                    ),
              const SizedBox(height: 100), // Espaço extra para não cobrir com o painel inferior
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomPanel(),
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
    final categoriesAsync = ref.watch(categoriesProvider);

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

        final activeServices = services.where((s) => s.active).toList();

        return categoriesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator(color: FlowTheme.accentCyan)),
          error: (err, _) => _buildListWithoutCategories(activeServices),
          data: (categories) {
            if (categories.isEmpty) {
              return _buildListWithoutCategories(activeServices);
            }

            final Map<String, List<ServiceModel>> grouped = {};
            final Map<String, String> categoryNames = {};

            for (final cat in categories) {
              grouped[cat.id] = [];
              categoryNames[cat.id] = cat.name;
            }
            
            final List<ServiceModel> uncategorized = [];

            for (final s in activeServices) {
              if (s.categoryId != null && grouped.containsKey(s.categoryId)) {
                grouped[s.categoryId!]!.add(s);
              } else {
                uncategorized.add(s);
              }
            }

            final List<Widget> children = [];

            for (final catId in grouped.keys) {
              final catServices = grouped[catId]!;
              if (catServices.isNotEmpty) {
                children.add(_buildCategorySection(catId, categoryNames[catId]!, catServices));
                children.add(const SizedBox(height: 20));
              }
            }

            if (uncategorized.isNotEmpty) {
              children.add(_buildCategorySection("uncategorized", "Geral", uncategorized));
              children.add(const SizedBox(height: 20));
            }

            if (children.isEmpty) {
              return const Text(
                "Nenhum serviço ativo disponível.",
                style: TextStyle(color: FlowTheme.textSecondary),
              );
            }

            children.removeLast();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            );
          },
        );
      },
    );
  }

  Widget _buildListWithoutCategories(List<ServiceModel> activeServices) {
    return SizedBox(
      height: 220,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: activeServices.length,
        separatorBuilder: (context, index) => const SizedBox(width: 16),
        itemBuilder: (context, index) {
          final service = activeServices[index];
          return _buildServiceItem(service);
        },
      ),
    );
  }

  Widget _buildCategorySection(String categoryId, String categoryName, List<ServiceModel> categoryServices) {
    final isExpanded = _expandedCategories.contains(categoryId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () {
            setState(() {
              if (isExpanded) {
                _expandedCategories.remove(categoryId);
              } else {
                _expandedCategories.add(categoryId);
              }
            });
          },
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  categoryName.toUpperCase(),
                  style: GoogleFonts.inter(
                    color: FlowTheme.accentCyan,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
                Icon(
                  isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                  color: FlowTheme.accentCyan,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: SizedBox(
            height: 220,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: categoryServices.length,
              separatorBuilder: (context, index) => const SizedBox(width: 16),
              itemBuilder: (context, index) {
                final service = categoryServices[index];
                return _buildServiceItem(service);
              },
            ),
          ),
          crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 250),
        ),
      ],
    );
  }

  Widget _buildServiceItem(ServiceModel service) {
    final isSelected = _selectedServices.any((s) => s.id == service.id);
    return GestureDetector(
      onTap: () {
        setState(() {
          if (isSelected) {
            _selectedServices.removeWhere((s) => s.id == service.id);
          } else {
            _selectedServices.add(service);
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 260,
        decoration: BoxDecoration(
          color: FlowTheme.surface,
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
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                    child: service.photoUrl != null && service.photoUrl!.isNotEmpty
                        ? (service.photoUrl!.startsWith('assets/')
                            ? Image.asset(
                                service.photoUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => _buildPlaceholderImage(),
                              )
                            : Image.network(
                                normalizeUrl(service.photoUrl!),
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => _buildPlaceholderImage(),
                              ))
                        : _buildPlaceholderImage(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              service.name,
                              style: TextStyle(
                                color: isSelected ? FlowTheme.accentCyan : FlowTheme.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              service.durationMinutes != null
                                  ? '${service.durationMinutes} min'
                                  : 'Duração variável',
                              style: const TextStyle(
                                color: FlowTheme.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        service.formattedPrice,
                        style: TextStyle(
                          color: isSelected ? FlowTheme.accentCyan : FlowTheme.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? FlowTheme.accentCyan : Colors.black.withValues(alpha: 0.5),
                  border: Border.all(
                    color: isSelected ? FlowTheme.accentCyan : Colors.white.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                  boxShadow: isSelected ? [
                    BoxShadow(
                      color: FlowTheme.accentCyan.withValues(alpha: 0.3),
                      blurRadius: 6,
                      spreadRadius: 1,
                    )
                  ] : [],
                ),
                child: isSelected
                    ? const Icon(Icons.check, color: Colors.black, size: 14, fontWeight: FontWeight.bold)
                    : null,
              ),
            ),
          ],
        ),
      ),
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
                    gradient: isSelected
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFFA855F7), // Roxo do design
                              Color(0xFF7C3AED), // Roxo mais escuro
                            ],
                          )
                        : null,
                    color: isSelected ? null : Colors.white.withValues(alpha: 0.02),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? Colors.purpleAccent.withValues(alpha: 0.5)
                          : Colors.white.withValues(alpha: 0.05),
                      width: 1,
                    ),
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
                                  image: (barber.photoUrl!.startsWith('data:image')
                                      ? MemoryImage(base64Decode(barber.photoUrl!.split(',').last)) as ImageProvider
                                      : NetworkImage(normalizeUrl(barber.photoUrl!)) as ImageProvider),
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
                          color: Colors.white,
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
              final isClosed = date.weekday == DateTime.sunday;
              final isDisabled = isBeforeToday || isClosed;

              return GestureDetector(
                onTap: isDisabled ? null : () {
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
                            : (isDisabled 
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
              gradient: isSelected
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFA855F7), // Roxo do design
                        Color(0xFF7C3AED), // Roxo mais escuro
                      ],
                    )
                  : null,
              color: isSelected ? null : Colors.white.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? Colors.purpleAccent.withValues(alpha: 0.5)
                    : Colors.white.withValues(alpha: 0.05),
                width: 1,
              ),
            ),
            child: Text(
              time,
              style: TextStyle(
                color: Colors.white,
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

  Widget _buildGlassmorphicContainer({required Widget child, double padding = 20.0}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: const Color(0xFF16161C).withValues(alpha: 0.65), // Translúcido escuro
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.06),
              width: 1.0,
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget? _buildBottomPanel() {
    if (_selectedServices.isEmpty) {
      return null;
    }

    final totalCents = _selectedServices.fold<int>(0, (sum, s) => sum + s.priceCents);
    final totalDuration = _selectedServices.fold<int>(0, (sum, s) => sum + (s.durationMinutes ?? 30));
    final double totalValue = totalCents / 100.0;
    final formattedPrice = 'R\$ ${totalValue.toStringAsFixed(2).replaceAll('.', ',')}';
    
    final servicesText = _selectedServices.length == 1
        ? _selectedServices.first.name
        : '${_selectedServices.length} Serviços Selecionados';

    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF121217).withValues(alpha: 0.85),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      servicesText,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$totalDuration min · $formattedPrice',
                      style: GoogleFonts.inter(
                        color: FlowTheme.accentCyan,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _canConfirm ? _createAppointment : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: FlowTheme.accentCyan,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: Colors.white.withValues(alpha: 0.05),
                    disabledForegroundColor: Colors.white.withValues(alpha: 0.3),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                    elevation: _canConfirm ? 6 : 0,
                    shadowColor: FlowTheme.accentCyan.withValues(alpha: 0.4),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                  ),
                  child: _isLoading 
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                      : Text(
                          widget.isRetroactive ? 'Salvar' : 'Agendar',
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
