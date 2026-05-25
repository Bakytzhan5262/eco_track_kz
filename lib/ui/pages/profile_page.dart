import 'package:flutter/material.dart';

import '../../models/user.dart';
import '../../services/auth_service.dart';
import 'admin_page.dart';
import 'change_password_page.dart';
import 'login_page.dart';

class ProfilePage extends StatefulWidget {
  final User currentUser;

  const ProfilePage({
    super.key,
    required this.currentUser,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  User? user;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadUser();
  }

  @override
  void didUpdateWidget(covariant ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentUser.id != widget.currentUser.id ||
        oldWidget.currentUser.points != widget.currentUser.points ||
        oldWidget.currentUser.name != widget.currentUser.name) {
      loadUser();
    }
  }

  Future<void> loadUser() async {
    final current = await AuthService.getCurrentUser();

    if (!mounted) return;

    setState(() {
      user = current ?? widget.currentUser;
      isLoading = false;
    });
  }

  Widget buildInfoTile({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
      ),
    );
  }

  Future<void> _editName(User current) async {
    final controller = TextEditingController(text: current.name);

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Изменить имя'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: 'Имя',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Сохранить'),
            ),
          ],
        );
      },
    );

    if (result != true) return;

    final newName = controller.text.trim();
    if (newName.isEmpty || newName.length < 2) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Имя должно содержать минимум 2 символа'),
        ),
      );
      return;
    }

    final success = await AuthService.updateProfile(name: newName);

    if (!mounted) return;

    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Не удалось обновить профиль'),
        ),
      );
      return;
    }

    await loadUser();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Имя успешно обновлено'),
      ),
    );
  }

  Future<void> _logout() async {
    await AuthService.logout();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginPage(),
      ),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = user ?? widget.currentUser;
    final isAdmin = current.role == 'admin';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Профиль'),
        actions: [
          IconButton(
            onPressed: loadUser,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 40,
                    child: Icon(Icons.person, size: 40),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    current.name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    current.role == 'admin'
                        ? 'Администратор'
                        : 'Пользователь',
                    style: const TextStyle(
                      fontSize: 15,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          buildInfoTile(
            icon: Icons.person_outline,
            title: 'Имя',
            subtitle: current.name,
          ),
          buildInfoTile(
            icon: Icons.email_outlined,
            title: 'Email',
            subtitle: current.email,
          ),
          buildInfoTile(
            icon: Icons.verified_user_outlined,
            title: 'Роль',
            subtitle: current.role,
          ),
          buildInfoTile(
            icon: Icons.stars_outlined,
            title: 'Баллы',
            subtitle: current.points.toString(),
          ),
          buildInfoTile(
            icon: Icons.emoji_events_outlined,
            title: 'Ранг',
            subtitle: current.rank,
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: () => _editName(current),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Изменить имя'),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () async {
              final result = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => const ChangePasswordPage(),
                ),
              );

              if (result == true) {
                await loadUser();
              }
            },
            icon: const Icon(Icons.lock_reset_outlined),
            label: const Text('Сменить пароль'),
          ),
          if (isAdmin) ...[
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AdminPage(),
                  ),
                );
                await loadUser();
              },
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: const Text('Открыть админ-панель'),
            ),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            label: const Text('Выйти'),
          ),
        ],
      ),
    );
  }
}