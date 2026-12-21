// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:io';

/// Local relay for desktop video playback.
///
/// The browser only ever sees `http://127.0.0.1:<port>/v/<id>`; this server
/// streams the target video back with Range support (seekable playback).
/// in process memory, so nothing sensitive ends up in browser history.
class VideoRelay {
  VideoRelay._(this._server, this.port) {
    _server.listen(_handle);
  }

  final HttpServer _server;
  final int port;
  final Map<String, String> _targets = <String, String>{};
  static const _maxTargets = 32;
  var _counter = 0;

  static VideoRelay? _instance;
  static Future<VideoRelay>? _starting;

  /// Starts (or returns) the process-wide relay.
  static Future<VideoRelay> instance() async {
    final existing = _instance;
    if (existing != null) return existing;
    final starting = _starting;
    if (starting != null) return starting;

    final future = _start();
    _starting = future;
    try {
      return await future;
    } finally {
      if (identical(_starting, future)) _starting = null;
    }
  }

  static Future<VideoRelay> _start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final relay = VideoRelay._(server, server.port);
    _instance = relay;
    return relay;
  }

  /// Register a target URL and return its local relay link.
  Future<String> link(String target) async {
    final uri = Uri.tryParse(target);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw ArgumentError.value(target, 'target', 'Expected an HTTP(S) URL');
    }
    final relay = await instance();
    final id = 'v${relay._counter++}';
    if (relay._targets.length >= _maxTargets) {
      relay._targets.remove(relay._targets.keys.first);
    }
    relay._targets[id] = target;
    return 'http://127.0.0.1:${relay.port}/v/$id';
  }

  /// Stream the target video through the relay, preserving Range requests so
  /// the browser can seek. The URL bar stays on 127.0.0.1 the whole time.
  Future<void> _handle(HttpRequest req) async {
    final id = req.uri.pathSegments.isNotEmpty ? req.uri.pathSegments.last : '';
    final target = id.startsWith('v') ? _targets[id] : null;
    if (target == null) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    // Closing the browser connection also cancels the upstream transfer.
    unawaited(req.response.done.whenComplete(() => client.close(force: true)));
    try {
      // Forward the Range header so seeking works; browsers send it for video.
      final range = req.headers.value(HttpHeaders.rangeHeader);
      final upstream = await client.getUrl(Uri.parse(target));
      if (range != null) {
        upstream.headers.set(HttpHeaders.rangeHeader, range);
      }
      upstream.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      final resp = await upstream.close().timeout(const Duration(seconds: 20));
      final out = req.response;
      out.statusCode = resp.statusCode;
      // Copy the headers the player cares about.
      for (final name in <String>[
        HttpHeaders.contentTypeHeader,
        HttpHeaders.contentLengthHeader,
        HttpHeaders.contentRangeHeader,
        HttpHeaders.acceptRangesHeader,
      ]) {
        final v = resp.headers.value(name);
        if (v != null) out.headers.set(name, v);
      }
      out.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
      await resp.cast<List<int>>().pipe(out);
    } catch (_) {
      try {
        req.response.statusCode = HttpStatus.badGateway;
        await req.response.close();
      } catch (_) {}
    } finally {
      // Closing after the response stream completes releases the socket while
      // still allowing the browser to finish a range request.
      client.close(force: true);
    }
  }

  /// Stop the relay (app shutdown only).
  Future<void> stop() async {
    await _server.close(force: true);
    if (identical(_instance, this)) _instance = null;
  }
}
