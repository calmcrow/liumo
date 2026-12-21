// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io' show Platform, Process, ProcessException;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../core/theme.dart';
import '../core/video_relay.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../widgets/common.dart';

/// 单字示范视频：服务端按字返回直链；返回空则显示「暂无示范」。
///
/// 注意：video_player 在 Linux 桌面没有平台实现，initialize() 会抛
/// UnimplementedError 导致应用崩溃。桌面版改为显示直链（可复制），
/// 不初始化原生播放器；移动端仍使用原生播放。
class VideoPlayerPage extends StatefulWidget {
  const VideoPlayerPage({
    super.key,
    required this.rubbingId,
    required this.wordsId,
    required this.word,
    required this.repo,
    this.directUrl = '',
    this.videoTitle = '',
  });

  final String rubbingId;
  final String wordsId;
  final String word;
  final Repository repo;

  /// 直链视频（老师课程 succinctly 来源）：非空时直接播放，不走按字接口
  final String directUrl;

  /// 视频标题（直链模式显示）
  final String videoTitle;

  @override
  State<VideoPlayerPage> createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends State<VideoPlayerPage> {
  late final Future<VideoResult> _resultFuture;
  VideoPlayerController? _controller;
  String? _initError;
  bool _isInitializing = false;

  /// 桌面端无原生 video_player 实现，走链接降级。
  bool get _isDesktop =>
      !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

  @override
  void initState() {
    super.initState();
    if (widget.directUrl.isNotEmpty) {
      // 直链模式：直接给结果
      _resultFuture = Future<VideoResult>.value(
        VideoResult(url: widget.directUrl, teacher: widget.videoTitle),
      );
    } else {
      _resultFuture = widget.repo.wordVideo(widget.rubbingId, widget.wordsId);
    }
  }

  Future<void> _initPlayer(String url) async {
    if (_isDesktop || _isInitializing) return;
    _isInitializing = true;
    final previous = _controller;
    if (mounted) {
      setState(() {
        _controller = null;
        _initError = null;
      });
    }
    await previous?.dispose();
    VideoPlayerController? controller;
    try {
      final player = VideoPlayerController.networkUrl(Uri.parse(url));
      player.addListener(_onPlayerChanged);
      controller = player;
      await player.initialize();
      if (!mounted) {
        await player.dispose();
        return;
      }
      setState(() {
        _controller = player;
        _initError = null;
      });
      await player.play();
    } catch (e) {
      await controller?.dispose();
      if (mounted) {
        setState(() {
          _controller = null;
          _initError = e.toString();
        });
      }
    } finally {
      _isInitializing = false;
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onPlayerChanged);
    _controller?.dispose();
    super.dispose();
  }

  void _onPlayerChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('示范 · ${widget.word}')),
      body: FutureBuilder<VideoResult>(
        future: _resultFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const AppLoadingIndicator();
          }
          if (snap.hasError || !snap.hasData || !snap.data!.available) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.play_disabled,
                    size: 48,
                    color: AppTheme.inkLight,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '暂无示范视频',
                    style: TextStyle(color: AppTheme.inkLight, fontSize: 16),
                  ),
                  if (snap.hasError)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        '${snap.error}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.inkLight,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }
          final result = snap.data!;
          if (_isDesktop) {
            return _desktopView(result);
          }
          return _mobileView(result);
        },
      ),
    );
  }

  /// 桌面端：桌面系统没有内置视频解码器，因此本页不直接播放，
  /// 而是把视频交给系统浏览器。链接走本地 127.0.0.1 中转，不暴露原始地址。
  Widget _desktopView(VideoResult result) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: const Text(
            '桌面版暂不支持内置视频播放，请点击下方按钮，'
            '在浏览器中观看示范视频。',
            style: TextStyle(fontSize: 14, color: AppTheme.ink, height: 1.6),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          '讲师：${result.teacher.isEmpty ? '未知' : result.teacher}',
          style: const TextStyle(fontSize: 14, color: AppTheme.ink),
        ),
        const SizedBox(height: 14),
        ElevatedButton.icon(
          onPressed: () => _openRelayed(result.url),
          icon: const Icon(Icons.open_in_browser),
          label: const Text('在浏览器中播放'),
        ),
      ],
    );
  }

  /// Hand the browser a 127.0.0.1 relay link instead of the raw CDN URL.
  Future<void> _openRelayed(String url) async {
    try {
      final relay = await VideoRelay.instance();
      final link = await relay.link(url);
      final process = switch (Platform.operatingSystem) {
        'linux' => ('xdg-open', <String>[link]),
        'macos' => ('open', <String>[link]),
        'windows' => ('cmd', <String>['/c', 'start', '', link]),
        _ => throw UnsupportedError('Desktop browser launch is unavailable'),
      };
      final result = await Process.run(process.$1, process.$2);
      if (result.exitCode != 0) {
        throw ProcessException(process.$1, process.$2, '${result.stderr}');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('无法打开浏览器')));
      }
    }
  }

  /// 移动端：原生 video_player 播放。
  Widget _mobileView(VideoResult result) {
    final controller = _controller;
    if (controller == null && _initError == null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _initPlayer(result.url),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        if (_initError != null)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Text(
              '播放失败：$_initError\n直链：${result.url}',
              style: const TextStyle(fontSize: 12, color: AppTheme.inkLight),
            ),
          )
        else if (controller == null)
          const SizedBox(height: 220, child: AppLoadingIndicator())
        else
          AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: VideoPlayer(controller),
          ),
        const SizedBox(height: 16),
        Text(
          '讲师：${result.teacher.isEmpty ? '未知' : result.teacher}',
          style: const TextStyle(fontSize: 14, color: AppTheme.ink),
        ),
        const SizedBox(height: 16),
        if (controller != null)
          Row(
            children: <Widget>[
              IconButton(
                icon: Icon(
                  controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
                ),
                onPressed: () => setState(() {
                  controller.value.isPlaying
                      ? controller.pause()
                      : controller.play();
                }),
              ),
              Expanded(
                child: VideoProgressIndicator(controller, allowScrubbing: true),
              ),
            ],
          ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: () => _initPlayer(result.url),
          icon: const Icon(Icons.refresh),
          label: const Text('重新加载'),
        ),
      ],
    );
  }
}
