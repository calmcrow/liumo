// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/app_state.dart';
import 'core/theme.dart';
import 'pages/about_page.dart';
import 'pages/home_page.dart';
import 'pages/stele_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.create();
  runApp(
    ChangeNotifierProvider<AppState>(
      create: (_) => state,
      child: const ZsbtApp(),
    ),
  );
}

class ZsbtApp extends StatelessWidget {
  const ZsbtApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '劉墨',
      theme: AppTheme.light(),
      debugShowCheckedModeBanner: false,
      home: const MainShell(),
    );
  }
}

/// 底部 3 个主 Tab + 字典/关于入口（无「动态」「我的」账号 Tab）。
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  static const _pages = <Widget>[
    HomePage(),
    _ComingSoonPage('集字功能开发中，敬请期待'),
    StelePage(),
    // Dictionary UI is finished but hidden pending a data-source review;
    // the page code stays in dictionary_page.dart for future re-enablement.
    _ComingSoonPage('字典功能整理中，敬请期待'),
  ];
  static const _titles = <String>['首页', '集字', '碑帖', '字典'];

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        final index = state.tab.clamp(0, _pages.length - 1);
        return Scaffold(
          body: IndexedStack(index: index, children: _pages),
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) => state.tab = i,
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                label: '首页',
              ),
              NavigationDestination(
                icon: Icon(Icons.grid_view_outlined),
                label: '集字',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                label: '碑帖',
              ),
              NavigationDestination(icon: Icon(Icons.translate), label: '字典'),
            ],
          ),
          appBar: AppBar(
            title: Text(_titles[index]),
            actions: <Widget>[
              IconButton(
                tooltip: '关于',
                icon: const Icon(Icons.info_outline),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AboutPage()),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 占位页：功能未完成提示。
class _ComingSoonPage extends StatelessWidget {
  const _ComingSoonPage(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Icon(Icons.construction, size: 56, color: AppTheme.inkLight),
          const SizedBox(height: 16),
          Text(
            message,
            style: const TextStyle(fontSize: 15, color: AppTheme.inkLight),
          ),
        ],
      ),
    );
  }
}
