class Reward {
  final String id;
  final String title;
  final String description;
  final int cost;
  final int stock;

  Reward({
    required this.id,
    required this.title,
    required this.description,
    required this.cost,
    required this.stock,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'cost': cost,
      'stock': stock,
    };
  }

  factory Reward.fromMap(Map<String, dynamic> map) {
    return Reward(
      id: map['id'] as String,
      title: map['title'] as String,
      description: map['description'] as String,
      cost: map['cost'] as int,
      stock: map['stock'] as int,
    );
  }
}