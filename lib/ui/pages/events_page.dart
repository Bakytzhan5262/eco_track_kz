import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/event.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../services/database_helper.dart';
import 'event_chat_page.dart';

class EventsPage extends StatefulWidget {
  const EventsPage({super.key});

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  List<_EventCardView> events = [];
  User? currentUser;
  bool isLoading = true;
  String selectedFilter = 'available';

  final List<_FilterItem> filters = const [
    _FilterItem(value: 'available', label: 'Доступные'),
    _FilterItem(value: 'awaiting', label: 'Ожидают подтверждения'),
    _FilterItem(value: 'completed', label: 'Завершённые'),
    _FilterItem(value: 'all', label: 'Все'),
  ];

  @override
  void initState() {
    super.initState();
    loadData();
  }

  String formatEventType(String type) {
    switch (type) {
      case 'subbotnik':
        return 'Субботник';
      case 'meeting':
        return 'Встреча';
      default:
        return type;
    }
  }

  String formatStatus(String status) {
    switch (status) {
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
      case 'closed':
        return 'Закрыто';
      default:
        return status;
    }
  }

  String formatDate(String isoDate) {
    final date = DateTime.tryParse(isoDate);
    if (date == null) return isoDate;

    return '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')}.'
        '${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  String buildEventHint(_EventCardView item) {
    if (item.joined) {
      if (item.myRole == 'leader') {
        return 'Вы лидер этого события. Основные действия доступны во вкладке "Работа".';
      }
      return 'Вы уже участвуете в событии. Детали и действия доступны во вкладке "Работа".';
    }

    if (item.event.status == 'awaiting_closure') {
      return 'Итог события уже отправлен. Сейчас идёт проверка администратора.';
    }

    if (item.event.status == 'completed') {
      return 'Событие завершено. Можно посмотреть итог и результаты.';
    }

    if (item.participantCount >= item.event.maxParticipants) {
      return 'Свободных мест нет. Дождитесь, если кто-то выйдет из события.';
    }

    return 'Можно подключиться к событию и позже управлять участием через вкладку "Работа".';
  }

  Future<void> loadData() async {
    final Database db = await DatabaseHelper.instance.database;
    final user = await AuthService.getCurrentUser();

    final eventRows = await db.query(
      'events',
      where: 'access_type = ?',
      whereArgs: ['public'],
      orderBy: 'event_date ASC',
    );

    final List<_EventCardView> loaded = [];

    for (final row in eventRows) {
      final event = Event.fromMap(row);

      final participantCountRows = await db.rawQuery(
        '''
        SELECT COUNT(*) as total
        FROM participants
        WHERE event_id = ? AND status != ?
        ''',
        [event.id, 'cancelled'],
      );

      final int participantCount =
      ((participantCountRows.first['total'] ?? 0) as num).toInt();

      bool joined = false;
      String? myRole;

      if (user != null) {
        final joinedRows = await db.query(
          'participants',
          where: 'event_id = ? AND user_id = ? AND status != ?',
          whereArgs: [event.id, user.id, 'cancelled'],
          limit: 1,
        );

        if (joinedRows.isNotEmpty) {
          joined = true;
          myRole = (joinedRows.first['role'] ?? 'participant') as String;
        }
      }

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

      loaded.add(
        _EventCardView(
          event: event,
          participantCount: participantCount,
          joined: joined,
          myRole: myRole,
          leader: leader,
        ),
      );
    }

    if (!mounted) return;
    setState(() {
      currentUser = user;
      events = loaded;
      isLoading = false;
    });
  }

  List<_EventCardView> get filteredEvents {
    switch (selectedFilter) {
      case 'available':
        return events.where((item) {
          return item.event.status == 'recruiting' ||
              item.event.status == 'full' ||
              item.event.status == 'open';
        }).toList();
      case 'awaiting':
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

  Future<void> joinEvent(_EventCardView item) async {
    if (currentUser == null) return;

    final event = item.event;
    if (item.joined) return;
    if (item.participantCount >= event.maxParticipants) return;

    final db = await DatabaseHelper.instance.database;

    await db.insert('participants', {
      'id': 'participant_${DateTime.now().millisecondsSinceEpoch}',
      'event_id': event.id,
      'user_id': currentUser!.id,
      'joined_at': DateTime.now().toIso8601String(),
      'role': 'participant',
      'status': 'joined',
      'earned_points': 0,
    });

    final newCount = item.participantCount + 1;
    if (newCount >= event.maxParticipants &&
        (event.status == 'recruiting' || event.status == 'open')) {
      await db.update(
        'events',
        {'status': 'full'},
        where: 'id = ?',
        whereArgs: [event.id],
      );
    }

    await loadData();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Вы подключились к событию')),
    );
  }

  Future<void> leaveEvent(_EventCardView item) async {
    if (currentUser == null) return;

    final db = await DatabaseHelper.instance.database;

    await db.update(
      'participants',
      {'status': 'cancelled'},
      where: 'event_id = ? AND user_id = ?',
      whereArgs: [item.event.id, currentUser!.id],
    );

    if (item.event.status == 'full') {
      await db.update(
        'events',
        {'status': 'recruiting'},
        where: 'id = ?',
        whereArgs: [item.event.id],
      );
    }

    await loadData();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Вы вышли из события')),
    );
  }

  void openChat(Event event) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventChatPage(event: event),
      ),
    );
  }

  Widget buildBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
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

  Widget buildEmptyState() {
    String text;
    switch (selectedFilter) {
      case 'available':
        text = 'Сейчас нет доступных событий для участия.';
        break;
      case 'awaiting':
        text = 'Сейчас нет событий, ожидающих подтверждения.';
        break;
      case 'completed':
        text = 'Завершённых событий пока нет.';
        break;
      default:
        text = 'Событий пока нет.';
    }

    return SizedBox(
      height: 320,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.event_busy_outlined, size: 64, color: Colors.grey),
              const SizedBox(height: 14),
              const Text(
                'Ничего не найдено',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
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

  Widget buildEventCard(_EventCardView item) {
    final event = item.event;
    final bool isFull = item.participantCount >= event.maxParticipants;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              event.title,
              style: const TextStyle(
                fontSize: 18,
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
                buildBadge(formatEventType(event.eventType), Colors.teal),
                buildBadge(formatStatus(event.status), Colors.orange),
                if (item.myRole != null)
                  buildBadge(
                    item.myRole == 'leader' ? 'Лидер' : 'Участник',
                    item.myRole == 'leader' ? Colors.deepPurple : Colors.blue,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Дата: ${formatDate(event.eventDate)}'),
            const SizedBox(height: 4),
            Text('Длительность: ${event.durationMinutes} мин'),
            const SizedBox(height: 4),
            Text('Участники: ${item.participantCount} / ${event.maxParticipants}'),
            const SizedBox(height: 4),
            Text('Лидер: ${item.leader?.name ?? 'ещё не назначен'}'),
            const SizedBox(height: 4),
            Text('Баллы участнику: ${event.rewardPoints}'),
            const SizedBox(height: 4),
            Text('Баллы лидеру: ${event.leaderRewardPoints}'),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.blueGrey.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, size: 18, color: Colors.blueGrey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      buildEventHint(item),
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Colors.black87,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: item.joined
                      ? OutlinedButton.icon(
                    onPressed: () => leaveEvent(item),
                    icon: const Icon(Icons.exit_to_app),
                    label: const Text('Выйти'),
                  )
                      : ElevatedButton.icon(
                    onPressed: isFull ||
                        event.status == 'awaiting_closure' ||
                        event.status == 'completed' ||
                        event.status == 'cancelled'
                        ? null
                        : () => joinEvent(item),
                    icon: const Icon(Icons.group_add_outlined),
                    label: Text(
                      isFull ? 'Мест нет' : 'Участвовать',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: item.joined ? () => openChat(event) : null,
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: const Text('Чат'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = filteredEvents;

    return Scaffold(
      appBar: AppBar(
        title: const Text('События'),
        actions: [
          IconButton(
            onPressed: loadData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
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
            if (visibleItems.isEmpty)
              buildEmptyState()
            else
              ...visibleItems.map(buildEventCard),
          ],
        ),
      ),
    );
  }
}

class _EventCardView {
  final Event event;
  final int participantCount;
  final bool joined;
  final String? myRole;
  final User? leader;

  _EventCardView({
    required this.event,
    required this.participantCount,
    required this.joined,
    required this.myRole,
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