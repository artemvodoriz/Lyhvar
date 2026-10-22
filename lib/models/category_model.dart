/// Represents a subcategory with optional icon and tint color.
class SubcategoryModel {
  final String name;
  final String? icon;
  final String? color;

  const SubcategoryModel({
    required this.name,
    this.icon,
    this.color,
  });

  dynamic toJson() {
    if ((icon == null || icon!.isEmpty) && (color == null || color!.isEmpty)) {
      return name;
    }
    return {
      'name': name,
      if (icon != null && icon!.isNotEmpty) 'icon': icon,
      if (color != null && color!.isNotEmpty) 'color': color,
    };
  }

  factory SubcategoryModel.fromDynamic(dynamic data) {
    if (data is Map<String, dynamic>) {
      return SubcategoryModel(
        name: data['name']?.toString() ?? '',
        icon: data['icon']?.toString(),
        color: data['color']?.toString(),
      );
    }
    return SubcategoryModel(name: data?.toString() ?? '');
  }

  SubcategoryModel copyWith({
    String? name,
    String? icon,
    String? color,
  }) {
    return SubcategoryModel(
      name: name ?? this.name,
      icon: icon ?? this.icon,
      color: color ?? this.color,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubcategoryModel && runtimeType == other.runtimeType && name == other.name;

  @override
  int get hashCode => name.hashCode;
}

/// Represents a budget category with optional subcategories, icon, color, and income/expense classification.
class CategoryModel {
  final String name;
  final String? icon;
  final String? color;
  final bool isIncome;
  final List<SubcategoryModel> subcategoryItems;

  CategoryModel({
    required this.name,
    this.icon,
    this.color,
    this.isIncome = false,
    List<dynamic>? subcategories,
  }) : subcategoryItems = _parseSubcategories(subcategories);

  static List<SubcategoryModel> _parseSubcategories(List<dynamic>? items) {
    if (items == null) return const [];
    return List.unmodifiable(items.map((e) {
      if (e is SubcategoryModel) return e;
      return SubcategoryModel.fromDynamic(e);
    }));
  }

  /// Convenience getter for string names of subcategories (100% backwards-compatible).
  List<String> get subcategories => subcategoryItems.map((s) => s.name).toList();

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      if (icon != null && icon!.isNotEmpty) 'icon': icon,
      if (color != null && color!.isNotEmpty) 'color': color,
      'isIncome': isIncome,
      'subcategories': subcategoryItems.map((s) => s.toJson()).toList(),
    };
  }

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final rawIncome = json['isIncome'];
    final bool parsedIncome = rawIncome is bool
        ? rawIncome
        : (rawIncome == 'true' || rawIncome == 1);

    return CategoryModel(
      name: json['name'] as String,
      icon: json['icon']?.toString(),
      color: json['color']?.toString(),
      isIncome: rawIncome != null
          ? parsedIncome
          : (json['type'] == 'income' || json['name'] == 'Прибуток' || json['name'] == 'Заробітна плата'),
      subcategories: json['subcategories'] as List<dynamic>?,
    );
  }

  CategoryModel copyWith({
    String? name,
    String? icon,
    String? color,
    bool? isIncome,
    List<dynamic>? subcategories,
  }) {
    return CategoryModel(
      name: name ?? this.name,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      isIncome: isIncome ?? this.isIncome,
      subcategories: subcategories ?? subcategoryItems,
    );
  }
}
