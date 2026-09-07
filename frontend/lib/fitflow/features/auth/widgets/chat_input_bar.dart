import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/config/client_config.dart';

/// Formata celular BR conforme digita: (88) 9 9999-9999
/// Fixo (10 dígitos): (88) 9999-9999
class BrazilianPhoneInputFormatter extends TextInputFormatter {
  const BrazilianPhoneInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final clipped = digits.length > 11 ? digits.substring(0, 11) : digits;
    final formatted = formatBrazilianPhone(clipped);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

String formatBrazilianPhone(String digits) {
  final d = digits.replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return '';

  final buf = StringBuffer();
  final isMobile = d.length >= 3 && d[2] == '9';

  for (var i = 0; i < d.length; i++) {
    if (i == 0) buf.write('(');
    buf.write(d[i]);
    if (i == 1) buf.write(') ');
    if (isMobile) {
      if (i == 2) buf.write(' ');
      if (i == 6) buf.write('-');
    } else if (i == 5) {
      buf.write('-');
    }
  }
  return buf.toString();
}

class QuickReply {
  final String label;
  final String value;
  final bool isPrimary;

  const QuickReply({
    required this.label,
    required this.value,
    this.isPrimary = false,
  });
}

class ChatInputBar extends ConsumerStatefulWidget {
  final String hintText;
  final bool isLoading;
  final bool obscureText;
  final TextInputType keyboardType;
  final List<TextInputFormatter> inputFormatters;
  final List<QuickReply> quickReplies;
  final void Function(String) onSend;
  final void Function(QuickReply)? onQuickReply;
  final bool hideTextField;

  const ChatInputBar({
    super.key,
    required this.hintText,
    required this.onSend,
    this.isLoading = false,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.inputFormatters = const [],
    this.quickReplies = const [],
    this.onQuickReply,
    this.hideTextField = false,
  });

  @override
  ConsumerState<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends ConsumerState<ChatInputBar>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _hasText = false;
  bool _hidePassword = true;
  late final AnimationController _anim;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _hidePassword = widget.obscureText;
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _opacity = CurvedAnimation(parent: _anim, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward();

    _controller.addListener(() {
      final has = _controller.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
  }

  @override
  void didUpdateWidget(ChatInputBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hintText != widget.hintText ||
        oldWidget.keyboardType != widget.keyboardType ||
        oldWidget.obscureText != widget.obscureText) {
      _controller.clear();
      _hasText = false;
      _hidePassword = widget.obscureText;
      if (!widget.hideTextField) {
        _focusNode.unfocus();
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) {
            _focusNode.requestFocus();
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _anim.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty || widget.isLoading) return;
    _controller.clear();
    setState(() => _hasText = false);
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: Container(
          padding: const EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: 8,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFF111111),
            border: Border(
              top: BorderSide(color: Color(0xFF2C2C2E), width: 1),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Quick reply chips
              if (widget.quickReplies.isNotEmpty)
                _QuickRepliesRow(
                  replies: widget.quickReplies,
                  onTap: widget.onQuickReply,
                  isLoading: widget.isLoading,
                ),

              // Text input row — hidden on category/plan steps
              if (!widget.hideTextField)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 46),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1C1C1E),
                        borderRadius: BorderRadius.circular(23),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      child: TextField(
                        key: ValueKey(widget.keyboardType),
                        controller: _controller,
                        focusNode: _focusNode,
                        obscureText: widget.obscureText && _hidePassword,
                        keyboardType: widget.keyboardType,
                        inputFormatters: widget.inputFormatters,
                        textInputAction: TextInputAction.send,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                        ),
                        maxLines: widget.obscureText ||
                                widget.keyboardType == TextInputType.phone
                            ? 1
                            : 4,
                        minLines: 1,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          hintText: widget.hintText,
                          hintStyle: TextStyle(
                            color: Colors.white.withValues(alpha: 0.3),
                            fontSize: 15,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          suffixIcon: widget.obscureText
                              ? IconButton(
                                  tooltip: _hidePassword
                                      ? 'Mostrar senha'
                                      : 'Ocultar senha',
                                  icon: Icon(
                                    _hidePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: Colors.white54,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    setState(
                                      () => _hidePassword = !_hidePassword,
                                    );
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Send button
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: (_hasText && !widget.isLoading)
                          ? ClientConfig.primaryColor
                          : Colors.white.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(23),
                        onTap: (_hasText && !widget.isLoading) ? _submit : null,
                        child: Center(
                          child: widget.isLoading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white),
                                  ),
                                )
                              : Icon(
                                  Icons.arrow_upward_rounded,
                                  size: 20,
                                  color: _hasText
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.3),
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickRepliesRow extends StatelessWidget {
  final List<QuickReply> replies;
  final void Function(QuickReply)? onTap;
  final bool isLoading;

  const _QuickRepliesRow({
    required this.replies,
    required this.onTap,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: replies.map((r) {
            final isPrimary = r.isPrimary;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: isLoading ? null : () => onTap?.call(r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: isPrimary
                        ? ClientConfig.primaryColor
                        : const Color(0xFF2C2C2E),
                    borderRadius: BorderRadius.circular(20),
                    border: isPrimary
                        ? null
                        : Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                  ),
                  child: Text(
                    r.label,
                    style: TextStyle(
                      color: isPrimary ? Colors.white : Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}