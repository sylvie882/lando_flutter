import 'package:dio/dio.dart';

class ApiClient {
  ApiClient._() {
    dio = Dio(BaseOptions(
      baseUrl: 'https://api.hypermarket.co.ke/api',
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Accept': 'application/json'},
    ));
  }

  static final ApiClient instance = ApiClient._();
  late final Dio dio;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    final response = await dio.get(path, queryParameters: query);
    return response.data;
  }
}
