import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../data/mentor_controller.dart';
import '../data/mentor_specialists.dart';
import '../../dashboard/presentation/flowos_mindmap_export.dart'
    show saveMindMapExport, utf8Bytes;
import 'alinhamento_theme.dart';
import 'mentor_export.dart';
import 'mentor_message.dart';
import 'mentor_start.dart';
import 'mentor_research_controls.dart';

class MentorChat extends ConsumerStatefulWidget {
  final MentorController controller;
  final String? initialQuestion;
  const MentorChat({super.key, required this.controller, this.initialQuestion});

  @override
  ConsumerState<MentorChat> createState() => _MentorChatState();
}

class _MentorChatState extends ConsumerState<MentorChat> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late final FocusNode _inputFocusNode;
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechReady = false;
  bool _listening = false;
  String _speechPrefix = '';
  int _messageCount = 0;

  @override
  void initState() {
    super.initState();
    _inputFocusNode = FocusNode(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.enter &&
            !HardwareKeyboard.instance.isShiftPressed) {
          _send();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
    );
    _input.text = widget.initialQuestion ?? '';
    _scrollToBottom(immediate: true);
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final pasted = data?.text;
    if (pasted == null || pasted.isEmpty) return;
    final sel = _input.selection;
    final text = _input.text;
    final start = sel.isValid ? sel.start.clamp(0, text.length) : text.length;
    final end = sel.isValid ? sel.end.clamp(start, text.length) : text.length;
    final nextText = text.replaceRange(start, end, pasted);
    _input.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + pasted.length),
    );
    _inputFocusNode.requestFocus();
  }

  void _scrollToBottom({bool immediate = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if (immediate) {
        _scroll.jumpTo(max);
      } else {
        _scroll.animateTo(
          max,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
      Future.delayed(const Duration(milliseconds: 120), () {
        if (!mounted || !_scroll.hasClients) return;
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });
    });
  }

  void _send([String? question]) {
    final text = question ?? _input.text;
    if (text.trim().isEmpty ||
        widget.controller.busy ||
        !widget.controller.enabled) {
      return;
    }
    _input.clear();
    if (_listening) {
      _speech.stop();
      setState(() => _listening = false);
    }
    widget.controller.ask(text);
  }

  Future<void> _toggleVoice() async {
    if (!widget.controller.enabled || widget.controller.busy) return;
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    try {
      if (!_speechReady) {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if ((status == 'done' || status == 'notListening') && mounted) {
              setState(() => _listening = false);
            }
          },
          onError: (_) {
            if (mounted) setState(() => _listening = false);
          },
        );
      }
      if (!_speechReady) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Microfone indisponível neste navegador/dispositivo.'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      _speechPrefix = _input.text.trim();
      setState(() => _listening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(localeId: 'pt_BR'),
        onResult: (res) {
          if (!mounted) return;
          final spoken = res.recognizedWords.trim();
          final next = _speechPrefix.isEmpty
              ? spoken
              : (spoken.isEmpty ? _speechPrefix : '$_speechPrefix $spoken');
          _input.text = next;
          _input.selection = TextSelection.collapsed(offset: next.length);
        },
      );
    } catch (_) {
      if (mounted) setState(() => _listening = false);
    }
  }

  /// Exporta a conversa inteira (carrega todas as páginas antigas antes) em Markdown.
  Future<void> _exportConversation() async {
    final state = widget.controller;
    if (state.busy || state.messages.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final title = (state.specialist ?? kMentorSupremo).name;
    messenger.showSnackBar(
      const SnackBar(content: Text('Preparando a exportação da conversa…')),
    );
    try {
      final rows = await state.loadFullConversation();
      final now = DateTime.now();
      final markdown = buildMentorChatMarkdown(
        title: title,
        messages: rows,
        exportedAt: now,
      );
      final destination = await saveMindMapExport(
        bytes: utf8Bytes(markdown),
        fileName: mentorExportFileName(title, now),
        mimeType: 'text/markdown',
      );
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            destination == null
                ? 'Conversa pronta para compartilhar.'
                : 'Conversa exportada: $destination',
          ),
        ),
      );
    } catch (e) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Não foi possível exportar a conversa: ${'$e'.replaceFirst('Exception: ', '')}'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _pickAttachment() async {
    final state = widget.controller;
    if (state.busy || !state.enabled || state.attachments.length >= 3) return;
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'pdf', 'mp3', 'wav', 'm4a', 'ogg'],
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return;
    if (bytes.length > 4 * 1024 * 1024) {
      state.error = 'Arquivo muito grande (máximo 4 MB).';
      state.emit();
      return;
    }
    final ext = (file.extension ?? '').toLowerCase();
    final mime = switch (ext) {
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'pdf' => 'application/pdf',
      'mp3' => 'audio/mpeg',
      'wav' => 'audio/wav',
      'm4a' => 'audio/mp4',
      'ogg' => 'audio/ogg',
      _ => 'application/octet-stream',
    };
    state.addAttachment(file.name, mime, base64Encode(bytes));
  }

  @override
  void dispose() {
    _speech.stop();
    _inputFocusNode.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.controller;
    final activeSpec = state.specialist ?? kMentorSupremo;

    if (state.messages.length != _messageCount) {
      final wasEmpty = _messageCount == 0;
      _messageCount = state.messages.length;
      if (state.previous == null) {
        _scrollToBottom(immediate: wasEmpty);
      }
    }

    return LayoutBuilder(builder: (context, box) {
      const maxContent = 860.0;
      final side = box.maxWidth > maxContent + 28
          ? (box.maxWidth - maxContent) / 2
          : 14.0;
      return SizedBox(
      width: double.infinity,
      child: Column(
          children: [
            if (!state.enabled)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Text(
                  'O Mentor aguarda a ativação do Gemini no servidor. Seu histórico continua disponível.',
                  style: alnText(11.5, color: Colors.orangeAccent),
                ),
              ),

            Expanded(
              child: ListView(
                controller: _scroll,
                padding: EdgeInsets.symmetric(horizontal: side, vertical: 14),
                children: [
                  if (state.previous != null)
                    Center(
                      child: TextButton(
                        onPressed: state.busy ? null : state.older,
                        child: Text('Ver mensagens anteriores', style: alnText(11.5, color: kAlnTextSec)),
                      ),
                    ),
                  if (state.messages.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: MentorStart(
                        onQuestion: _send,
                        enabled: state.enabled && !state.busy,
                        specialist: activeSpec,
                      ),
                    ),
                  for (final message in state.messages)
                    MentorMessage(
                      message: message,
                      assistantName: activeSpec.isInfra ? activeSpec.name : 'Jarvis',
                      onSendPrompt: _send,
                      onEdit: state.editAndResend,
                      busy: state.busy,
                    ),
                  if (state.busy)
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: kAlnPrimary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              state.busyStage.isNotEmpty
                                  ? state.busyStage
                                  : '${activeSpec.name} está analisando seus dados e executando ações…',
                              style: alnText(12, color: const Color(0xFFA78BFA)),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            if (state.error != null)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: side, vertical: 4),
                child: SelectableText(
                  state.error!,
                  style: alnText(11.5, color: Colors.orangeAccent),
                ),
              ),

            SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(side, 6, side, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 32,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Row(
                          children: [
                            Text(
                              '${state.status['daily'] ?? 0}/${state.status['dailyLimit'] ?? 20}',
                              style: alnText(10, color: kAlnTextSec.withValues(alpha: 0.8)),
                            ),
                            const SizedBox(width: 8),
                            _MentorChipBtn(
                              icon: Icons.bolt_rounded,
                              label: 'Briefing do Dia',
                              active: false,
                              accent: const Color(0xFFF59E0B),
                              onTap: state.enabled && !state.busy
                                  ? () => state.dailyBriefing()
                                  : null,
                            ),
                            const SizedBox(width: 6),
                            _MentorChipBtn(
                              icon: Icons.psychology_rounded,
                              label: 'Modo Profundo',
                              active: state.deepMode,
                              accent: const Color(0xFFA78BFA),
                              onTap: state.busy
                                  ? null
                                  : () {
                                      state.deepMode = !state.deepMode;
                                      state.emit();
                                    },
                            ),
                            const SizedBox(width: 6),
                            _MentorChipBtn(
                              icon: Icons.attach_file_rounded,
                              label: 'Anexar',
                              active: state.attachments.isNotEmpty,
                              accent: const Color(0xFF10B981),
                              onTap: state.enabled && !state.busy
                                  ? _pickAttachment
                                  : null,
                            ),
                            const SizedBox(width: 6),
                            _MentorChipBtn(
                              icon: Icons.content_paste_rounded,
                              label: 'Colar',
                              active: false,
                              accent: const Color(0xFF38BDF8),
                              onTap: state.enabled && !state.busy
                                  ? _pasteFromClipboard
                                  : null,
                            ),
                            const SizedBox(width: 6),
                            _MentorChipBtn(
                              icon: Icons.download_rounded,
                              label: 'Exportar conversa',
                              active: false,
                              accent: const Color(0xFFFB923C),
                              onTap: !state.busy && state.messages.isNotEmpty
                                  ? _exportConversation
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (state.attachments.isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (var i = 0; i < state.attachments.length; i++)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFF10B981).withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '📎 ${state.attachments[i]['name']}',
                                        style: alnText(10.5, color: const Color(0xFF10B981)),
                                      ),
                                      const SizedBox(width: 4),
                                      InkWell(
                                        onTap: () => state.removeAttachment(i),
                                        child: const Icon(Icons.close_rounded, size: 13, color: Color(0xFF10B981)),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    MentorResearchControls(controller: state),
                    Container(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1F20),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Tooltip(
                          message: state.researchEnabled
                              ? 'Pesquisa na internet ativada (${state.status['research_daily'] ?? 0}/${state.status['researchDailyLimit'] ?? 5} hoje)'
                              : 'Ativar pesquisa na internet (${state.status['research_daily'] ?? 0}/${state.status['researchDailyLimit'] ?? 5} hoje)',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: state.busy || state.status['researchEnabled'] == false
                                ? null
                                : () {
                                    state.researchEnabled = !state.researchEnabled;
                                    state.emit();
                                  },
                            child: Container(
                              height: 36,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: state.researchEnabled
                                    ? const Color(0xFF00E5FF).withValues(alpha: 0.16)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.travel_explore_rounded,
                                    size: 16,
                                    color: state.researchEnabled
                                        ? const Color(0xFF00E5FF)
                                        : kAlnTextSec,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Web ${state.status['research_daily'] ?? 0}/${state.status['researchDailyLimit'] ?? 5}',
                                    style: alnText(
                                      11,
                                      color: state.researchEnabled
                                          ? const Color(0xFF00E5FF)
                                          : kAlnTextSec,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _input,
                            focusNode: _inputFocusNode,
                            enabled: state.enabled && !state.busy,
                            minLines: 1,
                            maxLines: 4,
                            maxLength: 3000,
                            style: alnText(14),
                            decoration: InputDecoration(
                              hintText: activeSpec.isInfra ? 'Peça à ${activeSpec.name}' : 'Peça ao Jarvis',
                              hintStyle: alnText(14, color: Colors.white54),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 9,
                              ),
                              isDense: true,
                              counterText: '',
                            ),
                            onSubmitted: (_) => _send(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 38,
                          height: 38,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            tooltip: _listening
                                ? 'Parar ditado'
                                : (activeSpec.isInfra ? 'Falar com a ${activeSpec.name}' : 'Falar com o Jarvis'),
                            onPressed: state.enabled && !state.busy ? _toggleVoice : null,
                            style: IconButton.styleFrom(
                              backgroundColor: _listening
                                  ? Colors.redAccent.withValues(alpha: 0.2)
                                  : Colors.transparent,
                              shape: const CircleBorder(),
                            ),
                            icon: Icon(
                              _listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                              color: _listening ? Colors.redAccent : kAlnTextSec,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        SizedBox(
                          width: 38,
                          height: 38,
                          child: IconButton.filled(
                            padding: EdgeInsets.zero,
                            tooltip: 'Enviar pergunta',
                            onPressed: state.enabled && !state.busy
                                ? () => _send()
                                : null,
                            style: IconButton.styleFrom(
                              backgroundColor: kAlnPrimary,
                              shape: const CircleBorder(),
                            ),
                            icon: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 18),
                          ),
                        ),
                      ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _MentorChipBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color accent;
  final VoidCallback? onTap;
  const _MentorChipBtn({
    required this.icon,
    required this.label,
    required this.active,
    required this.accent,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: active ? accent.withValues(alpha: 0.16) : kAlnSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? accent : kAlnBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: active ? accent : kAlnTextSec),
            const SizedBox(width: 4),
            Text(
              label,
              style: alnText(
                10.5,
                color: active ? accent : kAlnTextSec,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
