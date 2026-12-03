import 'dart:async';
import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:path_provider/path_provider.dart';

import 'config.dart';
import 'storage.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.status, this.code, this.offline = false});

  final String message;
  final int? status;
  final String? code;
  final bool offline;

  bool get unauthorized => status == 401 || status == 403;

  @override
  String toString() => message;
}

/// HTTP client for https://shonizplus.ir/api/.
///
/// * JWT `Authorization: Bearer` with automatic refresh on 401.
/// * Persistent cookies: checkout keeps the chosen address/slot in the Django session.
/// * `X-Cart-Key` for the guest cart, `X-Warehouse-Code` for per-warehouse price and stock.
class Api {
  Api._();
  static final Api I = Api._();

  late final Dio dio;
  late final PersistCookieJar cookies;
  Completer<bool>? _refreshing;

  /// Called when the refresh token is no longer valid (user must log in again).
  void Function()? onSessionExpired;

  Future<void> init() async {
    final dir = await getApplicationSupportDirectory();
    cookies = PersistCookieJar(storage: FileStorage('${dir.path}/cookies/'));
    dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBase,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 40),
      sendTimeout: const Duration(seconds: 30),
      headers: {
        'Accept': 'application/json',
        'Accept-Language': 'fa',
        'X-Client': 'shonizplus-android',
      },
    ));
    dio.interceptors.add(CookieManager(cookies));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        final access = Prefs.access;
        if (access != null && options.extra['noAuth'] != true) {
          options.headers['Authorization'] = 'Bearer $access';
        } else {
          options.headers.remove('Authorization');
        }
        final cartKey = Prefs.cartKey;
        if (cartKey != null) options.headers['X-Cart-Key'] = cartKey;
        // Only the (ASCII) warehouse code is sent: HTTP headers can't carry Persian city names.
        final wh = Prefs.warehouseCode;
        if (wh != null) options.headers['X-Warehouse-Code'] = wh;
        handler.next(options);
      },
      onError: (e, handler) async {
        final req = e.requestOptions;
        final isAuthCall = req.path.contains('auth/');
        if (e.response?.statusCode == 401 && req.extra['retried'] != true && !isAuthCall) {
          req.extra['retried'] = true;
          final hadToken = Prefs.access != null;
          final ok = hadToken ? await _refreshToken() : false;
          if (!ok && hadToken) {
            await _dropTokens();
            onSessionExpired?.call();
          }
          if (ok || hadToken) {
            try {
              final res = await dio.fetch(req);
              return handler.resolve(res);
            } on DioException catch (err) {
              return handler.next(err);
            }
          }
        }
        handler.next(e);
      },
    ));
  }

  Future<void> _dropTokens() async {
    await Prefs.setStr('access', null);
    await Prefs.setStr('refresh', null);
  }

  Future<bool> _refreshToken() async {
    if (_refreshing != null) return _refreshing!.future;
    final completer = Completer<bool>();
    _refreshing = completer;
    try {
      final refresh = Prefs.refresh;
      if (refresh == null) {
        completer.complete(false);
      } else {
        final plain = Dio(BaseOptions(baseUrl: AppConfig.apiBase, connectTimeout: const Duration(seconds: 15)));
        final res = await plain.post('auth/token/refresh/', data: {'refresh': refresh});
        final data = res.data;
        if (data is Map && data['access'] is String) {
          await Prefs.setStr('access', data['access'] as String);
          if (data['refresh'] is String) await Prefs.setStr('refresh', data['refresh'] as String);
          completer.complete(true);
        } else {
          completer.complete(false);
        }
      }
    } catch (_) {
      completer.complete(false);
    } finally {
      _refreshing = null;
    }
    return completer.future;
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _run(() => dio.get(path, queryParameters: query));

  Future<dynamic> post(String path, [Object? data]) => _run(() => dio.post(path, data: data ?? {}));

  Future<dynamic> patch(String path, [Object? data]) => _run(() => dio.patch(path, data: data ?? {}));

  Future<dynamic> put(String path, [Object? data]) => _run(() => dio.put(path, data: data ?? {}));

  Future<dynamic> delete(String path, [Object? data]) => _run(() => dio.delete(path, data: data));

  Future<dynamic> _run(Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      return res.data;
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<void> clearCookies() => cookies.deleteAll();
}

ApiException toApiException(Object e) {
  if (e is ApiException) return e;
  if (e is DioException) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return ApiException('اتصال به اینترنت برقرار نیست. دوباره تلاش کنید.', offline: true);
      default:
        break;
    }
    if (e.error is SocketException || e.error is HandshakeException) {
      return ApiException('اتصال به اینترنت برقرار نیست. دوباره تلاش کنید.', offline: true);
    }
    final status = e.response?.statusCode;
    final data = e.response?.data;
    String? msg;
    String? code;
    if (data is Map) {
      code = data['code']?.toString();
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) msg = detail;
      final errors = data['errors'] is Map ? data['errors'] as Map : (msg == null ? data : null);
      if (errors != null) {
        final first = _firstMessage(errors);
        if (first != null) msg = (msg == null || code == 'validation_error') ? first : '$msg\n$first';
      }
    } else if (data is List && data.isNotEmpty) {
      msg = data.first.toString();
    }
    msg ??= switch (status) {
      401 => 'برای ادامه وارد حساب کاربری شوید.',
      403 => 'دسترسی به این بخش مجاز نیست.',
      404 => 'موردی پیدا نشد.',
      429 => 'تعداد درخواست‌ها زیاد است. کمی بعد دوباره تلاش کنید.',
      int s when s >= 500 => 'سرور موقتاً در دسترس نیست. کمی بعد دوباره تلاش کنید.',
      _ => 'خطایی رخ داد. دوباره تلاش کنید.',
    };
    return ApiException(msg, status: status, code: code);
  }
  return ApiException('خطای غیرمنتظره‌ای رخ داد.');
}

String? _firstMessage(Object? v) {
  if (v is String) return v;
  if (v is List) {
    for (final x in v) {
      final m = _firstMessage(x);
      if (m != null) return m;
    }
  }
  if (v is Map) {
    for (final entry in v.entries) {
      if (entry.key == 'code' || entry.key == 'status') continue;
      final m = _firstMessage(entry.value);
      if (m != null) return m;
    }
  }
  return null;
}
