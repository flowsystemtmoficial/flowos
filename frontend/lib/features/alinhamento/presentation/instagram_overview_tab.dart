import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'alinhamento_theme.dart';
import 'instagram_hero.dart';

const _metricas = [
  ('views', 'Visualizações', Icons.visibility_outlined, Color(0xFF60A5FA)),
  ('reach', 'Contas alcançadas', Icons.wifi_tethering_rounded, Color(0xFF22D3EE)),
  ('accounts_engaged', 'Contas engajadas', Icons.group_outlined, Color(0xFFA78BFA)),
  ('total_interactions', 'Interações', Icons.favorite_border_rounded, Color(0xFFF472B6)),
  ('profile_links_taps', 'Toques no link', Icons.ads_click_rounded, kAlnGold),
];

const _publicos = {'cidades': 'Cidades', 'idades': 'Idades', 'generos': 'Gênero'};
const _generos = {'F': 'Mulheres', 'M': 'Homens', 'U': 'Não informado'};

/// Métricas, evolução de seguidores, público e publicações.
class InstagramOverviewTab extends StatelessWidget {
  const InstagramOverviewTab({super.key, required this.dados, required this.sincronizando, required this.onSincronizar});

  final Map<String, dynamic> dados;
  final bool sincronizando;
  final VoidCallback onSincronizar;

  @override
  Widget build(BuildContext context) {
    final insights = dados['insights'] as Map? ?? const {};
    final totais = insights['totals'] as Map? ?? const {};
    final publico = insights['audience'] as Map? ?? const {};
    final semPermissao = insights['missingPermission'] == true;
    final posts = [for (final p in dados['media'] as List? ?? const []) Map<String, dynamic>.from(p as Map)];
    final historico = [
      for (final h in dados['history'] as List? ?? const [])
        if ((h as Map)['followers'] is num) (dia: '${h['day']}', total: (h['followers'] as num).toDouble()),
    ];
    final grupos = [
      for (final g in _publicos.entries)
        if (publico[g.key] is List && (publico[g.key] as List).isNotEmpty) g,
    ];
    final vazio = totais.isEmpty && grupos.isEmpty && posts.isEmpty && historico.length < 2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (semPermissao)
          IgCartao(
            child: Text(
              'A Meta não liberou as métricas. Adicione a permissão de insights ao app na Meta e reconecte o Instagram.',
              style: alnText(13, color: kAlnGold),
            ),
          ),
        if (vazio) _vazio(context),
        if (totais.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 2),
            child: Text(
              'Últimos ${insights['days'] ?? 28} dias',
              style: alnText(12, weight: FontWeight.w700, color: kAlnTextSec),
            ),
          ),
          _blocos(totais),
        ],
        if (historico.length >= 2) _evolucao(historico),
        if (grupos.isNotEmpty)
          IgCartao(
            titulo: 'Quem segue você',
            icone: Icons.pie_chart_outline_rounded,
            child: LayoutBuilder(
              builder: (context, c) {
                final colunas = c.maxWidth >= 720 ? grupos.length : 1;
                final largura = (c.maxWidth - 24 * (colunas - 1)) / colunas;
                return Wrap(
                  spacing: 24,
                  runSpacing: 18,
                  children: [
                    for (final g in grupos)
                      SizedBox(width: largura, child: _barras(g.key, g.value, publico[g.key] as List)),
                  ],
                );
              },
            ),
          ),
        if (posts.isNotEmpty) _grade(posts.take(12).toList()),
      ],
    );
  }

  Widget _vazio(BuildContext context) {
    final conectado = dados['connected'] == true;
    return IgCartao(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 22),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: kIgGradiente),
              child: const Icon(Icons.insights_rounded, color: Colors.white),
            ),
            const SizedBox(height: 14),
            Text(
              sincronizando ? 'Buscando dados do Instagram…' : 'Ainda não há métricas por aqui',
              style: alnText(16, weight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              conectado
                  ? 'Atualize para puxar alcance, público e publicações.'
                  : 'Conecte o Instagram para ver alcance, público e publicações.',
              style: alnText(12.5, color: kAlnTextSec),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: !conectado
                  ? () => context.go('/alinhamento/operacao/conexao')
                  : (sincronizando ? null : onSincronizar),
              icon: Icon(conectado ? Icons.refresh : Icons.link_rounded, size: 16),
              label: Text(conectado ? 'Atualizar' : 'Conectar Instagram'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _blocos(Map totais) {
    final itens = [
      for (final m in _metricas)
        if (totais[m.$1] != null) m,
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final colunas = c.maxWidth >= 800 ? itens.length.clamp(1, 5) : (c.maxWidth >= 480 ? 3 : 2);
        final largura = (c.maxWidth - 10 * (colunas - 1)) / colunas;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (chave, rotulo, icone, cor) in itens)
                Container(
                  width: largura,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [cor.withValues(alpha: 0.14), kAlnSurface],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icone, size: 18, color: cor),
                      const SizedBox(height: 10),
                      Text(igNumero(totais[chave]), style: alnText(24, weight: FontWeight.w900)),
                      Text(rotulo, style: alnText(11.5, color: kAlnTextSec), overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _evolucao(List<({String dia, double total})> historico) {
    final diferenca = (historico.last.total - historico.first.total).round();
    final totais = historico.map((h) => h.total);
    final menor = totais.reduce((a, b) => a < b ? a : b);
    final maior = totais.reduce((a, b) => a > b ? a : b);
    final folga = maior == menor ? 1.0 : (maior - menor) * 0.15;
    String diaMes(String iso) => iso.length >= 10 ? '${iso.substring(8, 10)}/${iso.substring(5, 7)}' : iso;

    return IgCartao(
      titulo: 'Evolução de seguidores',
      icone: Icons.show_chart_rounded,
      acao: AlnPill(
        label: '${diferenca > 0 ? '+' : ''}$diferenca no período',
        color: diferenca < 0 ? const Color(0xFFF87171) : const Color(0xFF10B981),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 140,
            child: LineChart(
              LineChartData(
                minY: menor - folga,
                maxY: maior + folga,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: const FlTitlesData(show: false),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => kAlnSurfaceAlt,
                    getTooltipItems: (pontos) => [
                      for (final p in pontos)
                        LineTooltipItem(
                          '${diaMes(historico[p.x.toInt()].dia)} · ${igNumero(p.y.round())}',
                          alnText(12, weight: FontWeight.w700),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [for (var i = 0; i < historico.length; i++) FlSpot(i.toDouble(), historico[i].total)],
                    isCurved: true,
                    preventCurveOverShooting: true,
                    barWidth: 3,
                    gradient: kIgGradiente,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [kIgRosa.withValues(alpha: 0.25), kIgRosa.withValues(alpha: 0)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(diaMes(historico.first.dia), style: alnText(11, color: kAlnTextSec)),
              Text(diaMes(historico.last.dia), style: alnText(11, color: kAlnTextSec)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _barras(String chave, String titulo, List itens) {
    final linhas = [
      for (final item in itens.map((i) => i as Map))
        (
          rotulo: chave == 'generos' ? _generos['${item['label']}'] ?? '${item['label']}' : '${item['label']}',
          valor: (item['value'] as num?) ?? 0,
        ),
    ];
    final maior = linhas.fold<num>(1, (m, l) => l.valor > m ? l.valor : m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(titulo, style: alnText(12.5, weight: FontWeight.w800, color: kAlnTextSec)),
        for (final l in linhas) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text(l.rotulo, style: alnText(12.5), overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              Text(igNumero(l.valor), style: alnText(12, weight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: l.valor / maior,
            minHeight: 5,
            borderRadius: BorderRadius.circular(4),
            backgroundColor: kAlnSurfaceAlt,
            valueColor: const AlwaysStoppedAnimation(kIgRosa),
          ),
        ],
      ],
    );
  }

  Widget _grade(List<Map<String, dynamic>> posts) {
    num curtidas(Map p) => (p['likes'] as num?) ?? 0;
    final campeao = posts.reduce((a, b) => curtidas(b) > curtidas(a) ? b : a);
    return IgCartao(
      titulo: 'Publicações recentes',
      icone: Icons.grid_on_rounded,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [for (final post in posts) _post(post, destaque: identical(post, campeao) && curtidas(post) > 0)],
          ),
        ),
      ),
    );
  }

  Widget _post(Map<String, dynamic> post, {required bool destaque}) {
    final legenda = post['caption'] as String? ?? '';
    final miniatura = post['thumbnail'] as String?;
    final link = post['permalink'] as String?;
    final tipo = switch (post['type']) {
      'REELS' || 'VIDEO' => Icons.play_circle_outline_rounded,
      'CAROUSEL_ALBUM' => Icons.filter_none_rounded,
      _ => null,
    };
    const sombra = [Shadow(color: Colors.black, blurRadius: 6)];

    return Tooltip(
      message: [
        if (legenda.isNotEmpty) legenda.length > 140 ? '${legenda.substring(0, 140)}…' : legenda,
        igQuando(post['timestamp']),
      ].join('\n'),
      child: GestureDetector(
        onTap: link == null ? null : () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication),
        child: MouseRegion(
          cursor: link == null ? MouseCursor.defer : SystemMouseCursors.click,
          child: Container(
            foregroundDecoration: destaque
                ? BoxDecoration(
                    border: Border.all(color: kAlnGold, width: 2),
                    borderRadius: BorderRadius.circular(8),
                  )
                : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (miniatura != null)
                    IgImagem(url: miniatura)
                  else
                    Container(
                      color: kAlnSurfaceAlt,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        legenda.isEmpty ? 'Sem legenda' : legenda,
                        style: alnText(11.5, color: kAlnTextSec),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (tipo != null)
                    Positioned(top: 6, right: 6, child: Icon(tipo, size: 18, color: Colors.white, shadows: sombra)),
                  if (destaque)
                    const Positioned(
                      top: 6,
                      left: 6,
                      child: Icon(Icons.star_rounded, size: 18, color: kAlnGold, shadows: sombra),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 14, 8, 5),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black87],
                        ),
                      ),
                      child: Text(
                        '♥ ${post['likes'] ?? '—'}   💬 ${post['comments'] ?? '—'}',
                        style: alnText(11.5, weight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
