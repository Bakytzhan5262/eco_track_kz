import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/point.dart';
import '../../services/auth_service.dart';
import '../../services/database_helper.dart';

class SubmitIndividualReportPage extends StatefulWidget {
  final String assignmentId;
  final Point point;

  const SubmitIndividualReportPage({
    super.key,
    required this.assignmentId,
    required this.point,
  });

  @override
  State<SubmitIndividualReportPage> createState() =>
      _SubmitIndividualReportPageState();
}

class _SubmitIndividualReportPageState extends State<SubmitIndividualReportPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _commentController = TextEditingController();

  File? selectedImage;
  bool isSaving = false;

  @override
  void dispose() {
    _commentController.dispose();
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

  Future<void> saveReport() async {
    if (!_formKey.currentState!.validate()) return;

    if (selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Добавьте фото результата')),
      );
      return;
    }

    final currentUser = await AuthService.getCurrentUser();
    if (currentUser == null) return;

    setState(() {
      isSaving = true;
    });

    final Database db = await DatabaseHelper.instance.database;

    await db.insert('individual_task_reports', {
      'id': 'ind_report_${DateTime.now().millisecondsSinceEpoch}',
      'assignment_id': widget.assignmentId,
      'point_id': widget.point.id,
      'user_id': currentUser.id,
      'photo_path': selectedImage!.path,
      'comment': _commentController.text.trim(),
      'status': 'pending_review',
      'admin_comment': null,
      'created_at': DateTime.now().toIso8601String(),
    });

    if (!mounted) return;

    setState(() {
      isSaving = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Индивидуальный отчет отправлен на проверку')),
    );

    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Отчет по задаче'),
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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.point.type,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(widget.point.description),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Фото результата',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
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
                    child: Text('Фото не выбрано'),
                  ),
                ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: pickImage,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Выбрать фото'),
              ),
              const SizedBox(height: 18),
              const Text(
                'Комментарий',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _commentController,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Опишите, что было сделано',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Введите комментарий';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: saveReport,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: const Text('Отправить отчет'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}