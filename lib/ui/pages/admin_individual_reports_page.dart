import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/point_request.dart';
import '../../services/database_helper.dart';

class AdminIndividualReportsPage extends StatefulWidget {
  const AdminIndividualReportsPage({super.key});

  @override
  State<AdminIndividualReportsPage> createState() =>
      _AdminIndividualReportsPageState();
}

class _AdminIndividualReportsPageState
    extends State<AdminIndividualReportsPage> {
  bool isLoading = true;
  String selectedFilter = 'all';
  List<PointRequest> reports = [];

  final List<_FilterItem> filters = const [
    _FilterItem(value: 'all', label: 'Все'),
    _FilterItem(value: 'small', label: 'Небольшие'),
    _FilterItem(value: 'medium', label: 'Средние'),
    _FilterItem(value: 'large', label: 'Большие'),
    _FilterItem(value: 'critical', label: 'Опасные'),
  ];

  @override
  void initState() {
    super.initState();
    loadReports();
  }

  Future<void> loadReports() async {
    setState(() {
      isLoading = true;
    });

    final Database db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'point_requests',
      where: 'status = ?',
      whereArgs: ['submitted_for_review'],
      orderBy: 'submitted_for_review_at DESC, created_at DESC',
    );

    if (!mounted) return;
    setState(() {
      reports = result.map(PointRequest.fromMap).toList();
      isLoading = false;
    });
  }

  List<PointRequest> get filteredReports {
    if (selectedFilter == 'all') return reports;
    return reports.where((item) => item.severity == selectedFilter).toList();
  }

  int pointsForSeverity(String severity) {
    switch (severity) {
      case 'medium':
        return 35;
      case 'large':
        return 50;
      case 'critical':
        return 70;
      case 'small':
      default:
        return 20;
    }
  }

  String nextRank(int points) {
    if (points >= 500) return 'Eco Hero';
    if (points >= 300) return 'Eco Leader';
    if (points >= 150) return 'Eco Activist';
    return 'Eco Starter';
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

  Color severityColor(String value) {
    switch (value) {
      case 'small':
        return Colors.green;
      case 'medium':
        return Colors.orange;
      case 'large':
        return Colors.deepOrange;
      case 'critical':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Future<void> approveReport(PointRequest request) async {
    final db = await DatabaseHelper.instance.database;
    final reward = pointsForSeverity(request.severity);

    await db.transaction((txn) async {
      await txn.update(
        'point_requests',
        {
          'status': 'approved',
          'reviewed_at': DateTime.now().toIso8601String(),
          'resolved_by_user_id': request.userId,
          'admin_comment': 'Уборка подтверждена администратором',
        },
        where: 'id = ?',
        whereArgs: [request.id],
      );

      final users = await txn.query(
        'users',
        where: 'id = ?',
        whereArgs: [request.userId],
        limit: 1,
      );

      if (users.isNotEmpty) {
        final currentPoints = (users.first['points'] as num).toInt();
        final newPoints = currentPoints + reward;

        await txn.update(
          'users',
          {
            'points': newPoints,
            'rank': nextRank(newPoints),
          },
          where: 'id = ?',
          whereArgs: [request.userId],
        );

        await txn.insert('user_notifications', {
          'id': 'notif_${DateTime.now().microsecondsSinceEpoch}',
          'user_id': request.userId,
          'title': 'Заявка одобрена',
          'body':
          'Ваша заявка по теме "${request.type}" одобрена. Начислено $reward баллов. Текущий баланс обновлён.',
          'type': 'request_approved',
          'related_id': request.id,
          'is_read': 0,
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    });

    await loadReports();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Отчёт одобрен. Начислено $reward баллов')),
    );
  }

  Future<void> rejectReport(PointRequest request) async {
    final controller = TextEditingController(
      text: request.adminComment ?? 'Фото после не подтверждает выполнение',
    );

    final shouldReject = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Отклонить отчёт'),
          content: TextField(
            controller: controller,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Причина отказа',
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
        ? 'Отчёт отклонён администратором'
        : controller.text.trim();

    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      await txn.update(
        'point_requests',
        {
          'status': 'rejected',
          'reviewed_at': DateTime.now().toIso8601String(),
          'admin_comment': reason,
        },
        where: 'id = ?',
        whereArgs: [request.id],
      );

      await txn.insert('user_notifications', {
        'id': 'notif_${DateTime.now().microsecondsSinceEpoch}',
        'user_id': request.userId,
        'title': 'Заявка отклонена',
        'body':
        'Ваша заявка по теме "${request.type}" отклонена. Причина: $reason',
        'type': 'request_rejected',
        'related_id': request.id,
        'is_read': 0,
        'created_at': DateTime.now().toIso8601String(),
      });
    });

    await loadReports();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Отчёт отклонён')),
    );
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
    final total = reports.length;
    final small = reports.where((e) => e.severity == 'small').length;
    final critical = reports.where((e) => e.severity == 'critical').length;

    return Row(
      children: [
        _SummaryCard(
          title: 'Всего',
          value: '$total',
          icon: Icons.assignment_outlined,
        ),
        _SummaryCard(
          title: 'Небольшие',
          value: '$small',
          icon: Icons.eco_outlined,
        ),
        _SummaryCard(
          title: 'Опасные',
          value: '$critical',
          icon: Icons.warning_amber_rounded,
        ),
      ],
    );
  }

  Widget buildEmptyState() {
    return const SizedBox(
      height: 320,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.task_alt_outlined, size: 64, color: Colors.grey),
              SizedBox(height: 12),
              Text(
                'Очередь пуста',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(
                'Сейчас личных отчётов на проверке нет.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildCard(PointRequest request) {
    final reward = pointsForSeverity(request.severity);
    final sevColor = severityColor(request.severity);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              request.type,
              style: const TextStyle(
                fontSize: 18,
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
                  label: 'Самостоятельная уборка',
                  color: Colors.teal,
                ),
                _MiniBadge(
                  label: severityLabel(request.severity),
                  color: sevColor,
                ),
                _MiniBadge(
                  label: '+$reward баллов',
                  color: Colors.green,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.indigo.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Icon(Icons.info_outline, size: 18, color: Colors.indigo),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Проверьте, действительно ли фото после подтверждает уборку именно этого места и соответствует фото до.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Colors.indigo,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text('Создано: ${formatDate(request.createdAt)}'),
            if (request.submittedForReviewAt != null)
              Text('Отправлено: ${formatDate(request.submittedForReviewAt!)}'),
            const SizedBox(height: 12),
            buildPhoto('Фото до', request.beforePhotoPath ?? request.photoPath),
            const SizedBox(height: 16),
            buildPhoto('Фото после', request.afterPhotoPath),
            if (request.adminComment != null &&
                request.adminComment!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Комментарий: ${request.adminComment!}',
                  style: const TextStyle(
                    color: Colors.red,
                    height: 1.35,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => approveReport(request),
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Одобрить'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => rejectReport(request),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Отказать'),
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
    final visibleItems = filteredReports;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Проверка личных уборок'),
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
              ...visibleItems.map(buildCard),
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