import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';


class StudentAttendancePage extends ConsumerStatefulWidget {
  const StudentAttendancePage({super.key});

  @override
  ConsumerState<StudentAttendancePage> createState() => _StudentAttendancePageState();
}

class _StudentAttendancePageState extends ConsumerState<StudentAttendancePage> {
  bool _isLoading = true;
  Map<String, dynamic>? _profile;
  List<dynamic> _attendanceList = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // Load profile info
      final profileData = await client.query('members:getMe', {
        'token': token,
      });

      // Load attendance history
      final attendanceData = await client.query('attendance:getMyAttendance', {
        'token': token,
      });

      setState(() {
        _profile = profileData;
        _attendanceList = attendanceData ?? [];
        _isLoading = false;
      });
    } catch (e) {
      final errorStr = e.toString().toLowerCase();
      final isNetwork = errorStr.contains('socketexception') ||
          errorStr.contains('handshakeexception') ||
          errorStr.contains('failed host lookup') ||
          errorStr.contains('certificate_verify_failed') ||
          errorStr.contains('connection failed') ||
          errorStr.contains('clientexception') ||
          errorStr.contains('network') ||
          errorStr.contains('offline') ||
          errorStr.contains('connection closed') ||
          errorStr.contains('connection abort');
      setState(() {
        _error = isNetwork
            ? 'Sem conexão com a internet. Verifique sua conexão e tente novamente.'
            : e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  bool _isCheckedInToday() {
    if (_attendanceList.isEmpty) return false;
    
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    
    for (final item in _attendanceList) {
      final int ts = item['timestamp'] ?? 0;
      final dt = DateTime.fromMillisecondsSinceEpoch(ts);
      if (dt.isAfter(todayStart)) {
        return true;
      }
    }
    return false;
  }

  String _getTodayCheckInTime() {
    if (_attendanceList.isEmpty) return '';
    
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    
    for (final item in _attendanceList) {
      final int ts = item['timestamp'] ?? 0;
      final dt = DateTime.fromMillisecondsSinceEpoch(ts);
      if (dt.isAfter(todayStart)) {
        return DateFormat('HH:mm').format(dt);
      }
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: const Color(0xFF000000),
        title: const Text('Frequência & Presença', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
              ),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
                        const SizedBox(height: 16),
                        Text(_error!, style: const TextStyle(color: Colors.redAccent), textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadData,
                          child: const Text('Tentar Novamente'),
                        ),
                      ],
                    ),
                  ),
                )
              : _buildAttendanceContent(),
    );
  }

  Widget _buildAttendanceContent() {
    final member = _profile?['member'] ?? {};
    final hasFaceId = member['faceDescriptors'] != null;
    final checkedInToday = _isCheckedInToday();
    final todayTime = _getTodayCheckInTime();

    return RefreshIndicator(
      onRefresh: _loadData,
      color: ClientConfig.primaryColor,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Today Status Banner
            Card(
              color: checkedInToday ? Colors.green.withValues(alpha: 0.1) : const Color(0xFF121212),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: checkedInToday ? Colors.greenAccent.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.05),
                  width: 1.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  children: [
                    Icon(
                      checkedInToday ? Icons.check_circle : Icons.sports_mma_outlined,
                      size: 64,
                      color: checkedInToday ? Colors.greenAccent : ClientConfig.primaryColor,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      checkedInToday ? 'Frequência Confirmada Hoje!' : 'Treino de Hoje',
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      checkedInToday
                          ? 'Presença registrada hoje às $todayTime'
                          : 'Aproxime-se do Totem de Reconhecimento Facial na recepção para confirmar seu treino hoje.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                    if (checkedInToday) ...[
                      const SizedBox(height: 16),
                      Chip(
                        avatar: const Icon(
                          Icons.check_circle_outline,
                          color: Colors.greenAccent,
                          size: 16,
                        ),
                        label: const Text(
                          'Presença registrada com sucesso',
                          style: TextStyle(
                            color: Colors.greenAccent,
                            fontSize: 12,
                          ),
                        ),
                        backgroundColor:
                            Colors.greenAccent.withValues(alpha: 0.08),
                        side: BorderSide(
                          color: Colors.greenAccent.withValues(alpha: 0.3),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // FaceID configuration status
            Card(
              color: const Color(0xFF121212),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Material(color: Colors.transparent, child: ListTile(
                leading: Icon(
                  hasFaceId ? Icons.face_retouching_natural : Icons.face_unlock_outlined,
                  color: hasFaceId ? Colors.blueAccent : Colors.white30,
                  size: 28,
                ),
                title: Text(
                  hasFaceId ? 'FaceID Configurado' : 'Acesso Facial Pendente',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
                subtitle: Text(
                  hasFaceId
                      ? 'Reconhecimento biométrico automático liberado.'
                      : 'Cadastre sua foto no menu Perfil para fazer check-in sem digitar.',
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              )),
            ),
            const SizedBox(height: 28),

            // Timelines of check-ins
            const Text(
              'HISTÓRICO DE TREINOS',
              style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2),
            ),
            const SizedBox(height: 12),
            if (_attendanceList.isEmpty)
              const Card(
                color: Color(0xFF121212),
                child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Center(
                    child: Text(
                      'Nenhum treino registrado ainda.',
                      style: TextStyle(color: Colors.white30),
                    ),
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _attendanceList.length,
                itemBuilder: (context, index) {
                  final item = _attendanceList[index];
                  final int timestamp = item['timestamp'] ?? 0;
                  final String type = item['status'] ?? 'confirmed';

                  final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
                  final formattedDate = DateFormat("EEEE, dd/MM 'às' HH:mm", 'pt_BR').format(date);
                  final capitalizedDate = formattedDate[0].toUpperCase() + formattedDate.substring(1);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Material(
                      color: const Color(0xFF121212),
                      borderRadius: BorderRadius.circular(12),
                      child: Material(color: Colors.transparent, child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: ClientConfig.primaryColor.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.fitness_center_outlined, color: ClientConfig.primaryColor, size: 20),
                        ),
                        title: Text(
                          capitalizedDate,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        subtitle: Text(
                          type == 'manual' ? 'Presença confirmada pelo professor' : 'Presença facial automatizada',
                          style: const TextStyle(color: Colors.white54, fontSize: 11),
                        ),
                      )),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
