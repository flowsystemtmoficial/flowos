/// Resolve o slug do CT a partir do hostname (web/PWA por subdomínio).
class CtHostnameResolver {
  CtHostnameResolver._();

  static const _mainDomain = 'fightflowtm.com.br';
  static const _reservedSubdomains = {'www', 'admin', 'app'};

  /// Retorna o slug do CT ou `null` se o host não representa um CT.
  static String? resolveSlug(String host) {
    final hostname = host.split(':').first.toLowerCase().trim();
    if (hostname.isEmpty) return null;
    // Endereço do produto FightGrowth: não é academia.
    if (hostname == 'fightgrowth.fgaos.com.br') return null;

    if (hostname == 'localhost' || hostname.endsWith('.localhost')) {
      final parts = hostname.split('.');
      if (parts.length > 1 && !_reservedSubdomains.contains(parts.first)) {
        return parts.first;
      }
      return null;
    }

    if (hostname.endsWith('.vercel.app')) {
      final parts = hostname.split('.');
      if (parts.length > 3) {
        final sub = parts.first;
        if (!_reservedSubdomains.contains(sub)) return sub;
      }
      return null;
    }

    if (hostname.endsWith(_mainDomain)) {
      final parts = hostname.split('.');
      if (parts.length < 4) return null;
      final sub = parts.first;
      if (sub.isEmpty || _reservedSubdomains.contains(sub)) return null;
      return sub;
    }

    if (hostname == 'www' ||
        hostname.startsWith('admin.') ||
        hostname.startsWith('app.')) {
      return null;
    }

    // Domínio customizado do CT (ex.: academia.com.br)
    return hostname;
  }
}
