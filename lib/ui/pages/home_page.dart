import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../services/auth_service.dart';
import '../../services/database_helper.dart';
import 'create_page.dart';
import 'my_requests_page.dart';
import 'my_work_page.dart';
import 'notifications_page.dart';
import 'status_guide_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int unreadNotifications = 0;
  int activeWorkCount = 0;
  int submittedForReviewCount = 0;
  int joinedEventsCount = 0;
  int createdRequestsCount = 0;

  bool isLoadingDashboard = true;

  @override
  void initState() {
    super.initState();
    loadDashboard();
  }

  Future<void> loadDashboard() async {
    setState(() {
      isLoadingDashboard = true;
    });

    final user = await AuthService.getCurrentUser();
    if (user == null) {
      if (!mounted) return;
      setState(() {
        unreadNotifications = 0;
        activeWorkCount = 0;
        submittedForReviewCount = 0;
        joinedEventsCount = 0;
        createdRequestsCount = 0;
        isLoadingDashboard = false;
      });
      return;
    }

    final Database db = await DatabaseHelper.instance.database;

    final unread = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM user_notifications
            WHERE user_id = ? AND is_read = 0
            ''',
        [user.id],
      ),
    ) ??
        0;

    final activeWork = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM point_requests
            WHERE user_id = ? AND status = ?
            ''',
        [user.id, 'self_cleanup_in_progress'],
      ),
    ) ??
        0;

    final submitted = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM point_requests
            WHERE user_id = ? AND status = ?
            ''',
        [user.id, 'submitted_for_review'],
      ),
    ) ??
        0;

    final joinedEvents = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM participants
            WHERE user_id = ? AND status != ?
            ''',
        [user.id, 'cancelled'],
      ),
    ) ??
        0;

    final createdRequests = Sqflite.firstIntValue(
      await db.rawQuery(
        '''
            SELECT COUNT(*) FROM point_requests
            WHERE user_id = ? AND status = ?
            ''',
        [user.id, 'created'],
      ),
    ) ??
        0;

    if (!mounted) return;
    setState(() {
      unreadNotifications = unread;
      activeWorkCount = activeWork;
      submittedForReviewCount = submitted;
      joinedEventsCount = joinedEvents;
      createdRequestsCount = createdRequests;
      isLoadingDashboard = false;
    });
  }

  Future<void> openPage(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    await loadDashboard();
  }

  Widget buildBellButton() {
    return IconButton(
      onPressed: () => openPage(const NotificationsPage()),
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.notifications_outlined),
          if (unreadNotifications > 0)
            Positioned(
              right: -3,
              top: -3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(999),
                ),
                constraints: const BoxConstraints(minWidth: 18),
                child: Text(
                  unreadNotifications > 99
                      ? '99+'
                      : unreadNotifications.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget buildActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
    int? badgeCount,
  }) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 24,
                    child: Icon(icon, size: 24),
                  ),
                  if (badgeCount != null && badgeCount > 0)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        constraints: const BoxConstraints(minWidth: 18),
                        child: Text(
                          badgeCount > 99 ? '99+' : badgeCount.toString(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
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
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildStatCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          child: Column(
            children: [
              Icon(icon, size: 26),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13),
              ),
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

    if (activeWorkCount > 0) {
      widgets.add(
        buildAttentionCard(
          title: 'Есть активная работа',
          description: activeWorkCount == 1
              ? 'У вас есть 1 заявка, которую нужно завершить.'
              : 'У вас есть $activeWorkCount активных заявок, которые нужно завершить.',
          icon: Icons.construction_outlined,
          color: Colors.orange,
          onTap: () => openPage(const MyWorkPage()),
        ),
      );
    }

    if (createdRequestsCount > 0) {
      widgets.add(
        buildAttentionCard(
          title: 'Есть созданные заявки',
          description: createdRequestsCount == 1
              ? 'У вас есть 1 созданная заявка. Её можно взять в работу.'
              : 'У вас есть $createdRequestsCount созданных заявок. Их можно взять в работу.',
          icon: Icons.playlist_add_check_circle_outlined,
          color: Colors.blueGrey,
          onTap: () => openPage(const MyRequestsPage(initialFilter: 'needs_action')),
        ),
      );
    }

    if (submittedForReviewCount > 0) {
      widgets.add(
        buildAttentionCard(
          title: 'Ожидается решение администратора',
          description: submittedForReviewCount == 1
              ? '1 ваша заявка уже на проверке.'
              : '$submittedForReviewCount ваших заявок уже на проверке.',
          icon: Icons.fact_check_outlined,
          color: Colors.indigo,
          onTap: () =>
              openPage(const MyRequestsPage(initialFilter: 'waiting_admin')),
        ),
      );
    }

    if (unreadNotifications > 0) {
      widgets.add(
        buildAttentionCard(
          title: 'Есть новые уведомления',
          description: unreadNotifications == 1
              ? 'У вас 1 новое уведомление о решении или начислении баллов.'
              : 'У вас $unreadNotifications новых уведомлений о решениях и баллах.',
          icon: Icons.notifications_active_outlined,
          color: Colors.red,
          onTap: () => openPage(const NotificationsPage()),
        ),
      );
    }

    if (joinedEventsCount > 0) {
      widgets.add(
        buildAttentionCard(
          title: 'Вы участвуете в событиях',
          description: joinedEventsCount == 1
              ? 'У вас 1 активное участие в событии.'
              : 'У вас $joinedEventsCount активных участий в событиях.',
          icon: Icons.groups_outlined,
          color: Colors.deepPurple,
          onTap: () => openPage(const MyWorkPage()),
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
                  'Сейчас ничего не требует вашего внимания',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 6),
                Text(
                  'Можно создать новую заявку или посмотреть доступные события.',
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
                      'Не знаете, что делать дальше?',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Откройте краткую памятку по статусам, заявкам и событиям.',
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
    final requestBadge = unreadNotifications > 0 ? unreadNotifications : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('EcoTrack KZ'),
        centerTitle: true,
        actions: [
          buildBellButton(),
        ],
      ),
      body: isLoadingDashboard
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: loadDashboard,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Добро пожаловать',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'На этой странице собраны ваши ключевые действия: заявки, работа, события и уведомления.',
                      style: TextStyle(fontSize: 15),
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
                  title: 'Создано',
                  value: '$createdRequestsCount',
                  icon: Icons.note_add_outlined,
                ),
                buildStatCard(
                  title: 'В работе',
                  value: '$activeWorkCount',
                  icon: Icons.construction_outlined,
                ),
                buildStatCard(
                  title: 'События',
                  value: '$joinedEventsCount',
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
              title: 'Создать заявку',
              subtitle: 'Сообщить о проблеме и добавить фото до уборки',
              icon: Icons.add_circle_outline,
              onTap: () => openPage(const CreatePage()),
            ),
            buildActionCard(
              title: 'Мои заявки',
              subtitle: requestBadge != null
                  ? 'Есть новые решения по вашим заявкам'
                  : 'Созданные, на проверке, одобренные, отказанные и для служб',
              icon: Icons.description_outlined,
              badgeCount: requestBadge,
              onTap: () => openPage(const MyRequestsPage()),
            ),
            buildActionCard(
              title: 'Работа',
              subtitle: 'Мои работы и события, в которых я участвую',
              icon: Icons.construction_outlined,
              onTap: () => openPage(const MyWorkPage()),
            ),
            buildActionCard(
              title: 'Уведомления',
              subtitle: unreadNotifications > 0
                  ? 'Новых уведомлений: $unreadNotifications'
                  : 'История решений по заявкам и событиям',
              icon: Icons.notifications_outlined,
              badgeCount:
              unreadNotifications > 0 ? unreadNotifications : null,
              onTap: () => openPage(const NotificationsPage()),
            ),
          ],
        ),
      ),
    );
  }
}