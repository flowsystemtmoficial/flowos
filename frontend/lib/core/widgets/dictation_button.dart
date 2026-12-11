import 'dart:async';
import 'package:flutter/material.dart';
import '../speech/dictation_session.dart';

class DictationButton extends StatefulWidget {
  final TextEditingController controller;
  final VoidCallback? onChanged;
  final DictationSession? session;
  const DictationButton({
    super.key,
    required this.controller,
    this.onChanged,
    this.session,
  });
  @override
  State<DictationButton> createState() => _DictationButtonState();
}

class _DictationButtonState extends State<DictationButton>
    with WidgetsBindingObserver {
  late final session = widget.session ?? DictationSession.shared;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant DictationButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      unawaited(session.release(oldWidget.controller));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ([
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.detached,
    ].contains(state)) {
      unawaited(session.release(widget.controller));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(session.release(widget.controller));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final active = session.activeController == widget.controller;
      final blocked =
          session.stopping || (session.activeController != null && !active);
      return IconButton(
        tooltip: active
            ? 'Parar ditado'
            : 'Ditar em português (o serviço de voz pode usar a internet)',
        color: active
            ? Colors.redAccent
            : Theme.of(context).colorScheme.primary,
        icon: active && session.starting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                active ? Icons.stop_circle_outlined : Icons.mic_none,
                size: 22,
              ),
        onPressed: blocked
            ? null
            : () async {
                if (active) {
                  await session.stop();
                  return;
                }
                await session.start(
                  widget.controller,
                  onChanged: widget.onChanged,
                  onError: (message) {
                    if (mounted) {
                      ScaffoldMessenger.maybeOf(
                        context,
                      )?.showSnackBar(SnackBar(content: Text(message)));
                    }
                  },
                );
              },
      );
    },
  );
}
