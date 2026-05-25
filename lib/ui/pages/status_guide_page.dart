import 'package:flutter/material.dart';

class StatusGuidePage extends StatelessWidget {
  const StatusGuidePage({super.key});

  Widget buildSectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget buildStatusCard({
    required Color color,
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: const TextStyle(height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildStepCard({
    required String step,
    required String text,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 16,
              child: Text(
                step,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(height: 1.35),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildRoleCard({
    required String title,
    required String text,
    required IconData icon,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    text,
                    style: const TextStyle(height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildWarningCard() {
    return Card(
      color: Colors.orange.withValues(alpha: 0.10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Icon(Icons.warning_amber_rounded, color: Colors.orange),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Если проблема опасная, связана с дымом, водой, химией или техникой, не пытайтесь устранять её самостоятельно. В таких случаях лучше выбрать маршрут “Нужны службы”.',
                style: TextStyle(height: 1.35),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Как это работает'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'Памятка пользователя',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Здесь коротко объясняется, как создавать заявки, как понимать статусы и как работать с событиями.',
                    style: TextStyle(fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          buildSectionTitle('Как проходит обычная заявка'),
          const SizedBox(height: 10),
          buildStepCard(
            step: '1',
            text: 'Вы создаёте заявку, добавляете фото до уборки и отмечаете место на карте.',
          ),
          buildStepCard(
            step: '2',
            text: 'Если вы выбрали “Я уберу сам”, заявку можно сразу взять в работу.',
          ),
          buildStepCard(
            step: '3',
            text: 'После уборки вы добавляете фото после и отправляете результат на проверку.',
          ),
          buildStepCard(
            step: '4',
            text: 'Администратор либо одобряет заявку и начисляет баллы, либо отклоняет её с причиной.',
          ),
          const SizedBox(height: 18),
          buildSectionTitle('Что означают статусы заявки'),
          const SizedBox(height: 10),
          buildStatusCard(
            color: Colors.blueGrey,
            icon: Icons.note_add_outlined,
            title: 'Создана',
            description: 'Заявка сохранена, но вы ещё не начали по ней работу.',
          ),
          buildStatusCard(
            color: Colors.orange,
            icon: Icons.construction_outlined,
            title: 'В работе',
            description: 'Вы взяли заявку в работу и можете завершить уборку.',
          ),
          buildStatusCard(
            color: Colors.indigo,
            icon: Icons.fact_check_outlined,
            title: 'На проверке',
            description: 'Фото после уже отправлено. Теперь решение принимает администратор.',
          ),
          buildStatusCard(
            color: Colors.green,
            icon: Icons.verified_outlined,
            title: 'Одобрена',
            description: 'Администратор подтвердил результат. Баллы начислены.',
          ),
          buildStatusCard(
            color: Colors.red,
            icon: Icons.cancel_outlined,
            title: 'Отказано',
            description: 'Результат не подтверждён. Обычно в заявке указана причина отказа.',
          ),
          buildStatusCard(
            color: Colors.deepPurple,
            icon: Icons.event_outlined,
            title: 'Создано событие',
            description: 'По вашей заявке организован субботник или групповое событие.',
          ),
          buildStatusCard(
            color: Colors.blue,
            icon: Icons.support_agent_outlined,
            title: 'Передано в службу',
            description: 'Проблема ушла в служебный маршрут и не требует самостоятельной уборки.',
          ),
          const SizedBox(height: 18),
          buildSectionTitle('Как работают события'),
          const SizedBox(height: 10),
          buildRoleCard(
            title: 'Участник',
            text: 'Записывается на событие, следит за статусом, может открыть чат и видит итог после завершения.',
            icon: Icons.person_outline,
          ),
          buildRoleCard(
            title: 'Лидер',
            text: 'Руководит событием, может отправить итог на завершение и прикладывает фото до/после.',
            icon: Icons.workspace_premium_outlined,
          ),
          buildRoleCard(
            title: 'Если лидера нет',
            text: 'Обычный участник может предложить завершение события, но итог всё равно подтверждает администратор.',
            icon: Icons.group_work_outlined,
          ),
          const SizedBox(height: 18),
          buildSectionTitle('Важно помнить'),
          const SizedBox(height: 10),
          buildWarningCard(),
        ],
      ),
    );
  }
}