// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/remote_api.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../widgets/common.dart';

/// 印谱卷浏览页：该卷全部页图，左右滑动 + 底部页码目录。
class ImprintRollPage extends StatefulWidget {
  const ImprintRollPage({
    super.key,
    required this.rollId,
    required this.title,
    this.imprintTitle = '',
  });
  final int rollId;
  final String title;
  final String imprintTitle;

  @override
  State<ImprintRollPage> createState() => _ImprintRollPageState();
}

class _ImprintRollPageState extends State<ImprintRollPage> {
  late final Repository _repo;
  Future<List<String>>? _future;
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _repo = context.read<AppState>().repo;
    _future = _repo.imprintRollPages(widget.rollId);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _future = _repo.imprintRollPages(widget.rollId);
    });
  }

  /// 底部目录：页码缩略图，点击跳转。
  void _showCatalog(int total) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFEDE6D8),
      builder: (context) => SafeArea(
        child: Container(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List<Widget>.generate(total, (i) {
                final active = i == _currentPage;
                return GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    if (_pageController.hasClients) {
                      _pageController.jumpToPage(i);
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: active ? AppTheme.seal : Colors.transparent,
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(
                          width: 66,
                          height: 90,
                          child: RubbingImage(
                            url: ApiClient.imageUrl(_urlAt(i)),
                            radius: 4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  /// 目录里取第 i 页 URL（从 future 缓存；这里用简单方式：FutureBuilder 外部保存）
  String _urlAt(int i) => _cachedUrls.isNotEmpty
      ? _cachedUrls[i.clamp(0, _cachedUrls.length - 1)]
      : '';

  List<String> _cachedUrls = const <String>[];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: AsyncView<List<String>>(
        future: _future,
        onRetry: _reload,
        builder: (urls) {
          if (urls.isEmpty) {
            return const Center(
              child: Text('暂无内容', style: TextStyle(color: AppTheme.inkLight)),
            );
          }
          _cachedUrls = urls;
          return Stack(
            children: <Widget>[
              PageView.builder(
                controller: _pageController,
                itemCount: urls.length,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemBuilder: (context, i) {
                  return InteractiveViewer(
                    maxScale: 5.0,
                    child: Center(
                      child: Image.network(
                        urls[i],
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, progress) =>
                            progress == null
                            ? child
                            : const Center(child: AppLoadingIndicator()),
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(
                            Icons.broken_image,
                            size: 48,
                            color: AppTheme.inkLight,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              Positioned(
                top: 8,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_currentPage + 1} / ${urls.length}',
                    style: const TextStyle(fontSize: 12, color: Colors.white),
                  ),
                ),
              ),
              Positioned(
                bottom: 16,
                left: 0,
                right: 0,
                child: Center(
                  child: ElevatedButton.icon(
                    onPressed: () => _showCatalog(urls.length),
                    icon: const Icon(Icons.list_alt, size: 18),
                    label: const Text('目录'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
