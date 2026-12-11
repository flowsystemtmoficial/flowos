import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/touch_scale_effect.dart';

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
}

class _ChatMessage {
  final String id;
  final String text;
  final bool isMe; // true = atendente (direita), false = cliente (esquerda)
  final String time;
  final bool isAudio;
  final String? audioDuration;
  final bool isInternalNote;

  const _ChatMessage({
    required this.id,
    required this.text,
    required this.isMe,
    required this.time,
    this.isAudio = false,
    this.audioDuration,
    this.isInternalNote = false,
  });
}

class AtendimentoWhatsappPage extends ConsumerStatefulWidget {
  const AtendimentoWhatsappPage({super.key});

  @override
  ConsumerState<AtendimentoWhatsappPage> createState() => _AtendimentoWhatsappPageState();
}

class _AtendimentoWhatsappPageState extends ConsumerState<AtendimentoWhatsappPage> {
  String _selectedChannel = 'whatsapp';
  String _statusFilter = 'all'; // 'all' como padrão para exibir todas as conversas do WhatsApp!
  String _searchQuery = '';
  String _activeTab = 'resposta'; // 'resposta', 'nota'
  bool _isPlayingAudio = false;
  bool _loading = false;
  bool _sending = false;
  final Map<String, DateTime> _historySyncedAt = {};
  final Set<String> _loadingChats = {};

  List<_ChatItem> _conversations = [];
  _ChatItem? _selectedChat;

  Timer? _pollingTimer;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadBackendConversations();
    // Polling a cada 5 segundos para sincronizar novas mensagens exatamente como a tela de automação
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
  void dispose() {
    _pollingTimer?.cancel();
    _messageController.dispose();
    _chatScrollController.dispose();
    super.dispose();
  }

  Future<dynamic> _call(String method, String path, Map<String, dynamic> args) async {
    final auth = ref.read(authNotifierProvider.notifier);
    final token = await auth.authService.getToken();
    if (token == null) return null;
    final payload = {...args, 'token': token};
    final client = auth.authService.client;
    if (method == 'action') return client.action(path, payload);
    if (method == 'mutation') return client.mutation(path, payload);
    return client.query(path, payload);
  }

  Future<void> _loadBackendConversations({bool silent = false}) async {
    if (!silent) {
      setState(() => _loading = true);
    }
    try {
      final remoteList = await _call('query', 'communications:listConversations', {'provider':'all'});
      if (remoteList is List && mounted) {
        final List<_ChatItem> loaded = [];
        for (var i = 0; i < remoteList.length; i++) {
          final c = Map<String, dynamic>.from(remoteList[i]);
          final provider=c['provider']?.toString()??'whatsapp';
          final phone = provider=='instagram'?'Contato do Instagram':'${c['remoteJid'] ?? ''}'.split('@').first;
          final name = (c['memberName'] ?? c['contactName'] ?? (phone.isNotEmpty ? phone : 'Contato')).toString();
          final initials = name.trim().isNotEmpty
              ? name.trim().split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join().toUpperCase()
              : 'W';
          final lastBody = (c['lastBody'] ?? (c['mode'] == 'human' ? 'Atendimento manual' : 'Atendimento automático')).toString();
          
          final date = DateTime.tryParse('${c['lastMessageAt'] ?? c['updatedAt']}')?.toLocal();
          final time = date == null
              ? 'Hoje'
              : '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

          final isUnread = c['serviceStatus'] == 'new_interest' ||
              c['serviceStatus'] == 'waiting_team' ||
              c['unread'] == true;

          // Se já temos as mensagens dessa conversa em memória, preserva
          final existing = _conversations.where((x) => x.id == c['id']).firstOrNull;

          loaded.add(_ChatItem(
            id: (c['id'] ?? 'c_$i').toString(),
            name: name,
            initials: initials,
            avatarColor: Colors.primaries[i % Colors.primaries.length],
            lastMessage: lastBody,
            time: time,
            unreadCount: isUnread ? 1 : 0,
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
          if (_selectedChat == null && loaded.any((c)=>c.channel==_selectedChannel)) {
            _selectedChat = loaded.firstWhere((c)=>c.channel==_selectedChannel);
            _loadMessagesForChat(_selectedChat!);
          } else if (_selectedChat != null) {
            // Atualiza a referência do selecionado
            final updatedSelected = loaded.where((c) => c.id == _selectedChat!.id).firstOrNull;
            if (updatedSelected != null) {
              _selectedChat = updatedSelected;
            }
          }
        });
      }
    } catch (e) {
      debugPrint('Erro ao listar conversas: $e');
    } finally {
      if (mounted && !silent) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _loadMessagesForChat(_ChatItem chat, {bool silent = false}) async {
    if (!_loadingChats.add(chat.id)) return;
    final followLatest = !silent || (_selectedChat?.id == chat.id && _chatScrollController.hasClients && _chatScrollController.position.extentAfter < 100);
    try {
      final lastSync = _historySyncedAt[chat.id];
      if (chat.channel == 'whatsapp' && (lastSync == null || DateTime.now().difference(lastSync).inSeconds >= 60)) {
        _historySyncedAt[chat.id] = DateTime.now();
        await _call('action', 'communications:syncConversation', {'conversationId': chat.id}).catchError((Object _) => null);
      }
      final res = await _call('query', 'communications:listMessages', {
        'conversationId': chat.id,
      });

      if (res is List && mounted) {
        final List<_ChatMessage> msgs = [];
        for (final m in res) {
          final item = Map<String, dynamic>.from(m);
          final outgoing = item['direction'] == 'out';
          final sentAt = outgoing ? item['sentAt'] : null;
          final date = DateTime.tryParse('${sentAt ?? item['createdAt']}')?.toLocal();
          final time = date == null
              ? ''
              : '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

          final isAudio = item['kind'] == 'audio';
          final text = (item['body'] ?? (isAudio ? '🎙 Áudio do WhatsApp' : '')).toString();

          msgs.add(_ChatMessage(
            id: (item['id'] ?? DateTime.now().millisecondsSinceEpoch).toString(),
            text: text,
            isMe: outgoing,
            time: time,
            isAudio: isAudio,
            audioDuration: isAudio ? '0:15' : null,
          ));
        }

        setState(() {
          chat.messages.clear();
          chat.messages.addAll(msgs);
        });

        // Scroll para o fim se necessário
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

  void _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _selectedChat == null || _sending) return;
    final targetChat=_selectedChat!;

    final isInternal = _activeTab == 'nota';
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final tempMsg = _ChatMessage(
      id: 'local_${now.millisecondsSinceEpoch}',
      text: text,
      isMe: !isInternal,
      time: timeStr,
      isInternalNote: isInternal,
    );

    setState(() {
      _sending=true;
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
      if(mounted){setState((){targetChat.messages.removeWhere((m)=>m.id==tempMsg.id);if(_selectedChat?.id==targetChat.id)_messageController.text=text;});ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Mensagem não enviada: $e')));}
    } finally {
      if(mounted)setState(()=>_sending=false);
    }
  }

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
      debugPrint('Erro ao mudar modo: $e');
    }
  }

  void _showQuickRepliesDialog() {
    final templates = [
      'Olá! Seja bem-vindo à academia. Como posso te ajudar hoje?',
      r'Nossos planos começam a partir de R$ 99/mês. Quer agendar uma aula experimental?',
      'Seu pagamento via PIX foi confirmado com sucesso! Acesso na catraca liberado.',
      'A aula de hoje começa às 19h30 no tatame principal. Esperamos por você!',
      'Segue a chave PIX para renovação da mensalidade.',
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF16161C),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bookmark_border_rounded, color: Color(0xFF22C55E)),
                const SizedBox(width: 8),
                Text(
                  'Respostas Rápidas',
                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...templates.map((tpl) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.flash_on_rounded, color: Color(0xFF22C55E), size: 18),
                  title: Text(tpl, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _messageController.text = tpl;
                    });
                  },
                )),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 850;

    return Scaffold(
      backgroundColor: const Color(0xFF070709), // Fundo escuro padrão de todo o app
      body: AnimatedBackground(
        child: Column(
          children: [
            // Header Top Bar Escuro integrado ao tema do FitFlow
            _buildTopAppBar(),

            // Área Principal Dividida em Lista (Esquerda) e Chat (Direita)
            Expanded(
              child: isDesktop
                  ? Row(
                      children: [
                        // Coluna da Esquerda: Lista de Conversas
                        SizedBox(
                          width: 360,
                          child: _buildConversationsListPanel(),
                        ),
                        Container(
                          width: 1,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                        // Coluna da Direita: Chat Selecionado
                        Expanded(
                          child: _selectedChat != null
                              ? _buildChatPanel()
                              : Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        size: 48,
                                        color: Colors.white.withValues(alpha: 0.2),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Selecione uma conversa para atender.',
                                        style: GoogleFonts.inter(
                                          color: Colors.white.withValues(alpha: 0.4),
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ],
                    )
                  : (_selectedChat == null
                      ? _buildConversationsListPanel()
                      : _buildChatPanel(isMobile: true)),
            ),
          ],
        ),
      ),
    );
  }

  // --- TOP APP BAR ESCURO ---
  Widget _buildTopAppBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF101217).withValues(alpha: 0.95),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
      ),
      child: Row(
        children: [
          TouchScaleEffect(
            onTap: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/admin/painel/operacao');
              }
            },
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF16161C),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1),
                ),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFF22C55E).withValues(alpha: 0.3),
              ),
            ),
            child: const Icon(
              Icons.chat_bubble_outline_rounded,
              color: Color(0xFF22C55E),
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Atendimento · WhatsApp e Instagram',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  'Central de conversas unificada e CRM',
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          // Badge de Conexão WhatsApp
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF22C55E).withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF22C55E),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  'Canais de atendimento',
                  style: GoogleFonts.inter(
                    color: const Color(0xFF22C55E),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- PAINEL DA ESQUERDA: LISTA DE CONVERSAS (DARK THEME) ---
  Widget _buildConversationsListPanel() {
    final filtered = _conversations.where((chat) {
      if(chat.channel!=_selectedChannel)return false;
      if (_statusFilter == 'unread' && chat.unreadCount == 0) return false;
      if (_statusFilter == 'manual' && chat.mode != 'human') return false;
      if (_statusFilter == 'new_interest' && chat.serviceStatus != 'new_interest') return false;
      if (_searchQuery.isNotEmpty && !chat.name.toLowerCase().contains(_searchQuery.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    final unreadTotal = _conversations.fold<int>(0, (sum, c) => sum + c.unreadCount);

    return Container(
      color: const Color(0xFF0F1117), // Fundo escuro como no resto do app
      child: Column(
        children: [
          // Filtros Superiores: "Todas" (padrão), "Não lidas", "Manuais"
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildFilterTab(
                    label: 'Todas',
                    count: _conversations.length,
                    isSelected: _statusFilter == 'all',
                    onTap: () => setState(() => _statusFilter = 'all'),
                  ),
                  const SizedBox(width: 8),
                  _buildFilterTab(
                    label: 'Não lidas',
                    count: unreadTotal,
                    isSelected: _statusFilter == 'unread',
                    badgeColor: const Color(0xFF8B5CF6),
                    onTap: () => setState(() => _statusFilter = 'unread'),
                  ),
                  const SizedBox(width: 8),
                  _buildFilterTab(
                    label: 'Manuais',
                    isSelected: _statusFilter == 'manual',
                    onTap: () => setState(() => _statusFilter = 'manual'),
                  ),
                  const SizedBox(width: 8),
                  _buildFilterTab(
                    label: 'Interessados',
                    isSelected: _statusFilter == 'new_interest',
                    onTap: () => setState(() => _statusFilter = 'new_interest'),
                  ),
                ],
              ),
            ),
          ),

          // Ícones Rápidos de Canais
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(
              children: [
                _buildChannelFilterBtn(
                  icon: Icons.chat,
                  channel: 'whatsapp',
                  color: const Color(0xFF22C55E),
                  isSelected: _selectedChannel == 'whatsapp',
                ),
                const SizedBox(width: 8),
                _buildChannelFilterBtn(
                  icon: Icons.camera_alt_outlined,
                  channel: 'instagram',
                  color: const Color(0xFFEC4899),
                  isSelected: _selectedChannel == 'instagram',
                ),
                const SizedBox(width: 8),
                _buildChannelFilterBtn(
                  icon: Icons.phone_outlined,
                  channel: 'phone',
                  color: const Color(0xFF06B6D4),
                  isSelected: _selectedChannel == 'phone',
                ),
              ],
            ),
          ),

          // Campo de busca com tema escuro
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF161820),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(Icons.search, size: 18, color: Colors.white.withValues(alpha: 0.4)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: GoogleFonts.inter(fontSize: 13, color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Buscar conversa ou aluno...',
                        hintStyle: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.35)),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: 0.06)),

          // Lista de Conversas
          Expanded(
            child: _loading && _conversations.isEmpty
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.inbox_rounded,
                                size: 36,
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Nenhuma conversa nesta aba.',
                                style: GoogleFonts.inter(
                                  color: Colors.white.withValues(alpha: 0.45),
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => setState(() => _statusFilter = 'all'),
                                child: const Text('Ver todas as conversas'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        physics: const BouncingScrollPhysics(),
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          thickness: 1,
                          color: Colors.white.withValues(alpha: 0.04),
                        ),
                        itemBuilder: (context, index) {
                          final chat = filtered[index];
                          final isSelected = _selectedChat?.id == chat.id;

                          return TouchScaleEffect(
                            onTap: () {
                              setState(() {
                                _selectedChat = chat;
                              });
                              _loadMessagesForChat(chat);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFF1A1D27)
                                    : Colors.transparent,
                                border: Border(
                                  left: BorderSide(
                                    color: isSelected
                                        ? const Color(0xFF22C55E)
                                        : Colors.transparent,
                                    width: 3.5,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  // Avatar
                                  Stack(
                                    children: [
                                      CircleAvatar(
                                        radius: 20,
                                        backgroundColor: chat.avatarColor,
                                        child: Text(
                                          chat.initials,
                                          style: GoogleFonts.inter(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        right: 0,
                                        bottom: 0,
                                        child: Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF0F1117),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.chat,
                                            size: 11,
                                            color: Color(0xFF22C55E),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 12),

                                  // Nome e Última Mensagem
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          chat.name,
                                          style: GoogleFonts.inter(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          chat.lastMessage,
                                          style: GoogleFonts.inter(
                                            fontSize: 11.5,
                                            color: isSelected
                                                ? Colors.white.withValues(alpha: 0.8)
                                                : Colors.white.withValues(alpha: 0.5),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),

                                  // Horário e Badges
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        chat.time,
                                        style: GoogleFonts.inter(
                                          fontSize: 10.5,
                                          color: Colors.white.withValues(alpha: 0.35),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      if (chat.unreadCount > 0)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF8B5CF6),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            '${chat.unreadCount}',
                                            style: GoogleFonts.inter(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                    ],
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

  Widget _buildFilterTab({
    required String label,
    int? count,
    required bool isSelected,
    Color? badgeColor,
    required VoidCallback onTap,
  }) {
    return TouchScaleEffect(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF22C55E).withValues(alpha: 0.15)
              : const Color(0xFF161820),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? const Color(0xFF22C55E) : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.6),
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: badgeColor ?? const Color(0xFF22C55E),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChannelFilterBtn({
    required IconData icon,
    required String channel,
    required Color color,
    required bool isSelected,
  }) {
    return TouchScaleEffect(
      onTap: () {
        setState(() {
          _selectedChannel = channel;
          _selectedChat=_conversations.where((c)=>c.channel==channel).firstOrNull;
        });
        if(_selectedChat!=null)_loadMessagesForChat(_selectedChat!);
      },
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.2) : const Color(0xFF161820),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : Colors.white.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        child: Icon(icon, size: 16, color: color),
      ),
    );
  }

  // --- PAINEL DA DIREITA: CHAT COMPLETO (DARK THEME) ---
  Widget _buildChatPanel({bool isMobile = false}) {
    final chat = _selectedChat!;

    return Container(
      color: const Color(0xFF0A0C10), // Fundo escuro imersivo
      child: Column(
        children: [
          // Header do Contato Selecionado
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF101217),
              border: Border(
                bottom: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            child: Row(
              children: [
                if (isMobile)
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => setState(() => _selectedChat = null),
                  ),
                CircleAvatar(
                  radius: 18,
                  backgroundColor: chat.avatarColor,
                  child: Text(
                    chat.initials,
                    style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chat.name,
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Row(
                        children: [
                          Icon(
                            Icons.circle,
                            size: 6,
                            color: chat.mode == 'human' ? Colors.orange : const Color(0xFF22C55E),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            chat.mode == 'human'
                                ? 'Atendimento Manual · ${chat.attendant}'
                                : 'Atendimento Automático (Bot)',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.5),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Botão de assumir / devolver conversa ao bot
                TextButton.icon(
                  onPressed: _toggleConversationMode,
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.06),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: Icon(
                    chat.mode == 'human' ? Icons.smart_toy_outlined : Icons.person_outline,
                    size: 14,
                    color: Colors.white70,
                  ),
                  label: Text(
                    chat.mode == 'human' ? 'Devolver ao Bot' : 'Assumir Conversa',
                    style: const TextStyle(fontSize: 11.5, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),

          // Área de Mensagens (Scroll)
          Expanded(
            child: chat.messages.isEmpty
                ? Center(
                    child: Text(
                      'Nenhuma mensagem recente nesta conversa.',
                      style: GoogleFonts.inter(color: Colors.white38, fontSize: 13),
                    ),
                  )
                : ListView.builder(
                    controller: _chatScrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                    physics: const BouncingScrollPhysics(),
                    itemCount: chat.messages.length,
                    itemBuilder: (context, index) {
                      final msg = chat.messages[index];
                      return _buildMessageBubble(msg);
                    },
                  ),
          ),

          // Caixa de Entrada Inferior
          _buildInputBottomBar(),
        ],
      ),
    );
  }

  // Balão de Mensagem estilizado no Dark Theme
  Widget _buildMessageBubble(_ChatMessage msg) {
    if (msg.isInternalNote) {
      return Align(
        alignment: Alignment.center,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFD97706).withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.4)),
          ),
          child: Text(
            '📝 Nota Interna: ${msg.text}',
            style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFFBBF24)),
          ),
        ),
      );
    }

    if (msg.isMe) {
      // Balão do Atendente / Academia à Direita (Verde WhatsApp / Roxo Fitflow Dark)
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12, left: 60),
          constraints: const BoxConstraints(maxWidth: 580),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF005C4B), // Verde clássico do WhatsApp Web Dark
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(4),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (msg.isAudio) ...[
                // Player de Áudio
                Row(
                  children: [
                    TouchScaleEffect(
                      onTap: () {
                        setState(() {
                          _isPlayingAudio = !_isPlayingAudio;
                        });
                      },
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isPlayingAudio ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: _isPlayingAudio ? 0.65 : 0.2,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF22C55E),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      msg.audioDuration ?? '0:12',
                      style: GoogleFonts.inter(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ] else ...[
                Text(
                  msg.text,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    msg.time,
                    style: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.done_all_rounded, size: 14, color: Color(0xFF67E8F9)),
                ],
              ),
            ],
          ),
        ),
      );
    } else {
      // Balão do Aluno / Cliente à Esquerda (Grafite Dark)
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12, right: 60),
          constraints: const BoxConstraints(maxWidth: 580),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF1E232D), // Grafite escuro harmonioso
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(4),
              bottomRight: Radius.circular(16),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (msg.isAudio) ...[
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: Color(0xFF22C55E),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: 0.2,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF22C55E),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      msg.audioDuration ?? '0:04',
                      style: GoogleFonts.inter(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ] else ...[
                Text(
                  msg.text,
                  style: GoogleFonts.inter(
                    color: const Color(0xFFE5E7EB),
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  msg.time,
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.4),
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  // Barra de Envio Inferior (Dark Theme)
  Widget _buildInputBottomBar() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        border: Border(
          top: BorderSide(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
      ),
      child: Column(
        children: [
          // Abas superiores da caixa de texto: "Resposta" | "Nota interna" + Canal WhatsApp
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
            child: Row(
              children: [
                // Aba Resposta
                TouchScaleEffect(
                  onTap: () => setState(() => _activeTab = 'resposta'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _activeTab == 'resposta' ? const Color(0xFF22C55E) : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                    child: Text(
                      'Resposta',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: _activeTab == 'resposta' ? const Color(0xFF22C55E) : Colors.white.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Aba Nota Interna
                TouchScaleEffect(
                  onTap: () => setState(() => _activeTab = 'nota'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _activeTab == 'nota' ? const Color(0xFFD97706) : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                    child: Text(
                      'Nota interna',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _activeTab == 'nota' ? const Color(0xFFD97706) : Colors.white.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
                const Spacer(),

                // Canal Conectado
                Row(
                  children: [
                    const Icon(Icons.chat, size: 14, color: Color(0xFF22C55E)),
                    const SizedBox(width: 6),
                    Text(
                      _selectedChat?.channel=='instagram'?'Instagram':'WhatsApp',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.6),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Campo de Texto de Digitação
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: TextField(
              controller: _messageController,
              maxLines: 3,
              minLines: 1,
              style: GoogleFonts.inter(fontSize: 13.5, color: Colors.white),
              decoration: InputDecoration(
                hintText: _activeTab == 'resposta' ? 'Escreva uma resposta para o aluno...' : 'Adicione uma nota interna privada...',
                hintStyle: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.35)),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),

          // Barra de Ações Inferior: Anexos, Áudio, Respostas Rápidas e Botão Enviar
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.attach_file, color: Colors.white.withValues(alpha: 0.5), size: 20),
                  tooltip: 'Anexar documento ou imagem',
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Seletor de anexos aberto.')),
                    );
                  },
                ),
                IconButton(
                  icon: Icon(Icons.mic_none_outlined, color: Colors.white.withValues(alpha: 0.5), size: 20),
                  tooltip: 'Gravar áudio',
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Gravação de áudio iniciada...')),
                    );
                  },
                ),
                TouchScaleEffect(
                  onTap: _showQuickRepliesDialog,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161820),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.bookmark_outline, size: 14, color: Colors.white.withValues(alpha: 0.6)),
                        const SizedBox(width: 4),
                        Text(
                          'Respostas rápidas',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                TouchScaleEffect(
                  onTap: _sendMessage,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _activeTab == 'resposta'
                            ? [const Color(0xFF22C55E), const Color(0xFF16A34A)]
                            : [const Color(0xFFD97706), const Color(0xFFB45309)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: (_activeTab == 'resposta' ? const Color(0xFF22C55E) : const Color(0xFFD97706))
                              .withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Text(
                          _activeTab == 'resposta' ? 'Enviar' : 'Salvar Nota',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.send_rounded, size: 14, color: Colors.white),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
