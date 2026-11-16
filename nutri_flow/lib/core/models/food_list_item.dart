enum FoodListType {
  allowed('allowed', 'مسموح'),
  forbidden('forbidden', 'ممنوع');

  const FoodListType(this.value, this.labelAr);

  final String value;
  final String labelAr;

  static FoodListType fromValue(String value) => FoodListType.values.firstWhere(
    (e) => e.value == value,
    orElse: () => FoodListType.allowed,
  );
}

class FoodListItem {
  const FoodListItem({
    required this.id,
    required this.listType,
    required this.category,
    required this.item,
  });

  factory FoodListItem.fromMap(Map<String, dynamic> map) => FoodListItem(
    id: map['id'] as String,
    listType: FoodListType.fromValue(map['list_type'] as String? ?? 'allowed'),
    category: map['category'] as String? ?? '',
    item: map['item'] as String? ?? '',
  );
  final String id;
  final FoodListType listType;
  final String category;
  final String item;

  Map<String, dynamic> toInsertMap() => {
    'list_type': listType.value,
    'category': category,
    'item': item,
  };
}
