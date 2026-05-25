import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite/sqflite.dart';

import '../../services/auth_service.dart';
import '../../services/database_helper.dart';
import 'my_requests_page.dart';
import 'pick_location_page.dart';
import 'request_details_page.dart';
import 'status_guide_page.dart';

class CreatePage extends StatefulWidget {
  const CreatePage({super.key});

  @override
  State<CreatePage> createState() => _CreatePageState();
}

class _CreatePageState extends State<CreatePage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _descriptionController = TextEditingController();

  final List<String> types = [
    'Мусор',
    'Свалка',
    'Дым',
    'Загрязнение воды',
    'Другое',
  ];

  final List<_SeverityOption> severityOptions = const [
    _SeverityOption(
      value: 'small',
      title: 'Небольшое загрязнение',
      subtitle: 'Один человек, немного мусора, можно убрать быстро',
    ),
    _SeverityOption(
      value: 'medium',
      title: 'Среднее загрязнение',
      subtitle: 'Понадобится больше времени или несколько мешков мусора',
    ),
    _SeverityOption(
      value: 'large',
      title: 'Большое загрязнение',
      subtitle: 'Скорее всего лучше организовать групповую уборку',
    ),
    _SeverityOption(
      value: 'critical',
      title: 'Опасный случай',
      subtitle:
      'Может требоваться вмешательство служб, самостоятельно убирать рискованно',
    ),
  ];

  final List<_SolutionOption> solutionOptions = const [
    _SolutionOption(
      value: 'self',
      title: 'Я уберу сам',
      subtitle: 'После создания можно сразу взять заявку в работу',
      icon: Icons.cleaning_services_outlined,
    ),
    _SolutionOption(
      value: 'group',
      title: 'Нужна помощь группы',
      subtitle: 'Администратор сможет создать субботник и открыть набор',
      icon: Icons.groups_outlined,
    ),
    _SolutionOption(
      value: 'service',
      title: 'Нужны службы',
      subtitle: 'Случай требует официального реагирования',
      icon: Icons.support_agent_outlined,
    ),
  ];

  String selectedType = 'Мусор';
  String selectedSeverity = 'small';
  String selectedPreferredSolution = 'self';

  File? selectedImage;
  LatLng? selectedLocation;

  bool isSaving = false;

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);

    if (picked == null) return;

    setState(() {
      selectedImage = File(picked.path);
    });
  }

  Future<void> openMapPicker() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PickLocationPage()),
    );

    if (result != null && result is LatLng) {
      setState(() {
        selectedLocation = result;
      });
    }
  }

  bool get isUrgent =>
      selectedSeverity == 'large' || selectedSeverity == 'critical';

  bool get requiresOfficialResponse =>
      selectedPreferredSolution == 'service' ||
          selectedSeverity == 'critical';

  String getTaskScope() {
    switch (selectedPreferredSolution) {
      case 'group':
        return 'group';
      case 'service':
        return 'service';
      default:
        return 'individual';
    }
  }

  String getParticipationMode() {
    switch (selectedPreferredSolution) {
      case 'group':
        return 'community';
      case 'service':
        return 'service_only';
      default:
        return 'solo';
    }
  }

  String getHazardLevel() {
    switch (selectedSeverity) {
      case 'critical':
        return 'high';
      case 'large':
        return 'medium';
      default:
        return 'low';
    }
  }

  String getPriority() {
    switch (selectedSeverity) {
      case 'critical':
        return 'critical';
      case 'large':
        return 'high';
      case 'medium':
        return 'medium';
      default:
        return 'low';
    }
  }

  String getAssignedDepartment() {
    if (selectedPreferredSolution != 'service') {
      return 'none';
    }

    switch (selectedType) {
      case 'Загрязнение воды':
        return 'water_service';
      case 'Дым':
        return 'emergency';
      default:
        return 'eco_service';
    }
  }

  Future<void> saveRequest() async {
    if (!_formKey.currentState!.validate()) return;

    if (selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Добавьте фото загрязнения')),
      );
      return;
    }

    if (selectedLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сначала отметьте место на карте')),
      );
      return;
    }

    final currentUser = await AuthService.getCurrentUser();
    if (currentUser == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Пользователь не найден')),
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    final Database db = await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();
    final requestId = 'request_${DateTime.now().millisecondsSinceEpoch}';

    await db.insert('point_requests', {
      'id': requestId,
      'user_id': currentUser.id,
      'type': selectedType,
      'description': _descriptionController.text.trim(),
      'latitude': selectedLocation!.latitude,
      'longitude': selectedLocation!.longitude,
      'photo_path': selectedImage!.path,
      'before_photo_path': selectedImage!.path,
      'after_photo_path': null,
      'preferred_solution': selectedPreferredSolution,
      'severity': selectedSeverity,
      'submitted_for_review_at': null,
      'reviewed_at': null,
      'event_id': null,
      'resolved_by_user_id': null,
      'status': selectedPreferredSolution == 'service'
          ? 'forwarded_to_service'
          : 'created',
      'admin_comment': null,
      'created_at': now,
      'is_urgent': isUrgent ? 1 : 0,
      'task_scope': getTaskScope(),
      'participation_mode': getParticipationMode(),
      'hazard_level': getHazardLevel(),
      'requires_official_response': requiresOfficialResponse ? 1 : 0,
      'priority': getPriority(),
      'assigned_department': getAssignedDepartment(),
      'service_status':
      selectedPreferredSolution == 'service' ? 'queued' : 'none',
    });

    if (!mounted) return;

    setState(() {
      isSaving = false;
    });

    if (selectedPreferredSolution == 'self') {
      await showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (context) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Заявка создана',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Вы можете перейти в список заявок или сразу начать работу.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final db = await DatabaseHelper.instance.database;
                        await db.update(
                          'point_requests',
                          {'status': 'self_cleanup_in_progress'},
                          where: 'id = ?',
                          whereArgs: [requestId],
                        );

                        if (!context.mounted) return;
                        Navigator.pop(context);
                        Navigator.pushReplacement(
                          this.context,
                          MaterialPageRoute(
                            builder: (_) =>
                                RequestDetailsPage(requestId: requestId),
                          ),
                        );
                      },
                      icon: const Icon(Icons.play_arrow_outlined),
                      label: const Text('Начать работу сейчас'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.pushReplacement(
                          this.context,
                          MaterialPageRoute(
                            builder: (_) =>
                            const MyRequestsPage(initialFilter: 'needs_action'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.list_alt_outlined),
                      label: const Text('Перейти в мои заявки'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => MyRequestsPage(
          initialFilter: selectedPreferredSolution == 'service'
              ? 'services'
              : 'needs_action',
        ),
      ),
    );
  }

  Widget buildSectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
    );
  }

  Widget buildServiceWarning() {
    if (selectedPreferredSolution != 'service') {
      return const SizedBox.shrink();
    }

    return Card(
      color: Colors.orange.withValues(alpha: 0.10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Icon(Icons.warning_amber_rounded, color: Colors.orange),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Этот маршрут нужен для опасных случаев или ситуаций, где требуется официальное вмешательство. Не пытайтесь устранять проблему самостоятельно, если это небезопасно.',
                style: TextStyle(height: 1.35),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildSeverityCard(_SeverityOption option) {
    final isSelected = selectedSeverity == option.value;

    return _SelectableCard(
      title: option.title,
      subtitle: option.subtitle,
      isSelected: isSelected,
      onTap: () {
        setState(() {
          selectedSeverity = option.value;
          if (option.value == 'critical') {
            selectedPreferredSolution = 'service';
          }
        });
      },
    );
  }

  Widget buildSolutionCard(_SolutionOption option) {
    final isSelected = selectedPreferredSolution == option.value;
    final isDisabled =
        selectedSeverity == 'critical' && option.value != 'service';

    return _SelectableCard(
      title: option.title,
      subtitle: option.subtitle,
      icon: option.icon,
      isSelected: isSelected,
      isDisabled: isDisabled,
      onTap: isDisabled
          ? null
          : () {
        setState(() {
          selectedPreferredSolution = option.value;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Создание заявки'),
        actions: [
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const StatusGuidePage(),
                ),
              );
            },
            icon: const Icon(Icons.help_outline),
          ),
        ],
      ),
      body: isSaving
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildSectionTitle('Тип проблемы'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: selectedType,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                ),
                items: types
                    .map(
                      (type) => DropdownMenuItem<String>(
                    value: type,
                    child: Text(type),
                  ),
                )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    selectedType = value;
                  });
                },
              ),
              const SizedBox(height: 18),
              buildSectionTitle('Описание'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _descriptionController,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: 'Опишите проблему подробно',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Введите описание проблемы';
                  }
                  if (value.trim().length < 10) {
                    return 'Описание должно быть чуть подробнее';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              buildSectionTitle('Масштаб загрязнения'),
              const SizedBox(height: 8),
              ...severityOptions.map(buildSeverityCard),
              const SizedBox(height: 8),
              buildSectionTitle('Способ решения'),
              const SizedBox(height: 8),
              ...solutionOptions.map(buildSolutionCard),
              const SizedBox(height: 12),
              buildServiceWarning(),
              const SizedBox(height: 18),
              buildSectionTitle('Фото до уборки'),
              const SizedBox(height: 8),
              if (selectedImage != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    selectedImage!,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                )
              else
                Container(
                  height: 140,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Text('Фото пока не выбрано'),
                  ),
                ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: pickImage,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Выбрать фото'),
              ),
              const SizedBox(height: 18),
              buildSectionTitle('Место на карте'),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: const Text('Выбрать точку'),
                  subtitle: Text(
                    selectedLocation == null
                        ? 'Точка пока не выбрана'
                        : 'Широта: ${selectedLocation!.latitude.toStringAsFixed(5)}, '
                        'Долгота: ${selectedLocation!.longitude.toStringAsFixed(5)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: openMapPicker,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: saveRequest,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Создать заявку'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectableCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData? icon;
  final bool isSelected;
  final bool isDisabled;
  final VoidCallback? onTap;

  const _SelectableCard({
    required this.title,
    required this.subtitle,
    this.icon,
    required this.isSelected,
    this.isDisabled = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final borderColor =
    isSelected ? colorScheme.primary : Colors.grey.shade300;

    final backgroundColor = isDisabled
        ? Colors.grey.shade100
        : isSelected
        ? colorScheme.primary.withValues(alpha: 0.08)
        : Colors.white;

    final textColor = isDisabled ? Colors.grey : null;

    return Opacity(
      opacity: isDisabled ? 0.7 : 1,
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        elevation: isSelected ? 2 : 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: borderColor,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        color: backgroundColor,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: isDisabled
                      ? Colors.grey
                      : isSelected
                      ? colorScheme.primary
                      : Colors.grey,
                ),
                const SizedBox(width: 12),
                if (icon != null) ...[
                  Icon(
                    icon,
                    color: isDisabled ? Colors.grey : colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          height: 1.35,
                          color: textColor ?? Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SeverityOption {
  final String value;
  final String title;
  final String subtitle;

  const _SeverityOption({
    required this.value,
    required this.title,
    required this.subtitle,
  });
}

class _SolutionOption {
  final String value;
  final String title;
  final String subtitle;
  final IconData icon;

  const _SolutionOption({
    required this.value,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}