import 'dart:async';

import 'package:flow_os/core/network/app_error.dart';
import 'package:flutter/material.dart';

/// Erro de carregamento amigável. Para falhas passageiras (servidor reiniciando,
/// sem rede) chama [onRetry] sozinho, com intervalo crescente.
///
/// Use [compact] em cartões, diálogos e outros espaços pequenos.
class FlowErrorView extends StatefulWidget {
  const FlowErrorView({super.key, required this.error, this.onRetry, this.acao, this.compact = false});

  final Object error;
  final VoidCallback? onRetry;
  final bool compact;

  /// Botão extra da tela (ex.: voltar para a lista). Substitui o "Voltar" automático.
  final Widget? acao;

  @override
  State<FlowErrorView> createState() => _FlowErrorViewState();
}

class _FlowErrorViewState extends State<FlowErrorView> with SingleTickerProviderStateMixin {
  static const _esperas = [5, 10, 20, 30];

  late final AnimationController _pulso =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  Timer? _timer;
  int _tentativa = 0;
  int _restam = 0;

  AppError get _erro => AppError.de(widget.error);
  bool get _reconecta => widget.onRetry != null && _erro.passageiro;

  @override
  void initState() {
    super.initState();
    if (_erro.passageiro) _pulso.repeat(reverse: true);
    if (_reconecta) _agendar();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulso.dispose();
    super.dispose();
  }

  void _agendar() {
    _timer?.cancel();
    _restam = _esperas[_tentativa.clamp(0, _esperas.length - 1)];
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_restam > 1) {
        setState(() => _restam--);
        return;
      }
      _tentar();
    });
  }

  void _tentar() {
    _tentativa++;
    widget.onRetry?.call();
    if (mounted && _reconecta) setState(_agendar);
  }

  IconData get _icone => switch (_erro.tipo) {
        AppErrorTipo.servidorFora => Icons.cloud_sync_rounded,
        AppErrorTipo.semConexao => Icons.wifi_off_rounded,
        AppErrorTipo.muitasTentativas => Icons.hourglass_top_rounded,
        AppErrorTipo.semAcesso => Icons.lock_outline_rounded,
        AppErrorTipo.outro => Icons.error_outline_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final erro = _erro;
    final cores = Theme.of(context).colorScheme;
    final destaque = erro.passageiro ? cores.primary : const Color(0xFFFBBF24);
    final suave = cores.onSurface.withValues(alpha: 0.65);

    if (widget.compact) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Icon(_icone, size: 18, color: destaque),
            Text(erro.titulo, style: TextStyle(fontSize: 13, color: cores.onSurface)),
            if (widget.acao != null) widget.acao!,
            if (widget.onRetry != null)
              TextButton(
                onPressed: _tentar,
                child: Text(_reconecta ? 'Tentar agora (${_restam}s)' : 'Tentar de novo'),
              ),
          ],
        ),
      );
    }

    final podeVoltar = widget.acao == null && (Navigator.maybeOf(context)?.canPop() ?? false);

    final cartao = Container(
      constraints: const BoxConstraints(maxWidth: 380),
      padding: const EdgeInsets.fromLTRB(28, 32, 28, 20),
      decoration: BoxDecoration(
        color: cores.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cores.onSurface.withValues(alpha: 0.08)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulso,
            builder: (context, child) => Container(
              padding: EdgeInsets.all(8 + 6 * _pulso.value),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: destaque.withValues(alpha: 0.05 + 0.05 * _pulso.value),
              ),
              child: child,
            ),
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(shape: BoxShape.circle, color: destaque.withValues(alpha: 0.16)),
              child: Icon(_icone, size: 36, color: destaque),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            erro.titulo,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: cores.onSurface),
          ),
          const SizedBox(height: 8),
          Text(
            erro.mensagem,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.5, color: suave),
          ),
          if (_reconecta) ...[
            const SizedBox(height: 20),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: destaque),
                ),
                const SizedBox(width: 10),
                Text('Tentando de novo em ${_restam}s', style: TextStyle(fontSize: 12.5, color: suave)),
              ],
            ),
          ],
          if (widget.onRetry != null || widget.acao != null || podeVoltar) ...[
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (widget.acao != null) widget.acao!,
                if (podeVoltar)
                  OutlinedButton(onPressed: () => Navigator.maybePop(context), child: const Text('Voltar')),
                if (widget.onRetry != null)
                  FilledButton.icon(
                    onPressed: _tentar,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Tentar agora'),
                  ),
              ],
            ),
          ],
          if (erro.detalhe != null) ...[
            const SizedBox(height: 8),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Detalhes técnicos', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: suave)),
                children: [
                  SelectableText(erro.detalhe!, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: suave)),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    // Material próprio: o cartão também aparece fora de um Scaffold.
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: cartao),
      ),
    );
  }
}
