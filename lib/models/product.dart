import '../data/api_client.dart';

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
    this.stockQuantity,
  });

  final int id;
  final String name;
  final double price;
  final double? discountedPrice;
  final String? imageUrl;
  final String? categoryName;
  final double? rating;
  final bool inStock;
  final int? stockQuantity;

  double get displayPrice => discountedPrice ?? price;

  factory Product.fromJson(Map<String, dynamic> json) {
    double? number(dynamic value) {
      if (value == null) return null;
      return double.tryParse(value.toString());
    }

    String? imagePath(dynamic value) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
      if (value is Map) {
        for (final key in ['url', 'image_url', 'path', 'original_url', 'thumbnail_url']) {
          final nested = value[key];
          if (nested is String && nested.trim().isNotEmpty) return nested.trim();
        }
      }
      return null;
    }

    final candidates = [
      json['main_image'],
      json['image_url'],
      json['thumbnail_url'],
      json['thumbnail'],
      json['image'],
      json['image_path'],
      json['photo_url'],
      json['product_image'],
      if (json['images'] is List) ...(json['images'] as List),
      if (json['product_images'] is List) ...(json['product_images'] as List),
    ];
    String? rawImage;
    for (final candidate in candidates) {
      rawImage = imagePath(candidate);
      if (rawImage != null) break;
    }
    final image = ApiClient.instance.imageUrl(rawImage);

    final category = json['category'];
    return Product(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: (json['name'] ?? 'Product').toString(),
      price: number(json['price']) ?? 0,
      discountedPrice: number(json['final_price'] ?? json['discounted_price']),
      imageUrl: image,
      categoryName: category is Map ? category['name']?.toString() : null,
      rating: number(json['rating']),
      inStock: (int.tryParse(json['stock_quantity']?.toString() ?? '1') ?? 1) > 0,
      stockQuantity: int.tryParse(json['stock_quantity']?.toString() ?? ''),
    );
  }
}
