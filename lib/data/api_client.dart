import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiClient {
  ApiClient._() {
    dio = Dio(BaseOptions(baseUrl: 'https://api.hypermarket.co.ke/api', connectTimeout: const Duration(seconds: 15), receiveTimeout: const Duration(seconds: 25), headers: {'Accept': 'application/json'}));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) async {
      final token = await _storage.read(key: 'auth_token');
      options.headers['X-Guest-Id'] = await _guestId();
      if (token != null && token.isNotEmpty) options.headers['Authorization'] = 'Bearer $token';
      handler.next(options);
    }));
  }
  static final ApiClient instance = ApiClient._();
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  late final Dio dio;
  Future<String> _guestId() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('lando_guest_id');
    if (id == null || id.isEmpty) {
      id = 'lando-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
      await prefs.setString('lando_guest_id', id);
    }
    return id;
  }
  Future<void> saveToken(String token) => _storage.write(key: 'auth_token', value: token);
  Future<void> clearToken() => _storage.delete(key: 'auth_token');
  Future<bool> get isSignedIn async => (await _storage.read(key: 'auth_token'))?.isNotEmpty == true;

  /// Convert Laravel storage paths and already-resolved image URLs into
  /// absolute API-hosted URLs. Storage::url commonly returns /storage/...
  /// while raw model fields commonly return categories/... or products/....
  String? imageUrl(dynamic value) {
    final raw = value?.toString().trim() ?? '';
    if (raw.isEmpty) return null;

    final uri = Uri.tryParse(raw);
    const origin = 'https://api.hypermarket.co.ke';
    if (uri != null && uri.hasScheme && (uri.scheme == 'http' || uri.scheme == 'https')) {
      // Some Laravel accessors still emit the storefront hostname for files
      // that are actually served by the API storage symlink.
      if (uri.host == 'hypermarket.co.ke' || uri.host == 'www.hypermarket.co.ke') {
        return uri.replace(scheme: 'https', host: 'api.hypermarket.co.ke').toString();
      }
      return raw;
    }

    var path = raw.replaceAll('\\\\', '/').replaceFirst(RegExp(r'^/+'), '');
    if (path.startsWith('storage/')) {
      return '$origin/$path';
    }
    return '$origin/storage/$path';
  }
  /// Adds a product while ensuring the basket reaches the KSh 100 minimum.
  /// Existing basket value and quantity already in the basket are included.
  Future<int> addProductToCart({
    required int productId,
    required double unitPrice,
    int? stockQuantity,
    int requestedQuantity = 1,
  }) async {
    if (!unitPrice.isFinite || unitPrice <= 0) {
      throw Exception('This product has an invalid price.');
    }
    final response = await get('/cart');
    final root = response is Map ? (response['cart'] is Map ? response['cart'] : response) : null;
    final items = root is Map && root['items'] is List ? root['items'] as List : <dynamic>[];
    var subtotal = 0.0;
    var existingQuantity = 0;
    for (final raw in items) {
      if (raw is! Map) continue;
      final product = raw['product'] is Map ? raw['product'] as Map : const {};
      final price = double.tryParse((raw['price'] ?? product['final_price'] ?? product['discounted_price'] ?? product['price'] ?? 0).toString()) ?? 0;
      final quantity = int.tryParse((raw['quantity'] ?? 0).toString()) ?? 0;
      subtotal += price * quantity;
      final itemProductId = int.tryParse((raw['product_id'] ?? product['id'] ?? 0).toString());
      if (itemProductId == productId) existingQuantity += quantity;
    }
    final shortfall = (100 - subtotal).clamp(0, double.infinity);
    final quantityToAdd = (shortfall > 0 ? (shortfall / unitPrice).ceil() : 1).clamp(requestedQuantity.clamp(1, 1000000), 1000000).toInt();
    if (stockQuantity != null && stockQuantity > 0 && existingQuantity + quantityToAdd > stockQuantity) {
      throw Exception('Not enough stock to reach the KSh 100 minimum. Add another product to your basket.');
    }
    await post('/cart/add', data: {'product_id': productId, 'quantity': quantityToAdd});
    return quantityToAdd;
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async => (await dio.get(path, queryParameters: query)).data;
  Future<dynamic> post(String path, {Object? data}) async => (await dio.post(path, data: data)).data;
  Future<dynamic> put(String path, {Object? data}) async => (await dio.put(path, data: data)).data;
  Future<dynamic> delete(String path, {Object? data}) async => (await dio.delete(path, data: data)).data;
  String errorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null) return data['message'].toString();
      if (error.response?.statusCode == 401) return 'Please sign in to continue.';
      if (error.response?.statusCode == 422) return 'Please check the information and try again.';
      return error.message ?? 'Unable to connect. Please try again.';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }
}
