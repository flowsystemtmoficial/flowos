import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';

class ResultsTestimonialsListPage extends ConsumerStatefulWidget {
  const ResultsTestimonialsListPage({super.key});

  @override
  ConsumerState<ResultsTestimonialsListPage> createState() => _ResultsTestimonialsListPageState();
}

class _ResultsTestimonialsListPageState extends ConsumerState<ResultsTestimonialsListPage> {
  bool _isLoading = true;
  String? _error;
  List<dynamic> _testimonials = [];
  String _testimonialFilter = 'pending';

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

      if (token == null) throw Exception('Token não encontrado.');

      final testimonialsRes = await client.query('testimonials:listByCT', {'token': token});

      if (mounted) {
        setState(() {
          _testimonials = testimonialsRes ?? [];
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

  Future<void> _updateTestimonialStatus(String id, String status) async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('testimonials:updateStatus', {
        'token': token,
        'id': id,
        'status': status,
      });

      await _loadData();

      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text(
            status == 'approved'
                ? 'Depoimento aprovado com sucesso!'
                : 'Depoimento rejeitado.',
          ),
          backgroundColor:
              status == 'approved' ? Colors.green : Colors.redAccent,
        ),
      );
    } catch (e) {
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text(
            'Erro ao atualizar status: ${e.toString().replaceAll('Exception: ', '')}',
          ),
        ),
      );
    }
  }

  Widget _buildFilterChip(
    String key,
    String label,
    int count,
    Color activeColor,
  ) {
    final isSelected = _testimonialFilter == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _testimonialFilter = key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? activeColor.withValues(alpha: 0.15)
                : Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? activeColor.withValues(alpha: 0.3)
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                count.toString(),
                style: TextStyle(
                  color: isSelected ? activeColor : Colors.white70,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? activeColor : Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount =
        _testimonials.where((t) => t['status'] == 'pending').length;
    final approvedCount =
        _testimonials.where((t) => t['status'] == 'approved').length;
    final rejectedCount =
        _testimonials.where((t) => t['status'] == 'rejected').length;

    final filtered =
        _testimonials.where((t) => t['status'] == _testimonialFilter).toList();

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
          'Depoimentos',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: _loadData,
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                  ),
                )
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                  : Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Row(
                            children: [
                              _buildFilterChip('pending', 'Pendentes', pendingCount, Colors.amberAccent),
                              const SizedBox(width: 8),
                              _buildFilterChip('approved', 'Aprovados', approvedCount, Colors.greenAccent),
                              const SizedBox(width: 8),
                              _buildFilterChip('rejected', 'Rejeitados', rejectedCount, Colors.redAccent),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: filtered.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        _testimonialFilter == 'pending'
                                            ? Icons.check_circle_outline
                                            : _testimonialFilter == 'approved'
                                                ? Icons.rate_review_outlined
                                                : Icons.block_outlined,
                                        size: 48,
                                        color: Colors.white24,
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        _testimonialFilter == 'pending'
                                            ? 'Nenhum depoimento aguardando moderação'
                                            : _testimonialFilter == 'approved'
                                                ? 'Nenhum depoimento aprovado ainda'
                                                : 'Nenhum depoimento rejeitado',
                                        style: const TextStyle(
                                          color: Colors.white38,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : ListView.builder(
                                  physics: const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                                  itemCount: filtered.length,
                                  itemBuilder: (context, index) {
                                    final t = filtered[index];
                                    final id = t['_id'] as String;
                                    final rating = (t['rating'] as num?)?.toInt() ?? 5;
                                    final studentName = t['studentName'] ?? 'Aluno';
                                    final title = t['title'] ?? '';
                                    final text = t['text'] ?? '';

                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 16),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(24),
                                        child: BackdropFilter(
                                          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(alpha: 0.03),
                                              borderRadius: BorderRadius.circular(24),
                                              border: Border.all(
                                                color: Colors.white.withValues(alpha: 0.08),
                                                width: 1.0,
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(16.0),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.spaceBetween,
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          studentName,
                                                          style: const TextStyle(
                                                            color: Colors.white,
                                                            fontWeight: FontWeight.bold,
                                                            fontSize: 14,
                                                          ),
                                                        ),
                                                      ),
                                                      Row(
                                                        children: List.generate(5, (starIdx) {
                                                          return Icon(
                                                            starIdx < rating
                                                                ? Icons.star
                                                                : Icons.star_border,
                                                            color: const Color(0xFFFFCA28),
                                                            size: 16,
                                                          );
                                                        }),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 12),
                                                  if (title.isNotEmpty) ...[
                                                    Text(
                                                      title,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 13,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                  ],
                                                  Text(
                                                    text,
                                                    style: const TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 13,
                                                      height: 1.4,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 16),
                                                  Row(
                                                    mainAxisAlignment: MainAxisAlignment.end,
                                                    children: [
                                                      if (_testimonialFilter != 'rejected')
                                                        TextButton.icon(
                                                          onPressed: () =>
                                                              _updateTestimonialStatus(
                                                                  id, 'rejected'),
                                                          icon: const Icon(
                                                            Icons.close,
                                                            color: Colors.redAccent,
                                                            size: 16,
                                                          ),
                                                          label: const Text(
                                                            'Rejeitar',
                                                            style: TextStyle(
                                                              color: Colors.redAccent,
                                                              fontSize: 12,
                                                            ),
                                                          ),
                                                        ),
                                                      if (_testimonialFilter != 'rejected' &&
                                                          _testimonialFilter != 'approved')
                                                        const SizedBox(width: 8),
                                                      if (_testimonialFilter != 'approved')
                                                        ElevatedButton.icon(
                                                          onPressed: () =>
                                                              _updateTestimonialStatus(
                                                                  id, 'approved'),
                                                          icon: const Icon(
                                                            Icons.check,
                                                            color: Colors.black,
                                                            size: 16,
                                                          ),
                                                          label: const Text(
                                                            'Aprovar',
                                                            style: TextStyle(
                                                              color: Colors.black,
                                                              fontSize: 12,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                          style: ElevatedButton.styleFrom(
                                                            backgroundColor:
                                                                const Color(0xFF00F0FF),
                                                            shape: RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius.circular(8),
                                                            ),
                                                            padding: const EdgeInsets.symmetric(
                                                              horizontal: 16,
                                                              vertical: 8,
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}
