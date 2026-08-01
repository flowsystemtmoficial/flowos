import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/flow_theme.dart';

class BusinessHoursScreen extends StatefulWidget {
  const BusinessHoursScreen({super.key});

  @override
  State<BusinessHoursScreen> createState() => _BusinessHoursScreenState();
}

class _BusinessHoursScreenState extends State<BusinessHoursScreen> {
  bool _isLoading = false;

  final List<Map<String, dynamic>> _days = [
    {'name': 'Domingo', 'isOpen': false, 'start': '09:00', 'end': '13:00'},
    {'name': 'Segunda-feira', 'isOpen': true, 'start': '09:00', 'end': '19:00'},
    {'name': 'Terça-feira', 'isOpen': true, 'start': '09:00', 'end': '19:00'},
    {'name': 'Quarta-feira', 'isOpen': true, 'start': '09:00', 'end': '19:00'},
    {'name': 'Quinta-feira', 'isOpen': true, 'start': '09:00', 'end': '19:00'},
    {'name': 'Sexta-feira', 'isOpen': true, 'start': '09:00', 'end': '19:00'},
    {'name': 'Sábado', 'isOpen': true, 'start': '09:00', 'end': '18:00'},
  ];

  Future<void> _save() async {
    setState(() => _isLoading = true);
    // TODO: Salvar no Convex
    await Future.delayed(const Duration(seconds: 1));
    setState(() => _isLoading = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Horários de funcionamento atualizados com sucesso!'),
          backgroundColor: Colors.greenAccent.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.pop();
    }
  }

  Future<void> _selectTime(int index, bool isStart) async {
    final current = isStart ? _days[index]['start'] : _days[index]['end'];
    final timeParts = (current as String).split(':');
    final initialTime = TimeOfDay(
      hour: int.parse(timeParts[0]),
      minute: int.parse(timeParts[1]),
    );

    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: FlowTheme.accentCyan,
              onPrimary: Colors.black,
              surface: Color(0xFF1E1E1E),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        final formatted = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
        if (isStart) {
          _days[index]['start'] = formatted;
        } else {
          _days[index]['end'] = formatted;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlowTheme.background,
      appBar: AppBar(
        backgroundColor: FlowTheme.background,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: FlowTheme.textPrimary, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Horário de Funcionamento',
          style: TextStyle(
            color: FlowTheme.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                itemCount: _days.length,
                separatorBuilder: (context, index) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final day = _days[index];
                  final isOpen = day['isOpen'] as bool;

                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isOpen ? FlowTheme.surface : FlowTheme.surface.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isOpen ? FlowTheme.accentCyan.withOpacity(0.3) : Colors.white10,
                        width: 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              day['name'],
                              style: TextStyle(
                                color: isOpen ? FlowTheme.textPrimary : FlowTheme.textSecondary,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Switch(
                              value: isOpen,
                              onChanged: (val) {
                                setState(() {
                                  day['isOpen'] = val;
                                });
                              },
                              activeColor: FlowTheme.accentCyan,
                              activeTrackColor: FlowTheme.accentCyan.withOpacity(0.3),
                            ),
                          ],
                        ),
                        if (isOpen) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8.0),
                            child: Divider(color: Colors.white10),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _buildTimeSelector(
                                  label: 'Abertura',
                                  time: day['start'],
                                  onTap: () => _selectTime(index, true),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _buildTimeSelector(
                                  label: 'Fechamento',
                                  time: day['end'],
                                  onTap: () => _selectTime(index, false),
                                ),
                              ),
                            ],
                          ),
                        ]
                      ],
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: FlowTheme.background,
                border: Border(top: BorderSide(color: Colors.white.withOpacity(0.05))),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: FlowTheme.accentCyan,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                        )
                      : const Text(
                          'Salvar Horários',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeSelector({required String label, required String time, required VoidCallback onTap}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: FlowTheme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: FlowTheme.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  time,
                  style: const TextStyle(
                    color: FlowTheme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Icon(Icons.access_time, color: FlowTheme.accentCyan, size: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
