import 'dart:math';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/reward.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../services/database_helper.dart';

class RewardsPage extends StatefulWidget {
  const RewardsPage({super.key});

  @override
  State<RewardsPage> createState() => _RewardsPageState();
}

class _RewardsPageState extends State<RewardsPage> {
  List<Reward> rewards = [];
  User? currentUser;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadRewards();
  }

  Future<void> loadRewards() async {
    final Database db = await DatabaseHelper.instance.database;
    final result = await db.query('rewards');
    final user = await AuthService.getCurrentUser();

    setState(() {
      rewards = result.map((e) => Reward.fromMap(e)).toList();
      currentUser = user;
      isLoading = false;
    });
  }

  String generateCouponCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random();
    return List.generate(
      10,
          (index) => chars[random.nextInt(chars.length)],
    ).join();
  }

  Future<void> buyReward(Reward reward) async {
    if (currentUser == null) return;

    if (currentUser!.points < reward.cost) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Недостаточно баллов')),
      );
      return;
    }

    if (reward.stock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Награда закончилась')),
      );
      return;
    }

    final Database db = await DatabaseHelper.instance.database;
    final couponCode = generateCouponCode();

    await db.transaction((txn) async {
      await txn.update(
        'users',
        {
          'points': currentUser!.points - reward.cost,
        },
        where: 'id = ?',
        whereArgs: [currentUser!.id],
      );

      await txn.update(
        'rewards',
        {
          'stock': reward.stock - 1,
        },
        where: 'id = ?',
        whereArgs: [reward.id],
      );

      await txn.insert('redemptions', {
        'id': 'redeem_${DateTime.now().millisecondsSinceEpoch}',
        'user_id': currentUser!.id,
        'reward_id': reward.id,
        'code': couponCode,
        'created_at': DateTime.now().toIso8601String(),
      });
    });

    await loadRewards();

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Награда получена'),
        content: Text(
          'Ваш код: $couponCode\n\nСохраните его для получения награды.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  Widget buildRewardCard(Reward reward) {
    final userPoints = currentUser?.points ?? 0;
    final canBuy = userPoints >= reward.cost && reward.stock > 0;

    return Card(
      child: ListTile(
        leading: const Icon(Icons.card_giftcard_outlined),
        title: Text(reward.title),
        subtitle: Text(
          '${reward.description}\nСтоимость: ${reward.cost} баллов\nОстаток: ${reward.stock}',
        ),
        isThreeLine: true,
        trailing: ElevatedButton(
          onPressed: canBuy ? () => buyReward(reward) : null,
          child: const Text('Купить'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userPoints = currentUser?.points ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Награды'),
        actions: [
          IconButton(
            onPressed: loadRewards,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Card(
            margin: const EdgeInsets.all(16),
            child: ListTile(
              leading: const Icon(Icons.stars_outlined),
              title: const Text('Ваши баллы'),
              trailing: Text(
                userPoints.toString(),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          Expanded(
            child: rewards.isEmpty
                ? const Center(
              child: Text('Наград пока нет'),
            )
                : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: rewards.length,
              itemBuilder: (context, index) {
                return buildRewardCard(rewards[index]);
              },
            ),
          ),
        ],
      ),
    );
  }
}