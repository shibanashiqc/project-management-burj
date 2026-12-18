import 'dart:typed_data';

import 'package:dio/dio.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.details = const []});
  final String message;
  final int? statusCode;
  final List<String> details;

  @override
  String toString() => message;

  static ApiException from(Object e) {
    if (e is ApiException) return e;
    if (e is DioException) {
      final data = e.response?.data;
      String message = 'Something went wrong. Please try again.';
      List<String> details = const [];
      if (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout) {
        message = 'Cannot reach the server. Check your internet connection and server address.';
      } else if (data is Map) {
        final m = data['message'];
        if (m is List) {
          message = m.join('\n');
        } else if (m is String) {
          message = m;
        }
        if (data['blockers'] is List) details = (data['blockers'] as List).cast<String>();
      }
      return ApiException(message, statusCode: e.response?.statusCode, details: details);
    }
    return ApiException(e.toString());
  }
}

/// Thin wrapper over Dio for the project management API.
class ApiClient {
  ApiClient({required String baseUrl, this.token, this.onUnauthorized, Dio? dio}) : _dio = dio ?? Dio() {
    _dio.options
      ..baseUrl = _normalize(baseUrl)
      ..connectTimeout = const Duration(seconds: 15)
      ..receiveTimeout = const Duration(seconds: 60);
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) {
        if (token != null) o.headers['Authorization'] = 'Bearer $token';
        h.next(o);
      },
      onError: (e, h) {
        if (e.response?.statusCode == 401 && token != null) onUnauthorized?.call();
        h.next(e);
      },
    ));
  }

  final Dio _dio;
  final String? token;
  final void Function()? onUnauthorized;

  static String _normalize(String url) {
    var u = url.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    if (!u.endsWith('/api')) u = '$u/api';
    return '$u/';
  }

  Future<T> _wrap<T>(Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      return res.data as T;
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  static Map<String, dynamic>? _clean(Map<String, dynamic>? q) => q?..removeWhere((k, v) => v == null || v == '');

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) =>
      _wrap(() => _dio.get(_p(path), queryParameters: _clean(query)));
  Future<T> post<T>(String path, [Object? body]) => _wrap(() => _dio.post(_p(path), data: body ?? {}));
  Future<T> patch<T>(String path, Object body) => _wrap(() => _dio.patch(_p(path), data: body));
  Future<T> put<T>(String path, Object body) => _wrap(() => _dio.put(_p(path), data: body));
  Future<T> delete<T>(String path) => _wrap(() => _dio.delete(_p(path)));

  Future<Map<String, dynamic>> upload(String path, {required String fileName, required Uint8List bytes, required String mimeType, Map<String, String> fields = const {}}) {
    final form = FormData.fromMap({
      ...fields,
      'file': MultipartFile.fromBytes(bytes, filename: fileName, contentType: DioMediaType.parse(mimeType)),
    });
    return _wrap(() => _dio.post(_p(path), data: form));
  }

  Future<Uint8List> download(String path) async {
    try {
      final res = await _dio.get<List<int>>(_p(path), options: Options(responseType: ResponseType.bytes));
      return Uint8List.fromList(res.data ?? const []);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  String _p(String path) => path.startsWith('/') ? path.substring(1) : path;
}
