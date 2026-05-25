import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/event.dart';
import '../../services/auth_service.dart';
import '../../services/database_helper.dart';

class SubmitReportPage extends StatefulWidget {
  final Event event;

  const SubmitReportPage({
    super.key,
    required this.event,
  });

  @override
  State<SubmitReportPage> createState() => _SubmitReportPageState();
}

class _SubmitReportPageState extends State<SubmitReportPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _commentController = TextEditingController();

  File? beforeImage;
  File? afterImage;
  bool isSaving = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> pickBeforeImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    setState(() {
      beforeImage = File(picked.path);
    });
  }

  Future<void> pickAfterImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    setState(() {
      afterImage = File(picked.path);
    });
  }

  Future<void> saveReport() async {
    if (!_formKey.currentState!.validate()) return;

    if (beforeImage == null || afterImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Добавьте фото до и после')),
      );
      return;
    }

    final currentUser = await AuthService.getCurrentUser();
    if (currentUser == null) return;

    setState(() {
      isSaving = true;
    });

    final Database db = await DatabaseHelper.instance.database;

    await db.insert('report_submissions', {
      'id': 'report_${DateTime.now().millisecondsSinceEpoch}',
      'event_id': widget.event.id,
      'user_id': currentUser.id,
      'before_photo_path': beforeImage!.path,
      'after_photo_path': afterImage!.path,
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
      const SnackBar(content: Text('Отчет отправлен на проверку')),
    );

    Navigator.pop(context, true);
  }

  Widget buildImageBlock({
    required String title,
    required File? imageFile,
    required VoidCallback onPick,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        if (imageFile != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              imageFile,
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
          onPressed: onPick,
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Выбрать фото'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Отправить отчет'),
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
                        widget.event.title,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(widget.event.description),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              buildImageBlock(
                title: 'Фото до',
                imageFile: beforeImage,
                onPick: pickBeforeImage,
              ),
              const SizedBox(height: 18),
              buildImageBlock(
                title: 'Фото после',
                imageFile: afterImage,
                onPick: pickAfterImage,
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