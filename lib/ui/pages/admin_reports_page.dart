import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/report_submission.dart';
import '../../services/database_helper.dart';

class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key});

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  List<ReportSubmission> reports = [];
  bool isLoading = true;
  String selectedFilter = 'pending_review';

  final List<_FilterItem> filters = const [
    _FilterItem(value: 'pending_review', label: 'Ждут решения'),
    _FilterItem(value: 'approved', label: 'Подтверждённые'),
    _FilterItem(value: 'rejected', label: 'Отклонённые'),
    _FilterItem(value: 'all', label: 'Все'),
  ];

  @override
  void initState() {
    super.initState();
    loadReports();
  }

  Future<void> loadReports() async {
    final Database db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'report_submissions',
      orderBy: 'created_at DESC',
    );

    if (!mounted) return;
    setState(() {
      reports = result.map((e) => ReportSubmission.fromMap(e)).toList();
      isLoading = false;
    });
  }

  List<ReportSubmission> get filteredReports {
    if (selectedFilter == 'all') return reports;
    return reports.where((e) => e.status == selectedFilter).toList();
  }

  int get pendingCount =>
      reports.where((e) => e.status == 'pending_review').length;

  int get approvedCount =>
      reports.where((e) => e.status == 'approved').length;

  int get rejectedCount =>
      reports.where((e) => e.status == 'rejected').length;

  String nextRank(int points) {
    if (points >= 500) return 'Eco Hero';
    if (points >= 300) return 'Eco Leader';
    if (points >= 150) return 'Eco Activist';
    return 'Eco Starter';
  }

  String formatStatus(String status) {
    switch (status) {
      case 'pending_review':
        return 'Ждёт решения';
      case 'approved':
        return 'Подтверждён';
      case 'rejected':
        return 'Отклонён';
      default:
        return status;
    }
  }

  Color statusColor(String status) {
    switch (status) {
      case 'pending_review':
        return Colors.indigo;
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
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

  Future<String> getEventTitle(String eventId) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'events',
      where: 'id = ?',
      whereArgs: [eventId],
      limit: 1,
    );
    if (rows.isEmpty) return eventId;
    return (rows.first['title'] ?? eventId) as String;
  }

  Future<void> approveReport(ReportSubmission report) async {
    final Database db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      final eventRows = await txn.query(
        'events',
        where: 'id = ?',
        whereArgs: [report.eventId],
        limit: 1,
      );

      if (eventRows.isEmpty) return;

      final event = eventRows.first;
      final String eventTitle = (event['title'] ?? 'Событие') as String;
      final int rewardPoints = ((event['reward_points'] ?? 25) as num).toInt();
      final int leaderRewardPoints =
      ((event['leader_reward_points'] ?? 40) as num).toInt();
      final String? leaderUserId = event['leader_user_id'] as String?;

      await txn.update(
        'report_submissions',
        {
          'status': 'approved',
          'admin_comment': 'Итог события подтверждён администратором',
        },
        where: 'id = ?',
        whereArgs: [report.id],
      );

      await txn.update(
        'events',
        {
          'status': 'completed',
          'before_photo_path': report.beforePhotoPath,
          'after_photo_path': report.afterPhotoPath,
        },
        where: 'id = ?',
        whereArgs: [report.eventId],
      );

      final participants = await txn.query(
        'participants',
        where: 'event_id = ? AND status != ?',
        whereArgs: [report.eventId, 'cancelled'],
      );

      final bool noLeaderAssigned =
          leaderUserId == null || leaderUserId.trim().isEmpty;

      for (final participant in participants) {
        final String userId = participant['user_id'] as String;
        final String role = (participant['role'] ?? 'participant') as String;

        int earned = rewardPoints;

        if (role == 'leader') {
          earned = leaderRewardPoints;
        } else if (noLeaderAssigned && userId == report.userId) {
          earned = leaderRewardPoints;
        }

        final users = await txn.query(
          'users',
          where: 'id = ?',
          whereArgs: [userId],
          limit: 1,
        );

        if (users.isNotEmpty) {
          final currentPoints = (users.first['points'] as num).toInt();
          final newPoints = currentPoints + earned;

          await txn.update(
            'users',
            {
              'points': newPoints,
              'rank': nextRank(newPoints),
            },
            where: 'id = ?',
            whereArgs: [userId],
          );
        }

        await txn.update(
          'participants',
          {
            'status': 'completed',
            'earned_points': earned,
          },
          where: 'id = ?',
          whereArgs: [participant['id']],
        );

        await txn.insert('user_notifications', {
          'id': 'notif_${DateTime.now().microsecondsSinceEpoch}_$userId',
          'user_id': userId,
          'title': 'Событие завершено',
          'body':
          'Событие "$eventTitle" подтверждено администратором. Вам начислено $earned баллов.',
          'type': 'event_completed',
          'related_id': report.eventId,
          'is_read': 0,
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    });

    await loadReports();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Событие подтверждено и закрыто')),
    );
  }

  Future<void> rejectReport(ReportSubmission report) async {
    final controller = TextEditingController(
      text: report.adminComment ?? 'Нужно повторно отправить итог события',
    );

    final shouldReject = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Отклонить итог события'),
          content: TextField(
            controller: controller,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Причина',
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
              child: const Text('Отклонить'),
            ),
          ],
        );
      },
    );

    if (shouldReject != true) return;

    final reason = controller.text.trim().isEmpty
        ? 'Итог события отклонён'
        : controller.text.trim();

    final Database db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      await txn.update(
        'report_submissions',
        {
          'status': 'rejected',
          'admin_comment': reason,
        },
        where: 'id = ?',
        whereArgs: [report.id],
      );

      await txn.update(
        'events',
        {'status': 'in_progress'},
        where: 'id = ?',
        whereArgs: [report.eventId],
      );

      await txn.insert('user_notifications', {
        'id': 'notif_${DateTime.now().microsecondsSinceEpoch}_${report.userId}',
        'user_id': report.userId,
        'title': 'Итог события отклонён',
        'body': 'Администратор отклонил итог события. Причина: $reason',
        'type': 'event_rejected',
        'related_id': report.eventId,
        'is_read': 0,
        'created_at': DateTime.now().toIso8601String(),
      });
    });

    await loadReports();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Итог события отклонён')),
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

  Widget buildSummaryRow() {
    return Row(
      children: [
        _SummaryCard(
          title: 'Ждут решения',
          value: '$pendingCount',
          icon: Icons.hourglass_top_outlined,
        ),
        _SummaryCard(
          title: 'Подтверждены',
          value: '$approvedCount',
          icon: Icons.verified_outlined,
        ),
        _SummaryCard(
          title: 'Отклонены',
          value: '$rejectedCount',
          icon: Icons.cancel_outlined,
        ),
      ],
    );
  }

  Widget buildPhotoBlock(String title, String? path) {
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

  Widget buildEmptyState() {
    String text;
    switch (selectedFilter) {
      case 'pending_review':
        text = 'Сейчас нет итогов событий, ожидающих решения.';
        break;
      case 'approved':
        text = 'Подтверждённых итогов пока нет.';
        break;
      case 'rejected':
        text = 'Отклонённых итогов пока нет.';
        break;
      default:
        text = 'Отчётов по событиям пока нет.';
    }

    return SizedBox(
      height: 320,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.assignment_turned_in_outlined,
                  size: 64, color: Colors.grey),
              const SizedBox(height: 12),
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

  Widget buildReportCard(ReportSubmission report) {
    final color = statusColor(report.status);

    return FutureBuilder<String>(
      future: getEventTitle(report.eventId),
      builder: (context, snapshot) {
        final eventTitle = snapshot.data ?? report.eventId;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eventTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _MiniBadge(
                      label: formatStatus(report.status),
                      color: color,
                    ),
                    const _MiniBadge(
                      label: 'Итог события',
                      color: Colors.deepPurple,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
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
                          report.status == 'pending_review'
                              ? 'Проверьте, действительно ли фото до и после показывают итог события, и можно ли закрывать его как выполненное.'
                              : report.status == 'approved'
                              ? 'Этот итог уже был подтверждён администратором.'
                              : 'Этот итог был отклонён. При необходимости можно пересмотреть комментарий.',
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
                Text('Отправлено: ${formatDate(report.createdAt)}'),
                const SizedBox(height: 8),
                Text('Комментарий: ${report.comment}'),
                const SizedBox(height: 12),
                buildPhotoBlock('Фото до', report.beforePhotoPath),
                const SizedBox(height: 16),
                buildPhotoBlock('Фото после', report.afterPhotoPath),
                if (report.adminComment != null &&
                    report.adminComment!.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: report.status == 'rejected'
                          ? Colors.red.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Комментарий админа: ${report.adminComment!}',
                      style: TextStyle(
                        color:
                        report.status == 'rejected' ? Colors.red : Colors.black87,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
                if (report.status == 'pending_review') ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => approveReport(report),
                          icon: const Icon(Icons.check_circle_outline),
                          label: const Text('Подтвердить'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => rejectReport(report),
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('Отклонить'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = filteredReports;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Отчёты по событиям'),
        actions: [
          IconButton(
            onPressed: loadReports,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: loadReports,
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
            if (visibleItems.isEmpty)
              buildEmptyState()
            else
              ...visibleItems.map(buildReportCard),
          ],
        ),
      ),
    );
  }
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