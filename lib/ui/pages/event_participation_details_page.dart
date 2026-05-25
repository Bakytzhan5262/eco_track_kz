import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/event.dart';
import '../../models/report_submission.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../services/database_helper.dart';
import 'event_chat_page.dart';

class EventParticipationDetailsPage extends StatefulWidget {
  final String eventId;

  const EventParticipationDetailsPage({
    super.key,
    required this.eventId,
  });

  @override
  State<EventParticipationDetailsPage> createState() =>
      _EventParticipationDetailsPageState();
}

class _EventParticipationDetailsPageState
    extends State<EventParticipationDetailsPage> {
  bool isLoading = true;
  bool isActionLoading = false;

  Event? event;
  User? currentUser;
  User? leader;
  int participantCount = 0;

  String myRole = 'participant';
  String myStatus = 'joined';

  ReportSubmission? latestReport;
  List<User> participants = [];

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
    final user = await AuthService.getCurrentUser();

    if (user == null) {
      if (!mounted) return;
      setState(() {
        currentUser = null;
        isLoading = false;
      });
      return;
    }

    final eventRows = await db.query(
      'events',
      where: 'id = ?',
      whereArgs: [widget.eventId],
      limit: 1,
    );

    if (eventRows.isEmpty) {
      if (!mounted) return;
      setState(() {
        currentUser = user;
        event = null;
        isLoading = false;
      });
      return;
    }

    final loadedEvent = Event.fromMap(eventRows.first);

    final participantRows = await db.query(
      'participants',
      where: 'event_id = ? AND user_id = ? AND status != ?',
      whereArgs: [widget.eventId, user.id, 'cancelled'],
      limit: 1,
    );

    String role = 'participant';
    String status = 'joined';
    if (participantRows.isNotEmpty) {
      role = (participantRows.first['role'] ?? 'participant') as String;
      status = (participantRows.first['status'] ?? 'joined') as String;
    }

    final countRows = await db.rawQuery(
      '''
      SELECT COUNT(*) as total
      FROM participants
      WHERE event_id = ? AND status != ?
      ''',
      [widget.eventId, 'cancelled'],
    );

    final int count = ((countRows.first['total'] ?? 0) as num).toInt();

    User? loadedLeader;
    if (loadedEvent.leaderUserId != null &&
        loadedEvent.leaderUserId!.trim().isNotEmpty) {
      final leaderRows = await db.query(
        'users',
        where: 'id = ?',
        whereArgs: [loadedEvent.leaderUserId],
        limit: 1,
      );

      if (leaderRows.isNotEmpty) {
        loadedLeader = User.fromMap(leaderRows.first);
      }
    }

    final reportRows = await db.query(
      'report_submissions',
      where: 'event_id = ?',
      whereArgs: [widget.eventId],
      orderBy: 'created_at DESC',
      limit: 1,
    );

    final participantUserRows = await db.rawQuery(
      '''
      SELECT u.*
      FROM participants p
      JOIN users u ON u.id = p.user_id
      WHERE p.event_id = ? AND p.status != ?
      ORDER BY
        CASE WHEN p.role = 'leader' THEN 0 ELSE 1 END,
        u.name ASC
      ''',
      [widget.eventId, 'cancelled'],
    );

    if (!mounted) return;
    setState(() {
      currentUser = user;
      event = loadedEvent;
      leader = loadedLeader;
      participantCount = count;
      myRole = role;
      myStatus = status;
      latestReport =
      reportRows.isEmpty ? null : ReportSubmission.fromMap(reportRows.first);
      participants = participantUserRows.map(User.fromMap).toList();
      isLoading = false;
    });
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
        return 'Ждёт проверки админа';
      case 'completed':
        return 'Завершено';
      case 'cancelled':
        return 'Отменено';
      case 'open':
        return 'Открыто';
      default:
        return status;
    }
  }

  String formatMyRole(String role) {
    return role == 'leader' ? 'Лидер' : 'Участник';
  }

  String formatMyStatus(String status) {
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

  Widget buildPhoto(String title, String? path) {
    final file = path == null ? null : File(path);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (file != null && file.existsSync())
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              file,
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          )
        else
          Container(
            height: 120,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade400),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text('Фото отсутствует'),
          ),
      ],
    );
  }

  bool get canLeaveEvent {
    if (event == null) return false;
    if (myRole == 'leader') return false;
    return event!.status == 'recruiting' ||
        event!.status == 'full' ||
        event!.status == 'open';
  }

  bool get canLeaderSubmitCompletion {
    if (event == null) return false;
    if (myRole != 'leader') return false;
    if (event!.status == 'completed' || event!.status == 'cancelled') {
      return false;
    }
    if (latestReport != null && latestReport!.status == 'pending_review') {
      return false;
    }
    return true;
  }

  bool get canParticipantSuggestCompletion {
    if (event == null) return false;
    if (myRole == 'leader') return false;
    if (leader != null) return false;
    if (event!.status == 'completed' || event!.status == 'cancelled') {
      return false;
    }
    if (latestReport != null && latestReport!.status == 'pending_review') {
      return false;
    }
    return true;
  }

  String buildNextStepText() {
    if (event == null) return 'Событие не найдено.';

    if (event!.status == 'recruiting' || event!.status == 'full') {
      if (myRole == 'leader') {
        return 'Следующий шаг: координируйте участников и дождитесь начала события. При необходимости позже вы сможете отправить итог.';
      }
      return 'Следующий шаг: ожидайте начала события. Сейчас вы записаны как участник.';
    }

    if (event!.status == 'in_progress') {
      if (myRole == 'leader') {
        return 'Следующий шаг: после завершения уборки отправьте итог события с фото до и после.';
      }
      if (leader == null) {
        return 'Следующий шаг: если лидер так и не назначен, вы сможете предложить завершение события администратору.';
      }
      return 'Следующий шаг: участвуйте в событии и следите за действиями лидера.';
    }

    if (event!.status == 'awaiting_closure') {
      return 'Следующий шаг: итог уже отправлен. Ожидайте подтверждение администратора.';
    }

    if (event!.status == 'completed') {
      return 'Следующий шаг: событие уже завершено. Проверьте уведомления и начисленные баллы.';
    }

    if (event!.status == 'cancelled') {
      return 'Следующий шаг: событие отменено. Дополнительные действия не требуются.';
    }

    return 'Следующий шаг будет доступен после обновления статуса события.';
  }

  Future<void> leaveEvent() async {
    if (currentUser == null || event == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Выйти из события?'),
          content: const Text(
            'Вы перестанете участвовать в этом событии. Позже можно будет записаться снова, если набор ещё открыт.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Нет'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Выйти'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    setState(() {
      isActionLoading = true;
    });

    final db = await DatabaseHelper.instance.database;

    await db.update(
      'participants',
      {'status': 'cancelled'},
      where: 'event_id = ? AND user_id = ?',
      whereArgs: [event!.id, currentUser!.id],
    );

    final countRows = await db.rawQuery(
      '''
      SELECT COUNT(*) as total
      FROM participants
      WHERE event_id = ? AND status != ?
      ''',
      [event!.id, 'cancelled'],
    );

    final int count = ((countRows.first['total'] ?? 0) as num).toInt();

    if (event!.status == 'full' && count < event!.maxParticipants) {
      await db.update(
        'events',
        {'status': 'recruiting'},
        where: 'id = ?',
        whereArgs: [event!.id],
      );
    }

    if (!mounted) return;
    setState(() {
      isActionLoading = false;
    });

    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Вы вышли из события')),
    );
  }

  Future<void> openChat() async {
    if (event == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventChatPage(event: event!),
      ),
    );
  }

  Future<void> submitCompletion({
    required bool isLeaderFlow,
  }) async {
    if (event == null || currentUser == null) return;

    final db = await DatabaseHelper.instance.database;

    final pendingRows = await db.query(
      'report_submissions',
      where: 'event_id = ? AND status = ?',
      whereArgs: [event!.id, 'pending_review'],
      limit: 1,
    );

    if (pendingRows.isNotEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('По событию уже отправлен итог и ждёт проверки'),
        ),
      );
      return;
    }

    final picker = ImagePicker();

    String? beforePath = event!.beforePhotoPath;
    if (beforePath == null || beforePath.trim().isEmpty) {
      final before = await picker.pickImage(source: ImageSource.gallery);
      if (before == null) return;
      beforePath = before.path;
    }

    final after = await picker.pickImage(source: ImageSource.gallery);
    if (after == null) return;

    final controller = TextEditingController(
      text: isLeaderFlow
          ? 'Лидер отправил итог события на завершение'
          : 'Участник отправил итог события на завершение, так как лидер не назначен',
    );

    final shouldSubmit = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            isLeaderFlow
                ? 'Завершение события лидером'
                : 'Предложить завершение события',
          ),
          content: TextField(
            controller: controller,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Комментарий',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Отправить'),
            ),
          ],
        );
      },
    );

    if (shouldSubmit != true) return;

    setState(() {
      isActionLoading = true;
    });

    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      await txn.insert('report_submissions', {
        'id': 'report_${DateTime.now().millisecondsSinceEpoch}',
        'event_id': event!.id,
        'user_id': currentUser!.id,
        'before_photo_path': beforePath,
        'after_photo_path': after.path,
        'comment': controller.text.trim().isEmpty
            ? (isLeaderFlow
            ? 'Итог события от лидера'
            : 'Итог события от участника')
            : controller.text.trim(),
        'status': 'pending_review',
        'admin_comment': null,
        'created_at': now,
      });

      await txn.update(
        'events',
        {
          'before_photo_path': beforePath,
          'after_photo_path': after.path,
          'status': 'awaiting_closure',
        },
        where: 'id = ?',
        whereArgs: [event!.id],
      );
    });

    await loadData();

    if (!mounted) return;
    setState(() {
      isActionLoading = false;
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isLeaderFlow
              ? 'Итог события отправлен администратору'
              : 'Предложение о завершении отправлено администратору',
        ),
      ),
    );
  }

  Widget buildInfoCard({
    required String title,
    required Widget child,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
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
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }

  Widget buildParticipantList() {
    if (participants.isEmpty) {
      return const Text('Участников пока нет');
    }

    return Column(
      children: participants.map((user) {
        final bool isLeaderUser =
            event?.leaderUserId != null && event!.leaderUserId == user.id;

        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            child: Text(
              user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
            ),
          ),
          title: Text(user.name),
          subtitle: Text(user.email),
          trailing: isLeaderUser
              ? Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: Colors.deepPurple.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'Лидер',
              style: TextStyle(
                color: Colors.deepPurple,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
              : null,
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading || isActionLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Событие')),
        body: const Center(child: Text('Событие не найдено')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Моё участие'),
        actions: [
          IconButton(
            onPressed: loadData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event!.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(label: Text(formatEventStatus(event!.status))),
                      Chip(label: Text(formatMyRole(myRole))),
                      Chip(label: Text(formatMyStatus(myStatus))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          buildInfoCard(
            title: 'Что делать дальше',
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      buildNextStepText(),
                      style: const TextStyle(height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
          buildInfoCard(
            title: 'Описание',
            child: Text(
              event!.description,
              style: const TextStyle(fontSize: 15, height: 1.4),
            ),
          ),
          buildInfoCard(
            title: 'Информация о событии',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Дата: ${formatDate(event!.eventDate)}'),
                const SizedBox(height: 6),
                Text('Длительность: ${event!.durationMinutes} минут'),
                const SizedBox(height: 6),
                Text('Участники: $participantCount / ${event!.maxParticipants}'),
                const SizedBox(height: 6),
                Text('Лидер: ${leader?.name ?? 'не назначен'}'),
                const SizedBox(height: 6),
                Text(
                  'Ваши баллы: ${myRole == 'leader' ? event!.leaderRewardPoints : event!.rewardPoints}',
                ),
              ],
            ),
          ),
          buildInfoCard(
            title: 'Участники',
            child: buildParticipantList(),
          ),
          buildInfoCard(
            title: 'Фото события',
            child: Column(
              children: [
                buildPhoto('Фото до', event!.beforePhotoPath),
                const SizedBox(height: 16),
                buildPhoto('Фото после', event!.afterPhotoPath),
              ],
            ),
          ),
          if (latestReport != null)
            buildInfoCard(
              title: 'Последний итог по событию',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Статус: ${latestReport!.status}'),
                  const SizedBox(height: 6),
                  Text('Комментарий: ${latestReport!.comment}'),
                  if (latestReport!.adminComment != null &&
                      latestReport!.adminComment!.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('Комментарий админа: ${latestReport!.adminComment!}'),
                  ],
                ],
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Действия',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: openChat,
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Открыть чат события'),
                    ),
                  ),
                  if (canLeaveEvent) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: leaveEvent,
                        icon: const Icon(Icons.exit_to_app),
                        label: const Text('Выйти из события'),
                      ),
                    ),
                  ],
                  if (myRole == 'leader' && !canLeaveEvent) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Лидер не может выйти из события без переназначения. Это делается через админа.',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                  if (canLeaderSubmitCompletion) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => submitCompletion(isLeaderFlow: true),
                        icon: const Icon(Icons.flag_outlined),
                        label: const Text('Завершить событие как лидер'),
                      ),
                    ),
                  ],
                  if (canParticipantSuggestCompletion) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => submitCompletion(isLeaderFlow: false),
                        icon: const Icon(Icons.send_outlined),
                        label: const Text('Предложить завершение события'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Так как лидер не назначен, вы можете отправить итог события на проверку администратору.',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}