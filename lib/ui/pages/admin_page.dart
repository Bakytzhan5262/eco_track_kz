import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../services/database_helper.dart';
import 'admin_events_page.dart';
import 'admin_individual_reports_page.dart';
import 'admin_reports_page.dart';
import 'admin_service_requests_page.dart';
import 'status_guide_page.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  bool isLoading = true;

  int selfReportsCount = 0;
  int serviceRequestsCount = 0;
  int groupRequestsCount = 0;
  int activeEventsCount = 0;
  int awaitingClosureEventsCount = 0;
  int eventReportsCount = 0;
  int resolvedServiceCount = 0;

  @override
  void initState() {
    super.initState();
    loadStats();
  }

  Future<void> loadStats() async {
    setState(() {
      isLoading = true;
    });

    final Database db = await DatabaseHelper.instance.database;

    final selfReports = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM point_requests
            WHERE status = 'submitted_for_review'
            ''',
      ),
    ) ??
        0;

    final serviceRequests = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM point_requests
            WHERE (preferred_solution = 'service' OR status = 'forwarded_to_service')
              AND service_status IN ('queued', 'sent', 'in_progress', 'none')
            ''',
      ),
    ) ??
        0;

    final groupRequests = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM point_requests
            WHERE preferred_solution = 'group'
              AND (event_id IS NULL OR event_id = '')
              AND status IN ('created', 'planned_as_event')
            ''',
      ),
    ) ??
        0;

    final activeEvents = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM events
            WHERE status IN ('recruiting', 'full', 'in_progress', 'open')
            ''',
      ),
    ) ??
        0;

    final awaitingClosureEvents = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM events
            WHERE status = 'awaiting_closure'
            ''',
      ),
    ) ??
        0;

    final eventReports = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM report_submissions
            WHERE status = 'pending_review'
            ''',
      ),
    ) ??
        0;

    final resolvedService = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM point_requests
            WHERE preferred_solution = 'service'
              AND service_status = 'resolved'
            ''',
      ),
    ) ??
        0;

    if (!mounted) return;
    setState(() {
      selfReportsCount = selfReports;
      serviceRequestsCount = serviceRequests;
      groupRequestsCount = groupRequests;
      activeEventsCount = activeEvents;
      awaitingClosureEventsCount = awaitingClosureEvents;
      eventReportsCount = eventReports;
      resolvedServiceCount = resolvedService;
      isLoading = false;
    });
  }

  Future<void> openPage(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    await loadStats();
  }

  Widget buildStatCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
          child: Column(
            children: [
              Icon(icon, size: 28),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildActionCard({
    required String title,
    required String subtitle,
    required String badge,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                child: Icon(icon, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildAttentionCard({
    required String title,
    required String description,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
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
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(height: 1.35),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> buildAttentionSection() {
    final List<Widget> widgets = [];

    if (selfReportsCount > 0) {
      widgets.add(
        buildAttentionCard(
          title: 'Нужна проверка личных уборок',
          description: selfReportsCount == 1
              ? 'Есть 1 отчёт пользователя, который ждёт вашего решения.'
              : 'Есть $selfReportsCount отчётов пользователей, которые ждут вашего решения.',
          icon: Icons.verified_outlined,
          color: Colors.indigo,
          onTap: () => openPage(const AdminIndividualReportsPage()),
        ),
      );
    }

    if (groupRequestsCount > 0) {
      widgets.add(
        buildAttentionCard(
          title: 'Есть групповые заявки без события',
          description: groupRequestsCount == 1
              ? 'Есть 1 групповая заявка, по которой можно создать событие.'
              : 'Есть $groupRequestsCount групповых заявок, по которым можно создать события.',
          icon: Icons.groups_outlined,
          color: Colors.deepPurple,
          onTap: () => openPage(const AdminEventsPage()),
        ),
      );
    }

    if (awaitingClosureEventsCount > 0 || eventReportsCount > 0) {
      final int total = awaitingClosureEventsCount > eventReportsCount
          ? awaitingClosureEventsCount
          : eventReportsCount;

      widgets.add(
        buildAttentionCard(
          title: 'Есть события, ожидающие закрытия',
          description: total == 1
              ? 'Есть 1 итог события, который нужно подтвердить или отклонить.'
              : 'Есть $total итогов событий, которые нужно подтвердить или отклонить.',
          icon: Icons.flag_circle_outlined,
          color: Colors.orange,
          onTap: () => openPage(const AdminReportsPage()),
        ),
      );
    }

    if (serviceRequestsCount > 0) {
      widgets.add(
        buildAttentionCard(
          title: 'Есть заявки для служб',
          description: serviceRequestsCount == 1
              ? 'Есть 1 служебная заявка, которую нужно обработать.'
              : 'Есть $serviceRequestsCount служебных заявок, которые нужно обработать.',
          icon: Icons.support_agent_outlined,
          color: Colors.blue,
          onTap: () => openPage(const AdminServiceRequestsPage()),
        ),
      );
    }

    if (widgets.isEmpty) {
      widgets.add(
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: const [
                Icon(Icons.check_circle_outline, size: 44, color: Colors.green),
                SizedBox(height: 10),
                Text(
                  'Сейчас нет срочных задач',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 6),
                Text(
                  'Все основные очереди обработаны. Можно перейти к ручной проверке или редактированию событий.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return widgets;
  }

  Widget buildHelpCard() {
    return Card(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => openPage(const StatusGuidePage()),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Icon(Icons.help_outline),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Нужна памятка по статусам?',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Можно использовать общую памятку, чтобы быстро свериться со статусами и логикой приложения.',
                      style: TextStyle(height: 1.35),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalAttention =
        selfReportsCount + groupRequestsCount + eventReportsCount + serviceRequestsCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Админ-панель'),
        actions: [
          IconButton(
            onPressed: loadStats,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: loadStats,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Управление EcoTrack KZ',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Здесь собраны все основные очереди админа: личные уборки, события, служебные обращения и итоговые проверки.',
                      style: TextStyle(fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Chip(label: Text('Требуют внимания: $totalAttention')),
                        Chip(label: Text('Активные события: $activeEventsCount')),
                        Chip(label: Text('Закрыто службами: $resolvedServiceCount')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            buildHelpCard(),
            const SizedBox(height: 18),
            const Text(
              'Требует внимания',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            ...buildAttentionSection(),
            const SizedBox(height: 18),
            const Text(
              'Краткая сводка',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                buildStatCard(
                  title: 'Личные отчёты',
                  value: '$selfReportsCount',
                  icon: Icons.fact_check_outlined,
                ),
                buildStatCard(
                  title: 'Службы',
                  value: '$serviceRequestsCount',
                  icon: Icons.support_agent_outlined,
                ),
                buildStatCard(
                  title: 'События',
                  value: '$activeEventsCount',
                  icon: Icons.event_outlined,
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Разделы',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            buildActionCard(
              title: 'Проверка личных уборок',
              subtitle:
              'Фото до/после, подтверждение, отказ, начисление баллов',
              badge: '$selfReportsCount',
              icon: Icons.verified_outlined,
              onTap: () => openPage(const AdminIndividualReportsPage()),
            ),
            buildActionCard(
              title: 'События и субботники',
              subtitle:
              'Создание из групповых заявок, активные события, редактирование',
              badge: '${groupRequestsCount}/${activeEventsCount}',
              icon: Icons.groups_outlined,
              onTap: () => openPage(const AdminEventsPage()),
            ),
            buildActionCard(
              title: 'Заявки для служб',
              subtitle:
              'Очередь служебных обращений, отделы, статусы, комментарии',
              badge: '$serviceRequestsCount',
              icon: Icons.local_shipping_outlined,
              onTap: () => openPage(const AdminServiceRequestsPage()),
            ),
            buildActionCard(
              title: 'Отчёты по событиям',
              subtitle:
              'Итоговые отчёты по субботникам и групповым событиям',
              badge: '$eventReportsCount',
              icon: Icons.assignment_turned_in_outlined,
              onTap: () => openPage(const AdminReportsPage()),
            ),
          ],
        ),
      ),
    );
  }
}