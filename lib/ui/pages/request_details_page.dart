import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/point_request.dart';
import '../../services/database_helper.dart';

class RequestDetailsPage extends StatefulWidget {
  final String requestId;

  const RequestDetailsPage({
    super.key,
    required this.requestId,
  });

  @override
  State<RequestDetailsPage> createState() => _RequestDetailsPageState();
}

class _RequestDetailsPageState extends State<RequestDetailsPage> {
  bool isLoading = true;
  bool isActionLoading = false;
  PointRequest? request;

  @override
  void initState() {
    super.initState();
    loadRequest();
  }

  Future<void> loadRequest() async {
    setState(() {
      isLoading = true;
    });

    final db = await DatabaseHelper.instance.database;
    final result = await db.query(
      'point_requests',
      where: 'id = ?',
      whereArgs: [widget.requestId],
      limit: 1,
    );

    if (!mounted) return;

    if (result.isEmpty) {
      setState(() {
        request = null;
        isLoading = false;
      });
      return;
    }

    setState(() {
      request = PointRequest.fromMap(result.first);
      isLoading = false;
    });
  }

  String getStatusLabel(String status) {
    switch (status) {
      case 'created':
        return 'Создана';
      case 'self_cleanup_in_progress':
        return 'В работе';
      case 'submitted_for_review':
        return 'На проверке';
      case 'approved':
        return 'Одобрена';
      case 'rejected':
        return 'Отказано';
      case 'revision_needed':
        return 'Нужна доработка';
      case 'planned_as_event':
        return 'Создано событие';
      case 'completed_via_event':
        return 'Решено через событие';
      case 'forwarded_to_service':
        return 'Передано в службу';
      case 'closed':
        return 'Закрыто';
      default:
        return status;
    }
  }

  String getSolutionLabel(String value) {
    switch (value) {
      case 'self':
        return 'Сам уберу';
      case 'group':
        return 'Нужна группа';
      case 'service':
        return 'Нужны службы';
      default:
        return value;
    }
  }

  String getSeverityLabel(String value) {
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

  Color getStatusColor(String status) {
    switch (status) {
      case 'created':
        return Colors.blueGrey;
      case 'self_cleanup_in_progress':
        return Colors.orange;
      case 'submitted_for_review':
        return Colors.indigo;
      case 'approved':
        return Colors.green;
      case 'rejected':
      case 'revision_needed':
        return Colors.red;
      case 'planned_as_event':
      case 'completed_via_event':
        return Colors.deepPurple;
      case 'forwarded_to_service':
        return Colors.blue;
      case 'closed':
        return Colors.grey;
      default:
        return Colors.black54;
    }
  }

  Widget buildPhoto(String? path, {double height = 220}) {
    if (path == null || path.trim().isEmpty) {
      return Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Center(
          child: Icon(Icons.image_not_supported_outlined, size: 42),
        ),
      );
    }

    final file = File(path);
    if (!file.existsSync()) {
      return Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Center(
          child: Icon(Icons.broken_image_outlined, size: 42),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.file(
        file,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
      ),
    );
  }

  Widget buildInfoBlock(String title, Widget child) {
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

  List<_TimelineItem> buildTimelineItems(PointRequest item) {
    final List<_TimelineItem> items = [];

    items.add(
      _TimelineItem(
        title: 'Заявка создана',
        subtitle: formatDate(item.createdAt),
        isCompleted: true,
        color: Colors.blueGrey,
      ),
    );

    if (item.status == 'self_cleanup_in_progress' ||
        item.status == 'submitted_for_review' ||
        item.status == 'approved' ||
        item.status == 'rejected' ||
        item.status == 'revision_needed') {
      items.add(
        _TimelineItem(
          title: 'Взята в работу',
          subtitle: 'Вы начали самостоятельную уборку',
          isCompleted: true,
          color: Colors.orange,
        ),
      );
    }

    if (item.submittedForReviewAt != null ||
        item.status == 'submitted_for_review' ||
        item.status == 'approved' ||
        item.status == 'rejected' ||
        item.status == 'revision_needed') {
      items.add(
        _TimelineItem(
          title: 'Отправлена на проверку',
          subtitle: item.submittedForReviewAt != null
              ? formatDate(item.submittedForReviewAt!)
              : 'Ожидает решения администратора',
          isCompleted: true,
          color: Colors.indigo,
        ),
      );
    }

    if (item.status == 'approved') {
      items.add(
        _TimelineItem(
          title: 'Одобрена',
          subtitle: item.reviewedAt != null
              ? formatDate(item.reviewedAt!)
              : 'Заявка подтверждена администратором',
          isCompleted: true,
          color: Colors.green,
        ),
      );
    }

    if (item.status == 'rejected' || item.status == 'revision_needed') {
      items.add(
        _TimelineItem(
          title: item.status == 'revision_needed'
              ? 'Нужна доработка'
              : 'Отказано',
          subtitle: item.adminComment?.trim().isNotEmpty == true
              ? item.adminComment!
              : 'Администратор не подтвердил результат',
          isCompleted: true,
          color: Colors.red,
        ),
      );
    }

    if (item.status == 'planned_as_event') {
      items.add(
        _TimelineItem(
          title: 'Создано событие',
          subtitle: 'По вашей заявке организован субботник',
          isCompleted: true,
          color: Colors.deepPurple,
        ),
      );
    }

    if (item.status == 'completed_via_event') {
      items.add(
        _TimelineItem(
          title: 'Решено через событие',
          subtitle: 'Проблема закрыта через групповую уборку',
          isCompleted: true,
          color: Colors.deepPurple,
        ),
      );
    }

    if (item.status == 'forwarded_to_service') {
      items.add(
        _TimelineItem(
          title: 'Передано в службу',
          subtitle: 'Заявка направлена в служебный маршрут',
          isCompleted: true,
          color: Colors.blue,
        ),
      );
    }

    if (item.status == 'closed') {
      items.add(
        _TimelineItem(
          title: 'Закрыто',
          subtitle: 'Заявка полностью завершена',
          isCompleted: true,
          color: Colors.grey,
        ),
      );
    }

    return items;
  }

  String buildNextStepText(PointRequest item) {
    if (item.status == 'created' && item.preferredSolution == 'self') {
      return 'Следующий шаг: начните работу по заявке, когда будете готовы приступить к уборке.';
    }

    if (item.status == 'self_cleanup_in_progress' &&
        item.preferredSolution == 'self') {
      return 'Следующий шаг: завершите уборку, добавьте фото после и отправьте заявку на проверку.';
    }

    if (item.status == 'submitted_for_review') {
      return 'Следующий шаг: ожидайте решение администратора. После проверки вы увидите одобрение или отказ.';
    }

    if (item.status == 'approved') {
      return 'Следующий шаг: заявка завершена успешно. Проверьте уведомления и начисленные баллы.';
    }

    if (item.status == 'rejected') {
      return 'Следующий шаг: ознакомьтесь с причиной отказа. При необходимости можно создать новую заявку и отправить корректный результат.';
    }

    if (item.status == 'revision_needed') {
      return 'Следующий шаг: исправьте результат и отправьте заявку повторно, если это потребуется.';
    }

    if (item.status == 'planned_as_event') {
      return 'Следующий шаг: администратор создал событие по вашей заявке. Дальше работа продолжится в формате субботника.';
    }

    if (item.status == 'completed_via_event') {
      return 'Следующий шаг: проблема решена через групповое событие.';
    }

    if (item.status == 'forwarded_to_service') {
      return 'Следующий шаг: ожидайте обработки заявки соответствующей службой.';
    }

    if (item.status == 'closed') {
      return 'Следующий шаг: дополнительных действий по этой заявке не требуется.';
    }

    return 'Следующий шаг будет доступен после обновления статуса заявки.';
  }

  String buildStatusHelpText(PointRequest item) {
    if (item.status == 'created') {
      return 'Заявка сохранена, но ещё не выполняется.';
    }
    if (item.status == 'self_cleanup_in_progress') {
      return 'Вы взяли заявку в работу и можете завершить уборку.';
    }
    if (item.status == 'submitted_for_review') {
      return 'Результат уже отправлен. Теперь решение принимает администратор.';
    }
    if (item.status == 'approved') {
      return 'Администратор подтвердил результат уборки.';
    }
    if (item.status == 'rejected') {
      return 'Администратор отклонил результат и указал причину.';
    }
    if (item.status == 'planned_as_event') {
      return 'Проблема будет решаться через событие или субботник.';
    }
    if (item.status == 'forwarded_to_service') {
      return 'Проблема передана в служебный маршрут, самостоятельная уборка не требуется.';
    }
    return 'Статус заявки обновлён.';
  }

  Future<void> startWork() async {
    if (request == null) return;

    setState(() {
      isActionLoading = true;
    });

    final db = await DatabaseHelper.instance.database;
    await db.update(
      'point_requests',
      {
        'status': 'self_cleanup_in_progress',
      },
      where: 'id = ?',
      whereArgs: [request!.id],
    );

    if (!mounted) return;
    await loadRequest();

    setState(() {
      isActionLoading = false;
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Заявка переведена в работу')),
    );
  }

  Future<void> cancelWork() async {
    if (request == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Отменить работу?'),
          content: const Text(
            'Заявка вернётся в раздел созданных, и вы сможете начать работу позже.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Нет'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Да'),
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
      'point_requests',
      {
        'status': 'created',
      },
      where: 'id = ?',
      whereArgs: [request!.id],
    );

    if (!mounted) return;
    await loadRequest();

    setState(() {
      isActionLoading = false;
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Заявка возвращена в созданные')),
    );
  }

  Future<void> completeAndSendForReview() async {
    if (request == null) return;

    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);

    if (picked == null) return;

    setState(() {
      isActionLoading = true;
    });

    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();

    await db.update(
      'point_requests',
      {
        'after_photo_path': picked.path,
        'submitted_for_review_at': now,
        'status': 'submitted_for_review',
      },
      where: 'id = ?',
      whereArgs: [request!.id],
    );

    if (!mounted) return;
    await loadRequest();

    setState(() {
      isActionLoading = false;
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Фото после добавлено. Заявка отправлена на проверку'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (request == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Заявка')),
        body: const Center(
          child: Text('Заявка не найдена'),
        ),
      );
    }

    final item = request!;
    final statusColor = getStatusColor(item.status);
    final timelineItems = buildTimelineItems(item);

    final bool canStartWork =
        item.status == 'created' && item.preferredSolution == 'self';

    final bool canCancelWork =
        item.status == 'self_cleanup_in_progress' &&
            item.preferredSolution == 'self';

    final bool canCompleteWork =
        item.status == 'self_cleanup_in_progress' &&
            item.preferredSolution == 'self';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Заявка'),
      ),
      body: isActionLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.type,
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
                      Chip(
                        label: Text(getStatusLabel(item.status)),
                        avatar: Icon(
                          Icons.circle,
                          size: 12,
                          color: statusColor,
                        ),
                      ),
                      Chip(label: Text(getSolutionLabel(item.preferredSolution))),
                      Chip(label: Text(getSeverityLabel(item.severity))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    buildStatusHelpText(item),
                    style: const TextStyle(
                      height: 1.35,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ),
          buildInfoBlock(
            'Что делать дальше',
            Container(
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
                      buildNextStepText(item),
                      style: const TextStyle(height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
          buildInfoBlock(
            'Этапы заявки',
            Column(
              children: timelineItems
                  .asMap()
                  .entries
                  .map(
                    (entry) => _TimelineTile(
                  item: entry.value,
                  isLast: entry.key == timelineItems.length - 1,
                ),
              )
                  .toList(),
            ),
          ),
          buildInfoBlock(
            'Описание',
            Text(
              item.description,
              style: const TextStyle(fontSize: 15, height: 1.4),
            ),
          ),
          buildInfoBlock(
            'Дата создания',
            Text(formatDate(item.createdAt)),
          ),
          buildInfoBlock(
            'Координаты',
            Text(
              '${item.latitude.toStringAsFixed(5)}, ${item.longitude.toStringAsFixed(5)}',
            ),
          ),
          buildInfoBlock(
            'Фото до',
            buildPhoto(item.beforePhotoPath ?? item.photoPath),
          ),
          if (item.afterPhotoPath != null &&
              item.afterPhotoPath!.trim().isNotEmpty)
            buildInfoBlock(
              'Фото после',
              buildPhoto(item.afterPhotoPath),
            ),
          if (item.adminComment != null &&
              item.adminComment!.trim().isNotEmpty)
            buildInfoBlock(
              item.status == 'rejected' || item.status == 'revision_needed'
                  ? 'Причина отказа / комментарий'
                  : 'Комментарий администратора',
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (item.status == 'rejected' ||
                      item.status == 'revision_needed')
                      ? Colors.red.withValues(alpha: 0.08)
                      : Colors.blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  item.adminComment!,
                  style: const TextStyle(fontSize: 15, height: 1.4),
                ),
              ),
            ),
          if (canStartWork || canCancelWork || canCompleteWork)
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
                    if (canStartWork)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: startWork,
                          icon: const Icon(Icons.play_arrow_outlined),
                          label: const Text('Начать работу'),
                        ),
                      ),
                    if (canCancelWork) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: cancelWork,
                          icon: const Icon(Icons.pause_circle_outline),
                          label: const Text('Отменить работу'),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (canCompleteWork)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: completeAndSendForReview,
                          icon: const Icon(Icons.check_circle_outline),
                          label: const Text(
                            'Завершить работу и отправить на проверку',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TimelineItem {
  final String title;
  final String subtitle;
  final bool isCompleted;
  final Color color;

  _TimelineItem({
    required this.title,
    required this.subtitle,
    required this.isCompleted,
    required this.color,
  });
}

class _TimelineTile extends StatelessWidget {
  final _TimelineItem item;
  final bool isLast;

  const _TimelineTile({
    required this.item,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: item.color,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  size: 12,
                  color: Colors.white,
                ),
              ),
              if (!isLast)
                Container(
                  width: 2,
                  height: 42,
                  color: item.color.withValues(alpha: 0.35),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.subtitle,
                    style: const TextStyle(
                      color: Colors.black54,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}