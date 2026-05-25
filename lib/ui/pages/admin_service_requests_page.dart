import 'dart:io';

import 'package:flutter/material.dart';

import '../../models/point_request.dart';
import '../../services/database_helper.dart';

class AdminServiceRequestsPage extends StatefulWidget {
  const AdminServiceRequestsPage({super.key});

  @override
  State<AdminServiceRequestsPage> createState() =>
      _AdminServiceRequestsPageState();
}

class _AdminServiceRequestsPageState extends State<AdminServiceRequestsPage> {
  bool isLoading = true;
  String selectedFilter = 'queued';
  List<PointRequest> items = [];

  final List<_FilterItem> filters = const [
    _FilterItem(value: 'queued', label: 'В очереди'),
    _FilterItem(value: 'sent', label: 'Передано'),
    _FilterItem(value: 'in_progress', label: 'В работе'),
    _FilterItem(value: 'resolved', label: 'Решено'),
    _FilterItem(value: 'all', label: 'Все'),
  ];

  @override
  void initState() {
    super.initState();
    loadItems();
  }

  Future<void> loadItems() async {
    setState(() {
      isLoading = true;
    });

    final db = await DatabaseHelper.instance.database;
    final result = await db.query(
      'point_requests',
      where: "preferred_solution = ? OR status = ?",
      whereArgs: ['service', 'forwarded_to_service'],
      orderBy: 'created_at DESC',
    );

    if (!mounted) return;
    setState(() {
      items = result.map(PointRequest.fromMap).toList();
      isLoading = false;
    });
  }

  List<PointRequest> get filteredItems {
    if (selectedFilter == 'all') return items;

    return items.where((item) {
      final status = item.serviceStatus == 'none' ? 'queued' : item.serviceStatus;
      return status == selectedFilter;
    }).toList();
  }

  int get queuedCount => items.where((item) {
    final status = item.serviceStatus == 'none' ? 'queued' : item.serviceStatus;
    return status == 'queued';
  }).length;

  int get sentCount => items.where((item) => item.serviceStatus == 'sent').length;

  int get inProgressCount =>
      items.where((item) => item.serviceStatus == 'in_progress').length;

  int get resolvedCount =>
      items.where((item) => item.serviceStatus == 'resolved').length;

  String formatSeverity(String value) {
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

  String formatServiceStatus(String value) {
    switch (value) {
      case 'queued':
      case 'none':
        return 'В очереди';
      case 'sent':
        return 'Передано';
      case 'in_progress':
        return 'В работе';
      case 'resolved':
        return 'Решено';
      default:
        return value;
    }
  }

  Color serviceStatusColor(String value) {
    switch (value) {
      case 'queued':
      case 'none':
        return Colors.blueGrey;
      case 'sent':
        return Colors.blue;
      case 'in_progress':
        return Colors.orange;
      case 'resolved':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String formatDepartment(String value) {
    switch (value) {
      case 'eco_service':
        return 'Эко-служба';
      case 'water_service':
        return 'Водная служба';
      case 'emergency':
        return 'Экстренная служба';
      case 'community_team':
        return 'Гражданская команда';
      default:
        return 'Не назначено';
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

  String buildHint(PointRequest item) {
    final status = item.serviceStatus == 'none' ? 'queued' : item.serviceStatus;

    switch (status) {
      case 'queued':
        return 'Следующий шаг: назначьте ответственную службу и определите, куда передать заявку.';
      case 'sent':
        return 'Следующий шаг: проверьте, принята ли заявка в работу исполнителем.';
      case 'in_progress':
        return 'Следующий шаг: дождитесь результата работ или переведите заявку в решённые.';
      case 'resolved':
        return 'Заявка уже решена. Здесь можно только просмотреть итоговую информацию.';
      default:
        return 'Статус обработки обновлён.';
    }
  }

  Future<void> editServiceRequest(PointRequest item) async {
    String selectedDepartment =
    item.assignedDepartment == 'none' ? 'eco_service' : item.assignedDepartment;
    String selectedStatus =
    item.serviceStatus == 'none' ? 'queued' : item.serviceStatus;
    final commentController =
    TextEditingController(text: item.adminComment ?? '');

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Обработка заявки для служб'),
          content: SingleChildScrollView(
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedDepartment,
                  decoration: const InputDecoration(
                    labelText: 'Назначение',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'eco_service',
                      child: Text('Эко-служба'),
                    ),
                    DropdownMenuItem(
                      value: 'water_service',
                      child: Text('Водная служба'),
                    ),
                    DropdownMenuItem(
                      value: 'emergency',
                      child: Text('Экстренная служба'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      selectedDepartment = value;
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedStatus,
                  decoration: const InputDecoration(
                    labelText: 'Статус',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'queued',
                      child: Text('В очереди'),
                    ),
                    DropdownMenuItem(
                      value: 'sent',
                      child: Text('Передано'),
                    ),
                    DropdownMenuItem(
                      value: 'in_progress',
                      child: Text('В работе'),
                    ),
                    DropdownMenuItem(
                      value: 'resolved',
                      child: Text('Решено'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      selectedStatus = value;
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: commentController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Комментарий',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Сохранить'),
            ),
          ],
        );
      },
    );

    if (shouldSave != true) return;

    final db = await DatabaseHelper.instance.database;
    await db.update(
      'point_requests',
      {
        'status': selectedStatus == 'resolved'
            ? 'closed'
            : 'forwarded_to_service',
        'assigned_department': selectedDepartment,
        'service_status': selectedStatus,
        'admin_comment': commentController.text.trim(),
      },
      where: 'id = ?',
      whereArgs: [item.id],
    );

    await loadItems();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Заявка обновлена')),
    );
  }

  Widget buildPhoto(String? path) {
    if (path == null || path.trim().isEmpty) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text('Фото отсутствует'),
      );
    }

    final file = File(path);
    if (!file.existsSync()) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text('Не удалось открыть фото'),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.file(
        file,
        height: 180,
        width: double.infinity,
        fit: BoxFit.cover,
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

  Widget buildSummaryRow() {
    return Row(
      children: [
        _SummaryCard(
          title: 'В очереди',
          value: '$queuedCount',
          icon: Icons.schedule_outlined,
        ),
        _SummaryCard(
          title: 'Передано',
          value: '$sentCount',
          icon: Icons.send_outlined,
        ),
        _SummaryCard(
          title: 'В работе',
          value: '$inProgressCount',
          icon: Icons.build_outlined,
        ),
      ],
    );
  }

  Widget buildEmptyState() {
    String text;
    switch (selectedFilter) {
      case 'queued':
        text = 'Сейчас нет заявок в очереди.';
        break;
      case 'sent':
        text = 'Сейчас нет заявок в статусе “Передано”.';
        break;
      case 'in_progress':
        text = 'Сейчас нет заявок в работе у служб.';
        break;
      case 'resolved':
        text = 'Решённых заявок пока нет.';
        break;
      default:
        text = 'Служебных заявок пока нет.';
    }

    return SizedBox(
      height: 320,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.support_agent_outlined,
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

  Widget buildCard(PointRequest item) {
    final sevColor = severityColor(item.severity);
    final status = item.serviceStatus == 'none' ? 'queued' : item.serviceStatus;
    final statusColor = serviceStatusColor(status);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.type,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(item.description),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MiniBadge(
                  label: formatSeverity(item.severity),
                  color: sevColor,
                ),
                _MiniBadge(
                  label: formatDepartment(item.assignedDepartment),
                  color: Colors.blue,
                ),
                _MiniBadge(
                  label: formatServiceStatus(status),
                  color: statusColor,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: statusColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      buildHint(item),
                      style: TextStyle(
                        fontSize: 13.5,
                        color: statusColor,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text('Создано: ${formatDate(item.createdAt)}'),
            const SizedBox(height: 12),
            buildPhoto(item.beforePhotoPath ?? item.photoPath),
            if (item.adminComment != null &&
                item.adminComment!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Комментарий: ${item.adminComment!}',
                  style: const TextStyle(
                    color: Colors.black87,
                    height: 1.35,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => editServiceRequest(item),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Обновить обработку'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = filteredItems;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Заявки для служб'),
        actions: [
          IconButton(
            onPressed: loadItems,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: loadItems,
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