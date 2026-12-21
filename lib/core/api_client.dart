// Copyright (C) 2026 zsbt_local contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// 公共参数的 token 算法来自对目标应用 5.0.0 业务 DEX 的静态还原：
//   token = MD5(MD5(签名常量) + MD5(秒级时间戳))，两者均由 native 层提供。
// 该 token 不是登录凭证；本项目不实现任何账号/会员逻辑。

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'native_config.dart';

class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? defaultBaseUrl;

  // Hosts and signing secret come only from the obfuscated native library.
  static String get defaultBaseUrl => NativeConfig.instance.baseUrl;
  static String get cdn => NativeConfig.instance.cdn;
  static String get _secret => NativeConfig.instance.signSecret;

  final http.Client _client;
  final String _baseUrl;
  String get baseUrl => _baseUrl;

  Map<String, String> commonParams() {
    final time = (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
    return <String, String>{
      'time': time,
      'token': _md5(_md5(_secret) + _md5(time)),
      'app': 'Android',
      'version': '10',
      'appVersion': '5.0.0',
      'loginChannel': 'official',
    };
  }

  Map<String, String> _jsonHeaders() => const <String, String>{
    'Content-Type': 'application/json',
    'System': 'tablet',
    'Connection': 'close',
    'Accept-Encoding': 'identity',
    'User-Agent': 'okhttp/3.12.0',
  };

  Uri _endpointUri(String path) {
    final base = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final relativePath = path.startsWith('/') ? path.substring(1) : path;
    return Uri.parse(base).resolve(relativePath);
  }

  /// POST JSON；返回已解包的 data 字段（失败抛 [ApiException]）。
  Future<dynamic> postData(String path, [Map<String, dynamic>? body]) async {
    return _withRetry(() async {
      final params = commonParams();
      body?.forEach((k, v) => params[k] = v.toString());
      final uri = _endpointUri(path);
      final resp = await _client
          .post(uri, headers: _jsonHeaders(), body: jsonEncode(params))
          .timeout(const Duration(seconds: 20));
      return _unwrap(resp);
    });
  }

  /// GET 请求；返回已解包的 data 字段。
  Future<dynamic> getData(String path, [Map<String, dynamic>? query]) async {
    return _withRetry(() async {
      final params = commonParams();
      query?.forEach((k, v) => params[k] = v.toString());
      final uri = _endpointUri(path).replace(queryParameters: params);
      final resp = await _client
          .get(uri, headers: _jsonHeaders())
          .timeout(const Duration(seconds: 20));
      return _unwrap(resp);
    });
  }

  /// 字典接口要求 application/x-www-form-urlencoded。
  Future<dynamic> postForm(String path, Map<String, String> fields) async {
    return _withRetry(() async {
      final params = commonParams();
      fields.forEach((k, v) => params[k] = v);
      final uri = _endpointUri(path);
      final resp = await _client
          .post(
            uri,
            headers: const <String, String>{
              'Content-Type': 'application/x-www-form-urlencoded',
              'System': 'tablet',
              'User-Agent': 'okhttp/3.12.0',
            },
            body: params,
          )
          .timeout(const Duration(seconds: 20));
      return _unwrap(resp);
    });
  }

  /// 网络抖动自动重试：DNS 偶发失败（errno -11）、连接被断等情况
  /// 最多重试 2 次，延迟逐步增加；业务错误不重试。
  Future<dynamic> _withRetry(Future<dynamic> Function() run) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        return await run();
      } on ApiException catch (error) {
        if (!error.isRetryable || attempt == 2) rethrow;
      } on http.ClientException {
        if (attempt == 2) rethrow;
      } on TimeoutException {
        if (attempt == 2) rethrow;
      }
      if (attempt < 2) {
        await Future<void>.delayed(Duration(milliseconds: 300 * (attempt + 1)));
      }
    }
    throw StateError('Request retry loop exited unexpectedly');
  }

  dynamic _unwrap(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    if (json['status'] != 0) {
      throw ApiException(json['msg']?.toString() ?? '接口返回 ${json['status']}');
    }
    return json['data'];
  }

  /// 把接口返回的相对路径拼成可访问 URL（中文自动百分号编码）。
  static String imageUrl(String? path, {String? domain}) {
    final s = ApiImage.encodeUrl(path);
    if (s.isEmpty) return '';
    final uri = Uri.tryParse(s);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return s;
    }
    return _joinUrl(domain ?? cdn, s);
  }

  static String _joinUrl(String base, String path) {
    final normalizedBase = base.endsWith('/')
        ? base.substring(0, base.length - 1)
        : base;
    final normalizedPath = path.startsWith('/') ? path.substring(1) : path;
    return '$normalizedBase/$normalizedPath';
  }

  void dispose() => _client.close();

  static String _md5(String input) =>
      md5.convert(utf8.encode(input)).toString();
}

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;
  bool get isRetryable =>
      statusCode == 408 || statusCode == 429 || (statusCode ?? 0) >= 500;

  @override
  String toString() => message;
}

/// 供 models.dart 使用的 URL 解析（与 ApiClient.imageUrl 同规则，避免循环依赖）
class ApiImage {
  static String get cdn => NativeConfig.instance.cdn;
  static String resolve(dynamic path, {String? domain}) {
    final s = encodeUrl(path);
    if (s.isEmpty) return '';
    final uri = Uri.tryParse(s);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return s;
    }
    return ApiClient._joinUrl(domain ?? cdn, s);
  }

  /// 对 URL 中的非 ASCII 字符做百分号编码（保留路径斜杠与 ? 之后的查询串）。
  /// 服务端返回的图片路径常含中文（如「改灵飞经a1.jpg」），
  /// 不编码会导致 Dart HTTP 客户端请求失败（图全挂）。
  static String encodeUrl(dynamic path) {
    if (path == null) return '';
    final raw = path.toString();
    if (raw.isEmpty) return '';
    final qIndex = raw.indexOf('?');
    final head = qIndex < 0 ? raw : raw.substring(0, qIndex);
    final query = qIndex < 0 ? '' : raw.substring(qIndex);
    // 只编码含非 ASCII 的路径段；协议头/域名/已编码段/查询串全部原样保留。
    // 若把整个 URL 编码，https: 会变成 https%3A，整个链接失效。
    final encoded = head
        .split('/')
        .map((seg) {
          if (seg.isEmpty) return seg;
          if (seg.codeUnits.every((c) => c < 128)) return seg;
          return Uri.encodeComponent(seg);
        })
        .join('/');
    return encoded + query;
  }
}

/// Strip HTML tags/entities and normalize whitespace from server text.
