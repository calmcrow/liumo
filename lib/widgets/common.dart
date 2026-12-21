// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../core/remote_api.dart';
import '../core/theme.dart';

/// 网络图统一组件：缓存 + 占位 + 失败兜底。
class RubbingImage extends StatelessWidget {
  const RubbingImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 10,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final child = url.isEmpty ? _placeholder() : _network(url);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: width, height: height, child: child),
    );
  }

  Widget _network(String u) {
    // 首页/列表里的封面图服务端常给 !70p（实测灼艾帖 5MB），
    // 统一改成按显示尺寸缩略，避免下载几 MB 大图。
    final displayW = width ?? height ?? 160;
    final thumbW = (displayW * 3).round().clamp(200, 900);
    final optimized = _withThumbnail(u, thumbW);

    // 按目标显示尺寸解码，避免把整张原图按原始分辨率驻留内存。
    final int? cacheW = width == null ? null : (width! * 2).round();
    final int? cacheH = height == null ? null : (height! * 2).round();
    return FadeInNetworkImage(
      url: optimized,
      fit: fit,
      cacheWidth: cacheW,
      cacheHeight: cacheH,
      errorBuilder: (_, _, _) => _placeholder(),
    );
  }

  /// 把 COS 图片 URL 的 imageMogr2 参数换成尺寸缩略。
  /// 保留中文路径（由 ApiImage.encodeUrl 处理），只替换 ? 之后的查询串。
  static String _withThumbnail(String u, int width) {
    final q = u.indexOf('?');
    if (q < 0) return '$u?imageMogr2/thumbnail/${width}x';
    final base = u.substring(0, q);
    return '$base?imageMogr2/thumbnail/${width}x';
  }

  Widget _placeholder() => Container(
    color: const Color(0xFFEFEAE1),
    alignment: Alignment.center,
    child: const Icon(Icons.auto_stories, color: AppTheme.gold, size: 28),
  );
}

/// 圆形书体/分类按钮（碑帖详情页的 学习/单字/示范）。
class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });
  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(31),
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: Container(
            width: 62,
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.gold.withValues(alpha: 0.6)),
              color: Colors.white,
            ),
            child: Text(
              label,
              style: const TextStyle(fontSize: 15, color: AppTheme.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// 通用异步内容：加载 / 错误 / 数据。
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.future,
    required this.builder,
    this.onRetry,
  });

  /// 允许 null：显示空态（用于数据源尚未初始化的场景）。
  final Future<T>? future;
  final Widget Function(T data) builder;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snap) {
        if (future == null) return const Center(child: Text('暂无数据'));
        if (snap.connectionState == ConnectionState.waiting) {
          return const AppLoadingIndicator();
        }
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.cloud_off,
                    size: 40,
                    color: AppTheme.inkLight,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '加载失败：${snap.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.inkLight,
                      fontSize: 13,
                    ),
                  ),
                  if (onRetry != null)
                    TextButton(onPressed: onRetry, child: const Text('重试')),
                ],
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: Text('暂无数据'));
        }
        return builder(snap.data as T);
      },
    );
  }
}

/// 顶部书体/筛选 chips（横向可滚动）。
class ChipRow extends StatelessWidget {
  const ChipRow({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
  });
  final List<String> items;
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final label = items[i];
          final active = label == selected;
          return ChoiceChip(
            label: Text(label),
            selected: active,
            onSelected: (_) => onChanged(label),
            selectedColor: AppTheme.gold.withValues(alpha: 0.25),
            backgroundColor: Colors.white,
            side: BorderSide(color: Colors.grey.shade200),
            labelStyle: TextStyle(
              color: active ? AppTheme.goldDark : AppTheme.ink,
            ),
          );
        },
      ),
    );
  }
}

/// 供页面复用的 CDN 地址拼接。
String cdnImage(String? path) => ApiClient.imageUrl(path);

/// 加载中占位：模仿原 App 的白底圆角小卡片 + 转圈（替换系统圆环 spinner）。
class AppLoadingIndicator extends StatelessWidget {
  const AppLoadingIndicator({super.key, this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 140,
        height: 96,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 12,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            SizedBox(
              width: size,
              height: size,
              child: const CircularProgressIndicator(
                strokeWidth: 2.4,
                color: Color(0xFF9C9188),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '正在加载中…',
              style: TextStyle(fontSize: 12, color: Color(0xFF9C9188)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 网络图 + 加载卡片 + 淡入动画。
/// 加载中显示白底圆角卡片「正在加载中…」；加载完成后从透明渐变显示。
class FadeInNetworkImage extends StatelessWidget {
  const FadeInNetworkImage({
    super.key,
    required this.url,
    this.fit = BoxFit.contain,
    this.errorBuilder,
    this.cacheWidth,
    this.cacheHeight,
  });

  final String url;
  final BoxFit fit;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;
  final int? cacheWidth;
  final int? cacheHeight;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      fit: fit,
      cacheWidth: cacheWidth,
      cacheHeight: cacheHeight,
      // 无论图片是否已缓存（同步加载），都从 0 → 1 渐显
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          builder: (context, v, _) => Opacity(opacity: v, child: child),
        );
      },
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return const AppLoadingIndicator();
      },
      errorBuilder: errorBuilder,
    );
  }
}
