/// Host web → slug do restaurante (`bragas.fgaos.com.br` → `bragas`).
/// Mantenha [reserved] em sincronia com `servidor/src/grill/web_slug.js`.
class GrillHostnameResolver {
  GrillHostnameResolver._();

  static const mainDomain = 'fgaos.com.br';

  static const reserved = {
    'www', 'api', 'sites', 'triforce', 'sentinela', 'fitflow', 'agenda', 'grillflow', 'autoflow',
    'admin', 'corretorlink', 'imobgrowth', 'app', 'mail', 'smtp', 'ftp', 'cdn', 'static', 'assets',
    'download', 'downloads', 'status', 'blog', 'docs', 'help', 'suporte', 'painel', 'dashboard',
  };

  static final _slugRe = RegExp(r'^[a-z0-9][a-z0-9-]{1,40}$');

  /// Slug do restaurante ou `null` (app genérico). [orgParam] vale só em localhost (testes).
  static String? resolveSlug(String host, {String? orgParam}) {
    final hostname = host.split(':').first.toLowerCase().trim();
    if (hostname.isEmpty) return null;

    if (hostname == 'localhost' || hostname == '127.0.0.1') {
      final p = (orgParam ?? '').trim().toLowerCase();
      return _slugRe.hasMatch(p) && !reserved.contains(p) ? p : null;
    }

    final suffix = '.$mainDomain';
    if (!hostname.endsWith(suffix)) return null;
    final sub = hostname.substring(0, hostname.length - suffix.length);
    // Só um rótulo (x.fitflow.fgaos.com.br não é restaurante).
    if (sub.contains('.') || reserved.contains(sub) || !_slugRe.hasMatch(sub)) return null;
    return sub;
  }
}
