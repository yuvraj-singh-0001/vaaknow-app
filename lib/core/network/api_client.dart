import 'package:dio/dio.dart';
import '../config/api_config.dart';
import '../storage/secure_store.dart';

class ApiClient {
  ApiClient._();

  static void Function()? onUnauthorized;
  static void Function(String? deactivatedUntil)? onSuspended;

  static final Dio dio = _createDio();

  static Dio _createDio() {
    final instance = Dio(
      BaseOptions(
        baseUrl: ApiConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 25),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    instance.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await SecureStore.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final status = error.response?.statusCode;
          final path = error.requestOptions.path;
          if (status == 401 && !path.contains('/auth/login') && !path.contains('/auth/signup')) {
            onUnauthorized?.call();
          } else if (status == 403 && error.response?.data is Map) {
            final data = error.response!.data as Map;
            if (data['deactivatedUntil'] != null) {
              onSuspended?.call(data['deactivatedUntil']?.toString());
            }
          }
          handler.next(error);
        },
      ),
    );

    return instance;
  }

  static String extractError(Object error, {String fallback = 'Something went wrong. Please try again.'}) {
    if (error is DioException) {
      if (error.response?.data is Map) {
        final msg = (error.response!.data as Map)['message'];
        if (msg is String && msg.isNotEmpty) return msg;
      }
      if (error.response?.statusCode == 429) {
        return 'Too many requests. Please slow down.';
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Connection timed out. Please check your internet.';
      }
      if (error.type == DioExceptionType.connectionError) {
        return 'No internet connection.';
      }
    }
    return fallback;
  }
}
