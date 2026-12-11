import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../data/livro.dart';

const kCerPrimary = Color(0xFF8B7CF6);
const kCerBg = Color(0xFF0E0E13);
const kCerSurface = Color(0xFF16161C);
const kCerSurfaceAlt = Color(0xFF1C1C24);
const kCerBorder = Color(0xFF2A2A35);
const kCerTextSec = Color(0xFF9CA3AF);
const kCerFavorito = Color(0xFFF472B6);
const kCerNota = Color(0xFFFBBF24);

final _dataLonga = DateFormat('dd/MM/yyyy', 'pt_BR');
final _dataHora = DateFormat("dd/MM/yyyy 'às' HH:mm", 'pt_BR');

String dataLonga(DateTime d) => _dataLonga.format(d);
String dataHora(DateTime d) => _dataHora.format(d);

Color statusColor(StatusLeitura s) => switch (s) {
      StatusLeitura.queroLer => const Color(0xFF60A5FA),
      StatusLeitura.lendo => const Color(0xFFFBBF24),
      StatusLeitura.pausado => kCerTextSec,
      StatusLeitura.lido => const Color(0xFF10B981),
      StatusLeitura.abandonado => const Color(0xFFF87171),
    };

IconData statusIcon(StatusLeitura s) => switch (s) {
      StatusLeitura.queroLer => Icons.bookmark_add_outlined,
      StatusLeitura.lendo => Icons.auto_stories_rounded,
      StatusLeitura.pausado => Icons.pause_circle_outline_rounded,
      StatusLeitura.lido => Icons.check_circle_rounded,
      StatusLeitura.abandonado => Icons.do_not_disturb_on_outlined,
    };

String _dias(int n) => '$n ${n == 1 ? 'dia' : 'dias'}';

/// Status de tempo de leitura ("Lido em 12 dias", "Lendo há 3 dias"...).
String tempoLeituraLabel(Livro l) {
  final dias = l.diasLeitura;
  switch (l.status) {
    case StatusLeitura.lido:
      return dias != null ? 'Lido em ${_dias(dias)}' : 'Lido';
    case StatusLeitura.lendo:
      return dias != null ? 'Lendo há ${_dias(dias)}' : 'Lendo';
    case StatusLeitura.pausado:
      return dias != null ? 'Pausado · ${_dias(dias)} desde o início' : 'Pausado';
    case StatusLeitura.abandonado:
      return dias != null ? 'Abandonado após ${_dias(dias)}' : 'Abandonado';
    case StatusLeitura.queroLer:
      return 'Ainda não iniciado';
  }
}

String paginasLabel(Livro l) {
  if (l.totalPaginas == null) return l.paginasLidas > 0 ? '${l.paginasLidas} págs lidas' : 'Total de páginas não informado';
  return '${l.paginasLidas} de ${l.totalPaginas} págs · ${l.progresso}%';
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final StatusLeitura status;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(statusIcon(status), size: 12, color: color),
          const SizedBox(width: 4),
          Text(status.label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class ProgressoBar extends StatelessWidget {
  const ProgressoBar({super.key, required this.progresso, this.height = 6});
  final int progresso;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: (progresso.clamp(0, 100)) / 100,
        minHeight: height,
        backgroundColor: kCerBorder,
        valueColor: AlwaysStoppedAnimation(progresso >= 100 ? statusColor(StatusLeitura.lido) : kCerPrimary),
      ),
    );
  }
}

/// Estrelas 0–5. Com [onChanged], vira um seletor (tocar na mesma estrela limpa a nota).
class NotaEstrelas extends StatelessWidget {
  const NotaEstrelas({super.key, required this.nota, this.size = 16, this.onChanged});
  final int? nota;
  final double size;
  final ValueChanged<int?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final valor = nota ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final filled = i < valor;
        final icon = Icon(
          filled ? Icons.star_rounded : Icons.star_outline_rounded,
          size: size,
          color: filled ? kCerNota : kCerTextSec.withValues(alpha: 0.6),
        );
        if (onChanged == null) return icon;
        return InkWell(
          borderRadius: BorderRadius.circular(size),
          onTap: () => onChanged!(valor == i + 1 ? null : i + 1),
          child: Padding(padding: const EdgeInsets.all(2), child: icon),
        );
      }),
    );
  }
}

class TagWrap extends StatelessWidget {
  const TagWrap({super.key, required this.tags, this.color = kCerPrimary, this.icon});
  final List<String> tags;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: tags
          .map((t) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
                    Flexible(
                      child: Text(t,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              ))
          .toList(),
    );
  }
}

class CerCard extends StatelessWidget {
  const CerCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: kCerSurface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kCerBorder),
          ),
          child: child,
        ),
      ),
    );
  }
}

class SecaoTitulo extends StatelessWidget {
  const SecaoTitulo(this.titulo, {super.key, this.icon, this.trailing});
  final String titulo;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, size: 16, color: kCerPrimary), const SizedBox(width: 8)],
          Expanded(
            child: Text(
              titulo.toUpperCase(),
              style: const TextStyle(color: kCerTextSec, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

void showCerSnack(BuildContext context, String msg, {bool erro = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(msg), backgroundColor: erro ? Colors.redAccent : kCerSurfaceAlt),
  );
}

/// Mensagem de erro amigável a partir de uma exceção do ConvexClient.
String erroAmigavel(Object e) {
  final s = e.toString().replaceFirst('Exception: ', '');
  final m = RegExp(r'"errorMessage":"([^"]+)"').firstMatch(s);
  return m?.group(1) ?? s;
}

/// Busca automaticamente a URL da capa do livro no Google Books / OpenLibrary.
Future<String?> buscarCapaAutomaticaLivro(String titulo, [String? autor]) async {
  final qTitulo = titulo.trim();
  if (qTitulo.isEmpty) return null;
  try {
    final query = [
      qTitulo,
      if (autor != null && autor.trim().isNotEmpty) autor.trim(),
    ].join(' ');
    final uri = Uri.https('www.googleapis.com', '/books/v1/volumes', {
      'q': query,
      'maxResults': '3',
    });
    final res = await http.get(uri).timeout(const Duration(seconds: 6));
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      final items = (data['items'] as List?) ?? const [];
      for (final item in items) {
        final links = (item as Map)['volumeInfo']?['imageLinks'] as Map?;
        final raw = (links?['thumbnail'] ?? links?['smallThumbnail'])?.toString();
        if (raw != null && raw.isNotEmpty) {
          return raw
              .replaceFirst('http://', 'https://')
              .replaceAll('&edge=curl', '');
        }
      }
    }
  } catch (_) {}
  try {
    final uri = Uri.https('openlibrary.org', '/search.json', {
      'title': qTitulo,
      if (autor != null && autor.trim().isNotEmpty) 'author': autor.trim(),
      'limit': '1',
    });
    final res = await http.get(uri).timeout(const Duration(seconds: 6));
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      final docs = (data['docs'] as List?) ?? const [];
      if (docs.isNotEmpty) {
        final coverId = (docs.first as Map)['cover_i'];
        if (coverId != null) {
          return 'https://covers.openlibrary.org/b/id/$coverId-L.jpg';
        }
      }
    }
  } catch (_) {}
  return null;
}

const kContasSugeridasPadrao = <String>[
  'Amazon (Conta Principal)',
  'Amazon (Conta 2)',
  'Kindle Unlimited',
  'Audible',
  'Livro Físico',
  'PDF / Digital',
  'Apple Books',
];

IconData iconeContaLivro(String? conta) {
  final c = (conta ?? '').toLowerCase();
  if (c.contains('amazon') || c.contains('kindle')) return Icons.shopping_bag_outlined;
  if (c.contains('audible') || c.contains('audio') || c.contains('áudio')) return Icons.headphones_rounded;
  if (c.contains('físico') || c.contains('fisico') || c.contains('estante')) return Icons.menu_book_rounded;
  if (c.contains('pdf') || c.contains('digital') || c.contains('epub')) return Icons.picture_as_pdf_outlined;
  return Icons.account_circle_outlined;
}

Color corContaLivro(String? conta) {
  final c = (conta ?? '').toLowerCase();
  if (c.contains('amazon') || c.contains('kindle')) return const Color(0xFFF59E0B);
  if (c.contains('audible') || c.contains('audio')) return const Color(0xFFFB923C);
  if (c.contains('físico') || c.contains('fisico')) return const Color(0xFF10B981);
  if (c.contains('pdf') || c.contains('digital')) return const Color(0xFF38BDF8);
  return const Color(0xFFA78BFA);
}

class ContaLivroBadge extends StatelessWidget {
  final String conta;
  final VoidCallback? onTap;
  const ContaLivroBadge({super.key, required this.conta, this.onTap});

  @override
  Widget build(BuildContext context) {
    final cor = corContaLivro(conta);
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cor.withValues(alpha: 0.42)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconeContaLivro(conta), size: 12, color: cor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              conta,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: cor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return badge;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: badge,
    );
  }
}

/// Capa 3D estilizada do livro (mostra a foto `capaUrl` ou gera uma capa editorial com lombada).
class LivroCapaWidget extends StatelessWidget {
  final String titulo;
  final String? autor;
  final String? capaUrl;
  final String? camada;
  final double width;
  final double height;
  final VoidCallback? onTap;

  const LivroCapaWidget({
    super.key,
    required this.titulo,
    this.autor,
    this.capaUrl,
    this.camada,
    this.width = 76,
    this.height = 112,
    this.onTap,
  });

  List<Color> _paleta() {
    final c = (camada ?? '').toLowerCase();
    if (c.contains('neg') || c.contains('vend')) {
      return const [Color(0xFF0F766E), Color(0xFF064E3B)];
    }
    if (c.contains('mental') || c.contains('filos')) {
      return const [Color(0xFF6D28D9), Color(0xFF3B0764)];
    }
    if (c.contains('estrat')) {
      return const [Color(0xFF1D4ED8), Color(0xFF1E1B4B)];
    }
    if (c.contains('fundam')) {
      return const [Color(0xFFB45309), Color(0xFF451A03)];
    }
    if (c.contains('técn') || c.contains('tecn')) {
      return const [Color(0xFF0369A1), Color(0xFF082F49)];
    }
    final hash = titulo.codeUnits.fold<int>(0, (a, b) => a + b);
    const paletas = [
      [Color(0xFF7C3AED), Color(0xFF2E1065)],
      [Color(0xFF2563EB), Color(0xFF172554)],
      [Color(0xFF059669), Color(0xFF064E3B)],
      [Color(0xFFD97706), Color(0xFF451A03)],
      [Color(0xFFDB2777), Color(0xFF500724)],
    ];
    return paletas[hash % paletas.length];
  }

  Widget _capaGerada() {
    final cores = _paleta();
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: cores,
        ),
      ),
      padding: EdgeInsets.fromLTRB(width * 0.14, height * 0.10, width * 0.08, height * 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (camada != null && camada!.isNotEmpty)
            Text(
              camada!.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: (width * 0.085).clamp(6.5, 9.0),
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
          const SizedBox(height: 3),
          Expanded(
            child: Text(
              titulo,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: (width * 0.13).clamp(9.0, 13.0),
                fontWeight: FontWeight.w800,
                height: 1.18,
              ),
            ),
          ),
          if (autor != null && autor!.isNotEmpty)
            Text(
              autor!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.78),
                fontSize: (width * 0.10).clamp(7.5, 10.0),
                fontWeight: FontWeight.w500,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = capaUrl != null && capaUrl!.trim().isNotEmpty;
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(3),
          bottomLeft: Radius.circular(3),
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 8,
            offset: const Offset(2, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasImage)
            Image.network(
              capaUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _capaGerada(),
            )
          else
            _capaGerada(),
          // Lombada 3D do livro (efeito de vinco na esquerda)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 7,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.42),
                    Colors.white.withValues(alpha: 0.18),
                    Colors.black.withValues(alpha: 0.12),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return box;
    return InkWell(onTap: onTap, child: box);
  }
}
