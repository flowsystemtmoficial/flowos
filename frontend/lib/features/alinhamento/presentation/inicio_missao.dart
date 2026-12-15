import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'alinhamento_theme.dart';
import 'inicio_widgets.dart';

/// Próxima ação como "missão ativa", com brilho pulsante.
class InicioMissao extends StatelessWidget {
  final InicioTrilhaData trilha;
  final void Function(Map passo) onAbrir;
  const InicioMissao({super.key, required this.trilha, required this.onAbrir});

  @override
  Widget build(BuildContext context) {
    final proximo = trilha.proximo;
    final proxima = trilha.proximaPatente;
    return InicioPulse(
      duration: const Duration(milliseconds: 2600),
      builder: (context, v) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              kAlnPrimary.withValues(alpha: .22),
              const Color(0xFF12111F),
              kInicioCiano.withValues(alpha: .10),
            ],
          ),
          border: Border.all(
            color: kInicioLilas.withValues(alpha: .25 + .3 * v),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: kAlnPrimary.withValues(alpha: .12 + .18 * v),
              blurRadius: 30 + 30 * v,
              spreadRadius: -4,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (proximo != null)
              Positioned(
                right: 24,
                top: -18,
                child: Text(
                  (trilha.indiceAtual + 1).toString().padLeft(2, '0'),
                  style: alnText(
                    150,
                    weight: FontWeight.w900,
                    color: Colors.white.withValues(alpha: .05),
                  ).copyWith(height: 1),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(30),
              child: proximo == null
                  ? _concluida(context)
                  : _ativa(context, proximo, proxima),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ativa(BuildContext context, Map proximo, InicioPatente? proxima) {
    final desc = '${proximo['como'] ?? proximo['porque'] ?? ''}';
    final progresso = proximo['progresso'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            const InicioChip('MISSÃO ATIVA', icone: Icons.my_location_rounded),
            InicioChip(
              'ETAPA ${trilha.indiceAtual + 1} DE ${trilha.total}',
              cor: kInicioCiano,
            ),
            if (progresso != null)
              InicioChip('$progresso', cor: kAlnGold, icone: Icons.timelapse),
          ],
        ),
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${proximo['titulo'] ?? ''}',
                style: alnText(30, weight: FontWeight.w800).copyWith(height: 1.15),
              ),
              if (desc.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  desc,
                  style: alnText(13, color: const Color(0xFFB5B1C5)).copyWith(height: 1.65),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 16,
          runSpacing: 14,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: () => onAbrir(proximo),
              icon: const Icon(Icons.rocket_launch_rounded, size: 18),
              label: const Text('Cumprir missão'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF1B1536),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                textStyle: alnText(14, weight: FontWeight.w800, color: Colors.black),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            if (proxima != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.emoji_events_rounded, size: 16, color: kAlnGold),
                  const SizedBox(width: 8),
                  Text(
                    'Recompensa: rumo a ${proxima.nome}',
                    style: alnText(12, color: kAlnTextSec),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  Widget _concluida(BuildContext context) => Row(
    children: [
      const InicioTriforce(size: 56),
      const SizedBox(width: 20),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              trilha.total == 0
                  ? 'Comece pelo seu plano'
                  : 'Jornada concluída. Hora de escalar.',
              style: alnText(24, weight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Abra seu plano e defina o próximo grande objetivo.',
              style: alnText(13, color: kAlnTextSec),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.push('/alinhamento/acao'),
              child: const Text('Abrir meu plano'),
            ),
          ],
        ),
      ),
    ],
  );
}

/// Mapa horizontal da jornada, centralizado na etapa atual.
class InicioJornada extends StatefulWidget {
  final InicioTrilhaData trilha;
  final void Function(Map passo) onAbrir;
  const InicioJornada({super.key, required this.trilha, required this.onAbrir});

  @override
  State<InicioJornada> createState() => _InicioJornadaState();
}

class _InicioJornadaState extends State<InicioJornada> {
  static const _largura = 150.0;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final i = widget.trilha.indiceAtual;
      if (i < 0) return;
      final alvo = (i * _largura - _scroll.position.viewportDimension / 2 + _largura / 2)
          .clamp(0.0, _scroll.position.maxScrollExtent);
      _scroll.animateTo(
        alvo,
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.trilha;
    return InicioGlass(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InicioSecaoTitulo(
            eyebrow: 'SUA TRILHA',
            titulo: 'Mapa da jornada',
            trailing: InicioChip(
              '${t.feitos} DE ${t.total} CONCLUÍDOS',
              cor: kInicioVerde,
              icone: Icons.check_circle_rounded,
            ),
          ),
          const SizedBox(height: 22),
          if (t.total == 0)
            Text('Sua trilha está sendo preparada.', style: alnText(13, color: kAlnTextSec))
          else
            SizedBox(
              height: 128,
              child: ListView.builder(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                itemCount: t.total,
                itemBuilder: (_, i) => _No(
                  largura: _largura,
                  passo: t.passos[i],
                  indice: i,
                  primeiro: i == 0,
                  ultimo: i == t.total - 1,
                  atual: i == t.indiceAtual,
                  alcancado: t.indiceAtual < 0 || i <= t.indiceAtual,
                  onTap: () => widget.onAbrir(t.passos[i]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _No extends StatelessWidget {
  final double largura;
  final Map passo;
  final int indice;
  final bool primeiro, ultimo, atual, alcancado;
  final VoidCallback onTap;
  const _No({
    required this.largura,
    required this.passo,
    required this.indice,
    required this.primeiro,
    required this.ultimo,
    required this.atual,
    required this.alcancado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final feito = passo['ok'] == true;
    final corLinhaEsq = alcancado ? kInicioVerde : kAlnBorder;
    final corLinhaDir = feito ? kInicioVerde : kAlnBorder;
    return SizedBox(
      width: largura,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          children: [
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 3,
                      color: primeiro ? Colors.transparent : corLinhaEsq,
                    ),
                  ),
                  _Marco(feito: feito, atual: atual, numero: indice + 1),
                  Expanded(
                    child: Container(
                      height: 3,
                      color: ultimo ? Colors.transparent : corLinhaDir,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (atual)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'VOCÊ ESTÁ AQUI',
                  style: alnText(8, weight: FontWeight.w800, color: kInicioLilas, spacing: 1.2),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                '${passo['titulo'] ?? ''}',
                textAlign: TextAlign.center,
                maxLines: atual ? 3 : 2,
                overflow: TextOverflow.ellipsis,
                style: alnText(
                  11,
                  weight: atual ? FontWeight.w700 : FontWeight.w500,
                  color: atual || feito ? Colors.white : kAlnTextSec,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Marco extends StatelessWidget {
  final bool feito, atual;
  final int numero;
  const _Marco({required this.feito, required this.atual, required this.numero});

  @override
  Widget build(BuildContext context) {
    if (atual) {
      return InicioPulse(
        duration: const Duration(milliseconds: 1500),
        builder: (_, v) => Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFF7C5CF0), Color(0xFF22D3EE)],
            ),
            boxShadow: [
              BoxShadow(
                color: kAlnPrimary.withValues(alpha: .4 + .4 * v),
                blurRadius: 12 + 14 * v,
                spreadRadius: 2 * v,
              ),
            ],
          ),
          child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
        ),
      );
    }
    if (feito) {
      return Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: kInicioVerde,
          boxShadow: [BoxShadow(color: kInicioVerde.withValues(alpha: .35), blurRadius: 10)],
        ),
        child: const Icon(Icons.check_rounded, size: 18, color: kAlnBackground),
      );
    }
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: kAlnSurface,
        border: Border.all(color: kAlnBorder, width: 1.5),
      ),
      child: Text('$numero', style: alnText(11, weight: FontWeight.w700, color: kAlnTextSec)),
    );
  }
}
