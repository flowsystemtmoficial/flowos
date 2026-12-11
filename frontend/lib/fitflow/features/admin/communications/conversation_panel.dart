import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../../core/widgets/flow_app_bar_title.dart';
import 'connection_panel.dart';
import 'conversation_message.dart';
import 'conversation_service.dart';
import 'contact_avatar.dart';
import '../../../core/widgets/animated_background.dart';

class ConversationPanel extends StatefulWidget {
  final Map<String, dynamic> conversation;
  final CommunicationsCall call;
  final bool embedded;
  const ConversationPanel({
    super.key,
    required this.conversation,
    required this.call,
    this.embedded = false,
  });
  @override
  State<ConversationPanel> createState() => _ConversationPanelState();
}

class _ConversationPanelState extends State<ConversationPanel> {
  final _reply = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  Timer? _timer;
  String? _error;
  bool _busy = false;
  bool _loading = false;
  String? _snapshot;
  DateTime? _syncedAt;
  late String _mode;
  late Map<String, dynamic> _details;

  @override
  void initState() {
    super.initState();
    _mode = widget.conversation['mode'] as String;
    _details = {...widget.conversation};
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _reply.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading ||
        !mounted ||
        ModalRoute.of(context)?.isCurrent == false ||
        !TickerMode.valuesOf(context).enabled) {
      return;
    }
    _loading = true;
    try {
      if (_syncedAt == null ||
          DateTime.now().difference(_syncedAt!).inMinutes >= 1) {
        await widget
            .call('action', 'communications:syncConversation', {
              'conversationId': widget.conversation['id'],
            })
            .timeout(const Duration(seconds: 20))
            .catchError((_) => null);
        _syncedAt = DateTime.now();
      }
      final responses = await Future.wait([
        widget.call('query', 'communications:listMessages', {
          'conversationId': widget.conversation['id'],
        }),
        widget.call('query', 'communications:getConversation', {
          'conversationId': widget.conversation['id'],
        }),
      ]).timeout(const Duration(seconds: 12));
      final results = responses[0] as List;
      final details = responses[1];
      final snapshot = jsonEncode(responses);
      if (_snapshot == snapshot && _error == null) return;
      _snapshot = snapshot;
      if (mounted) {
        final follow =
            !_scroll.hasClients ||
            _scroll.position.maxScrollExtent - _scroll.offset < 100;
        final changed = _messages.length != results.length;
        setState(() {
          _error = null;
          if (details is Map) {
            _details = {..._details, ...Map<String, dynamic>.from(details)};
            _mode = _details['mode']?.toString() ?? _mode;
          }
          _messages = results
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        });
        if (follow && changed) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _scroll.hasClients) {
              _scroll.jumpTo(_scroll.position.maxScrollExtent);
            }
          });
        }
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      _loading = false;
    }
  }

  Future<void> _mutate(String path, Map<String, dynamic> args) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.call('mutation', path, {
        'conversationId': widget.conversation['id'],
        ...args,
      });
      if (!mounted) return;
      setState(() {
        _mode =
            args['mode']?.toString() ??
            (path.endsWith('sendReply') ? 'human' : _mode);
      });
      if (path.endsWith('sendReply')) _reply.clear();
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: widget.embedded
        ? null
        : AppBar(
            title: const FlowAppBarTitle(
              title: 'Conversa',
              icon: Icons.forum,
              gradientColors: [Color(0xFF25D366), Color(0xFF075E54)],
            ),
          ),
    body: widget.embedded
        ? _conversationBody()
        : AnimatedBackground(child: _conversationBody()),
  );

  Widget _conversationBody() => SafeArea(
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ContactAvatar(
                radius: 16,
                url: _details['profilePictureUrl']?.toString(),
              ),
              Text(
                _details['memberName']?.toString() ??
                    _details['contactName']?.toString() ??
                    '${widget.conversation['remoteJid']}'.split('@').first,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(_mode == 'human' ? 'Manual' : 'Automático'),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _mutate('communications:setConversationMode', {
                        'mode': _mode == 'human' ? 'automatic' : 'human',
                      }),
                child: Text(
                  _mode == 'human'
                      ? 'Devolver ao automático'
                      : 'Assumir conversa',
                ),
              ),
            ],
          ),
        ),
        if (_error != null)
          Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
        ConversationService(
          conversation: _details,
          busy: _busy,
          mutate: _mutate,
        ),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: _messages.length,
            itemBuilder: (context, index) => ConversationMessage(
              message: _messages[index],
              call: widget.call,
            ),
          ),
        ),
        if (_details['optedOut'] == true)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Envios bloqueados: o contato pediu para parar.'),
          )
        else
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _reply,
                    maxLines: 3,
                    minLines: 1,
                    maxLength: 4000,
                    decoration: const InputDecoration(
                      hintText: 'Digite uma mensagem',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      counterText: '',
                      filled: true,
                      fillColor: Color(0xFF202C33),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(24)),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _busy
                      ? null
                      : () {
                          if (_reply.text.trim().isEmpty) return;
                          _mutate('communications:sendReply', {
                            'text': _reply.text,
                          });
                        },
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
