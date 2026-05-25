import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/event.dart';
import '../../models/point_request.dart';
import '../../models/user.dart';
import '../../services/database_helper.dart';
import 'create_event_page.dart';

class AdminEventsPage extends StatefulWidget {
  const AdminEventsPage({super.key});

  @override
  State<AdminEventsPage> createState() => _AdminEventsPageState();
}

class _AdminEventsPageState extends State<AdminEventsPage> {
  bool isLoading = true;
  String selectedFilter = 'waiting_creation';

  List<PointRequest> groupRequests = [];
  List<_AdminEventView> events = [];

  final List<_FilterItem> filters = const [
    _FilterItem(value: 'waiting_creation', label: 'Ждут создания'),
    _FilterItem(value: 'active', label: 'Активные'),
    _FilterItem(value: 'awaiting_closure', label: 'Ждут закрытия'),
    _FilterItem(value: 'completed', label: 'Завершённые'),
    _FilterItem(value: 'all', label: 'Все'),
  ];

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    setState(() {
      isLoading = true;
    });

    final db = await DatabaseHelper.instance.database;

    final requestRows = await db.query(
      'point_requests',
      where: "preferred_solution = ? AND (event_id IS NULL OR event_id = '')",
      whereArgs: ['group'],
      orderBy: 'created_at DESC',
    );

    final eventRows = await db.query(
      'events',
      orderBy: 'event_date DESC',
    );

    final List<_AdminEventView> eventViews = [];

    for (final row in eventRows) {
      final event = Event.fromMap(row);

      final participantsCount = Sqflite.firstIntValue(
        await db.rawQuery(
          '''
              SELECT COUNT(*) FROM participants
              WHERE event_id = ? AND status != ?
              ''',
          [event.id, 'cancelled'],
        ),
      ) ??
          0;

      User? leader;
      if (event.leaderUserId != null && event.leaderUserId!.isNotEmpty) {
        final leaderRows = await db.query(
          'users',
          where: 'id = ?',
          whereArgs: [event.leaderUserId],
          limit: 1,
        );
        if (leaderRows.isNotEmpty) {
          leader = User.fromMap(leaderRows.first);
        }
      }

      eventViews.add(
        _AdminEventView(
          event: event,
          participantCount: participantsCount,
          leader: leader,
        ),
      );
    }

    if (!mounted) return;
    setState(() {
      groupRequests = requestRows.map(PointRequest.fromMap).toList();
      events = eventViews;
      isLoading = false;
    });
  }

  String formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.day.toString().padLeft(2, '0')}.'
          '${dt.month.toString().padLeft(2, '0')}.'
          '${dt.year} '
          '${dt.hour.toString().padLeft(2, '0')}:'
          '${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }

  String formatStatus(String value) {
    switch (value) {
      case 'recruiting':
        return 'Набор открыт';
      case 'full':
        return 'Мест нет';
      case 'in_progress':
        return 'В процессе';
      case 'awaiting_closure':
        return 'Ждёт закрытия';
      case 'completed':
        return 'Завершено';
      case 'cancelled':
        return 'Отменено';
      case 'open':
        return 'Открыто';
      default:
        return value;
    }
  }

  Color statusColor(String value) {
    switch (value) {
      case 'recruiting':
      case 'open':
        return Colors.green;
      case 'full':
        return Colors.orange;
      case 'in_progress':
        return Colors.blue;
      case 'awaiting_closure':
        return Colors.indigo;
      case 'completed':
        return Colors.grey;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.black54;
    }
  }

  String severityLabel(String value) {
    switch (value) {
      case 'small':
        return 'Небольшое';
      case 'medium':
        return 'Среднее';
      case 'large':
        return 'Большое';
      case 'critical':
        return 'Опасное';
      default:
        return value;
    }
  }

  int get waitingCreationCount => groupRequests.length;

  int get activeEventsCount => events.where((e) {
    return e.event.status == 'recruiting' ||
        e.event.status == 'full' ||
        e.event.status == 'in_progress' ||
        e.event.status == 'open';
  }).length;

  int get awaitingClosureCount =>
      events.where((e) => e.event.status == 'awaiting_closure').length;

  int get completedCount =>
      events.where((e) => e.event.status == 'completed').length;

  List<_AdminEventView> get filteredEvents {
    switch (selectedFilter) {
      case 'active':
        return events.where((item) {
          return item.event.status == 'recruiting' ||
              item.event.status == 'full' ||
              item.event.status == 'in_progress' ||
              item.event.status == 'open';
        }).toList();
      case 'awaiting_closure':
        return events.where((item) {
          return item.event.status == 'awaiting_closure';
        }).toList();
      case 'completed':
        return events.where((item) {
          return item.event.status == 'completed';
        }).toList();
      case 'all':
      default:
        return events;
    }
  }

  Future<void> openCreateFromRequest(PointRequest request) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateEventPage(requestId: request.id),
      ),
    );
    await loadData();
  }

  Future<void> openManualCreate() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CreateEventPage(),
      ),
    );
    await loadData();
  }

  Future<void> openEditEvent(Event event) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateEventPage(eventId: event.id),
      ),
    );
    await loadData();
  }

  Widget buildFilterChips() {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = filters[index];
          return ChoiceChip(
            label: Text(item.label),
            selected: selectedFilter == item.value,
            onSelected: (_) {
              setState(() {
                selectedFilter = item.value;
              });
            },
          );
        },
      ),
    );
  }

  Widget buildSummaryRow() {
    return Row(
      children: [
        _SummaryCard(
          title: 'Ждут создания',
          value: '$waitingCreationCount',
          icon: Icons.playlist_add_circle_outlined,
        ),
        _SummaryCard(
          title: 'Активные',
          value: '$activeEventsCount',
          icon: Icons.event_available_outlined,
        ),
        _SummaryCard(
          title: 'Ждут закрытия',
          value: '$awaitingClosureCount',
          icon: Icons.flag_circle_outlined,
        ),
      ],
    );
  }

  String buildGroupRequestHint(PointRequest request) {
    if (request.severity == 'critical') {
      return 'Проверьте, действительно ли здесь нужен субботник. Возможно, случай лучше перевести в маршрут служб.';
    }
    if (request.severity == 'large') {
      return 'Подходящая заявка для субботника: можно создать событие и открыть набор участников.';
    }
    return 'По этой заявке можно создать небольшое групповое событие.';
  }

  String buildEventHint(_AdminEventView item) {
    if (item.event.status == 'awaiting_closure') {
      return 'Следующий шаг: проверить итог события и принять решение по закрытию.';
    }
    if (item.event.status == 'completed') {
      return 'Событие завершено. Здесь можно только просмотреть и при необходимости подправить данные.';
    }
    if (item.event.status == 'in_progress') {
      return 'Событие уже идёт. Следующий шаг — дождаться итога от лидера или участника.';
    }
    if (item.event.status == 'full') {
      return 'Набор закрыт: мест больше нет. Можно следить за началом и итогом события.';
    }
    return 'Следующий шаг: при необходимости скорректируйте параметры события, лидера или лимит участников.';
  }

  Widget buildGroupRequestCard(PointRequest request) {
    final sevColor = request.severity == 'critical'
        ? Colors.red
        : request.severity == 'large'
        ? Colors.deepOrange
        : Colors.orange;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              request.type,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(request.description),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                const _MiniBadge(
                  label: 'Групповая заявка',
                  color: Colors.deepPurple,
                ),
                _MiniBadge(
                  label: severityLabel(request.severity),
                  color: sevColor,
                ),
                _MiniBadge(
                  label: 'Создано: ${formatDate(request.createdAt)}',
                  color: Colors.blueGrey,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.deepPurple.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline,
                      size: 18, color: Colors.deepPurple),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      buildGroupRequestHint(request),
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Colors.deepPurple,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (request.adminComment != null &&
                request.adminComment!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Комментарий: ${request.adminComment!}',
                style: const TextStyle(color: Colors.black54),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => openCreateFromRequest(request),
                icon: const Icon(Icons.event_available_outlined),
                label: const Text('Создать событие из заявки'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildEventCard(_AdminEventView item) {
    final event = item.event;
    final color = statusColor(event.status);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              event.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(event.description),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MiniBadge(
                  label: formatStatus(event.status),
                  color: color,
                ),
                _MiniBadge(
                  label: 'Участники: ${item.participantCount}/${event.maxParticipants}',
                  color: Colors.teal,
                ),
                _MiniBadge(
                  label: 'Баллы: ${event.rewardPoints}',
                  color: Colors.green,
                ),
                _MiniBadge(
                  label: 'Лидер: ${item.leader?.name ?? 'не назначен'}',
                  color: Colors.deepPurple,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      buildEventHint(item),
                      style: TextStyle(
                        fontSize: 13.5,
                        color: color,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text('Дата: ${formatDate(event.eventDate)}'),
            const SizedBox(height: 4),
            Text('Длительность: ${event.durationMinutes} мин'),
            const SizedBox(height: 4),
            Text('Баллы лидеру: ${event.leaderRewardPoints}'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => openEditEvent(event),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Редактировать событие'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildWaitingCreationSection() {
    if (groupRequests.isEmpty) {
      return const SizedBox(
        height: 280,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.playlist_add_check_circle_outlined,
                    size: 64, color: Colors.grey),
                SizedBox(height: 12),
                Text(
                  'Нет заявок, ожидающих создания события',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 8),
                Text(
                  'Когда пользователь создаст групповую заявку, она появится здесь.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: groupRequests.map(buildGroupRequestCard).toList(),
    );
  }

  Widget buildEventsSection() {
    final visibleItems = filteredEvents;

    if (visibleItems.isEmpty) {
      String text;
      switch (selectedFilter) {
        case 'active':
          text = 'Активных событий сейчас нет.';
          break;
        case 'awaiting_closure':
          text = 'Событий, ожидающих закрытия, сейчас нет.';
          break;
        case 'completed':
          text = 'Завершённых событий пока нет.';
          break;
        default:
          text = 'Событий пока нет.';
      }

      return SizedBox(
        height: 280,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.event_busy_outlined,
                    size: 64, color: Colors.grey),
                const SizedBox(height: 12),
                const Text(
                  'Ничего не найдено',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: visibleItems.map(buildEventCard).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool showingRequests = selectedFilter == 'waiting_creation';

    return Scaffold(
      appBar: AppBar(
        title: const Text('События и субботники'),
        actions: [
          IconButton(
            onPressed: openManualCreate,
            icon: const Icon(Icons.add),
          ),
          IconButton(
            onPressed: loadData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: openManualCreate,
        icon: const Icon(Icons.add),
        label: const Text('Создать вручную'),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            buildSummaryRow(),
            const SizedBox(height: 14),
            const Text(
              'Фильтры',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            buildFilterChips(),
            const SizedBox(height: 16),
            Text(
              showingRequests
                  ? 'Групповые заявки без события'
                  : 'Список событий',
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            if (showingRequests)
              buildWaitingCreationSection()
            else
              buildEventsSection(),
          ],
        ),
      ),
    );
  }
}

class _AdminEventView {
  final Event event;
  final int participantCount;
  final User? leader;

  _AdminEventView({
    required this.event,
    required this.participantCount,
    required this.leader,
  });
}

class _FilterItem {
  final String value;
  final String label;

  const _FilterItem({
    required this.value,
    required this.label,
  });
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniBadge({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          child: Column(
            children: [
              Icon(icon, size: 24),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}