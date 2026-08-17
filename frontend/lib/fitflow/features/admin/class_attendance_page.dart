import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import 'photo_attendance_page.dart';

class ClassAttendancePage extends ConsumerStatefulWidget {
  final Map<String, dynamic> category;

  const ClassAttendancePage({super.key, required this.category});

  @override
  ConsumerState<ClassAttendancePage> createState() => _ClassAttendancePageState();
}

class _ClassAttendancePageState extends ConsumerState<ClassAttendancePage> {
  bool _isLoading = true;
  List<dynamic> _students = [];
  Set<String> _presentStudentIds = {};
  String? _error;
  bool _facialAttendanceEnabled = false;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final categoryId = widget.category['_id'];

      // Fetch CT settings to verify facial attendance
      final ct = await client.query('cts:getMyCT', {
        'token': token,
      });

      // Fetch students in this category
      final studs = await client.query('students:listByCategory', {
        'token': token,
        'categoryId': categoryId,
      });

      // Fetch today's attendance for this category
      final presentIdsList = await client.query('attendance_admin:getCategoryAttendanceToday', {
        'token': token,
        'categoryId': categoryId,
      });

      setState(() {
        _students = studs ?? [];
        _presentStudentIds = Set<String>.from(presentIdsList ?? []);
        _facialAttendanceEnabled = ct?['facialAttendanceEnabled'] == true;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _markAttendance(String studentId, String studentName) async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      await client.mutation('attendance_admin:registerManualAttendance', {
        'token': token,
        'studentId': studentId,
      });

      setState(() {
        _presentStudentIds.add(studentId);
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Presença de $studentName registrada!'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao registrar presença: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final catName = widget.category['name'] ?? 'Turma';
    final catTime = widget.category['time'] ?? 'Sem Horário';

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16162A),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(catName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            Text(catTime, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          ],
        ),
        elevation: 0,
        actions: [
          if (_facialAttendanceEnabled)
            IconButton(
              icon: const Icon(Icons.face_retouching_natural, color: Color(0xFFFF6D00)),
              tooltip: 'Chamada por Foto',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => PhotoAttendancePage(category: widget.category),
                  ),
                ).then((_) => _fetchData());
              },
            ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: _fetchData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
              ),
            )
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
              : _students.isEmpty
                  ? const Center(
                      child: Text(
                        'Nenhum aluno matriculado nesta turma.',
                        style: TextStyle(color: Colors.white54),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _students.length,
                      itemBuilder: (context, index) {
                        final student = _students[index];
                        final studentId = student['_id'];
                        final name = student['name'] ?? 'Aluno';
                        final isPresent = _presentStudentIds.contains(studentId);

                        return Card(
                          color: const Color(0xFF16162A),
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: isPresent ? Colors.green.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.05),
                            ),
                          ),
                          child: Material(color: Colors.transparent, child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFFFF6D00).withValues(alpha: 0.1),
                              child: student['avatarUrl'] != null && student['avatarUrl'].toString().isNotEmpty
                                  ? ClipOval(
                                      child: Image.network(
                                        student['avatarUrl'].toString(),
                                        width: double.infinity,
                                        height: double.infinity,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) => const Icon(
                                          Icons.person,
                                          color: Color(0xFFFF6D00),
                                        ),
                                      ),
                                    )
                                  : const Icon(Icons.person, color: Color(0xFFFF6D00)),
                            ),
                            title: Text(
                              name,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              isPresent ? 'Presente Hoje' : 'Pendente',
                              style: TextStyle(
                                color: isPresent ? Colors.greenAccent : Colors.white38,
                                fontSize: 12,
                              ),
                            ),
                            trailing: isPresent
                                ? const Icon(Icons.check_circle, color: Colors.greenAccent)
                                : ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFFF6D00),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      padding: const EdgeInsets.symmetric(horizontal: 16),
                                    ),
                                    onPressed: () => _markAttendance(studentId, name),
                                    child: const Text('Presença', style: TextStyle(color: Colors.white, fontSize: 12)),
                                  ),
                          )),
                        );
                      },
                    ),
    );
  }
}
