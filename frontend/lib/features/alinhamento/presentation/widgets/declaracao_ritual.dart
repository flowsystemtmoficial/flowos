import 'package:flutter/material.dart';

import '../../data/triforce.dart';
import '../alinhamento_theme.dart';

const _ouro = Color(0xFFF5C542);
const _roxo = Color(0xFF8B5CF6);
const _verde = Color(0xFF10B981);

/// Etapa "Declare ⚡" do check-in matinal: Princípio Supremo + declarações
/// ativas, cada uma recitada segurando o botão por 3 segundos
/// (mão no coração, voz firme).
class DeclaracaoRitual extends StatelessWidget {
  final List<DeclaracaoItem> declaracoes;
  final Future<void> Function(DeclaracaoItem) onRecitar;
  final VoidCallback onCriar;

  const DeclaracaoRitual({
    super.key,
    required this.declaracoes,
    required this.onRecitar,
    required this.onCriar,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              colors: [
                _ouro.withValues(alpha: 0.18),
                _roxo.withValues(alpha: 0.10),
              ],
            ),
            border: Border.all(color: _ouro.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PRINCÍPIO SUPREMO DE COMPROMISSO',
                style: alnText(10.5, weight: FontWeight.w800, color: _ouro),
              ),
              const SizedBox(height: 8),
              Text(
                '"A definição de comprometer-se é: dedicar-se incondicionalmente."',
                style: alnText(15, weight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Mão no coração. Voz firme. Segure o botão e declare em voz alta.',
                style: alnText(12, color: kAlnTextSec),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (declaracoes.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kAlnBorder),
            ),
            child: Column(
              children: [
                Text(
                  'Você ainda não tem declarações ativas.',
                  style: alnText(13.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _ouro,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: onCriar,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Criar minha declaração'),
                ),
              ],
            ),
          )
        else
          for (final d in declaracoes)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _DeclaracaoCard(
                key: ValueKey(d.id),
                item: d,
                onRecitar: onRecitar,
              ),
            ),
      ],
    );
  }
}

class _DeclaracaoCard extends StatefulWidget {
  final DeclaracaoItem item;
  final Future<void> Function(DeclaracaoItem) onRecitar;
  const _DeclaracaoCard({
    super.key,
    required this.item,
    required this.onRecitar,
  });

  @override
  State<_DeclaracaoCard> createState() => _DeclaracaoCardState();
}

class _DeclaracaoCardState extends State<_DeclaracaoCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    _hold.addStatusListener((s) async {
      if (s == AnimationStatus.completed &&
          !_enviando &&
          !widget.item.recitadoHoje) {
        setState(() => _enviando = true);
        try {
          await widget.onRecitar(widget.item);
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
          }
        } finally {
          if (mounted) {
            _hold.value = 0;
            setState(() => _enviando = false);
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _soltar() {
    if (_hold.status != AnimationStatus.completed) _hold.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.item;
    final feito = d.recitadoHoje;
    final cor = feito ? _verde : _ouro;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: cor.withValues(alpha: feito ? 0.6 : 0.35),
          width: feito ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                feito
                    ? Icons.check_circle_rounded
                    : Icons.electric_bolt_rounded,
                color: cor,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  d.titulo,
                  style: alnText(15, weight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _ouro.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '🔥 ${feito ? d.streakDias : d.streakDias + 1}d',
                  style: alnText(11, weight: FontWeight.w800, color: _ouro),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kAlnSurfaceAlt,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kAlnBorder),
            ),
            child: Text(
              '"${d.texto}"',
              style: alnText(
                14,
                color: Colors.white,
              ).copyWith(fontStyle: FontStyle.italic, height: 1.45),
            ),
          ),
          const SizedBox(height: 14),
          if (feito)
            Center(
              child: Text(
                '⚡ Declarado hoje. Energia emitida.',
                style: alnText(13, weight: FontWeight.w700, color: _verde),
              ),
            )
          else
            Center(
              child: GestureDetector(
                onLongPressStart: (_) => _hold.forward(),
                onLongPressEnd: (_) => _soltar(),
                onLongPressCancel: _soltar,
                child: AnimatedBuilder(
                  animation: _hold,
                  builder: (_, _) => SizedBox(
                    width: 112,
                    height: 112,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 112,
                          height: 112,
                          child: CircularProgressIndicator(
                            value: _enviando ? null : _hold.value,
                            strokeWidth: 5,
                            color: _ouro,
                            backgroundColor: kAlnSurfaceAlt,
                          ),
                        ),
                        Container(
                          width: 90 + 10 * _hold.value,
                          height: 90 + 10 * _hold.value,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                _ouro.withValues(alpha: 0.95),
                                _roxo.withValues(alpha: 0.55),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _ouro.withValues(
                                  alpha: 0.15 + 0.4 * _hold.value,
                                ),
                                blurRadius: 12 + 24 * _hold.value,
                              ),
                            ],
                          ),
                          child: Text(
                            _hold.value > 0 ? 'Declare!' : 'Segure\n⚡',
                            textAlign: TextAlign.center,
                            style: alnText(
                              13,
                              weight: FontWeight.w800,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (!feito) ...[
            const SizedBox(height: 8),
            Center(
              child: Text(
                'Segure por 3 segundos enquanto recita em voz alta',
                style: alnText(11.5, color: kAlnTextSec),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
