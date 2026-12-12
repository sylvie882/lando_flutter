class Product {
  const Product({
    required this.id,
    required this.name,
    required this.price,
    this.discountedPrice,
    this.imageUrl,
    this.categoryName,
    this.rating,
    this.inStock = true,
  });

  final int id;
  final String name;
  final double price;
  final double? discountedPrice;
  final String? imageUrl;
  final String? categoryName;
  final double? rating;
  final bool inStock;

  double get displayPrice => discountedPrice ?? price;

  factory Product.fromJson(Map<String, dynamic> json) {
    double? number(dynamic value) {
      if (value == null) return null;
      return double.tryParse(value.toString());
    }

    String? image = (json['thumbnail_url'] ??
            json['image_url'] ??
            json['thumbnail'] ??
            json['image'])
        ?.toString();
    if (image != null && image.isNotEmpty && !image.startsWith('http')) {
      image = 'https://api.hypermarket.co.ke/storage/${image.replaceFirst(RegExp(r'^/'), '')}';
    }

    final category = json['category'];
    return Product(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: (json['name'] ?? 'Product').toString(),
      price: number(json['price']) ?? 0,
      discountedPrice: number(json['discounted_price']),
      imageUrl: image,
      categoryName: category is Map ? category['name']?.toString() : null,
      rating: number(json['rating']),
      inStock: (int.tryParse(json['stock_quantity']?.toString() ?? '1') ?? 1) > 0,
    );
  }
}
