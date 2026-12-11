part of 'business_growth_project.dart';

extension _GrowthsystemsView on BizGrowthProject {
  Widget systemsView(BuildContext context, WidgetRef ref) {
    final links = growthRows(data.growth, 'system_links', infra.id);
    return section('Sistemas vinculados · desenho do processo', [
      Text(
        'Vincular o mapa documenta a entrega. A execução real é verificada pela jornada e suas evidências.',
        style: alnText(12, color: kAlnTextSec),
      ),
      for (final link in links)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            data.systems
                    .where((s) => s.id == link['system_id'])
                    .firstOrNull
                    ?.name ??
                'Sistema',
            style: alnText(13),
          ),
          trailing: IconButton(
            tooltip: 'Desvincular sistema',
            onPressed: () => unlink(context, ref, link),
            icon: const Icon(Icons.link_off),
          ),
        ),
      if (data.systems.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => BizGrowthForm(
                title: 'Vincular sistema',
                action: 'linkBusinessSystem',
                initial: {'infrastructure_id': infra.id},
                fields: [
                  GrowthField(
                    'system_id',
                    'Sistema',
                    choices: {for (final s in data.systems) s.id: s.name},
                  ),
                ],
              ),
            ),
            icon: const Icon(Icons.add_link),
            label: const Text('Vincular sistema'),
          ),
        ),
      if (data.systems.isEmpty)
        Text(
          'Crie um mapa na aba Sistemas para vinculá-lo aqui.',
          style: alnText(12, color: kAlnTextSec),
        ),
    ]);
  }
}
