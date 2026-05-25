import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/event.dart';
import '../../models/point.dart';
import '../../models/report_submission.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../services/database_helper.dart';
import 'submit_individual_report_page.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  User? currentUser;
  bool isLoading = true;

  List<Point> availableIndividualTasks = [];
  List<Point> myIndividualTasks = [];
  List<Point> completedIndividualTasks = [];
  List<Event> myEvents = [];
  List<ReportSubmission> myReports = [];
  List<Map<String, dynamic>> activityHistory = [];

  final Map<String, String> assignmentIdsByPoint = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> loadData() async {
    final Database db = await DatabaseHelper.instance.database;
    final user = await AuthService.getCurrentUser();

    if (user == null) {
      setState(() {
        currentUser = null;
        isLoading = false;
      });
      return;
    }

    final inProgressAssignments = await db.query(
      'individual_task_assignments',
      where: 'user_id = ? AND status = ?',
      whereArgs: [user.id, 'in_progress'],
    );

    final completedAssignments = await db.query(
      'individual_task_assignments',
      where: 'user_id = ? AND status = ?',
      whereArgs: [user.id, 'completed'],
    );

    assignmentIdsByPoint.clear();
    for (final row in inProgressAssignments) {
      assignmentIdsByPoint[row['point_id'] as String] = row['id'] as String;
    }

    final pointRows = await db.query(
      'points',
      where: 'task_scope = ? AND participation_mode = ? AND status = ?',
      whereArgs: ['individual', 'solo', 'active'],
      orderBy: 'created_at DESC',
    );

    final allIndividualPoints = pointRows.map((e) => Point.fromMap(e)).toList();

    final available = allIndividualPoints
        .where((point) => !assignmentIdsByPoint.containsKey(point.id))
        .where((point) => !completedAssignments.any((a) => a['point_id'] == point.id))
        .toList();

    final mine = allIndividualPoints
        .where((point) => assignmentIdsByPoint.containsKey(point.id))
        .toList();

    final completedPointIds =
    completedAssignments.map((e) => e['point_id'] as String).toSet();

    final completed = allIndividualPoints
        .where((point) => completedPointIds.contains(point.id))
        .toList();

    final participantRows = await db.query(
      'participants',
      where: 'user_id = ?',
      whereArgs: [user.id],
    );

    final eventIds = participantRows.map((e) => e['event_id'] as String).toList();

    List<Event> loadedEvents = [];
    if (eventIds.isNotEmpty) {
      final placeholders = List.filled(eventIds.length, '?').join(',');
      final eventRows = await db.rawQuery(
        'SELECT * FROM events WHERE id IN ($placeholders) ORDER BY event_date ASC',
        eventIds,
      );
      loadedEvents = eventRows.map((e) => Event.fromMap(e)).toList();
    }

    final reportRows = await db.query(
      'report_submissions',
      where: 'user_id = ?',
      whereArgs: [user.id],
      orderBy: 'created_at DESC',
    );

    final individualReportRows = await db.query(
      'individual_task_reports',
      where: 'user_id = ? AND status = ?',
      whereArgs: [user.id, 'approved'],
      orderBy: 'created_at DESC',
    );

    final approvedEventReports = reportRows
        .where((e) => (e['status'] as String) == 'approved')
        .toList();

    final history = <Map<String, dynamic>>[];

    for (final row in individualReportRows) {
      history.add({
        'kind': 'individual',
        'title': 'Индивидуальная задача завершена',
        'comment': row['comment'] as String,
        'created_at': row['created_at'] as String,
      });
    }

    for (final row in approvedEventReports) {
      history.add({
        'kind': 'event',
        'title': 'Отчет по событию одобрен',
        'comment': row['comment'] as String,
        'created_at': row['created_at'] as String,
      });
    }

    history.sort((a, b) =>
        (b['created_at'] as String).compareTo(a['created_at'] as String));

    setState(() {
      currentUser = user;
      availableIndividualTasks = available;
      myIndividualTasks = mine;
      completedIndividualTasks = completed;
      myEvents = loadedEvents;
      myReports = reportRows.map((e) => ReportSubmission.fromMap(e)).toList();
      activityHistory = history;
      isLoading = false;
    });
  }

  Future<void> takeTask(Point point) async {
    if (currentUser == null) return;

    final Database db = await DatabaseHelper.instance.database;

    final existing = await db.query(
      'individual_task_assignments',
      where: 'point_id = ? AND user_id = ? AND status = ?',
      whereArgs: [point.id, currentUser!.id, 'in_progress'],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      await loadData();
      return;
    }

    await db.insert('individual_task_assignments', {
      'id': 'assign_${DateTime.now().millisecondsSinceEpoch}',
      'point_id': point.id,
      'user_id': currentUser!.id,
      'status': 'in_progress',
      'assigned_at': DateTime.now().toIso8601String(),
      'completed_at': null,
    });

    await loadData();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Задача взята в работу')),
    );
  }

  Future<void> openSubmitIndividualReport(Point point) async {
    final assignmentId = assignmentIdsByPoint[point.id];
    if (assignmentId == null) return;

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SubmitIndividualReportPage(
          assignmentId: assignmentId,
          point: point,
        ),
      ),
    );

    if (result == true) {
      await loadData();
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

  String formatReportStatus(String status) {
    switch (status) {
      case 'pending_review':
        return 'На проверке';
      case 'approved':
        return 'Одобрено';
      case 'rejected':
        return 'Отклонено';
      default:
        return status;
    }
  }

  Color reportStatusColor(String status) {
    switch (status) {
      case 'pending_review':
        return Colors.orange;
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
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

  Widget buildAvailableTasksTab() {
    if (availableIndividualTasks.isEmpty) {
      return const Center(
        child: Text('Доступных индивидуальных задач пока нет'),
      );
    }

    return RefreshIndicator(
      onRefresh: loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: availableIndividualTasks.length,
        itemBuilder: (context, index) {
          final point = availableIndividualTasks[index];

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    point.type,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(point.description),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      buildBadge('Индивидуальная', Colors.green),
                      if (point.isUrgent) buildBadge('Срочная', Colors.red),
                      buildBadge('Риск: ${point.hazardLevel}', Colors.orange),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Координаты: ${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => takeTask(point),
                      icon: const Icon(Icons.play_arrow_outlined),
                      label: const Text('Взять в работу'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget buildMyTasksTab() {
    if (myIndividualTasks.isEmpty) {
      return const Center(
        child: Text('У вас пока нет индивидуальных задач в работе'),
      );
    }

    return RefreshIndicator(
      onRefresh: loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: myIndividualTasks.length,
        itemBuilder: (context, index) {
          final point = myIndividualTasks[index];

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    point.type,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(point.description),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      buildBadge('В работе', Colors.blue),
                      if (point.isUrgent) buildBadge('Срочная', Colors.red),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Координаты: ${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => openSubmitIndividualReport(point),
                      icon: const Icon(Icons.upload_file_outlined),
                      label: const Text('Отправить отчет'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget buildMyEventsTab() {
    if (myEvents.isEmpty) {
      return const Center(
        child: Text('Вы пока не участвуете в событиях'),
      );
    }

    return RefreshIndicator(
      onRefresh: loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: myEvents.length,
        itemBuilder: (context, index) {
          final event = myEvents[index];

          return Card(
            child: ListTile(
              leading: const Icon(Icons.event_outlined),
              title: Text(event.title),
              subtitle: Text(
                '${event.description}\n'
                    'Тип: ${formatEventType(event.eventType)}\n'
                    'Дата: ${formatDate(event.eventDate)}',
              ),
              isThreeLine: true,
            ),
          );
        },
      ),
    );
  }

  Widget buildMyReportsTab() {
    if (myReports.isEmpty) {
      return const Center(
        child: Text('Вы еще не отправляли отчеты'),
      );
    }

    return RefreshIndicator(
      onRefresh: loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: myReports.length,
        itemBuilder: (context, index) {
          final report = myReports[index];
          final color = reportStatusColor(report.status);

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Отчет по событию: ${report.eventId}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(report.comment),
                  const SizedBox(height: 10),
                  buildBadge(formatReportStatus(report.status), color),
                  if (report.adminComment != null &&
                      report.adminComment!.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text('Комментарий админа: ${report.adminComment}'),
                  ],
                  const SizedBox(height: 10),
                  Text('Дата: ${formatDate(report.createdAt)}'),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget buildHistoryTab() {
    if (activityHistory.isEmpty && completedIndividualTasks.isEmpty) {
      return const Center(
        child: Text('История активности пока пуста'),
      );
    }

    return RefreshIndicator(
      onRefresh: loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (completedIndividualTasks.isNotEmpty) ...[
            const Text(
              'Завершенные индивидуальные задачи',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ...completedIndividualTasks.map((point) {
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(point.type),
                  subtitle: Text(point.description),
                ),
              );
            }),
            const SizedBox(height: 18),
          ],
          if (activityHistory.isNotEmpty) ...[
            const Text(
              'История отчетов',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ...activityHistory.map((item) {
              return Card(
                child: ListTile(
                  leading: Icon(
                    item['kind'] == 'individual'
                        ? Icons.task_alt_outlined
                        : Icons.event_available_outlined,
                  ),
                  title: Text(item['title'] as String),
                  subtitle: Text(
                    '${item['comment']}\n${formatDate(item['created_at'] as String)}',
                  ),
                  isThreeLine: true,
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Активность'),
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Активность'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Доступные'),
            Tab(text: 'Мои задачи'),
            Tab(text: 'Мои события'),
            Tab(text: 'Мои отчеты'),
            Tab(text: 'История'),
          ],
        ),
        actions: [
          IconButton(
            onPressed: loadData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          buildAvailableTasksTab(),
          buildMyTasksTab(),
          buildMyEventsTab(),
          buildMyReportsTab(),
          buildHistoryTab(),
        ],
      ),
    );
  }
}