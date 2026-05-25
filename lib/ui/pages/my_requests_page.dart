import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/point_request.dart';
import '../../services/auth_service.dart';
import '../../services/database_helper.dart';
import 'create_page.dart';
import 'request_details_page.dart';

class MyRequestsPage extends StatefulWidget {
  final String initialFilter;

  const MyRequestsPage({
    super.key,
    this.initialFilter = 'needs_action',
  });

  @override
  State<MyRequestsPage> createState() => _MyRequestsPageState();
}

class _MyRequestsPageState extends State<MyRequestsPage> {
  bool isLoading = true;
  late String selectedFilter;
  List<PointRequest> requests = [];

  final List<_FilterItem> filters = const [
    _FilterItem(value: 'needs_action', label: 'Требуют действий'),
    _FilterItem(value: 'waiting_admin', label: 'Ждут администратора'),
    _FilterItem(value: 'completed', label: 'Завершённые'),
    _FilterItem(value: 'rejected', label: 'Отказано'),
    _FilterItem(value: 'events', label: 'События'),
    _FilterItem(value: 'services', label: 'Для служб'),
    _FilterItem(value: 'all', label: 'Все'),
  ];

  @override
  void initState() {
    super.initState();
    selectedFilter = widget.initialFilter;
    loadRequests();
  }

  Future<void> loadRequests() async {
    setState(() {
      isLoading = true;
    });

    final currentUser = await AuthService.getCurrentUser();
    if (currentUser == null) {
      if (!mounted) return;
      setState(() {
        requests = [];
        isLoading = false;
      });
      return;
    }

    final Database db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'point_requests',
      where: 'user_id = ?',
      whereArgs: [currentUser.id],
      orderBy: 'created_at DESC',
    );

    if (!mounted) return;
    setState(() {
      requests = result.map(PointRequest.fromMap).toList();
      isLoading = false;
    });
  }

  List<PointRequest> get filteredRequests {
    switch (selectedFilter) {
      case 'needs_action':
        return requests.where((item) {
          return item.status == 'created' ||
              item.status == 'self_cleanup_in_progress' ||
              item.status == 'revision_needed';
        }).toList();

      case 'waiting_admin':
        return requests.where((item) {
          return item.status == 'submitted_for_review';
        }).toList();

      case 'completed':
        return requests.where((item) {
          return item.status == 'approved' ||
              item.status == 'completed_via_event' ||
              item.status == 'closed';
        }).toList();

      case 'rejected':
        return requests.where((item) {
          return item.status == 'rejected' || item.status == 'revision_needed';
        }).toList();

      case 'events':
        return requests.where((item) {
          return item.status == 'planned_as_event' ||
              item.status == 'completed_via_event';
        }).toList();

      case 'services':
        return requests.where((item) {
          return item.status == 'forwarded_to_service' ||
              item.preferredSolution == 'service';
        }).toList();

      case 'all':
      default:
        return requests;
    }
  }

  int get needsActionCount => requests.where((item) {
    return item.status == 'created' ||
        item.status == 'self_cleanup_in_progress' ||
        item.status == 'revision_needed';
  }).length;

  int get waitingAdminCount => requests
      .where((item) => item.status == 'submitted_for_review')
      .length;

  int get completedCount => requests.where((item) {
    return item.status == 'approved' ||
        item.status == 'completed_via_event' ||
        item.status == 'closed';
  }).length;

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
      case 'revision_needed':
        return 'Нужна доработка';
      case 'rejected':
        return 'Отказано';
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
      case 'revision_needed':
        return Colors.amber.shade800;
      case 'rejected':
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

  String formatCreatedAt(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      final day = dt.day.toString().padLeft(2, '0');
      final month = dt.month.toString().padLeft(2, '0');
      final year = dt.year.toString();
      final hour = dt.hour.toString().padLeft(2, '0');
      final minute = dt.minute.toString().padLeft(2, '0');
      return '$day.$month.$year $hour:$minute';
    } catch (_) {
      return iso;
    }
  }

  String buildNextHint(PointRequest item) {
    if (item.status == 'created' && item.preferredSolution == 'self') {
      return 'Ожидает ваших действий: можно начать работу.';
    }
    if (item.status == 'self_cleanup_in_progress') {
      return 'Ожидает ваших действий: завершите уборку и отправьте на проверку.';
    }
    if (item.status == 'submitted_for_review') {
      return 'Ожидает администратора: решение ещё не принято.';
    }
    if (item.status == 'approved') {
      return 'Решение принято: заявка успешно одобрена.';
    }
    if (item.status == 'rejected') {
      return 'Решение принято: заявка отклонена, проверьте причину.';
    }
    if (item.status == 'revision_needed') {
      return 'Ожидает ваших действий: нужно исправить результат.';
    }
    if (item.status == 'planned_as_event') {
      return 'По этой заявке создано событие.';
    }
    if (item.status == 'completed_via_event') {
      return 'Проблема решена через групповое событие.';
    }
    if (item.status == 'forwarded_to_service') {
      return 'Заявка передана в служебный маршрут.';
    }
    if (item.status == 'closed') {
      return 'Заявка полностью завершена.';
    }
    return 'Статус обновлён.';
  }

  Color buildHintColor(PointRequest item) {
    if (item.status == 'created' ||
        item.status == 'self_cleanup_in_progress' ||
        item.status == 'revision_needed') {
      return Colors.orange;
    }
    if (item.status == 'submitted_for_review') {
      return Colors.indigo;
    }
    if (item.status == 'approved') {
      return Colors.green;
    }
    if (item.status == 'rejected') {
      return Colors.red;
    }
    if (item.status == 'planned_as_event' ||
        item.status == 'completed_via_event') {
      return Colors.deepPurple;
    }
    if (item.status == 'forwarded_to_service') {
      return Colors.blue;
    }
    return Colors.grey;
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

  Future<void> openCreatePage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CreatePage(),
      ),
    );
    await loadRequests();
  }

  Future<void> openDetails(String requestId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RequestDetailsPage(requestId: requestId),
      ),
    );
    await loadRequests();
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
          title: 'Требуют действий',
          value: '$needsActionCount',
          icon: Icons.play_arrow_outlined,
        ),
        _SummaryCard(
          title: 'На проверке',
          value: '$waitingAdminCount',
          icon: Icons.fact_check_outlined,
        ),
        _SummaryCard(
          title: 'Завершены',
          value: '$completedCount',
          icon: Icons.verified_outlined,
        ),
      ],
    );
  }

  String emptyTextByFilter() {
    switch (selectedFilter) {
      case 'needs_action':
        return 'Сейчас нет заявок, где нужны ваши действия.';
      case 'waiting_admin':
        return 'Сейчас нет заявок, ожидающих решение администратора.';
      case 'completed':
        return 'Завершённых заявок пока нет.';
      case 'rejected':
        return 'Отклонённых заявок пока нет.';
      case 'events':
        return 'По вашим заявкам пока не создавались события.';
      case 'services':
        return 'Заявок для служб пока нет.';
      case 'all':
      default:
        return 'Заявок пока нет.';
    }
  }

  Widget buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.inbox_outlined, size: 64, color: Colors.grey),
            const SizedBox(height: 14),
            const Text(
              'Ничего не найдено',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              emptyTextByFilter(),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: openCreatePage,
              icon: const Icon(Icons.add),
              label: const Text('Создать заявку'),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildRequestCard(PointRequest request) {
    final statusColor = getStatusColor(request.status);
    final hintColor = buildHintColor(request);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => openDetails(request.id),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildPhoto(request.beforePhotoPath ?? request.photoPath),
              const SizedBox(width: 12),
              Expanded(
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
                    const SizedBox(height: 6),
                    Text(
                      request.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(height: 1.35),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _MiniBadge(
                          label: getStatusLabel(request.status),
                          color: statusColor,
                        ),
                        _MiniBadge(
                          label: getSolutionLabel(request.preferredSolution),
                          color: Colors.teal,
                        ),
                        _MiniBadge(
                          label: getSeverityLabel(request.severity),
                          color: Colors.deepOrange,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: hintColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 18,
                            color: hintColor,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              buildNextHint(request),
                              style: TextStyle(
                                fontSize: 13.5,
                                color: hintColor,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      formatCreatedAt(request.createdAt),
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black54,
                      ),
                    ),
                    if (request.adminComment != null &&
                        request.adminComment!.trim().isNotEmpty &&
                        (request.status == 'rejected' ||
                            request.status == 'revision_needed')) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Причина: ${request.adminComment!}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.red,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = filteredRequests;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Мои заявки'),
        actions: [
          IconButton(
            onPressed: openCreatePage,
            icon: const Icon(Icons.add),
          ),
          IconButton(
            onPressed: loadRequests,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: openCreatePage,
        icon: const Icon(Icons.add),
        label: const Text('Создать'),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: loadRequests,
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
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.58,
                child: buildEmptyState(),
              )
            else
              ...visibleItems.map(buildRequestCard),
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