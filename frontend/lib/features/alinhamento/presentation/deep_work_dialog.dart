import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'alinhamento_theme.dart';
import 'spotify_player_dialog.dart';

void abrirModoDeepWork(BuildContext context, {List<String> tarefasSugeridas = const []}) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: 0.88),
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: _DeepWorkDialog(tarefasSugeridas: tarefasSugeridas),
      ),
    ),
  );
}

class _DeepWorkDialog extends ConsumerStatefulWidget {
  final List<String> tarefasSugeridas;
  const _DeepWorkDialog({required this.tarefasSugeridas});

  @override
  ConsumerState<_DeepWorkDialog> createState() => _DeepWorkDialogState();
}

class _DeepWorkDialogState extends ConsumerState<_DeepWorkDialog> {
  int _duracaoMin = 50;
  late int _restanteSeg = 50 * 60;
  bool _rodando = false;
  Timer? _timer;
  late final TextEditingController _focoCtrl;
  final _notasCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _focoCtrl = TextEditingController(
      text: widget.tarefasSugeridas.isNotEmpty ? widget.tarefasSugeridas.first : '',
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focoCtrl.dispose();
    _notasCtrl.dispose();
    super.dispose();
  }

  void _setDuracao(int min) {
    _timer?.cancel();
    setState(() {
      _rodando = false;
      _duracaoMin = min;
      _restanteSeg = min * 60;
    });
  }

  void _toggle() {
    if (_rodando) {
      _timer?.cancel();
      setState(() => _rodando = false);
      return;
    }
    setState(() => _rodando = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_restanteSeg <= 1) {
        _timer?.cancel();
        setState(() {
          _rodando = false;
          _restanteSeg = 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🔥 Bloco Deep Work concluído!')),
        );
      } else {
        setState(() => _restanteSeg--);
      }
    });
  }

  String _fmt(int seg) {
    final m = (seg ~/ 60).toString().padLeft(2, '0');
    final s = (seg % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final pct = _duracaoMin > 0 ? (1.0 - (_restanteSeg / (_duracaoMin * 60))).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1017),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(color: kAlnPrimary.withValues(alpha: 0.2), blurRadius: 36, offset: const Offset(0, 12)),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: kAlnPrimary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: kAlnPrimary.withValues(alpha: 0.5)),
                  ),
                  child: const Icon(Icons.center_focus_strong_rounded, color: Color(0xFFC4B5FD), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Modo Deep Work', style: alnText(16.5, weight: FontWeight.w800, color: Colors.white)),
                      Text('Execução sem distrações', style: alnText(12, color: kAlnTextSec)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Abrir Spotify',
                  onPressed: () => abrirSpotifyPlayer(context),
                  icon: const Icon(Icons.graphic_eq_rounded, color: Color(0xFF1DB954), size: 21),
                ),
                IconButton(
                  tooltip: 'Sair do Modo Foco',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Center(
              child: Text(
                _fmt(_restanteSeg),
                style: alnText(52, weight: FontWeight.w900, color: Colors.white, spacing: 2),
              ),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: pct,
              backgroundColor: Colors.white10,
              color: kAlnPrimary,
              minHeight: 4,
              borderRadius: BorderRadius.circular(99),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in const [25, 50, 90])
                  ChoiceChip(
                    selected: _duracaoMin == m,
                    onSelected: (_) => _setDuracao(m),
                    label: Text('${m}m'),
                    showCheckmark: false,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: kAlnPrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  ),
                  onPressed: _toggle,
                  icon: Icon(_rodando ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 22),
                  label: Text(_rodando ? 'Pausar' : 'Iniciar foco'),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  onPressed: () => _setDuracao(_duracaoMin),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Zerar'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _focoCtrl,
              style: alnText(13.5, weight: FontWeight.w700),
              decoration: const InputDecoration(
                labelText: 'Batalha única deste bloco',
                hintText: 'No que você vai focar agora?',
                isDense: true,
              ),
            ),
            if (widget.tarefasSugeridas.isNotEmpty) ...[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final t in widget.tarefasSugeridas.take(5))
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          label: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(11)),
                          onPressed: () => setState(() => _focoCtrl.text = t),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _notasCtrl,
              minLines: 3,
              maxLines: 6,
              style: alnText(13),
              decoration: const InputDecoration(
                labelText: 'Rascunho rápido da sessão',
                hintText: 'Ideias ou pendências que surgirem sem quebrar o foco...',
                isDense: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
