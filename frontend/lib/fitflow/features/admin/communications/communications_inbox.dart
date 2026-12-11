import 'package:flutter/material.dart';
import 'connection_panel.dart';
import 'conversation_panel.dart';
import 'conversation_service.dart';
import 'contact_avatar.dart';

class CommunicationsInbox extends StatefulWidget {
  final List<Map<String, dynamic>> conversations;
  final CommunicationsCall call;
  const CommunicationsInbox({
    super.key,
    required this.conversations,
    required this.call,
  });
  @override
  State<CommunicationsInbox> createState() => _CommunicationsInboxState();
}

class _CommunicationsInboxState extends State<CommunicationsInbox> {
  String _search = '';
  String? _selected;
  bool _pendingOnly = false;
  bool _overdueOnly = false;
  bool _interestsOnly = false;
  bool _departedOnly = false;
  bool _overdue(Map<String, dynamic> chat) {
    final due = DateTime.tryParse('${chat['followupDueAt']}');
    return chat['serviceStatus'] != 'resolved' &&
        chat['departed'] != true &&
        due != null &&
        due.isBefore(DateTime.now());
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 850;
      final chats = widget.conversations
          .where(
            (chat) =>
                "${chat['memberName'] ?? ''} ${chat['contactName'] ?? ''} ${chat['remoteJid']}"
                    .toLowerCase()
                    .contains(_search.toLowerCase()) &&
                (!_pendingOnly || chat['mode'] == 'human') &&
                (!_overdueOnly || _overdue(chat)) &&
                (!_interestsOnly || chat['serviceStatus'] == 'new_interest') &&
                (!_departedOnly || chat['departed'] == true),
          )
          .toList();
      final selected = widget.conversations
          .where((chat) => chat['id'] == _selected)
          .firstOrNull;
      final list = Material(
        color: Colors.white.withValues(alpha: .035),
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Conversas',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextField(
                onChanged: (value) => setState(() => _search = value.trim()),
                decoration: const InputDecoration(
                  hintText: 'Buscar nome ou número',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  prefixIcon: Icon(Icons.search),
                  filled: true,
                  fillColor: Color(0xFF202C33),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(24)),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('Todas'),
                      selected:
                          !_pendingOnly &&
                          !_overdueOnly &&
                          !_interestsOnly &&
                          !_departedOnly,
                      onSelected: (_) => setState(() {
                        _pendingOnly = false;
                        _overdueOnly = false;
                        _interestsOnly = false;
                        _departedOnly = false;
                      }),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Manuais'),
                      selected: _pendingOnly,
                      onSelected: (_) => setState(() => _pendingOnly = true),
                    ),
                    FilterChip(
                      label: const Text('Novos interessados'),
                      selected: _interestsOnly,
                      onSelected: (value) =>
                          setState(() => _interestsOnly = value),
                    ),
                    FilterChip(
                      label: const Text('Retornos atrasados'),
                      selected: _overdueOnly,
                      onSelected: (value) =>
                          setState(() => _overdueOnly = value),
                    ),
                    FilterChip(
                      label: const Text('Saiu'),
                      selected: _departedOnly,
                      onSelected: (value) =>
                          setState(() => _departedOnly = value),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: chats.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Nenhuma conversa aqui ainda.\nAs mensagens recebidas aparecerão nesta lista.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: chats.length,
                      separatorBuilder: (_, _) => const Divider(
                        height: 1,
                        indent: 76,
                        color: Color(0xFF202C33),
                      ),
                      itemBuilder: (context, index) {
                        final chat = chats[index];
                        final phone = '${chat['remoteJid']}'.split('@').first;
                        final date = DateTime.tryParse(
                          '${chat['lastMessageAt'] ?? chat['updatedAt']}',
                        )?.toLocal();
                        final time = date == null
                            ? ''
                            : '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                        return ListTile(
                          selected: wide && _selected == chat['id'],
                          selectedTileColor: const Color(0xFF2A3942),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 2,
                          ),
                          leading: ContactAvatar(
                            url: chat['profilePictureUrl']?.toString(),
                          ),
                          title: Text(
                            chat['memberName']?.toString() ??
                                chat['contactName']?.toString() ??
                                phone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                chat['optedOut'] == true
                                    ? 'Contato pediu para parar'
                                    : '${chat['lastBody'] ?? chat['pendingReason'] ?? (chat['mode'] == 'human' ? 'Atendimento manual' : 'Atendimento automático')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${ConversationService.labels[ConversationService.status(chat)] ?? 'Em conversa'}${_overdue(chat) ? ' · Retorno atrasado' : ''}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _overdue(chat)
                                      ? Colors.orange
                                      : const Color(0xFF00A884),
                                ),
                              ),
                            ],
                          ),
                          trailing: Text(
                            time,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF8696A0),
                            ),
                          ),
                          onTap: () {
                            if (wide) {
                              setState(() => _selected = '${chat['id']}');
                              return;
                            }
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ConversationPanel(
                                  conversation: chat,
                                  call: widget.call,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      );
      if (!wide) return list;
      return Row(
        children: [
          SizedBox(width: 280, child: list),
          const VerticalDivider(width: 1, color: Color(0xFF2A3942)),
          Expanded(
            child: selected == null
                ? const ColoredBox(
                    color: Colors.transparent,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.forum_outlined,
                            size: 70,
                            color: Color(0xFF00A884),
                          ),
                          SizedBox(height: 20),
                          Text(
                            'Recepção digital',
                            style: TextStyle(fontSize: 26),
                          ),
                          SizedBox(height: 8),
                          Text('Selecione uma conversa para atender.'),
                        ],
                      ),
                    ),
                  )
                : ConversationPanel(
                    key: ValueKey(selected['id']),
                    conversation: selected,
                    call: widget.call,
                    embedded: true,
                  ),
          ),
        ],
      );
    },
  );
}
