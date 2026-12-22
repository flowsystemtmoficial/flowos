import 'package:flutter/material.dart';

import 'alinhamento_theme.dart';

/// Seções recolhidas pelo usuário, lembradas enquanto o app estiver aberto (tela + título).
final _recolhidas = <String>{};

/// Cabeçalho que abre e fecha o [child]. Começa aberta. O conteúdo recolhido continua montado,
/// porque algumas seções alimentam os indicadores do topo da tela ao carregar.
class SecaoRecolhivel extends StatefulWidget {
  final String titulo;
  final Widget cabecalho;
  final Widget child;

  const SecaoRecolhivel({super.key, required this.titulo, required this.cabecalho, required this.child});

  @override
  State<SecaoRecolhivel> createState() => _SecaoRecolhivelState();
}

class _SecaoRecolhivelState extends State<SecaoRecolhivel> {
  String get _id => '${ModalRoute.of(context)?.settings.name ?? ''}:${widget.titulo}';

  @override
  Widget build(BuildContext context) {
    final aberta = !_recolhidas.contains(_id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => aberta ? _recolhidas.add(_id) : _recolhidas.remove(_id)),
          child: Row(
            children: [
              Expanded(child: widget.cabecalho),
              const SizedBox(width: 8),
              Icon(
                aberta ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                color: kAlnTextSec,
                semanticLabel: aberta ? 'Recolher seção' : 'Expandir seção',
              ),
            ],
          ),
        ),
        Visibility(visible: aberta, maintainState: true, child: widget.child),
      ],
    );
  }
}
