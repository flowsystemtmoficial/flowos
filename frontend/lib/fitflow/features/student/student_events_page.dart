import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../shared/pix_payment_bottom_sheet.dart';
import '../../core/config/client_config.dart';

class StudentEventsPage extends ConsumerStatefulWidget {
  const StudentEventsPage({super.key});

  @override
  ConsumerState<StudentEventsPage> createState() => _StudentEventsPageState();
}

class _StudentEventsPageState extends ConsumerState<StudentEventsPage> {
  bool _isLoading = true;
  String? _error;
  List<dynamic> _events = [];
  bool _isBusy = false;

  Color get _orange => ClientConfig.primaryColor;

  static const Map<String, Map<String, dynamic>> _typeMeta = {
    'graduation': {'label': 'Graduação', 'icon': Icons.military_tech_outlined, 'color': Color(0xFFFF6D00)},
    'tournament': {'label': 'Torneio', 'icon': Icons.emoji_events_outlined, 'color': Color(0xFFFFC107)},
    'seminar': {'label': 'Seminário', 'icon': Icons.school_outlined, 'color': Color(0xFF64B5F6)},
  };

  static const Map<String, Map<String, dynamic>> _regStatusMeta = {
    'pending': {'label': 'Aguardando aprovação', 'color': Color(0xFFFFC107), 'icon': Icons.hourglass_empty},
    'confirmed': {'label': 'Inscrição confirmada', 'color': Color(0xFF66BB6A), 'icon': Icons.check_circle_outline},
    'paid': {'label': 'Inscrição paga', 'color': Color(0xFF66BB6A), 'icon': Icons.paid_outlined},
    'cancelled': {'label': 'Cancelada', 'color': Color(0xFFEF5350), 'icon': Icons.cancel_outlined},
    'waitlist': {'label': 'Lista de espera', 'color': Color(0xFF616161), 'icon': Icons.queue_outlined},
    'checked_in': {'label': 'Check-in feito', 'color': Color(0xFF42A5F5), 'icon': Icons.how_to_reg},
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Sessão expirada.');
      final data = await client.query('events:listMyEvents', {'token': token});
      setState(() { _events = data ?? []; _isLoading = false; });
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

  Future<void> _register(dynamic event) async {
    setState(() => _isBusy = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final result = await client.mutation('events:registerInternal', {
        'token': token,
        'eventId': event['_id'],
      });

      if (result != null && result['needsPayment'] == true) {
        final checkout = await client.action('eventPayments:createEventPaymentCheckout', {
          'token': token,
          'registrationId': result['registrationId'],
        });
        final String? paymentId = checkout != null ? checkout['paymentId']?.toString() : null;
        if (paymentId != null && mounted) {
          final paid = await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (context) => PixPaymentBottomSheet(paymentId: paymentId),
          );
          if (paid == true && mounted) {
            _showSnack('Pagamento confirmado! Inscrição concluída.');
          }
        }
      } else {
        final status = result?['status'];
        _showSnack(status == 'waitlist' ? 'Você entrou na lista de espera!' : 'Inscrição realizada com sucesso!');
      }
      unawaited(_load());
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
      final msg = isNetwork
          ? 'Sem conexão com a internet. Verifique sua conexão e tente novamente.'
          : e.toString().replaceAll('Exception: ', '');
      _showSnack(msg, isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _cancel(String registrationId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Cancelar inscrição?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text('Deseja cancelar sua inscrição neste evento?', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Não', style: TextStyle(color: Colors.white54))),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red), child: const Text('Sim, cancelar', style: TextStyle(color: Colors.white))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _isBusy = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Sessão expirada.');
      await client.mutation('events:cancelMyRegistration', {'token': token, 'registrationId': registrationId});
      _showSnack('Inscrição cancelada.');
      unawaited(_load());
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
      final msg = isNetwork
          ? 'Sem conexão com a internet. Verifique sua conexão e tente novamente.'
          : e.toString().replaceAll('Exception: ', '');
      _showSnack(msg, isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red.shade900 : const Color(0xFF1A1A1A),
    ));
  }

  String _formatDate(int ts) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ts);
    final months = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];
    return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year} · ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  int? _asMs(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  List<dynamic> get _upcoming {
    final now = DateTime.now().millisecondsSinceEpoch;
    return _events.where((e) {
      final endsAt = _asMs(e['endsAt']);
      return endsAt == null || endsAt > now;
    }).toList();
  }

  List<dynamic> get _past {
    final now = DateTime.now().millisecondsSinceEpoch;
    return _events.where((e) {
      final endsAt = _asMs(e['endsAt']);
      return endsAt != null && endsAt <= now;
    }).toList();
  }

  void _addToCalendar(dynamic event) {
    final startsAt = _asMs(event['startsAt']);
    if (startsAt == null) return;
    final endsAt = _asMs(event['endsAt']);
    final Event calendarEvent = Event(
      title: event['title'] ?? 'Evento FightFlow',
      description: event['description'] ?? '',
      location: event['location'] ?? '',
      startDate: DateTime.fromMillisecondsSinceEpoch(startsAt),
      endDate: endsAt != null
          ? DateTime.fromMillisecondsSinceEpoch(endsAt)
          : DateTime.fromMillisecondsSinceEpoch(startsAt).add(const Duration(hours: 2)),
    );

    Add2Calendar.addEvent2Cal(calendarEvent);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: _isLoading
                      ? Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(_orange)))
                      : _error != null
                          ? _buildError()
                          : RefreshIndicator(
                              onRefresh: _load,
                              color: _orange,
                              backgroundColor: const Color(0xFF1A1A1A),
                              child: _buildList(),
                            ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 12, 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70, size: 20),
            onPressed: () => context.pop(),
            tooltip: 'Voltar',
          ),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _orange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _orange.withValues(alpha: 0.25)),
            ),
            child: Icon(Icons.event_note_outlined, color: _orange, size: 22),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Eventos', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: -0.5)),
                Text('Inscreva-se em eventos do CT', style: TextStyle(color: Colors.white38, fontSize: 12)),
              ],
            ),
          ),
          IconButton(icon: const Icon(Icons.refresh, color: Colors.white38, size: 20), onPressed: _load),
        ],
      ),
    );
  }

  Widget _buildList() {
    final upcoming = _upcoming;
    final past = _past;

    if (upcoming.isEmpty && past.isEmpty) {
      return ListView(children: [
        const SizedBox(height: 80),
        Center(child: Column(
          children: [
            Container(padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(shape: BoxShape.circle,
                color: _orange.withValues(alpha: 0.08),
                border: Border.all(color: _orange.withValues(alpha: 0.2))),
              child: Icon(Icons.event_outlined, color: _orange, size: 40)),
            const SizedBox(height: 20),
            const Text('Nenhum evento agendado', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Fique atento! Novos eventos\naparecerão aqui quando publicados.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 13)),
          ],
        )),
      ]);
    }

    final totalItems = (upcoming.isNotEmpty ? upcoming.length + 1 : 0) + (past.isNotEmpty ? past.length + 1 : 0);

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      itemCount: totalItems,
      itemBuilder: (context, index) {
        if (upcoming.isNotEmpty) {
          if (index == 0) return Padding(padding: const EdgeInsets.only(bottom: 10), child: _sectionLabel('PRÓXIMOS'));
          if (index <= upcoming.length) return _buildEventCard(upcoming[index - 1], isPast: false);
        }

        final pastIndexStart = upcoming.isNotEmpty ? upcoming.length + 1 : 0;
        if (past.isNotEmpty) {
          if (index == pastIndexStart) return Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: _sectionLabel('JÁ REALIZADOS'));
          return _buildEventCard(past[index - pastIndexStart - 1], isPast: true);
        }
        return const SizedBox.shrink();
      },
    );
  }

  Widget _sectionLabel(String text) {
    return Text(text, style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5));
  }

  Widget _buildEventCard(dynamic event, {required bool isPast}) {
    final type = event['type'] as String? ?? 'seminar';
    final typeMeta = _typeMeta[type] ?? _typeMeta['seminar']!;
    final typeColor = typeMeta['color'] as Color;
    final reg = event['myRegistration'] as Map<String, dynamic>?;
    final regStatus = reg?['status'] as String?;
    final regMeta = regStatus != null ? (_regStatusMeta[regStatus] ?? _regStatusMeta['pending']!) : null;
    final priceCents = _asMs(event['priceCents']);
    final isFree = priceCents == null || priceCents <= 0;
    final startsAt = _asMs(event['startsAt']);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (event['coverUrl'] != null && (event['coverUrl'] as String).isNotEmpty)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              child: SizedBox(
                height: 120, width: double.infinity,
                child: Stack(fit: StackFit.expand, children: [
                  Image.network(
                    event['coverUrl'], 
                    fit: BoxFit.cover,
                    cacheWidth: 800,
                    errorBuilder: (_, _, _) => Container(color: Colors.white.withValues(alpha: 0.03)),
                  ),
                  Container(decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black.withValues(alpha: 0.5)]))),
                ]),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(color: typeColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(7)),
                    child: Icon(typeMeta['icon'] as IconData, color: typeColor, size: 13)),
                  const SizedBox(width: 7),
                  Text(typeMeta['label'] as String, style: TextStyle(color: typeColor, fontWeight: FontWeight.bold, fontSize: 11)),
                  const Spacer(),
                  if (!isFree)
                    Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: _orange.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                      child: Text('R\$ ${((priceCents ?? 0) / 100).toStringAsFixed(2)}',
                          style: TextStyle(color: _orange, fontSize: 10, fontWeight: FontWeight.bold)))
                  else
                    Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFF66BB6A).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                      child: const Text('Gratuito', style: TextStyle(color: Color(0xFF66BB6A), fontSize: 10, fontWeight: FontWeight.bold))),
                ]),
                const SizedBox(height: 8),
                Text(event['title'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold), maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                if (startsAt != null)
                  Row(children: [
                    const Icon(Icons.calendar_today_outlined, size: 11, color: Colors.white38),
                    const SizedBox(width: 5),
                    Text(_formatDate(startsAt), style: const TextStyle(color: Colors.white54, fontSize: 11)),
                  ]),
                if (event['location'] != null && (event['location'] as String).isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(children: [
                    const Icon(Icons.place_outlined, size: 11, color: Colors.white38),
                    const SizedBox(width: 5),
                    Expanded(child: Text(event['location'], style: const TextStyle(color: Colors.white54, fontSize: 11), overflow: TextOverflow.ellipsis)),
                  ]),
                ],
                if (regMeta != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: (regMeta['color'] as Color).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: (regMeta['color'] as Color).withValues(alpha: 0.3)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(regMeta['icon'] as IconData, size: 12, color: regMeta['color'] as Color),
                      const SizedBox(width: 5),
                      Text(regMeta['label'] as String, style: TextStyle(color: regMeta['color'] as Color, fontSize: 11, fontWeight: FontWeight.bold)),
                    ]),
                  ),
                ],
                if (!isPast) ...[
                  const SizedBox(height: 12),
                  const Divider(color: Colors.white10, height: 1),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (reg == null || regStatus == 'cancelled')
                        ElevatedButton(
                          onPressed: _isBusy ? null : () => _register(event),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _orange, foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 0,
                          ),
                          child: _isBusy
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Text('Inscrever-se', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        )
                      else if (regStatus != 'checked_in' && regStatus != 'cancelled') ...[
                        TextButton.icon(
                          onPressed: _isBusy ? null : () => _cancel(reg['_id']),
                          icon: const Icon(Icons.cancel_outlined, size: 15, color: Color(0xFFEF5350)),
                          label: const Text('Cancelar', style: TextStyle(color: Color(0xFFEF5350), fontSize: 12)),
                        ),
                        if (regStatus == 'pending' && reg['paymentId'] != null) ...[
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: _isBusy ? null : () async {
                              final paid = await showModalBottomSheet<bool>(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (context) => PixPaymentBottomSheet(paymentId: reg['paymentId']),
                              );
                              if (paid == true && mounted) {
                                _showSnack('Pagamento confirmado! Inscrição concluída.');
                                unawaited(_load());
                              }
                            },
                            icon: const Icon(Icons.qr_code, size: 14, color: Colors.white),
                            label: const Text('Pagar Pix', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _orange,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              elevation: 0,
                            ),
                          ),
                        ],
                      ],
                      // Add to Calendar Button
                      IconButton(
                        onPressed: () => _addToCalendar(event),
                        icon: const Icon(Icons.calendar_today_rounded, color: Colors.white38, size: 20),
                        tooltip: 'Adicionar à agenda',
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }



  Widget _buildError() {
    return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Icon(Icons.cloud_off_outlined, color: Colors.redAccent, size: 48),
      const SizedBox(height: 16),
      Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54)),
      const SizedBox(height: 20),
      ElevatedButton(onPressed: _load, style: ElevatedButton.styleFrom(backgroundColor: _orange),
          child: const Text('Tentar Novamente', style: TextStyle(color: Colors.white))),
    ]));
  }
}
