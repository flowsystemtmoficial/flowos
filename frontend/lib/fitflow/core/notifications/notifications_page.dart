import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../auth/auth_provider.dart';
import '../config/client_config.dart';
import '../../../core/widgets/flow_app_bar_title.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  List<dynamic>? _notifications;
  String? _error;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _fetchNotifications();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _fetchNotifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // Attempt to fetch notifications from Convex
      // Note: If the 'notifications:list' query doesn't exist yet, this will fail
      // We should handle the case where it might not be implemented on the backend yet
      final data = await client.query('notifications:list', {
        'token': token,
      });

      if (mounted) {
        setState(() {
          _notifications = data;
          _isLoading = false;
        });
        unawaited(_animationController.forward());
      }

      // Mark all as read in the background
      unawaited(client.mutation('notifications:markAllAsRead', {
        'token': token,
      }).catchError((e) {
        debugPrint('Erro ao marcar notificações como lidas: $e');
      }));
    } catch (e) {
      if (mounted) {
        setState(() {
          // If the query is missing, we'll show an empty state or a friendly message
          if (e.toString().contains('Function not found')) {
            _notifications = [];
            _isLoading = false;
          } else {
            _error = e.toString().replaceAll('Exception: ', '');
            _isLoading = false;
          }
        });
      }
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
        title: FlowAppBarTitle(
          title: 'Notificações',
          icon: Icons.notifications_none_rounded,
          gradientColors: [ClientConfig.primaryColor, ClientConfig.primaryColor.withValues(alpha: 0.7)],
        ),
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
      ),
      body: Stack(
        children: [
          // Background Glow
          
          
          _isLoading
              ? Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
                  ),
                )
              : _error != null
                  ? _buildErrorState()
                  : (_notifications == null || _notifications!.isEmpty)
                      ? _buildEmptyState()
                      : _buildNotificationsList(),
        ],
      ),
    );
  }

  Widget _buildNotificationsList() {
    return RefreshIndicator(
      onRefresh: _fetchNotifications,
      color: ClientConfig.primaryColor,
      backgroundColor: const Color(0xFF16161C),
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + kToolbarHeight + 16, 16, 40),
        itemCount: _notifications!.length,
        itemBuilder: (context, index) {
          final notification = _notifications![index];
          return _buildNotificationItem(notification, index);
        },
      ),
    );
  }

  Widget _buildNotificationItem(dynamic notification, int index) {
    final title = notification['title'] ?? 'Sem título';
    final body = notification['message'] ?? '';
    final type = notification['type']?.toString() ?? '';
    final createdAt = notification['_creationTime'] != null 
        ? DateTime.fromMillisecondsSinceEpoch(notification['_creationTime'].toInt())
        : DateTime.now();
    final timeStr = DateFormat('dd/MM HH:mm').format(createdAt);
    final isRead = notification['status'] == 'read';
    final iconData = switch (type) {
      'billing_late' => Icons.warning_amber_rounded,
      'billing_pending' => Icons.payments_outlined,
      'admin_new_student' => Icons.person_add_alt_1_rounded,
      'admin_payment_paid' => Icons.pix_rounded,
      'admin_billing_digest' => Icons.insights_rounded,
      _ => isRead ? Icons.notifications_none_rounded : Icons.notifications_active_rounded,
    };
    final iconColor = switch (type) {
      'billing_late' => Colors.redAccent,
      'billing_pending' => const Color(0xFFFF9100),
      'admin_new_student' => ClientConfig.primaryColor,
      'admin_payment_paid' => const Color(0xFF00E676),
      'admin_billing_digest' => const Color(0xFFFF9100),
      _ => isRead ? Colors.white54 : ClientConfig.primaryColor,
    };

    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        final animationValue = CurvedAnimation(
          parent: _animationController,
          curve: Interval(
            (index * 0.05).clamp(0.0, 1.0),
            ((index * 0.05) + 0.4).clamp(0.0, 1.0),
            curve: Curves.easeOut,
          ),
        ).value;

        return Opacity(
          opacity: animationValue,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - animationValue)),
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isRead ? Colors.white.withValues(alpha: 0.03) : ClientConfig.primaryColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isRead ? Colors.white.withValues(alpha: 0.06) : ClientConfig.primaryColor.withValues(alpha: 0.2),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                // Future: handle marking as read or detail view
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        iconData,
                        color: iconColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  style: GoogleFonts.outfit(
                                    color: isRead ? Colors.white70 : Colors.white,
                                    fontWeight: isRead ? FontWeight.w500 : FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Text(
                                timeStr,
                                style: const TextStyle(color: Colors.white38, fontSize: 11),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            body,
                            style: GoogleFonts.inter(
                              color: isRead ? Colors.white38 : Colors.white70,
                              fontSize: 14,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.notifications_off_outlined,
              size: 64,
              color: Colors.white.withValues(alpha: 0.1),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Nenhuma notificação',
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Você está em dia com tudo!',
            style: GoogleFonts.inter(
              color: Colors.white38,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 32),
          TextButton.icon(
            onPressed: _fetchNotifications,
            icon: Icon(Icons.refresh_rounded, color: ClientConfig.primaryColor),
            label: Text(
              'Atualizar',
              style: GoogleFonts.outfit(color: ClientConfig.primaryColor, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 48),
            const SizedBox(height: 16),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _fetchNotifications,
              style: ElevatedButton.styleFrom(
                backgroundColor: ClientConfig.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                'Tentar novamente',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
