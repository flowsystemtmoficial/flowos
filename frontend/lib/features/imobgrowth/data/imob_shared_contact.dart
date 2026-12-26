import 'dart:convert';

/// Contato ou texto recebido pelo "Compartilhar" do Android, já separado nos campos do atendimento.
class ImobSharedContact {
  final String name;
  final String phone;
  final String email;
  final String message;
  const ImobSharedContact({this.name = '', this.phone = '', this.email = '', this.message = ''});

  bool get isEmpty => name.isEmpty && phone.isEmpty && email.isEmpty && message.isEmpty;

  static final _url = RegExp(r'https?://\S+');
  static final _email = RegExp(r'[\w.+-]+@[\w-]+(\.[\w-]+)+');
  static final _phone = RegExp(r'\+?\(?\d[\d ().-]{8,}\d');

  /// Texto solto (mensagem do WhatsApp, anúncio): acha telefone e e-mail e guarda o texto inteiro.
  factory ImobSharedContact.fromText(String text) {
    final clean = text.trim();
    final noUrl = clean.replaceAll(_url, ' ');
    var phone = '';
    for (final m in _phone.allMatches(noUrl)) {
      final digits = m.group(0)!.replaceAll(RegExp(r'\D'), '');
      // Valor em reais também é uma sequência longa de números.
      final price = noUrl.substring(0, m.start).trimRight().endsWith(r'R$');
      if (!price && digits.length >= 10 && digits.length <= 13) {
        phone = m.group(0)!.trim();
        break;
      }
    }
    final email = _email.firstMatch(noUrl)?.group(0) ?? '';
    final onlyContact = clean == phone || clean == email;
    return ImobSharedContact(phone: phone, email: email, message: onlyContact ? '' : clean);
  }

  /// Cartão de contato (.vcf) da agenda ou do WhatsApp: nome, primeiro telefone e primeiro e-mail.
  factory ImobSharedContact.fromVcard(String vcard) {
    // Linhas quebradas continuam com espaço (vCard 3) ou, em quoted-printable, terminam em "=".
    var unfolded = vcard.replaceAll('\r\n', '\n').replaceAll(RegExp(r'\n[ \t]'), '');
    final softBreak = RegExp(r'(QUOTED-PRINTABLE[^\n]*)=\n', caseSensitive: false);
    while (softBreak.hasMatch(unfolded)) {
      unfolded = unfolded.replaceAllMapped(softBreak, (m) => m.group(1)!);
    }
    String first(String field) {
      for (final line in unfolded.split('\n')) {
        final colon = line.indexOf(':');
        if (colon < 0) continue;
        final head = line.substring(0, colon).toUpperCase().split(';');
        // O WhatsApp prefixa "item1." nos campos.
        if (head.first.split('.').last != field) continue;
        var value = line.substring(colon + 1).trim();
        if (head.contains('ENCODING=QUOTED-PRINTABLE')) value = _quotedPrintable(value);
        if (value.isNotEmpty) return value;
      }
      return '';
    }

    return ImobSharedContact(name: first('FN'), phone: first('TEL'), email: first('EMAIL'));
  }

  static String _quotedPrintable(String value) {
    final bytes = <int>[];
    for (var i = 0; i < value.length; i++) {
      final hex = value[i] == '=' && i + 2 < value.length ? int.tryParse(value.substring(i + 1, i + 3), radix: 16) : null;
      if (hex != null) {
        bytes.add(hex);
        i += 2;
      } else if (value[i] != '=') {
        bytes.addAll(utf8.encode(value[i]));
      }
    }
    return utf8.decode(bytes, allowMalformed: true);
  }
}
