/// Represents a budget category with optional subcategories.
class CategoryModel {
  final String name;
  final List<String> subcategories;

  CategoryModel({
    required this.name,
    List<String>? subcategories,
  }) : subcategories = subcategories != null ? List.unmodifiable(subcategories) : const [];

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'subcategories': subcategories,
    };
  }

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      name: json['name'] as String,
      subcategories: (json['subcategories'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }

  CategoryModel copyWith({
    String? name,
    List<String>? subcategories,
  }) {
    return CategoryModel(
      name: name ?? this.name,
      subcategories: subcategories ?? this.subcategories,
    );
  }
}
