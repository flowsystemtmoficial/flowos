import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'business_leads_screen.dart';
import 'triforce_maps_lead_extraction_screen.dart';

class _ChatItem {
  final String id;
  final String name;
  final String initials;
  final Color avatarColor;
  final String lastMessage;
  final String time;
  final int unreadCount;
  final String attendant;
  final String channel;
  final String? profilePictureUrl;
  final String mode; // 'human' ou 'automatic'
  final String? serviceStatus;
  final List<_ChatMessage> messages;

  _ChatItem({
    required this.id,
    required this.name,
    required this.initials,
    required this.avatarColor,
    required this.lastMessage,
    required this.time,
    this.unreadCount = 0,
    this.attendant = 'Atendente',
    this.channel = 'whatsapp',
    this.profilePictureUrl,
    this.mode = 'automatic',
    this.serviceStatus,
    required this.messages,
  });

  _ChatItem copyWith({
    String? name,
    String? initials,
    Color? avatarColor,
    String? lastMessage,
    String? time,
    int? unreadCount,
    String? attendant,
    String? channel,
    String? profilePictureUrl,
    String? mode,
    String? serviceStatus,
  }) {
    return _ChatItem(
      id: id,
      name: name ?? this.name,
      initials: initials ?? this.initials,
      avatarColor: avatarColor ?? this.avatarColor,
      lastMessage: lastMessage ?? this.lastMessage,
      time: time ?? this.time,
      unreadCount: unreadCount ?? this.unreadCount,
      attendant: attendant ?? this.attendant,
      channel: channel ?? this.channel,
      profilePictureUrl: profilePictureUrl ?? this.profilePictureUrl,
      mode: mode ?? this.mode,
      serviceStatus: serviceStatus ?? this.serviceStatus,
      messages: messages,
    );
  }
}

class _ChatMessage {
  final String id;
  final String text;
  final bool isMe; // true = atendente (direita), false = cliente (esquerda)
  final String time;
  final bool isAudio;
  final String? audioDuration;
  final bool isInternalNote;
  final DateTime date;

  const _ChatMessage({
    required this.id,
    required this.text,
    required this.isMe,
    required this.time,
    this.isAudio = false,
    this.audioDuration,
    this.isInternalNote = false,
    required this.date,
  });
}

class TriforceOperacaoScreen extends ConsumerStatefulWidget {
  final int initialTab; // 0 = Atendimento, 1 = Conexões (WhatsApp & Instagram), 2 = Leads & Diagnósticos, 3 = Extração Google Maps
  final String? initialNiche;
  final String? initialCity;
  final String? initialMarketId;

  const TriforceOperacaoScreen({
    super.key,
    this.initialTab = 0,
    this.initialNiche,
    this.initialCity,
    this.initialMarketId,
  });

  @override
  ConsumerState<TriforceOperacaoScreen> createState() => _TriforceOperacaoScreenState();
}

class _TriforceOperacaoScreenState extends ConsumerState<TriforceOperacaoScreen> {
  late int _activeTab; // 0: Atendimento, 1: Canais & Conexões, 2: Leads & Diagnósticos, 3: Extração Maps
  int _conexoesSubTab = 0; // 0: WhatsApp, 1: Instagram
  static const String _appContext = 'triforce'; // Instância e canal 100% isolados para o Triforce (Operação)
  String _channelFilter = 'all'; // 'all', 'whatsapp', 'instagram'
  String _statusFilter = 'all'; // 'all', 'unread', 'human'
  String _searchQuery = '';
  String _activeMessageTab = 'resposta'; // 'resposta', 'nota'
  bool _loading = false;
  bool _sending = false;
  final Map<String, DateTime> _historySyncedAt = {};
  final Set<String> _loadingChats = {};

  List<_ChatItem> _conversations = [];
  _ChatItem? _selectedChat;

  Timer? _pollingTimer;
  Timer? _qrTimer;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();

  // Estado de conexão do WhatsApp
  bool _loadingConfig = false;
  bool _isWhatsappConnected = false;
  String _connectedPhone = '';
  String _instanceName = 'WhatsApp da Operação';
  Map<String, dynamic>? _qrData;
  bool _refreshingQr = false;

  // Estado de conexão do Instagram Direct
  bool _loadingIgConfig = false;
  bool _isInstagramConnected = false;
  bool _isInstagramReady = false;
  bool _isInstagramEnabled = false;
  String _instagramUsername = '';
  String? _igLastError;
  Map<String, dynamic> _igConfig = {};
  String? _igAuthUrl;
  bool _igBusy = false;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    _loadWhatsappConfig();
    _loadInstagramConfig();
    _loadBackendConversations();

    // Polling a cada 5 segundos para novas mensagens
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) {
        _loadBackendConversations(silent: true);
        if (_selectedChat != null) {
          _loadMessagesForChat(_selectedChat!, silent: true);
        }
      }
    });
  }

  @override
  void didUpdateWidget(covariant TriforceOperacaoScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab && _activeTab != widget.initialTab) {
      setState(() => _activeTab = widget.initialTab);
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _qrTimer?.cancel();
    _messageController.dispose();
    _chatScrollController.dispose();
    super.dispose();
  }

  Future<dynamic> _call(String method, String path, Map<String, dynamic> args) async {
    final client = ref.read(convexClientProvider);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_jwt_token');
    final payload = {
      ...args,
      if (token != null && token.isNotEmpty) 'token': token,
      'appContext': _appContext,
    };
    if (method == 'action') return client.action(path, payload);
    if (method == 'mutation') return client.mutation(path, payload);
    return client.query(path, payload);
  }

  // --- CARREGAR CONFIGURAÇÃO DO WHATSAPP ---
  Future<void> _loadWhatsappConfig() async {
    setState(() => _loadingConfig = true);
    try {
      final config = await _call('query', 'communications:getConfig', {});
      if (config is Map && mounted) {
        setState(() {
          _isWhatsappConnected = config['state'] == 'open';
          _connectedPhone = config['phoneNumber']?.toString() ?? config['phone']?.toString() ?? '';
          _instanceName = config['instanceName']?.toString() ?? 'WhatsApp da Operação';
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar config WhatsApp: $e');
    } finally {
      if (mounted) setState(() => _loadingConfig = false);
    }
  }

  // --- CARREGAR CONFIGURAÇÃO DO INSTAGRAM ---
  Future<void> _loadInstagramConfig() async {
    setState(() => _loadingIgConfig = true);
    try {
      final res = await _call('query', 'communications:getInstagramConfig', {});
      if (res is Map && mounted) {
        setState(() {
          _igConfig = Map<String, dynamic>.from(res);
          _isInstagramConnected = _igConfig['connected'] == true;
          _isInstagramReady = _igConfig['configured'] == true;
          _isInstagramEnabled = _igConfig['enabled'] == true;
          _instagramUsername = _igConfig['username']?.toString() ?? '';
          _igLastError = _igConfig['lastError']?.toString();
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar config Instagram: $e');
    } finally {
      if (mounted) setState(() => _loadingIgConfig = false);
    }
  }

  // --- CONECTAR INSTAGRAM (OAUTH DA META) ---
  Future<void> _connectInstagram() async {
    setState(() {
      _igBusy = true;
      _igAuthUrl = null;
    });
    try {
      final result = await _call('action', 'communications:connectInstagram', {});
      if (result is Map && result['url'] != null) {
        final url = result['url'].toString();
        _igAuthUrl = url;
        final uri = Uri.tryParse(url);
        if (uri != null) {
          final launched = await launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
            webOnlyWindowName: '_blank',
          );
          if (!launched && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Clique no botão para abrir a autorização da Meta.')),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao iniciar conexão do Instagram: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _igBusy = false);
    }
  }

  Future<void> _openInstagramAuth() async {
    if (_igAuthUrl == null) return;
    final uri = Uri.tryParse(_igAuthUrl!);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
    }
  }

  Future<void> _toggleInstagramAutomation(bool val) async {
    setState(() => _igBusy = true);
    try {
      await _call('mutation', 'communications:updateInstagramConfig', {'enabled': val});
      await _loadInstagramConfig();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(val ? '✅ Atendimento por DM no Instagram ativado!' : '⏸️ Atendimento por DM pausado.'),
            backgroundColor: val ? const Color(0xFF22C55E) : Colors.amber.shade800,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao atualizar: $e')));
      }
    } finally {
      if (mounted) setState(() => _igBusy = false);
    }
  }

  Future<void> _disconnectInstagram() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Desconectar Instagram?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'O histórico de conversas será preservado, mas novos envios e respostas via Direct serão interrompidos.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Desconectar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      setState(() => _igBusy = true);
      try {
        await _call('mutation', 'communications:disconnectInstagram', {});
        await _loadInstagramConfig();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Instagram desconectado.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao desconectar: $e')));
        }
      } finally {
        if (mounted) setState(() => _igBusy = false);
      }
    }
  }

  // --- GERAR / REFRESH QR CODE ---
  Future<void> _generateQrCode() async {
    if (_refreshingQr) return;
    setState(() {
      _refreshingQr = true;
      _qrData = null;
    });

    try {
      dynamic qrResult;
      try {
        qrResult = await _call('action', 'communications:connect', {'replaceConnection': false});
      } catch (_) {
        qrResult = await _call('action', 'communications:getConnectionQr', {});
      }
      if (qrResult is Map && mounted) {
        setState(() {
          _qrData = Map<String, dynamic>.from(qrResult);
          if (_qrData!['state'] == 'open') {
            _isWhatsappConnected = true;
            _qrData = null;
            _qrTimer?.cancel();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('🎉 WhatsApp conectado com sucesso!'),
                backgroundColor: Color(0xFF22C55E),
              ),
            );
          }
        });

        // Inicia loop de verificação automática a cada 5s até conectar
        _qrTimer?.cancel();
        if (_qrData != null && !_isWhatsappConnected) {
          _qrTimer = Timer.periodic(const Duration(seconds: 5), (_) => _pollQrStatus());
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível obter o QR Code: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshingQr = false);
    }
  }

  Future<void> _pollQrStatus() async {
    if (!mounted || _isWhatsappConnected) {
      _qrTimer?.cancel();
      return;
    }
    try {
      final qrResult = await _call('action', 'communications:getConnectionQr', {});
      if (qrResult is Map && mounted) {
        final state = qrResult['state'];
        if (state == 'open') {
          _qrTimer?.cancel();
          setState(() {
            _isWhatsappConnected = true;
            _qrData = null;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('🎉 WhatsApp pareado e conectado com sucesso!'),
              backgroundColor: Color(0xFF22C55E),
            ),
          );
          _loadWhatsappConfig();
          _loadBackendConversations();
        } else if (qrResult['code'] != null || qrResult['base64'] != null) {
          setState(() {
            _qrData = Map<String, dynamic>.from(qrResult);
          });
        }
      }
    } catch (_) {}
  }

  // --- CARREGAR CONVERSAS DO BACKEND ---
  Future<void> _loadBackendConversations({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final remoteList = await _call('query', 'communications:listConversations', {'provider': 'all'});
      if (remoteList is List && mounted) {
        final List<_ChatItem> loaded = [];
        for (var i = 0; i < remoteList.length; i++) {
          final c = Map<String, dynamic>.from(remoteList[i]);
          final provider = c['provider']?.toString() ?? 'whatsapp';
          final phone = provider == 'instagram' ? 'Instagram' : '${c['remoteJid'] ?? ''}'.split('@').first;
          final contactName = c['contactName']?.toString().trim();
          final memberName = c['memberName']?.toString().trim();
          final rawName = (memberName != null && memberName.isNotEmpty)
              ? memberName
              : ((contactName != null && contactName.isNotEmpty) ? contactName : phone);
          final name = rawName.isNotEmpty ? rawName : (provider == 'instagram' ? 'Contato Instagram' : 'Contato WhatsApp');
          final initials = name.trim().isNotEmpty
              ? name.trim().split(' ').where((e) => e.isNotEmpty).map((e) => e[0]).take(2).join().toUpperCase()
              : (provider == 'instagram' ? 'IG' : 'WA');
          final lastBody = (c['lastBody'] ?? (c['mode'] == 'human' ? 'Atendimento manual' : 'Atendimento automático')).toString();

          final date = DateTime.tryParse('${c['lastMessageAt'] ?? c['updatedAt']}')?.toLocal();
          final time = date == null
              ? 'Hoje'
              : '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

          final rawUnread = c['unreadCount'];
          final unreadCount = rawUnread is int ? rawUnread : (int.tryParse('$rawUnread') ?? (c['unread'] == true ? 1 : 0));

          final existing = _conversations.where((x) => x.id == c['id']).firstOrNull;

          loaded.add(_ChatItem(
            id: (c['id'] ?? 'c_$i').toString(),
            name: name,
            initials: initials,
            avatarColor: Colors.primaries[i % Colors.primaries.length],
            lastMessage: lastBody,
            time: time,
            unreadCount: unreadCount,
            attendant: c['assignedTo']?.toString() ?? (c['mode'] == 'human' ? 'Você' : 'Bot'),
            channel: provider,
            profilePictureUrl: c['profilePictureUrl']?.toString(),
            mode: c['mode']?.toString() ?? 'automatic',
            serviceStatus: c['serviceStatus']?.toString(),
            messages: existing?.messages ?? [],
          ));
        }

        setState(() {
          _conversations = loaded;
          if (_selectedChat != null) {
            _selectedChat = _conversations.where((x) => x.id == _selectedChat!.id).firstOrNull;
          }
        });
      }
    } catch (e) {
      debugPrint('Erro ao listar conversas da Operação: $e');
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  void _markChatAsRead(String conversationId) {
    _call('mutation', 'communications:markAsRead', {'conversationId': conversationId}).catchError((_) => null);
  }

  // --- CARREGAR MENSAGENS DE UMA CONVERSA ---
  Future<void> _loadMessagesForChat(_ChatItem chat, {bool silent = false, bool followLatest = false}) async {
    if (_loadingChats.contains(chat.id)) return;
    _loadingChats.add(chat.id);

    try {
      final remoteMsgs = await _call('query', 'communications:listMessages', {'conversationId': chat.id});
      if (remoteMsgs is List && mounted) {
        final List<_ChatMessage> msgs = [];
        for (final item in remoteMsgs) {
          final outgoing = item['direction'] == 'out';
          final date = DateTime.tryParse('${item['sentAt'] ?? item['createdAt']}')?.toLocal() ?? DateTime.now();
          final time = '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
          final isAudio = item['kind'] == 'audio';
          final text = (item['body'] ?? (isAudio ? '🎙 Áudio WhatsApp' : '')).toString();

          msgs.add(_ChatMessage(
            id: '${item['id']}',
            text: text,
            isMe: outgoing,
            time: time,
            isAudio: isAudio,
            audioDuration: isAudio ? '0:15' : null,
            date: date,
          ));
        }

        setState(() {
          chat.messages.clear();
          chat.messages.addAll(msgs);
        });

        if (followLatest && _selectedChat?.id == chat.id) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _selectedChat?.id == chat.id && _chatScrollController.hasClients) {
              _chatScrollController.jumpTo(_chatScrollController.position.maxScrollExtent);
            }
          });
        }
      }
    } catch (e) {
      debugPrint('Erro ao carregar mensagens do chat: $e');
    } finally {
      _loadingChats.remove(chat.id);
    }
  }

  // --- ENVIAR RESPOSTA / NOTA ---
  void _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _selectedChat == null || _sending) return;
    final targetChat = _selectedChat!;

    final isInternal = _activeMessageTab == 'nota';
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final tempMsg = _ChatMessage(
      id: 'local_${now.millisecondsSinceEpoch}',
      text: text,
      isMe: !isInternal,
      time: timeStr,
      isInternalNote: isInternal,
      date: now,
    );

    setState(() {
      _sending = true;
      targetChat.messages.add(tempMsg);
      _messageController.clear();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScrollController.hasClients) {
        _chatScrollController.animateTo(
          _chatScrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });

    try {
      if (!isInternal) {
        await _call('mutation', 'communications:sendReply', {
          'conversationId': targetChat.id,
          'text': text,
        });
        _loadMessagesForChat(targetChat, silent: true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          targetChat.messages.removeWhere((m) => m.id == tempMsg.id);
          if (_selectedChat?.id == targetChat.id) _messageController.text = text;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar: $e')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // --- ALTERNAR MODO (BOT vs HUMANO) ---
  void _toggleConversationMode() async {
    if (_selectedChat == null) return;
    final nextMode = _selectedChat!.mode == 'human' ? 'automatic' : 'human';
    try {
      await _call('mutation', 'communications:setConversationMode', {
        'conversationId': _selectedChat!.id,
        'mode': nextMode,
      });
      _loadBackendConversations(silent: true);
    } catch (e) {
      debugPrint('Erro ao alternar modo: $e');
    }
  }

  // --- SINCRONIZAR HISTÓRICO ---
  void _syncWhatsappHistory() async {
    if (_selectedChat == null) return;
    final target = _selectedChat!;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sincronizando histórico do WhatsApp com o servidor...')),
    );
    try {
      await _call('action', 'communications:syncConversation', {'conversationId': target.id});
      _historySyncedAt[target.id] = DateTime.now();
      await _loadMessagesForChat(target, followLatest: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro na sincronização: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      mostrarAssistente: false,
      body: Column(
        children: [
          if (_activeTab != 2) _buildHeader(),
          Expanded(
            child: _activeTab == 0
                ? _buildAtendimentoBody()
                : (_activeTab == 1
                    ? _buildConexaoBody()
                    : (_activeTab == 2
                        ? const BusinessLeadsScreen()
                        : TriforceMapsLeadExtractionScreen(
                            initialNiche: widget.initialNiche,
                            initialCity: widget.initialCity,
                            initialMarketId: widget.initialMarketId,
                          ))),
          ),
        ],
      ),
    );
  }

  // --- HEADER PRINCIPAL DE OPERAÇÃO ---
  Widget _buildHeader() {
    Color headerColor;
    IconData headerIcon;
    String headerTitle;
    String headerBadge;
    String headerSubtitle;

    if (_activeTab == 3) {
      headerColor = const Color(0xFFF59E0B);
      headerIcon = Icons.travel_explore_rounded;
      headerTitle = 'Operação · Extração Google Maps';
      headerBadge = 'PROSPECÇÃO ATIVA';
      headerSubtitle = 'Extraia empresas ativas dos nichos mapeados em qualquer região via Google Places API';
    } else if (_activeTab == 2) {
      headerColor = const Color(0xFF00E5FF);
      headerIcon = Icons.person_pin_circle_rounded;
      headerTitle = 'Operação · Leads & Diagnósticos';
      headerBadge = 'CRM';
      headerSubtitle = 'Pipeline de leads, diagnósticos de maturidade e simulações comerciais';
    } else if (_activeTab == 1) {
      headerColor = const Color(0xFF818CF8);
      headerIcon = CupertinoIcons.link;
      headerTitle = 'Operação · Canais & Conexões';
      headerBadge = 'CANAIS & CONEXÕES';
      headerSubtitle = 'Gerencie o pareamento do WhatsApp e a conexão do Instagram Direct';
    } else {
      headerColor = const Color(0xFF22C55E);
      headerIcon = CupertinoIcons.chat_bubble_2_fill;
      headerTitle = 'Operação · Central de Atendimento';
      headerBadge = 'CHAT MULTICANAL';
      headerSubtitle = 'Central unificada de atendimento por WhatsApp e Instagram Direct';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: kAlnSurface,
        border: Border(bottom: BorderSide(color: kAlnBorder, width: 1)),
      ),
      child: Row(
        children: [
          // Ícone e Título
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: headerColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: headerColor.withValues(alpha: 0.3),
              ),
            ),
            child: Icon(headerIcon, color: headerColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      headerTitle,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.2,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: headerColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        headerBadge,
                        style: GoogleFonts.inter(
                          color: headerColor,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  headerSubtitle,
                  style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 11),
                ),
              ],
            ),
          ),

          // Seletor de Abas de Operação
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildOperacaoTabBtn(0, 'Atendimento', CupertinoIcons.chat_bubble_2_fill, const Color(0xFF22C55E)),
              _buildOperacaoTabBtn(1, 'Canais & Conexões', CupertinoIcons.link, const Color(0xFF818CF8)),
              _buildOperacaoTabBtn(2, 'Leads & CRM', Icons.person_pin_circle_rounded, const Color(0xFF00E5FF)),
              _buildOperacaoTabBtn(3, 'Extração Maps', Icons.travel_explore_rounded, const Color(0xFFF59E0B)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOperacaoTabBtn(int tabIndex, String label, IconData icon, Color color) {
    final active = _activeTab == tabIndex;
    return TouchScaleEffect(
      onTap: () => setState(() => _activeTab = tabIndex),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: active ? color.withValues(alpha: 0.5) : kAlnBorder,
            width: active ? 1.2 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: active ? color : kAlnTextSec),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                color: active ? Colors.white : kAlnTextSec,
                fontSize: 12,
                fontWeight: active ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- COMPONENTE DE AVATAR COM FOTO REAL E BADGE DO CANAL ---
  Widget _buildAvatar({
    required String? imageUrl,
    required String initials,
    required Color avatarColor,
    required double radius,
    required bool isInstagram,
    double badgeSize = 10,
  }) {
    final hasImage = imageUrl != null &&
        imageUrl.trim().isNotEmpty &&
        (imageUrl.startsWith('http://') || imageUrl.startsWith('https://'));

    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: avatarColor.withValues(alpha: 0.25),
          child: ClipOval(
            child: hasImage
                ? Image.network(
                    imageUrl,
                    width: radius * 2,
                    height: radius * 2,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Center(
                      child: Text(
                        initials,
                        style: TextStyle(
                          color: avatarColor,
                          fontWeight: FontWeight.bold,
                          fontSize: radius * 0.65,
                        ),
                      ),
                    ),
                  )
                : Center(
                    child: Text(
                      initials,
                      style: TextStyle(
                        color: avatarColor,
                        fontWeight: FontWeight.bold,
                        fontSize: radius * 0.65,
                      ),
                    ),
                  ),
          ),
        ),
        Positioned(
          bottom: -2,
          right: -2,
          child: Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              color: const Color(0xFF0F1117),
              shape: BoxShape.circle,
              border: Border.all(
                color: isInstagram ? const Color(0xFFE1306C) : const Color(0xFF22C55E),
                width: 1.2,
              ),
            ),
            child: Icon(
              isInstagram ? Icons.camera_alt_rounded : CupertinoIcons.chat_bubble_fill,
              size: badgeSize,
              color: isInstagram ? const Color(0xFFE1306C) : const Color(0xFF22C55E),
            ),
          ),
        ),
      ],
    );
  }

  // --- SEPARADOR DE DIAS NO CHAT ESTILO WHATSAPP ---
  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  Widget _buildDateSeparator(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(date.year, date.month, date.day);
    final diffDays = today.difference(msgDay).inDays;

    String text;
    if (diffDays == 0) {
      text = 'Hoje';
    } else if (diffDays == 1) {
      text = 'Ontem';
    } else if (diffDays < 7 && diffDays > 1) {
      const weekdays = [
        'Segunda-feira',
        'Terça-feira',
        'Quarta-feira',
        'Quinta-feira',
        'Sexta-feira',
        'Sábado',
        'Domingo',
      ];
      text = weekdays[date.weekday - 1];
    } else {
      final day = date.day.toString().padLeft(2, '0');
      final month = date.month.toString().padLeft(2, '0');
      text = '$day/$month/${date.year}';
    }

    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF18222D).withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Text(
          text,
          style: GoogleFonts.inter(
            color: const Color(0xFF8696A0),
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }

  // --- CORPO DA ABA DE ATENDIMENTO ---
  Widget _buildAtendimentoBody() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 850;

        // Se for desktop, split view (320px lista | resto chat)
        if (isDesktop) {
          return Row(
            children: [
              SizedBox(
                width: 330,
                child: _buildConversationsListPanel(),
              ),
              const VerticalDivider(width: 1, color: kAlnBorder),
              Expanded(
                child: _selectedChat != null ? _buildChatDetailPanel() : _buildEmptyChatPlaceholder(),
              ),
            ],
          );
        }

        // Se for mobile, alterna entre lista e chat
        if (_selectedChat != null) {
          return _buildChatDetailPanel(isMobile: true);
        }
        return _buildConversationsListPanel();
      },
    );
  }

  // --- PAINEL LATERAL: LISTA DE CONVERSAS ---
  Widget _buildConversationsListPanel() {
    final filtered = _conversations.where((c) {
      if (_channelFilter != 'all' && c.channel != _channelFilter) return false;
      if (_statusFilter == 'unread' && c.unreadCount == 0) return false;
      if (_statusFilter == 'human' && c.mode != 'human') return false;
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        return c.name.toLowerCase().contains(q) || c.lastMessage.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Container(
      color: kAlnSurface,
      child: Column(
        children: [
          // Campo de busca
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Container(
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: kAlnBorder),
              ),
              child: TextField(
                style: alnText(12.5),
                onChanged: (val) => setState(() => _searchQuery = val),
                decoration: const InputDecoration(
                  hintText: 'Buscar conversa por nome...',
                  hintStyle: TextStyle(color: kAlnTextSec, fontSize: 12),
                  prefixIcon: Icon(Icons.search_rounded, size: 17, color: kAlnTextSec),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 9),
                ),
              ),
            ),
          ),

          // Filtro por Canal (Todos / WhatsApp / Instagram)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(
              children: [
                _buildChannelFilterChip('all', 'Todos', null, Colors.white),
                const SizedBox(width: 5),
                _buildChannelFilterChip('whatsapp', 'WhatsApp', CupertinoIcons.chat_bubble_fill, const Color(0xFF22C55E)),
                const SizedBox(width: 5),
                _buildChannelFilterChip('instagram', 'Instagram', Icons.camera_alt_rounded, const Color(0xFFE1306C)),
              ],
            ),
          ),

          // Filtros rápidos de status
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
            child: Row(
              children: [
                _buildFilterChip('all', 'Todas'),
                const SizedBox(width: 6),
                _buildFilterChip('unread', 'Não lidas'),
                const SizedBox(width: 6),
                _buildFilterChip('human', 'Manual'),
              ],
            ),
          ),
          const Divider(height: 8, color: kAlnBorder),

          // Lista de conversas
          Expanded(
            child: _loading && _conversations.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(CupertinoIcons.chat_bubble_2, size: 38, color: Colors.white.withValues(alpha: 0.2)),
                            const SizedBox(height: 10),
                            Text(
                              _conversations.isEmpty ? 'Nenhuma conversa recebida ainda' : 'Nenhuma conversa encontrada',
                              style: alnText(12, color: kAlnTextSec),
                            ),
                            if (_conversations.isEmpty && !_isWhatsappConnected && !_isInstagramConnected) ...[
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: () => setState(() => _activeTab = 1),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF22C55E),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                ),
                                icon: const Icon(CupertinoIcons.link, size: 14),
                                label: const Text('Conectar Meus Canais', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: filtered.length,
                        physics: const BouncingScrollPhysics(),
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          final isSelected = _selectedChat?.id == item.id;
                          final isInstagram = item.channel == 'instagram';

                          return TouchScaleEffect(
                            onTap: () {
                              setState(() {
                                _selectedChat = item;
                                final idx = _conversations.indexWhere((x) => x.id == item.id);
                                if (idx != -1) {
                                  _conversations[idx] = _conversations[idx].copyWith(unreadCount: 0);
                                }
                              });
                              _loadMessagesForChat(item, followLatest: true);
                              _markChatAsRead(item.id);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? kAlnPrimary.withValues(alpha: 0.15)
                                    : Colors.transparent,
                                border: Border(
                                  bottom: BorderSide(color: Colors.white.withValues(alpha: 0.04)),
                                  left: isSelected
                                      ? BorderSide(color: isInstagram ? const Color(0xFFE1306C) : kAlnPrimary, width: 3)
                                      : BorderSide.none,
                                ),
                              ),
                              child: Row(
                                children: [
                                  // Avatar com foto real ou iniciais e badge do canal
                                  _buildAvatar(
                                    imageUrl: item.profilePictureUrl,
                                    initials: item.initials,
                                    avatarColor: item.avatarColor,
                                    radius: 20,
                                    isInstagram: isInstagram,
                                    badgeSize: 9,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.name,
                                                style: alnText(
                                                  13,
                                                  weight: item.unreadCount > 0 ? FontWeight.bold : FontWeight.w600,
                                                  color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.9),
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            Text(
                                              item.time,
                                              style: alnText(10.5, color: kAlnTextSec),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.lastMessage,
                                                style: alnText(
                                                  11.5,
                                                  color: item.unreadCount > 0 ? Colors.white : kAlnTextSec,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (item.unreadCount > 0)
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: isInstagram ? const Color(0xFFE1306C) : const Color(0xFF22C55E),
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                child: Text(
                                                  '${item.unreadCount}',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 10,
                                                  ),
                                                ),
                                              ),
                                          ],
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
          ),
        ],
      ),
    );
  }

  Widget _buildChannelFilterChip(String channelKey, String label, IconData? icon, Color activeColor) {
    final active = _channelFilter == channelKey;
    final count = channelKey == 'all'
        ? _conversations.length
        : _conversations.where((c) => c.channel == channelKey).length;
    return Expanded(
      child: TouchScaleEffect(
        onTap: () => setState(() => _channelFilter = channelKey),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
            color: active ? activeColor.withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: active ? activeColor.withValues(alpha: 0.45) : kAlnBorder,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 11, color: active ? activeColor : kAlnTextSec),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: GoogleFonts.inter(
                  color: active ? activeColor : kAlnTextSec,
                  fontSize: 10.5,
                  fontWeight: active ? FontWeight.bold : FontWeight.w500,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: active ? activeColor.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: active ? activeColor : kAlnTextSec,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String filterKey, String label) {
    final active = _statusFilter == filterKey;
    return TouchScaleEffect(
      onTap: () => setState(() => _statusFilter = filterKey),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF22C55E).withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: active ? const Color(0xFF22C55E).withValues(alpha: 0.5) : kAlnBorder,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            color: active ? const Color(0xFF22C55E) : kAlnTextSec,
            fontSize: 11,
            fontWeight: active ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  // --- PAINEL DO CHAT ATIVO ---
  Widget _buildChatDetailPanel({bool isMobile = false}) {
    final chat = _selectedChat!;
    final isInstagram = chat.channel == 'instagram';

    return Container(
      color: const Color(0xFF0C0E12),
      child: Column(
        children: [
          // Header da conversa ativa
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              color: kAlnSurface,
              border: Border(bottom: BorderSide(color: kAlnBorder)),
            ),
            child: Row(
              children: [
                if (isMobile)
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: Colors.white),
                    onPressed: () => setState(() => _selectedChat = null),
                  ),
                _buildAvatar(
                  imageUrl: chat.profilePictureUrl,
                  initials: chat.initials,
                  avatarColor: chat.avatarColor,
                  radius: 18,
                  isInstagram: isInstagram,
                  badgeSize: 8,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              chat.name,
                              style: GoogleFonts.outfit(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: (isInstagram ? const Color(0xFFE1306C) : const Color(0xFF22C55E)).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isInstagram ? Icons.camera_alt_rounded : CupertinoIcons.chat_bubble_fill,
                                  size: 10,
                                  color: isInstagram ? const Color(0xFFE1306C) : const Color(0xFF22C55E),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isInstagram ? 'Instagram Direct' : 'WhatsApp',
                                  style: GoogleFonts.inter(
                                    color: isInstagram ? const Color(0xFFE1306C) : const Color(0xFF22C55E),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            chat.mode == 'human' ? CupertinoIcons.person_fill : CupertinoIcons.sparkles,
                            size: 11,
                            color: chat.mode == 'human' ? Colors.amber : const Color(0xFF22C55E),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            chat.mode == 'human' ? 'Atendimento Manual (Você)' : 'Bot Automatizado',
                            style: GoogleFonts.inter(
                              color: chat.mode == 'human' ? Colors.amber : const Color(0xFF22C55E),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Botões de ação do Chat
                if (!isInstagram) ...[
                  OutlinedButton.icon(
                    onPressed: _syncWhatsappHistory,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: kAlnBorder),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.sync_rounded, size: 14),
                    label: const Text('Sincronizar', style: TextStyle(fontSize: 11)),
                  ),
                  const SizedBox(width: 8),
                ],
                TextButton.icon(
                  onPressed: _toggleConversationMode,
                  style: TextButton.styleFrom(
                    foregroundColor: chat.mode == 'human' ? Colors.amber : const Color(0xFF22C55E),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  icon: Icon(chat.mode == 'human' ? CupertinoIcons.sparkles : CupertinoIcons.person_fill, size: 13),
                  label: Text(
                    chat.mode == 'human' ? 'Devolver ao Bot' : 'Assumir Atendimento',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),

          // Área de Mensagens (Estilo WhatsApp Web Dark)
          Expanded(
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFF090A0E),
              ),
              child: chat.messages.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(CupertinoIcons.chat_bubble_text, size: 36, color: Colors.white.withValues(alpha: 0.15)),
                          const SizedBox(height: 8),
                          Text(
                            'Nenhuma mensagem carregada nesta conversa.',
                            style: alnText(12, color: kAlnTextSec),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _syncWhatsappHistory,
                            child: const Text('Clique para sincronizar histórico'),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: _chatScrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                      itemCount: chat.messages.length,
                      physics: const BouncingScrollPhysics(),
                      itemBuilder: (context, index) {
                        final msg = chat.messages[index];
                        final showDateSeparator = index == 0 || !_isSameDay(chat.messages[index - 1].date, msg.date);

                        if (showDateSeparator) {
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildDateSeparator(msg.date),
                              _buildMessageBubble(msg),
                            ],
                          );
                        }
                        return _buildMessageBubble(msg);
                      },
                    ),
            ),
          ),

          // Caixa de envio inferior
          _buildMessageInputBox(),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(_ChatMessage msg) {
    if (msg.isInternalNote) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 20),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF78350F).withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.lock_rounded, size: 14, color: Colors.amber),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Nota interna: ${msg.text}',
                style: GoogleFonts.inter(color: Colors.amber.shade200, fontSize: 12),
              ),
            ),
            Text(msg.time, style: TextStyle(color: Colors.amber.withValues(alpha: 0.5), fontSize: 10)),
          ],
        ),
      );
    }

    final isMe = msg.isMe;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: const BoxConstraints(maxWidth: 480),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        decoration: BoxDecoration(
          color: isMe
              ? const Color(0xFF005C4B) // Verde clássico WhatsApp Web Dark
              : const Color(0xFF1F222A), // Cinza escuro WhatsApp
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: Radius.circular(isMe ? 12 : 2),
            bottomRight: Radius.circular(isMe ? 2 : 12),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (msg.isAudio)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Container(
                    width: 100,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(msg.audioDuration ?? '0:15', style: const TextStyle(color: Colors.white70, fontSize: 10)),
                ],
              )
            else
              Text(
                msg.text,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  msg.time,
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.55),
                    fontSize: 9.5,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.done_all_rounded, size: 13, color: Color(0xFF53BDEB)),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageInputBox() {
    final isInstagram = _selectedChat?.channel == 'instagram';
    final channelName = isInstagram ? 'Instagram Direct' : 'WhatsApp';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: kAlnSurface,
        border: Border(top: BorderSide(color: kAlnBorder)),
      ),
      child: Column(
        children: [
          // Alternador: Resposta oficial (WhatsApp ou Instagram) ou Nota interna
          Row(
            children: [
              _buildMsgTypeTab(
                'resposta',
                'Resposta ($channelName)',
                isInstagram ? Icons.camera_alt_rounded : CupertinoIcons.chat_bubble_fill,
              ),
              const SizedBox(width: 12),
              _buildMsgTypeTab('nota', 'Nota interna', Icons.lock_outline_rounded),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: TextField(
                    controller: _messageController,
                    style: alnText(13),
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      hintText: _activeMessageTab == 'resposta'
                          ? (isInstagram
                              ? 'Digite uma mensagem para o Instagram Direct...'
                              : 'Digite uma mensagem para o WhatsApp...')
                          : 'Adicione uma nota interna visível apenas para sua equipe...',
                      hintStyle: const TextStyle(color: kAlnTextSec, fontSize: 12.5),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              TouchScaleEffect(
                onTap: _sendMessage,
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isInstagram
                          ? [const Color(0xFFE1306C), const Color(0xFF833AB4)]
                          : [const Color(0xFF22C55E), const Color(0xFF16A34A)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: _sending
                      ? const Center(child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
                      : const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMsgTypeTab(String typeKey, String label, IconData icon) {
    final active = _activeMessageTab == typeKey;
    final isInstagram = _selectedChat?.channel == 'instagram';
    final activeColor = typeKey == 'nota'
        ? Colors.amber
        : (isInstagram ? const Color(0xFFE1306C) : const Color(0xFF22C55E));

    return TouchScaleEffect(
      onTap: () => setState(() => _activeMessageTab = typeKey),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: active ? activeColor : kAlnTextSec,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.inter(
              color: active ? activeColor : kAlnTextSec,
              fontSize: 11.5,
              fontWeight: active ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyChatPlaceholder() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(CupertinoIcons.chat_bubble_2_fill, size: 36, color: Color(0xFF22C55E)),
          ),
          const SizedBox(height: 16),
          Text(
            'Selecione uma conversa para atender',
            style: GoogleFonts.outfit(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            'As mensagens enviadas serão entregues diretamente ao WhatsApp ou Instagram do contato.',
            style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 12),
          ),
          if (!_isWhatsappConnected && !_isInstagramConnected) ...[
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () => setState(() => _activeTab = 1),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF22C55E),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(CupertinoIcons.link, size: 16),
              label: const Text('Conectar Meus Canais de Atendimento', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ],
      ),
    );
  }

  // --- CORPO DA ABA DE CONEXÕES (WHATSAPP & INSTAGRAM) ---
  Widget _buildConexaoBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Seletor de Sub-aba: WhatsApp vs Instagram
              Container(
                margin: const EdgeInsets.only(bottom: 22),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kAlnBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildConexaoSubTabBtn(
                        0,
                        'WhatsApp da Operação',
                        CupertinoIcons.chat_bubble_fill,
                        const Color(0xFF22C55E),
                        _isWhatsappConnected,
                        _loadingConfig,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _buildConexaoSubTabBtn(
                        1,
                        'Instagram Direct',
                        Icons.camera_alt_rounded,
                        const Color(0xFFE1306C),
                        _isInstagramConnected,
                        _loadingIgConfig,
                      ),
                    ),
                  ],
                ),
              ),

              if (_conexoesSubTab == 0)
                _buildWhatsappConexaoSection()
              else
                _buildInstagramConexaoSection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConexaoSubTabBtn(
    int index,
    String label,
    IconData icon,
    Color activeColor,
    bool isConnected,
    bool isLoading,
  ) {
    final active = _conexoesSubTab == index;
    return TouchScaleEffect(
      onTap: () => setState(() => _conexoesSubTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: active ? activeColor.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: active ? activeColor.withValues(alpha: 0.45) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: active ? activeColor : kAlnTextSec),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                color: active ? Colors.white : kAlnTextSec,
                fontSize: 12.5,
                fontWeight: active ? FontWeight.bold : FontWeight.w500,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: (isConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444)).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(6),
              ),
              child: isLoading
                  ? SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: isConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
                      ),
                    )
                  : Text(
                      isConnected ? 'CONECTADO' : 'OFF',
                      style: GoogleFonts.inter(
                        color: isConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // --- SEÇÃO 1: CONEXÃO WHATSAPP ---
  Widget _buildWhatsappConexaoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card do Status Atual do WhatsApp
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kAlnBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: (_isWhatsappConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444)).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isWhatsappConnected ? Icons.check_circle_rounded : Icons.portable_wifi_off_rounded,
                  color: _isWhatsappConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          _instanceName,
                          style: GoogleFonts.outfit(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (_isWhatsappConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444)).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _isWhatsappConnected ? 'ONLINE & CONECTADO' : 'DESCONECTADO',
                            style: GoogleFonts.inter(
                              color: _isWhatsappConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _isWhatsappConnected
                          ? (_connectedPhone.isNotEmpty
                              ? 'Número conectado: $_connectedPhone · Pronto para envio e recebimento de mensagens'
                              : 'Instância conectada ao WhatsApp oficial · Pronto para atendimento')
                          : 'A instância do WhatsApp precisa ser pareada. Clique abaixo para gerar o QR Code.',
                      style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _generateQrCode,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF22C55E),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(CupertinoIcons.qrcode, size: 16),
                label: Text(
                  _isWhatsappConnected ? 'Reconectar / QR Code' : 'Parear QR Code',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),

        // Visualização do QR Code se solicitado
        if (_qrData != null) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF22C55E).withValues(alpha: 0.4)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.qr_code_scanner_rounded, color: Color(0xFF22C55E), size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Aponte a câmera do WhatsApp para conectar',
                      style: GoogleFonts.outfit(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'O QR Code se renova automaticamente. Quando a leitura for concluída, a tela atualizará.',
                  style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: _qrData!['code'] != null
                        ? QrImageView(
                            data: '${_qrData!['code']}',
                            size: 220,
                            version: QrVersions.auto,
                          )
                        : const Padding(
                            padding: EdgeInsets.all(32),
                            child: CircularProgressIndicator(),
                          ),
                  ),
                ),
                const SizedBox(height: 18),
                TextButton.icon(
                  onPressed: () {
                    _qrTimer?.cancel();
                    setState(() => _qrData = null);
                  },
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('Fechar QR Code'),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 24),

        // Passo a passo de conexão
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Como conectar seu WhatsApp no Triforce:',
                style: GoogleFonts.outfit(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              _buildStepRow('1', 'Abra o WhatsApp no seu smartphone.'),
              _buildStepRow('2', 'Toque nos três pontinhos ⋮ (Android) ou em Configurações ⚙ (iPhone).'),
              _buildStepRow('3', 'Selecione "Aparelhos conectados" e depois toque em "Conectar um aparelho".'),
              _buildStepRow('4', 'Aponte a câmera do seu celular para o QR Code gerado nesta tela.'),
              _buildStepRow('5', 'Pronto! Suas conversas serão sincronizadas e você poderá atender seus clientes por aqui.'),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Card de Sincronizar
        _buildSyncCard('WhatsApp', _loadWhatsappConfig),
      ],
    );
  }

  // --- SEÇÃO 2: CONEXÃO INSTAGRAM DIRECT ---
  Widget _buildInstagramConexaoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card de Status do Instagram
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _isInstagramConnected
                  ? const Color(0xFFE1306C).withValues(alpha: 0.4)
                  : kAlnBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFF77737)],
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          _isInstagramConnected && _instagramUsername.isNotEmpty
                              ? '@$_instagramUsername'
                              : 'Instagram Direct',
                          style: GoogleFonts.outfit(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (_isInstagramConnected
                                    ? const Color(0xFF22C55E)
                                    : (_isInstagramReady ? const Color(0xFFEF4444) : Colors.amber))
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _isInstagramConnected
                                ? 'ONLINE & CONECTADO'
                                : (_isInstagramReady ? 'DESCONECTADO' : 'AGUARDANDO META APP'),
                            style: GoogleFonts.inter(
                              color: _isInstagramConnected
                                  ? const Color(0xFF22C55E)
                                  : (_isInstagramReady ? const Color(0xFFEF4444) : Colors.amber),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _isInstagramConnected
                          ? 'Sua conta profissional do Instagram está integrada. As DMs recebidas chegam em tempo real.'
                          : (_isInstagramReady
                              ? 'Conecte sua conta profissional para receber e responder DMs do Instagram diretamente por aqui.'
                              : 'O conector da Meta precisa das credenciais no servidor. Verifique os dados abaixo.'),
                      style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _igBusy ? null : _connectInstagram,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE1306C),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: _igBusy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.link_rounded, size: 16),
                label: Text(
                  _isInstagramConnected ? 'Reconectar Instagram' : 'Conectar Instagram',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),

        // Botão de contingência se a URL de autorização foi gerada
        if (_igAuthUrl != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFE1306C).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE1306C).withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.open_in_new_rounded, color: Color(0xFFE1306C), size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Se a janela de login da Meta não abriu automaticamente, clique ao lado:',
                    style: GoogleFonts.inter(color: Colors.white, fontSize: 12),
                  ),
                ),
                TextButton(
                  onPressed: _openInstagramAuth,
                  style: TextButton.styleFrom(foregroundColor: const Color(0xFFE1306C)),
                  child: const Text('Abrir Login Meta', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ],

        // Alerta de erro
        if (_igLastError != null && _igLastError!.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Aviso do conector: $_igLastError',
                    style: GoogleFonts.inter(color: Colors.orange.shade200, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],

        if (_isInstagramConnected) ...[
          const SizedBox(height: 18),
          // Switch de Automação de Mensagens
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kAlnBorder),
            ),
            child: Row(
              children: [
                const Icon(CupertinoIcons.sparkles, color: Color(0xFFE1306C), size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Resposta inicial automática nas DMs',
                        style: GoogleFonts.outfit(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Envia uma mensagem de boas-vindas avisando que a equipe vai responder e direciona o chat para manual.',
                        style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _isInstagramEnabled,
                  activeThumbColor: const Color(0xFFE1306C),
                  onChanged: _igBusy ? null : _toggleInstagramAutomation,
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Botão Desconectar
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _igBusy ? null : _disconnectInstagram,
              icon: const Icon(Icons.link_off_rounded, size: 16, color: Color(0xFFEF4444)),
              label: const Text('Desconectar Instagram', style: TextStyle(color: Color(0xFFEF4444), fontSize: 12.5)),
            ),
          ),
        ],

        const SizedBox(height: 20),

        // Como funciona a integração com o Instagram
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Como funciona a integração com Instagram Direct:',
                style: GoogleFonts.outfit(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              _buildStepRow('1', 'Sua conta do Instagram deve ser Profissional (Empresa ou Criador de Conteúdo).'),
              _buildStepRow('2', 'Vincule a conta do Instagram à Página do Facebook da sua empresa/agência.'),
              _buildStepRow('3', 'Clique em "Conectar Instagram" acima para autorizar o acesso oficial pela Meta.'),
              _buildStepRow('4', 'Após autorizar, quando um cliente enviar uma DM, a conversa aparecerá instantaneamente na aba "Conversas".'),
              _buildStepRow('5', 'Você pode responder por aqui dentro da janela oficial de atendimento da Meta de 24 horas.'),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Card de Informações Técnicas da Meta (Webhook e Callback)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.settings_suggest_rounded, color: kAlnTextSec, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Dados técnicos para configuração na Meta Developers (opcional):',
                    style: GoogleFonts.inter(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SelectableText(
                '• Callback URL: ${_igConfig['callbackUrl'] ?? 'https://api.fgaos.com.br/auth/instagram/callback'}',
                style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 11.5),
              ),
              const SizedBox(height: 4),
              SelectableText(
                '• Webhook URL: ${_igConfig['webhookUrl'] ?? 'https://api.fgaos.com.br/webhook/instagram'}',
                style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 11.5),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        _buildSyncCard('Instagram', _loadInstagramConfig),
      ],
    );
  }

  Widget _buildSyncCard(String channelLabel, Future<void> Function() onRefresh) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.refresh_rounded, color: kAlnTextSec, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Atualizar Status do $channelLabel',
                  style: GoogleFonts.outfit(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Sincroniza o estado da conexão e verifica novas mensagens.',
                  style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 11),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: () async {
              await onRefresh();
              await _loadBackendConversations();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Status do $channelLabel atualizado.')),
                );
              }
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: kAlnBorder),
            ),
            child: const Text('Atualizar'),
          ),
        ],
      ),
    );
  }

  Widget _buildStepRow(String stepNumber, String stepText) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: kAlnPrimary.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(color: kAlnPrimary.withValues(alpha: 0.4)),
            ),
            child: Center(
              child: Text(
                stepNumber,
                style: const TextStyle(color: kAlnPrimary, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              stepText,
              style: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}
