import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/point.dart';
import '../../services/database_helper.dart';
import 'create_page.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final MapController _mapController = MapController();
  final LatLng almatyCenter = const LatLng(43.238949, 76.889709);

  List<Point> points = [];
  bool isLoading = true;
  String selectedFilter = 'Все';

  final List<String> filters = [
    'Все',
    'Индивидуальные',
    'Групповые',
    'Служебные',
    'Срочные',
    'Мусор',
    'Свалка',
    'Дым',
    'Загрязнение воды',
    'Другое',
  ];

  @override
  void initState() {
    super.initState();
    loadPoints();
  }

  Future<void> loadPoints() async {
    final Database db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'points',
      orderBy: 'created_at DESC',
    );

    setState(() {
      points = result.map((e) => Point.fromMap(e)).toList();
      isLoading = false;
    });
  }

  List<Point> get filteredPoints {
    switch (selectedFilter) {
      case 'Индивидуальные':
        return points.where((p) => p.taskScope == 'individual').toList();
      case 'Групповые':
        return points.where((p) => p.taskScope == 'group').toList();
      case 'Служебные':
        return points.where((p) => p.taskScope == 'service').toList();
      case 'Срочные':
        return points.where((p) => p.isUrgent).toList();
      case 'Мусор':
      case 'Свалка':
      case 'Дым':
      case 'Загрязнение воды':
      case 'Другое':
        return points.where((p) => p.type == selectedFilter).toList();
      case 'Все':
      default:
        return points;
    }
  }

  IconData getPointIcon(Point point) {
    if (point.taskScope == 'service') {
      return Icons.shield_outlined;
    }

    switch (point.type.toLowerCase()) {
      case 'мусор':
        return Icons.delete_outline;
      case 'свалка':
        return Icons.warning_amber_rounded;
      case 'дым':
        return Icons.cloud_outlined;
      case 'загрязнение воды':
        return Icons.water_drop_outlined;
      default:
        return point.taskScope == 'group'
            ? Icons.groups_2_outlined
            : Icons.location_on_outlined;
    }
  }

  Color getPointColor(Point point) {
    if (point.taskScope == 'service') {
      return Colors.deepPurple;
    }

    if (point.isUrgent) {
      return Colors.red;
    }

    switch (point.type.toLowerCase()) {
      case 'мусор':
        return Colors.green;
      case 'свалка':
        return Colors.deepOrange;
      case 'дым':
        return Colors.blueGrey;
      case 'загрязнение воды':
        return Colors.blue;
      default:
        return point.taskScope == 'group' ? Colors.teal : Colors.redAccent;
    }
  }

  String getStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return 'Активная проблема';
      case 'in_progress':
        return 'В работе';
      case 'cleaned':
        return 'Очищено';
      case 'service_processing':
        return 'Передано службам';
      default:
        return status;
    }
  }

  String getTaskScopeLabel(String scope) {
    switch (scope) {
      case 'individual':
        return 'Индивидуальная';
      case 'group':
        return 'Групповая';
      case 'service':
        return 'Служебная';
      default:
        return scope;
    }
  }

  String getHazardLabel(String hazard) {
    switch (hazard) {
      case 'low':
        return 'Низкий';
      case 'medium':
        return 'Средний';
      case 'high':
        return 'Высокий';
      default:
        return hazard;
    }
  }

  void showPointDetails(Point point) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    getPointIcon(point),
                    color: getPointColor(point),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      point.type,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _badge(
                    getTaskScopeLabel(point.taskScope),
                    point.taskScope == 'service'
                        ? Colors.deepPurple
                        : point.taskScope == 'group'
                        ? Colors.teal
                        : Colors.green,
                  ),
                  if (point.isUrgent) _badge('Срочная', Colors.red),
                  _badge('Риск: ${getHazardLabel(point.hazardLevel)}', Colors.orange),
                ],
              ),
              const SizedBox(height: 12),
              Text(point.description),
              const SizedBox(height: 12),
              Text('Статус: ${getStatusLabel(point.status)}'),
              const SizedBox(height: 6),
              Text(
                'Режим участия: ${point.participationMode}',
              ),
              const SizedBox(height: 6),
              Text(
                'Официальная реакция: ${point.requiresOfficialResponse ? 'Да' : 'Нет'}',
              ),
              const SizedBox(height: 6),
              Text(
                'Координаты: ${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _badge(String text, Color color) {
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

  List<Marker> buildMarkers() {
    return filteredPoints.map((point) {
      return Marker(
        point: LatLng(point.latitude, point.longitude),
        width: 58,
        height: 58,
        child: GestureDetector(
          onTap: () => showPointDetails(point),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: getPointColor(point).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  getPointIcon(point),
                  color: getPointColor(point),
                  size: 30,
                ),
              ),
              if (point.isUrgent)
                const Positioned(
                  right: 6,
                  top: 6,
                  child: Icon(
                    Icons.priority_high,
                    color: Colors.red,
                    size: 18,
                  ),
                ),
              if (point.taskScope == 'group')
                const Positioned(
                  left: 6,
                  bottom: 6,
                  child: Icon(
                    Icons.groups_2,
                    color: Colors.teal,
                    size: 16,
                  ),
                ),
              if (point.taskScope == 'service')
                const Positioned(
                  left: 6,
                  bottom: 6,
                  child: Icon(
                    Icons.shield,
                    color: Colors.deepPurple,
                    size: 16,
                  ),
                ),
            ],
          ),
        ),
      );
    }).toList();
  }

  Future<void> openCreatePage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CreatePage(),
      ),
    );

    await loadPoints();
  }

  Widget buildFilterBar() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: filters.map((filter) {
          final isSelected = selectedFilter == filter;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(filter),
              selected: isSelected,
              onSelected: (_) {
                setState(() {
                  selectedFilter = filter;
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleCount = filteredPoints.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Карта'),
        actions: [
          IconButton(
            onPressed: loadPoints,
            icon: const Icon(Icons.refresh),
            tooltip: 'Обновить',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          const SizedBox(height: 8),
          buildFilterBar(),
          const SizedBox(height: 8),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: almatyCenter,
                    initialZoom: 12,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.eco_track_kz',
                    ),
                    MarkerLayer(
                      markers: buildMarkers(),
                    ),
                  ],
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: 16,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        visibleCount == 0
                            ? 'По текущему фильтру точек нет.'
                            : 'Отображается точек: $visibleCount',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: openCreatePage,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Сообщить'),
      ),
    );
  }
}