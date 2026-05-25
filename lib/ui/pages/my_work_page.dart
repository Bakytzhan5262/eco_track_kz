import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/event.dart';
import '../../models/point_request.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../services/database_helper.dart';
import 'event_participation_details_page.dart';
import 'request_details_page.dart';

class MyWorkPage extends StatefulWidget {
  const MyWorkPage({super.key});

  @override
  State<MyWorkPage> createState() => _MyWorkPageState();
}

class _MyWorkPageState extends State<MyWorkPage> {
  bool isLoading = true;
  String selectedTab = 'work';
  String selectedParticipationFilter = 'active';

  User? currentUser;
  List<PointRequest> myWorks = [];
  List<_JoinedEventView> myParticipations = [];

  final List<_ParticipationFilterItem> participationFilters = const [
    _ParticipationFilterItem(value: 'active', label: 'Активные'),
    _ParticipationFilterItem(value: 'awaiting', label: 'Ждут подтверждения'),
    _ParticipationFilterItem(value: 'completed', label: 'Завершённые'),
    _ParticipationFilterItem(value: 'all', label: 'Все'),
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

    final user = await AuthService.getCurrentUser();
    if (user == null) {
      if (!mounted) return;
      setState(() {
        currentUser = null;
        myWorks = [];
        myParticipations = [];
        isLoading = false;
      });
      return;
    }

    final db = await DatabaseHelper.instance.database;

    final requestRows = await db.query(
      'point_requests',
      where: 'user_id = ? AND status = ?',
      whereArgs: [user.id, 'self_cleanup_in_progress'],
      orderBy: 'created_at DESC',
    );

    final participantRows = await db.query(
      'participants',
      where: 'user_id = ? AND status != ?',
      whereArgs: [user.id, 'cancelled'],
      orderBy: 'joined_at DESC',
    );

    final List<_JoinedEventView> joinedViews = [];

    for (final row in participantRows) {
      final eventId = row['event_id'] as String;
      final eventResult = await db.query(
        'events',
        where: 'id = ?',
        whereArgs: [eventId],
        limit: 1,
      );

      if (eventResult.isEmpty) continue;

      final event = Event.fromMap(eventResult.first);

      final countRows = await db.rawQuery(
        '''
        SELECT COUNT(*) as total
        FROM participants
        WHERE event_id = ? AND status != ?
        ''',
        [event.id, 'cancelled'],
      );

      final int participantCount =
      ((countRows.first['total'] ?? 0) as num).toInt();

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

      joinedViews.add(
        _JoinedEventView(
          event: event,
          role: (row['role'] ?? 'participant') as String,
          status: (row['status'] ?? 'joined') as String,
          participantCount: participantCount,
          leader: leader,
        ),
      );
    }

    if (!mounted) return;
    setState(() {
      currentUser = user;
      myWorks = requestRows.map(PointRequest.fromMap).toList();
      myParticipations = joinedViews;
      isLoading = false;
    });
  }

  Future<void> openRequestDetails(String requestId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RequestDetailsPage(requestId: requestId),
      ),
    );
    await loadData();
  }

  Future<void> openEventDetails(String eventId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventParticipationDetailsPage(eventId: eventId),
      ),
    );
    await loadData();
  }

  Widget buildPhoto(String? path) {
    if (path == null || path.trim().isEmpty) {
      return Container(
        width: 92,
        height: 92,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.image_not_supported_outlined),
      );
    }

    final file = File(path);
    if (!file.existsSync()) {
      return Container(
        width: 92,
        height: 92,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.broken_image_outlined),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.file(
        file,
        width: 92,
        height: 92,
        fit: BoxFit.cover,
      ),
    );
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

  String formatRole(String role) {
    return role == 'leader' ? 'Лидер' : 'Участник';
  }

  String formatParticipantStatus(String status) {
    switch (status) {
      case 'joined':
        return 'Записан';
      case 'attended':
        return 'Присутствовал';
      case 'completed':
        return 'Завершено';
      case 'absent':
        return 'Не пришёл';
      default:
        return status;
    }
  }

  String formatEventStatus(String status) {
    switch (status) {
      case 'recruiting':
        return 'Набор открыт';
      case 'full':
        return 'Мест нет';
      case 'in_progress':
        return 'В процессе';
      case 'awaiting_closure':
        return 'Ждёт проверки';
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

  String buildParticipationHint(_JoinedEventView item) {
    if (item.event.status == 'awaiting_closure') {
      return 'Итог по событию уже отправлен. Сейчас ожидается подтверждение администратора.';
    }
    if (item.event.status == 'completed') {
      return 'Событие завершено. Можно посмотреть итог, роль и начисленные баллы.';
    }
    if (item.role == 'leader') {
      return 'Вы лидер события. При необходимости завершение отправляется с вашей стороны.';
    }
    return 'Вы участвуете в событии. Все действия доступны внутри страницы участия.';
  }

  List<_JoinedEventView> get filteredParticipations {
    switch (selectedParticipationFilter) {
      case 'active':
        return myParticipations.where((item) {
          return item.event.status == 'recruiting' ||
              item.event.status == 'full' ||
              item.event.status == 'in_progress' ||
              item.event.status == 'open';
        }).toList();
      case 'awaiting':
        return myParticipations.where((item) {
          return item.event.status == 'awaiting_closure';
        }).toList();
      case 'completed':
        return myParticipations.where((item) {
          return item.event.status == 'completed';
        }).toList();
      case 'all':
      default:
        return myParticipations;
    }
  }

  Widget buildTabs() {
    return Row(
      children: [
        Expanded(
          child: ChoiceChip(
            label: const Text('Мои работы'),
            selected: selectedTab == 'work',
            onSelected: (_) {
              setState(() {
                selectedTab = 'work';
              });
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ChoiceChip(
            label: const Text('Мои участия'),
            selected: selectedTab == 'events',
            onSelected: (_) {
              setState(() {
                selectedTab = 'events';
              });
            },
          ),
        ),
      ],
    );
  }

  Widget buildParticipationFilters() {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: participationFilters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = participationFilters[index];
          return ChoiceChip(
            label: Text(item.label),
            selected: selectedParticipationFilter == item.value,
            onSelected: (_) {
              setState(() {
                selectedParticipationFilter = item.value;
              });
            },
          );
        },
      ),
    );
  }

  Widget buildMyWorks() {
    if (myWorks.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 80),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.construction_outlined, size: 64, color: Colors.grey),
              SizedBox(height: 12),
              Text(
                'Сейчас у вас нет активной работы',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8),
              Text(
                'Возьмите свою заявку в работу из раздела "Мои заявки".',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: myWorks
          .map(
            (item) => Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => openRequestDetails(item.id),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildPhoto(item.beforePhotoPath ?? item.photoPath),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.type,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'В работе',
                            style: TextStyle(
                              color: Colors.orange,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          formatDate(item.createdAt),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
      )
          .toList(),
    );
  }

  Widget buildMyParticipations() {
    final visibleItems = filteredParticipations;

    if (myParticipations.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 80),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.groups_outlined, size: 64, color: Colors.grey),
              SizedBox(height: 12),
              Text(
                'Вы пока не участвуете в событиях',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8),
              Text(
                'Подключайтесь к субботникам во вкладке "События".',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        buildParticipationFilters(),
        const SizedBox(height: 16),
        if (visibleItems.isEmpty)
          const SizedBox(
            height: 260,
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.event_busy_outlined, size: 64, color: Colors.grey),
                    SizedBox(height: 12),
                    Text(
                      'По выбранному фильтру событий нет',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Попробуйте переключить фильтр выше.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          ...visibleItems.map(
                (item) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => openEventDetails(item.event.id),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.event.title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.event.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _MiniBadge(
                            label: formatRole(item.role),
                            color: item.role == 'leader'
                                ? Colors.deepPurple
                                : Colors.teal,
                          ),
                          _MiniBadge(
                            label: formatParticipantStatus(item.status),
                            color: Colors.indigo,
                          ),
                          _MiniBadge(
                            label: formatEventStatus(item.event.status),
                            color: Colors.orange,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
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
                            const Icon(
                              Icons.info_outline,
                              size: 18,
                              color: Colors.blueGrey,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                buildParticipationHint(item),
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
                      const SizedBox(height: 10),
                      Text('Дата: ${formatDate(item.event.eventDate)}'),
                      const SizedBox(height: 4),
                      Text(
                        'Участники: ${item.participantCount} / ${item.event.maxParticipants}',
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Лидер: ${item.leader?.name ?? 'ещё не назначен'}',
                      ),
                      const SizedBox(height: 8),
                      const Align(
                        alignment: Alignment.centerRight,
                        child: Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Работа'),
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
            buildTabs(),
            const SizedBox(height: 16),
            if (selectedTab == 'work') buildMyWorks(),
            if (selectedTab == 'events') buildMyParticipations(),
          ],
        ),
      ),
    );
  }
}

class _JoinedEventView {
  final Event event;
  final String role;
  final String status;
  final int participantCount;
  final User? leader;

  _JoinedEventView({
    required this.event,
    required this.role,
    required this.status,
    required this.participantCount,
    required this.leader,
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

class _ParticipationFilterItem {
  final String value;
  final String label;

  const _ParticipationFilterItem({
    required this.value,
    required this.label,
  });
}