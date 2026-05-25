import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/event.dart';
import '../../models/point_request.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../services/database_helper.dart';

class CreateEventPage extends StatefulWidget {
  final String? requestId;
  final String? eventId;

  const CreateEventPage({
    super.key,
    this.requestId,
    this.eventId,
  });

  @override
  State<CreateEventPage> createState() => _CreateEventPageState();
}

class _CreateEventPageState extends State<CreateEventPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _maxParticipantsController =
  TextEditingController(text: '15');
  final TextEditingController _rewardPointsController =
  TextEditingController(text: '25');
  final TextEditingController _leaderRewardPointsController =
  TextEditingController(text: '40');
  final TextEditingController _durationController =
  TextEditingController(text: '120');

  bool isLoading = true;
  bool isSaving = false;

  PointRequest? sourceRequest;
  List<User> users = [];

  String eventType = 'subbotnik';
  String eventStatus = 'recruiting';
  User? selectedLeader;
  DateTime? selectedDateTime;

  bool get isEditMode => widget.eventId != null;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _maxParticipantsController.dispose();
    _rewardPointsController.dispose();
    _leaderRewardPointsController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> loadData() async {
    setState(() {
      isLoading = true;
    });

    final db = await DatabaseHelper.instance.database;

    final userRows = await db.query(
      'users',
      where: 'role != ?',
      whereArgs: ['admin'],
      orderBy: 'name ASC',
    );

    users = userRows.map(User.fromMap).toList();

    if (widget.requestId != null) {
      final requestRows = await db.query(
        'point_requests',
        where: 'id = ?',
        whereArgs: [widget.requestId],
        limit: 1,
      );
      if (requestRows.isNotEmpty) {
        sourceRequest = PointRequest.fromMap(requestRows.first);
        _titleController.text = 'Субботник: ${sourceRequest!.type}';
        _descriptionController.text = sourceRequest!.description;
      }
    }

    if (widget.eventId != null) {
      final eventRows = await db.query(
        'events',
        where: 'id = ?',
        whereArgs: [widget.eventId],
        limit: 1,
      );

      if (eventRows.isNotEmpty) {
        final event = Event.fromMap(eventRows.first);

        _titleController.text = event.title;
        _descriptionController.text = event.description;
        _maxParticipantsController.text = event.maxParticipants.toString();
        _rewardPointsController.text = event.rewardPoints.toString();
        _leaderRewardPointsController.text =
            event.leaderRewardPoints.toString();
        _durationController.text = event.durationMinutes.toString();
        eventType = event.eventType;
        eventStatus = event.status;
        selectedDateTime = DateTime.tryParse(event.eventDate);

        if (event.leaderUserId != null) {
          for (final user in users) {
            if (user.id == event.leaderUserId) {
              selectedLeader = user;
              break;
            }
          }
        }
      }
    }

    selectedDateTime ??= DateTime.now().add(const Duration(days: 3));

    if (!mounted) return;
    setState(() {
      isLoading = false;
    });
  }

  Future<void> pickDateTime() async {
    final now = DateTime.now();
    final initial = selectedDateTime ?? now.add(const Duration(days: 1));

    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      initialDate: initial,
    );

    if (date == null) return;

    if (!mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );

    if (time == null) return;

    setState(() {
      selectedDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  String formatDateTime(DateTime? dt) {
    if (dt == null) return 'Не выбрано';
    return '${dt.day.toString().padLeft(2, '0')}.'
        '${dt.month.toString().padLeft(2, '0')}.'
        '${dt.year} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  Future<void> saveEvent() async {
    if (!_formKey.currentState!.validate()) return;
    if (selectedDateTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Выберите дату и время')),
      );
      return;
    }

    final user = await AuthService.getCurrentUser();
    if (user == null) return;

    setState(() {
      isSaving = true;
    });

    final db = await DatabaseHelper.instance.database;

    final eventData = {
      'point_id': sourceRequest?.id ?? 'manual',
      'title': _titleController.text.trim(),
      'description': _descriptionController.text.trim(),
      'event_type': eventType,
      'created_by': user.id,
      'event_date': selectedDateTime!.toIso8601String(),
      'status': eventStatus,
      'access_type': 'public',
      'organization_required': 1,
      'max_participants': int.parse(_maxParticipantsController.text.trim()),
      'reward_points': int.parse(_rewardPointsController.text.trim()),
      'leader_reward_points':
      int.parse(_leaderRewardPointsController.text.trim()),
      'leader_user_id': selectedLeader?.id,
      'duration_minutes': int.parse(_durationController.text.trim()),
    };

    if (isEditMode) {
      await db.update(
        'events',
        eventData,
        where: 'id = ?',
        whereArgs: [widget.eventId],
      );
    } else {
      final eventId = 'event_${DateTime.now().millisecondsSinceEpoch}';
      await db.insert('events', {
        'id': eventId,
        ...eventData,
      });

      if (sourceRequest != null) {
        await db.update(
          'point_requests',
          {
            'status': 'planned_as_event',
            'event_id': eventId,
            'admin_comment': 'По заявке создано событие',
          },
          where: 'id = ?',
          whereArgs: [sourceRequest!.id],
        );
      }
    }

    if (!mounted) return;
    setState(() {
      isSaving = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isEditMode ? 'Событие обновлено' : 'Событие создано'),
      ),
    );

    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final statusItems = const [
      DropdownMenuItem(value: 'recruiting', child: Text('Набор открыт')),
      DropdownMenuItem(value: 'full', child: Text('Мест нет')),
      DropdownMenuItem(value: 'in_progress', child: Text('В процессе')),
      DropdownMenuItem(
        value: 'awaiting_closure',
        child: Text('Ждёт закрытия'),
      ),
      DropdownMenuItem(value: 'completed', child: Text('Завершено')),
      DropdownMenuItem(value: 'cancelled', child: Text('Отменено')),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditMode ? 'Редактирование события' : 'Создать событие'),
      ),
      body: isLoading || isSaving
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              if (sourceRequest != null)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.assignment_outlined),
                    title: const Text('Источник события'),
                    subtitle: Text(
                      '${sourceRequest!.type}\n${sourceRequest!.description}',
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Название события',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                value == null || value.trim().isEmpty
                    ? 'Введите название'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Описание',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                value == null || value.trim().isEmpty
                    ? 'Введите описание'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: eventType,
                decoration: const InputDecoration(
                  labelText: 'Тип события',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'subbotnik',
                    child: Text('Субботник'),
                  ),
                  DropdownMenuItem(
                    value: 'meeting',
                    child: Text('Встреча'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      eventType = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: eventStatus,
                decoration: const InputDecoration(
                  labelText: 'Статус',
                  border: OutlineInputBorder(),
                ),
                items: statusItems,
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      eventStatus = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: pickDateTime,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Дата и время',
                    border: OutlineInputBorder(),
                  ),
                  child: Text(formatDateTime(selectedDateTime)),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _maxParticipantsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Максимум участников',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                value == null || int.tryParse(value) == null
                    ? 'Введите число'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _rewardPointsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Баллы участнику',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                value == null || int.tryParse(value) == null
                    ? 'Введите число'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _leaderRewardPointsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Баллы лидеру',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                value == null || int.tryParse(value) == null
                    ? 'Введите число'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _durationController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Длительность (минуты)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                value == null || int.tryParse(value) == null
                    ? 'Введите число'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<User?>(
                initialValue: selectedLeader,
                decoration: const InputDecoration(
                  labelText: 'Лидер группы',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<User?>(
                    value: null,
                    child: Text('Без лидера'),
                  ),
                  ...users.map(
                        (user) => DropdownMenuItem<User?>(
                      value: user,
                      child: Text(user.name),
                    ),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    selectedLeader = value;
                  });
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: saveEvent,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(
                    isEditMode ? 'Сохранить изменения' : 'Создать событие',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}