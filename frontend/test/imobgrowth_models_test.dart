import 'dart:async';

import 'package:flow_os/features/imobgrowth/data/imob_offline.dart';
import 'package:flow_os/features/imobgrowth/data/imob_shared_contact.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

ImobLead lead(Map<String, dynamic> json) => ImobLead.fromJson(json);

void main() {
  group('Modelos', () {
    test('lead: id, datas em milissegundos e textos vazios', () {
      final at = DateTime(2026, 3, 10, 14, 30);
      final l = lead({
        '_id': 'l1',
        'name': '  Ana  ',
        'phone': '',
        'email': 'null',
        'createdAt': at.millisecondsSinceEpoch,
        'purpose': null,
        'propertyPurpose': 'rent',
      });
      expect(l.id, 'l1');
      expect(l.name, 'Ana');
      expect(l.phone, isNull);
      expect(l.email, isNull);
      expect(l.createdAt, at);
      expect(l.source, 'form');
      expect(l.status, 'novo');
      expect(l.dealPurpose, 'rent');
      expect(l.isClick, isFalse);
    });

    test('lead parado: só a partir de 3 dias e sem próxima atividade', () {
      int ago(int days) => DateTime.now().subtract(Duration(days: days, hours: 1)).millisecondsSinceEpoch;
      expect(lead({'lastActivityAt': ago(2)}).idleDays, isNull);
      expect(lead({'lastActivityAt': ago(5)}).idleDays, 5);
      expect(lead({'lastActivityAt': ago(5), 'hasNextTask': true}).idleDays, isNull);
    });

    test('tarefa: visita, atrasada e concluída', () {
      final past = DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch;
      final open = ImobTask.fromJson({'id': 't1', 'kind': 'visit', 'dueAt': past});
      expect(open.isVisit, isTrue);
      expect(open.isLate, isTrue);
      expect(ImobTask.fromJson({'dueAt': past, 'doneAt': past}).isLate, isFalse);
    });
  });

  group('Funil', () {
    final stages = ImobStages([
      ImobStage.fromJson({'key': 'entrada', 'name': 'Entrada', 'color': '#38BDF8', 'kind': 'open'}),
      ImobStage.fromJson({'key': 'visita', 'name': 'Visita', 'color': '#A78BFA', 'kind': 'open'}),
      ImobStage.fromJson({'key': 'ganho', 'name': 'Ganho', 'color': '#34D399', 'kind': 'won'}),
      ImobStage.fromJson({'key': 'antiga', 'name': 'Antiga', 'color': '#94A3B8', 'kind': 'open', 'removed': true}),
    ]);

    test('entrada e próxima etapa vêm da ordem, não do nome', () {
      expect(stages.entry, 'entrada');
      expect(stages.next, 'visita');
    });

    test('etapa excluída só nomeia o histórico', () {
      expect(stages.active.map((s) => s.key), ['entrada', 'visita', 'ganho']);
      expect(stages.label('antiga'), 'Antiga');
      expect(stages.columnOf(lead({'status': 'antiga'})), 'entrada');
    });

    test('ganho fecha o atendimento', () {
      expect(stages.isOpen(lead({'status': 'ganho'})), isFalse);
      expect(stages.isOpen(lead({'status': 'visita'})), isTrue);
    });

    test('funil padrão enquanto carrega', () {
      expect(ImobStages.fallback.entry, 'novo');
      expect(ImobStages.fallback.isOpen(lead({'status': 'perdido'})), isFalse);
    });
  });

  group('Compartilhar para o app', () {
    test('vCard do WhatsApp', () {
      final c = ImobSharedContact.fromVcard(
          'BEGIN:VCARD\r\nVERSION:3.0\r\nFN:Maria Souza\r\nitem1.TEL;waid=5511999998888:+55 11 99999-8888\r\nEND:VCARD');
      expect(c.name, 'Maria Souza');
      expect(c.phone, '+55 11 99999-8888');
    });

    test('vCard 2.1 com nome acentuado em quoted-printable', () {
      final c = ImobSharedContact.fromVcard('BEGIN:VCARD\nVERSION:2.1\n'
          'FN;CHARSET=UTF-8;ENCODING=QUOTED-PRINTABLE:Jo=C3=A3o da Concei=\n=C3=A7=C3=A3o\n'
          'TEL;CELL:11988887777\nEND:VCARD');
      expect(c.name, 'João da Conceição');
      expect(c.phone, '11988887777');
    });

    test('texto: acha o telefone e ignora preço e link', () {
      final c = ImobSharedContact.fromText(r'Vi o anúncio https://x.com/123456789012 de R$ 1.250.000.000, me liga (11) 97777-6666');
      expect(c.phone, '(11) 97777-6666');
      expect(c.message, startsWith('Vi o anúncio'));
    });

    test('só o número não vira mensagem', () {
      final c = ImobSharedContact.fromText(' 11 97777-6666 ');
      expect(c.phone, '11 97777-6666');
      expect(c.message, isEmpty);
    });
  });

  test('cache offline só entra sem conexão ou com servidor fora', () {
    expect(ImobOffline.isUnreachable(TimeoutException('x')), isTrue);
    expect(ImobOffline.isUnreachable(Exception('Erro HTTP: 502 - x')), isTrue);
    expect(ImobOffline.isUnreachable(Exception('Erro HTTP: 401 - x')), isFalse);
    expect(ImobOffline.isUnreachable(Exception('Sem permissão.')), isFalse);
  });
}
