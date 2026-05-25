import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/user_notification.dart';
import '../../services/auth_service.dart';
import '../../services/database_helper.dart';
import 'my_requests_page.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool isLoading = true;
  List<UserNotification> items = [];

  @override
  void initState() {
    super.initState();
    loadNotifications();
  }

  Future<void> markAllAsRead() async {
    final user = await AuthService.getCurrentUser();
    if (user == null) return;

    final db = await DatabaseHelper.instance.database;
    await db.update(
      'user_notifications',
      {'is_read': 1},
      where: 'user_id = ? AND is_read = ?',
      whereArgs: [user.id, 0],
    );
  }

  Future<void> loadNotifications() async {
    setState(() {
      isLoading = true;
    });

    final user = await AuthService.getCurrentUser();
    if (user == null) {
      if (!mounted) return;
      setState(() {
        items = [];
        isLoading = false;
      });
      return;
    }

    final db = await DatabaseHelper.instance.database;
    final result = await db.query(
      'user_notifications',
      where: 'user_id = ?',
      whereArgs: [user.id],
      orderBy: 'created_at DESC',
    );

    await markAllAsRead();

    if (!mounted) return;
    setState(() {
      items = result.map(UserNotification.fromMap).toList();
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

  Color typeColor(String type) {
    switch (type) {
      case 'request_approved':
        return Colors.green;
      case 'request_rejected':
        return Colors.red;
      case 'event_completed':
        return Colors.blue;
      case 'event_rejected':
        return Colors.orange;
      default:
        return Colors.teal;
    }
  }

  IconData typeIcon(String type) {
    switch (type) {
      case 'request_approved':
        return Icons.verified_outlined;
      case 'request_rejected':
        return Icons.cancel_outlined;
      case 'event_completed':
        return Icons.flag_circle_outlined;
      case 'event_rejected':
        return Icons.report_problem_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  Future<void> openRelated(UserNotification item) async {
    if (item.type == 'request_approved' || item.type == 'request_rejected') {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MyRequestsPage(
            initialFilter:
            item.type == 'request_approved' ? 'approved' : 'rejected',
          ),
        ),
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MyRequestsPage(),
      ),
    );
  }

  Widget buildNotificationCard(UserNotification item) {
    final color = typeColor(item.type);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => openRelated(item),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(typeIcon(item.type), color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.body,
                      style: const TextStyle(height: 1.35),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      formatDate(item.createdAt),
                      style: const TextStyle(
                        fontSize: 12.5,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Уведомления'),
        actions: [
          IconButton(
            onPressed: loadNotifications,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? const Center(
        child: Text('Уведомлений пока нет'),
      )
          : RefreshIndicator(
        onRefresh: loadNotifications,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          itemBuilder: (context, index) {
            return buildNotificationCard(items[index]);
          },
        ),
      ),
    );
  }
}