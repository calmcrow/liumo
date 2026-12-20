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
    _server!.listen(_handle);
  }

  final HttpServer? _server;
  final int port;
  final Map<String, String> _targets = <String, String>{};
  var _counter = 0;

  static VideoRelay? _instance;
  static Future<VideoRelay>? _starting;

  /// Starts (or returns) the process-wide relay.
  static Future<VideoRelay> instance() async {
    final existing = _instance;
    if (existing != null) return existing;
    // Collapse concurrent callers onto one bind.
    return _starting ??= () async {
      final server =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0, shared: true);
      final relay = VideoRelay._(server, server.port);
      _instance = relay;
      return relay;
    }();
  }

  /// Register a target URL and return its local relay link.
  Future<String> link(String target) async {
    await instance();
    final id = 'v${_counter++}';
    _targets[id] = target;
    return 'http://127.0.0.1:$port/v/$id';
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
    try {
      final client = HttpClient();
      // Forward the Range header so seeking works; browsers send it for video.
      final range = req.headers.value(HttpHeaders.rangeHeader);
      final upstream = await client.getUrl(Uri.parse(target));
      if (range != null) {
        upstream.headers.set(HttpHeaders.rangeHeader, range);
      }
      upstream.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      final resp = await upstream.close();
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
      client.close();
    } catch (_) {
      try {
        req.response.statusCode = HttpStatus.badGateway;
        await req.response.close();
      } catch (_) {}
    }
  }

  /// Stop the relay (app shutdown only).
  Future<void> stop() async {
    await _server?.close(force: true);
    _instance = null;
    _starting = null;
  }
}
