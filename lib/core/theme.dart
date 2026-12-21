// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

/// 仿原 App 的米白 + 棕金配色（配色为近似，非原素材）。
class AppTheme {
  static const Color paper = Color(0xFFF7F5F0);
  static const Color card = Colors.white;
  static const Color ink = Color(0xFF3A3230);
  static const Color inkLight = Color(0xFF9C9188);
  static const Color gold = Color(0xFFB79A65);
  static const Color goldDark = Color(0xFF8F7442);
  static const Color seal = Color(0xFFB4453B);

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor: gold, primary: goldDark),
      // 显式指定中文字体回退链：Linux 桌面默认 fallback 可能命中缺字形的字体，
      // 导致简介等长文本显示为方块（tofu）。
      textTheme: base.textTheme.apply(
        bodyColor: ink,
        displayColor: ink,
        fontFamilyFallback: const <String>[
          'Noto Sans CJK SC',
          'Noto Sans CJK TC',
          'PingFang SC',
          'WenQuanYi Micro Hei',
          'sans-serif',
        ],
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: true,
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: Color(0xFFE9E1D2),
        elevation: 1,
      ),
    );
  }
}

/// 圆角白卡片容器，避免依赖随 Flutter 版本变化的 CardTheme 类型。
class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.onTap,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return card;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: card,
    );
  }
}

/// 章节标题 + 右侧「更多」。
class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.onMore});
  final String title;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const Spacer(),
          if (onMore != null)
            GestureDetector(
              onTap: onMore,
              child: const Text(
                '更多 ›',
                style: TextStyle(fontSize: 13, color: AppTheme.inkLight),
              ),
            ),
        ],
      ),
    );
  }
}
