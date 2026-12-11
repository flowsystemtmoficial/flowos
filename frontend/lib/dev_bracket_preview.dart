import 'package:flutter/material.dart';
import 'fitflow/features/admin/widgets/bracket_tree_view.dart';

void main() {
  runApp(const _PreviewApp());
}

const _photos = [
  'https://i.pravatar.cc/150?img=12',
  'https://i.pravatar.cc/150?img=32',
  'https://i.pravatar.cc/150?img=45',
  'https://i.pravatar.cc/150?img=5',
  null,
  'https://i.pravatar.cc/150?img=8',
  'https://i.pravatar.cc/150?img=15',
  'https://i.pravatar.cc/150?img=22',
];

Map<String, dynamic> _athlete(String id, String name, String academy, String? photo) =>
    {'id': id, 'registrationId': id, 'name': name, 'academy': academy, 'photoUrl': photo};

class _PreviewApp extends StatefulWidget {
  const _PreviewApp();
  @override
  State<_PreviewApp> createState() => _PreviewAppState();
}

class _PreviewAppState extends State<_PreviewApp> {
  late List<Map<String, dynamic>> athletes;
  late List<Map<String, dynamic>> rounds;

  @override
  void initState() {
    super.initState();
    final names = [
      ['a1', 'Cristiano Dias', 'Ac. G. Humaita'],
      ['a2', 'Rani Matuk', 'Ac. Boston JJ'],
      ['a3', 'Bruno Bastos', 'Ac. Nova Uniao'],
      ['a4', 'Giuliano Alves', 'Ac. Clan JJ'],
      ['a5', 'Flavius Silva', 'Ac. De La Riva'],
      ['a6', 'Alessandro Ferocino', 'Ac. G. Fighter'],
      ['a7', 'Marcus Almeida', 'Ac. Checkmat'],
      ['a8', 'Alexandre Ceconi', 'Ac. Ceconi Team'],
    ];
    athletes = [
      for (var i = 0; i < names.length; i++) _athlete(names[i][0], names[i][1], names[i][2], _photos[i]),
    ];

    rounds = [
      {
        'roundIndex': 0,
        'matches': [
          {'matchId': 'r0-m0', 'competitorA': athletes[0], 'competitorB': athletes[1], 'winnerId': athletes[0]['id']},
          {'matchId': 'r0-m1', 'competitorA': athletes[2], 'competitorB': athletes[3], 'winnerId': null},
          {'matchId': 'r0-m2', 'competitorA': athletes[4], 'competitorB': athletes[5], 'winnerId': athletes[5]['id']},
          {'matchId': 'r0-m3', 'competitorA': athletes[6], 'competitorB': athletes[7], 'winnerId': null},
        ],
      },
      {
        'roundIndex': 1,
        'matches': [
          {'matchId': 'r1-m0', 'competitorA': athletes[0], 'competitorB': null, 'winnerId': null},
          {'matchId': 'r1-m1', 'competitorA': null, 'competitorB': athletes[5], 'winnerId': athletes[5]['id']},
        ],
      },
      {
        'roundIndex': 2,
        'matches': [
          {'matchId': 'r2-m0', 'competitorA': null, 'competitorB': athletes[5], 'winnerId': athletes[5]['id']},
        ],
      },
    ];
  }

  Widget _avatar(String name, String? photoUrl, {double size = 34, double radius = 8}) {
    final url = photoUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.network(url, width: size, height: size, fit: BoxFit.cover),
      );
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(radius)),
      child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: size * 0.38)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        backgroundColor: const Color(0xFF0D0D0D),
        appBar: AppBar(title: const Text('Preview chaveamento (fotos)'), backgroundColor: const Color(0xFF121212)),
        body: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: BracketTreeView(
              rounds: rounds,
              athletes: athletes,
              primary: Colors.amber,
              isBusy: false,
              avatarBuilder: _avatar,
              onSetCompetitor: (matchId, slot, regId) => setState(() {}),
              onSetWinner: (matchId, winnerId) => setState(() {}),
            ),
          ),
        ),
      ),
    );
  }
}
