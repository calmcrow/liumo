// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// 关于页：显示 GPLv3 声明、无账号说明、第三方许可入口。
class AboutPage extends StatefulWidget {
  const AboutPage({super.key});
  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  String _licensePreview = '加载中…';

  @override
  void initState() {
    super.initState();
    rootBundle
        .loadString('assets/LICENSE')
        .then((s) {
          if (mounted) {
            final end = s.length > 600 ? 600 : s.length;
            setState(() => _licensePreview = s.substring(0, end));
          }
        })
        .catchError((_) {
          if (mounted) {
            setState(() => _licensePreview = 'GPLv3（详见项目根目录 LICENSE）');
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('关于')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          const ListTile(
            leading: Icon(Icons.auto_stories, color: AppTheme.goldDark),
            title: Text('劉墨'),
            subtitle: Text('留下墨迹，传承千年。无账号 · 无社交 · 无付费 · 数据本地保存'),
          ),
          const Divider(),
          const Text(
            '开源协议：GPLv3',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            _licensePreview,
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.inkLight,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '本项目源码按 GPLv3 发布；发布二进制时请同时提供对应源码。',
            style: TextStyle(fontSize: 13, color: AppTheme.ink),
          ),
          const SizedBox(height: 12),
          const Text(
            '碑帖图片与视频来自公开网络，版权归原权利人，本项目不随包分发。',
            style: TextStyle(fontSize: 13, color: AppTheme.ink),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('开源组件'),
            subtitle: const Text('许可与项目地址'),
            onTap: () => _showText(context, '开源组件', '''
本应用基于以下开源组件构建：

Flutter SDK — BSD-3-Clause
  https://github.com/flutter/flutter
  Google 的跨平台 UI 框架。

material_ui — BSD-3-Clause
  https://pub.dev/packages/material_ui
  Material 3 组件与主题。

http — BSD-3-Clause
  https://pub.dev/packages/http
  HTTP 客户端。

crypto — BSD-3-Clause
  https://pub.dev/packages/crypto
  MD5 等散列算法（公共参数生成）。

provider — MIT
  https://pub.dev/packages/provider
  状态管理。

shared_preferences — BSD-3-Clause
  https://pub.dev/packages/shared_preferences
  键值本地持久化（收藏/历史）。

shared_preferences_android — BSD-3-Clause
  https://pub.dev/packages/shared_preferences_android
  Android 偏好存储后端。

path_provider — BSD-3-Clause
  https://pub.dev/packages/path_provider
  平台目录定位（下载/文档）。

video_player — BSD-3-Clause
  https://pub.dev/packages/video_player
  视频播放（移动端）。

本项目源码 — GPL-3.0-or-later
  https://github.com/calmcrow/liumo
  全部业务代码以 GPLv3+ 发布。

⚠️ 本项目仅供学习研究；内容版权归原权利人。
'''),
          ),
        ],
      ),
    );
  }

  void _showText(BuildContext context, String title, String text) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Text(text, style: const TextStyle(fontSize: 13)),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }
}
