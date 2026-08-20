import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';

class ModalitiesListPage extends ConsumerStatefulWidget {
  const ModalitiesListPage({super.key});

  @override
  ConsumerState<ModalitiesListPage> createState() => _ModalitiesListPageState();
}

class _ModalitiesListPageState extends ConsumerState<ModalitiesListPage> {
  bool _isLoading = true;
  List<String> _modalities = [];
  List<dynamic> _classes = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) {
        throw Exception('Token não encontrado.');
      }

      // Fetch Classes for counting
      final classesResult = await client.query('categories:listByToken', {
        'token': token,
      });

      // Fetch Modalities from CT
      final ctData = await client.query('cts:getMyCT', {
        'token': token,
      });
      final List<String> mods = List<String>.from(ctData?['modalities'] ?? []);

      if (mounted) {
        setState(() {
          _classes = classesResult ?? [];
          _modalities = mods;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  void _navigateToModalityDetail(String modalityName) async {
    await context.push('/admin/academia/turmas/modalidade/detalhe', extra: modalityName);
  }

  void _navigateToModalityForm() async {
    final result = await context.push<bool>('/admin/academia/turmas/modalidade/formulario');
    if (result == true) {
      _loadAllData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Color(0xFF1F2937),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Lista de Modalidades',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
            onPressed: () => _navigateToModalityForm(),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _loadAllData,
            color: const Color(0xFF00F0FF),
            backgroundColor: const Color(0xFF09090B),
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                    ),
                  )
                : _error != null
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                          Center(
                            child: Text(
                              _error!,
                              style: const TextStyle(color: Colors.redAccent),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      )
                    : _buildModalitiesList(),
          ),
        ),
      ),
    );
  }

  Widget _buildModalitiesList() {
    if (_modalities.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.25),
          const Center(
            child: Text(
              'Nenhuma modalidade cadastrada',
              style: TextStyle(color: Colors.white54),
            ),
          ),
        ],
      );
    }
    return GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: MediaQuery.of(context).size.width >= 1100 ? 4 : (MediaQuery.of(context).size.width >= 800 ? 3 : (MediaQuery.of(context).size.width >= 600 ? 2 : 1)),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 110,
        ),
        itemCount: _modalities.length,
        itemBuilder: (context, index) {
          final mod = _modalities[index];
          // Count how many classes have this modality
          final classCount = _classes.where((c) {
            final mods = List<String>.from(c['modalities'] ?? []);
            return mods.contains(mod);
          }).length;

          return _buildListItem(
            title: mod,
            subtitle: '$classCount turmas vinculadas',
            trailingText: '',
            icon: Icons.sports_martial_arts,
            onTap: () => _navigateToModalityDetail(mod),
          );
        },
      );
  }

  Widget _buildListItem({
    required String title,
    required String subtitle,
    required String trailingText,
    IconData? icon,
    String? imageUrl,
    String? teacherName,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
  }) {
    Widget leadingWidget;

    if (imageUrl != null && imageUrl.isNotEmpty) {
      leadingWidget = CircleAvatar(
        radius: 22,
        backgroundColor: const Color(0xFF00F0FF).withValues(alpha: 0.2),
        backgroundImage: NetworkImage(imageUrl),
      );
    } else if (teacherName != null && teacherName.isNotEmpty && teacherName != 'Sem Instrutor') {
      final initial = teacherName.trim().substring(0, 1).toUpperCase();
      leadingWidget = CircleAvatar(
        radius: 22,
        backgroundColor: const Color(0xFF00F0FF),
        child: Text(
          initial,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      );
    } else {
      leadingWidget = Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(icon ?? Icons.person_outline, color: const Color(0xFF00F0FF)),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFF1F2937), width: 1.0),
          ),
          child: Material(color: Colors.transparent, child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            onTap: onTap,
            onLongPress: onLongPress,
            leading: leadingWidget,
            title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            subtitle: Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            isThreeLine: true,
            trailing: trailingText.isNotEmpty
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Icon(Icons.access_time, color: Colors.white38, size: 16),
                      const SizedBox(height: 4),
                      Text(trailingText, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  )
                : const Icon(Icons.chevron_right, color: Colors.white24),
          )),
        ),
      ),
    );
  }
}
