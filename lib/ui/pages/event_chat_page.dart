import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/event.dart';
import '../../models/message.dart' as chat_model;
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../services/database_helper.dart';

class EventChatPage extends StatefulWidget {
  final Event event;

  const EventChatPage({
    super.key,
    required this.event,
  });

  @override
  State<EventChatPage> createState() => _EventChatPageState();
}

class _EventChatPageState extends State<EventChatPage> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<chat_model.Message> messages = [];
  Map<String, String> userNames = {};
  User? currentUser;
  bool isLoading = true;
  bool isSending = false;

  @override
  void initState() {
    super.initState();
    loadChat();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> loadChat() async {
    final Database db = await DatabaseHelper.instance.database;
    final user = await AuthService.getCurrentUser();

    final messageRows = await db.query(
      'messages',
      where: 'event_id = ?',
      whereArgs: [widget.event.id],
      orderBy: 'created_at ASC',
    );

    final usersRows = await db.query('users');

    final names = <String, String>{};
    for (final row in usersRows) {
      names[row['id'] as String] = row['name'] as String;
    }

    setState(() {
      currentUser = user;
      messages = messageRows.map((e) => chat_model.Message.fromMap(e)).toList();
      userNames = names;
      isLoading = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  String formatDate(String isoDate) {
    final date = DateTime.tryParse(isoDate);
    if (date == null) return isoDate;

    return '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')}.'
        '${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  Future<void> sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;
    if (currentUser == null) return;

    setState(() {
      isSending = true;
    });

    final Database db = await DatabaseHelper.instance.database;

    await db.insert('messages', {
      'id': 'msg_${DateTime.now().millisecondsSinceEpoch}',
      'event_id': widget.event.id,
      'user_id': currentUser!.id,
      'text': _messageController.text.trim(),
      'created_at': DateTime.now().toIso8601String(),
    });

    _messageController.clear();

    await loadChat();

    if (!mounted) return;

    setState(() {
      isSending = false;
    });
  }

  Widget buildMessageBubble(chat_model.Message message) {
    final isMine = currentUser?.id == message.userId;
    final senderName = userNames[message.userId] ?? 'Неизвестно';

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Card(
          color: isMine
              ? Theme.of(context).colorScheme.primaryContainer
              : null,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Text(
                  senderName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Text(message.text),
                const SizedBox(height: 6),
                Text(
                  formatDate(message.createdAt),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.event.title),
        actions: [
          IconButton(
            onPressed: loadChat,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Text(
              'Чат события: ${widget.event.title}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: messages.isEmpty
                ? const Center(
              child: Text('Сообщений пока нет'),
            )
                : ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(12),
              itemCount: messages.length,
              itemBuilder: (context, index) {
                return buildMessageBubble(messages[index]);
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Введите сообщение',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  isSending
                      ? const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                      : IconButton(
                    onPressed: sendMessage,
                    icon: const Icon(Icons.send),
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