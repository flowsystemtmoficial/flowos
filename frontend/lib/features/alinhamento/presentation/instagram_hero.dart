import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'alinhamento_theme.dart';

const kIgRosa = Color(0xFFE1306C);

/// Degradê do Instagram: só em detalhes (anel, indicador de aba, gráfico).
const kIgGradiente = LinearGradient(
  begin: Alignment.bottomLeft,
  end: Alignment.topRight,
  colors: [Color(0xFFF9CE34), Color(0xFFEE2A7B), Color(0xFF6228D7)],
);

/// Datas do servidor: milissegundos ou texto ISO (a Meta manda o fuso como +0000, que o DateTime aceita).
DateTime? igData(Object? valor) {
  if (valor is num) return DateTime.fromMillisecondsSinceEpoch(valor.toInt());
  return DateTime.tryParse(valor?.toString() ?? '')?.toLocal();
}

String igQuando(Object? valor) {
  final d = igData(valor);
  if (d == null) return '';
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${dois(d.day)}/${dois(d.month)} às ${dois(d.hour)}:${dois(d.minute)}';
}

String igNumero(Object? valor) => valor is num ? NumberFormat.decimalPattern('pt_BR').format(valor) : '—';

/// Superfície padrão da tela.
class IgCartao extends StatelessWidget {
  const IgCartao({super.key, this.titulo, this.icone, this.acao, required this.child});

  final String? titulo;
  final IconData? icone;
  final Widget? acao;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: kAlnBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (titulo != null) ...[
          Row(
            children: [
              if (icone != null) ...[Icon(icone, size: 17, color: kIgRosa), const SizedBox(width: 8)],
              Expanded(child: Text(titulo!, style: alnText(15, weight: FontWeight.w800))),
              ?acao,
            ],
          ),
          const SizedBox(height: 14),
        ],
        child,
      ],
    ),
  );
}

/// Imagem de rede com substituto quando falta ou falha.
class IgImagem extends StatelessWidget {
  const IgImagem({super.key, required this.url, this.icone = Icons.image_outlined});

  final String? url;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    final vazio = ColoredBox(color: kAlnSurfaceAlt, child: Icon(icone, color: Colors.white38));
    if (url == null) return vazio;
    return Image.network(
      url!,
      fit: BoxFit.cover,
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
      errorBuilder: (_, _, _) => vazio,
    );
  }
}

/// Foto redonda com o anel degradê dos stories.
class IgAnel extends StatelessWidget {
  const IgAnel({super.key, required this.url, this.lado = 92});

  final String? url;
  final double lado;

  @override
  Widget build(BuildContext context) => Container(
    width: lado,
    height: lado,
    padding: const EdgeInsets.all(3),
    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: kIgGradiente),
    child: Container(
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(shape: BoxShape.circle, color: kAlnSurface),
      child: ClipOval(child: IgImagem(url: url, icone: Icons.person_outline)),
    ),
  );
}

/// Cabeçalho do perfil: identidade, números e situação da conexão.
class IgHero extends StatelessWidget {
  const IgHero({
    super.key,
    required this.dados,
    required this.fotoUrl,
    required this.sincronizando,
    required this.onSincronizar,
    required this.onEditar,
  });

  final Map<String, dynamic> dados;
  final String? fotoUrl;
  final bool sincronizando;
  final VoidCallback onSincronizar;
  final VoidCallback onEditar;

  @override
  Widget build(BuildContext context) {
    final conectado = dados['connected'] == true;
    final perfil = dados['view'] as Map? ?? const {};
    String? texto(String chave) {
      final valor = perfil[chave]?.toString() ?? '';
      return valor.isEmpty ? null : valor;
    }

    final usuario = texto('username');
    final nome = texto('name');
    final bio = texto('biography');
    final links = perfil['links'] as List? ?? const [];
    final banners = perfil['banners'] as List? ?? const [];
    final genero = switch (perfil['gender']) {
      'feminino' => 'Feminino',
      'masculino' => 'Masculino',
      'personalizado' => texto('genderCustom'),
      _ => null,
    };
    final detalhes = [?texto('pronouns'), ?genero, ...banners.map((b) => '$b')];
    final sincronizado = dados['syncedAt'] == null ? null : 'Atualizado em ${igQuando(dados['syncedAt'])}';

    final identidade = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(usuario == null ? 'Seu Instagram' : '@$usuario', style: alnText(21, weight: FontWeight.w900)),
            AlnPill(
              label: conectado ? 'Conectado' : 'Desconectado',
              color: conectado ? const Color(0xFF10B981) : kAlnGold,
              icon: conectado ? Icons.check_circle_rounded : Icons.link_off_rounded,
            ),
            if (perfil['aiCreator'] == true)
              const AlnPill(label: 'Criador com IA', color: kAlnPrimary, icon: Icons.auto_awesome),
          ],
        ),
        if (nome != null) Text(nome, style: alnText(13.5, weight: FontWeight.w700)),
        if (detalhes.isNotEmpty) Text(detalhes.join(' · '), style: alnText(12, color: kAlnTextSec)),
        if (bio != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(bio, style: alnText(13).copyWith(height: 1.45)),
          ),
        for (final link in links.map((l) => l as Map))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              (link['title']?.toString() ?? '').isEmpty ? '${link['url']}' : '${link['title']}: ${link['url']}',
              style: alnText(12.5, color: kIgRosa),
            ),
          ),
      ],
    );

    Widget numero(String rotulo, Object? valor) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(igNumero(valor), style: alnText(22, weight: FontWeight.w900)),
        Text(rotulo, style: alnText(11.5, color: kAlnTextSec)),
      ],
    );

    final numeros = Wrap(
      spacing: 36,
      runSpacing: 10,
      children: [
        numero('Seguidores', perfil['followers']),
        numero('Seguindo', perfil['follows']),
        numero('Publicações', perfil['posts']),
      ],
    );

    final acoes = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (conectado)
          FilledButton.icon(
            onPressed: sincronizando ? null : onSincronizar,
            icon: const Icon(Icons.refresh, size: 16),
            label: Text(sincronizando ? 'Atualizando…' : 'Atualizar'),
          ),
        OutlinedButton.icon(
          onPressed: onEditar,
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Editar perfil'),
        ),
      ],
    );

    return IgCartao(
      child: LayoutBuilder(
        builder: (context, c) {
          final largo = c.maxWidth >= 640;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (largo)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IgAnel(url: fotoUrl),
                    const SizedBox(width: 20),
                    Expanded(child: identidade),
                    const SizedBox(width: 16),
                    acoes,
                  ],
                )
              else ...[
                Align(alignment: Alignment.centerLeft, child: IgAnel(url: fotoUrl, lado: 80)),
                const SizedBox(height: 12),
                identidade,
                const SizedBox(height: 12),
                acoes,
              ],
              const SizedBox(height: 16),
              const Divider(height: 1, color: kAlnBorder),
              const SizedBox(height: 14),
              numeros,
              if (sincronizado != null) ...[
                const SizedBox(height: 10),
                Text(sincronizado, style: alnText(11.5, color: kAlnTextSec)),
              ],
              if (!conectado) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                  decoration: BoxDecoration(
                    color: kAlnGold.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kAlnGold.withValues(alpha: 0.35)),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        dados['lastError']?.toString() ?? 'Instagram desconectado.',
                        style: alnText(13, color: kAlnGold),
                      ),
                      TextButton.icon(
                        onPressed: () => context.go('/alinhamento/operacao/conexao'),
                        icon: const Icon(Icons.link_rounded, size: 16),
                        label: const Text('Ir para Canais & Conexões'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Um item da "força do perfil"; [aba] é onde ele se resolve.
typedef IgPasso = ({String rotulo, bool ok, int aba});

class IgForca extends StatelessWidget {
  const IgForca({super.key, required this.passos, required this.onAbrir});

  final List<IgPasso> passos;
  final ValueChanged<int> onAbrir;

  @override
  Widget build(BuildContext context) {
    final feitos = passos.where((p) => p.ok).length;
    final fracao = passos.isEmpty ? 0.0 : feitos / passos.length;
    final proximo = passos.where((p) => !p.ok).firstOrNull;
    return IgCartao(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Força do perfil', style: alnText(14, weight: FontWeight.w800))),
              Text('${(fracao * 100).round()}%', style: alnText(18, weight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 8,
              color: kAlnSurfaceAlt,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: fracao,
                heightFactor: 1,
                child: const DecoratedBox(decoration: BoxDecoration(gradient: kIgGradiente)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('$feitos de ${passos.length} itens prontos', style: alnText(12, color: kAlnTextSec)),
              if (proximo != null)
                ActionChip(
                  avatar: const Icon(Icons.arrow_forward_rounded, size: 15, color: kIgRosa),
                  label: Text('Próximo passo: ${proximo.rotulo}', style: alnText(12, weight: FontWeight.w700)),
                  onPressed: () => onAbrir(proximo.aba),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
