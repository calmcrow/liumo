// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../core/remote_api.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'rubbing_browse_page.dart';

/// 分类内容的完整分页列表（精选 / 初学入门 / 各专题）。
class RubbingListPage extends StatefulWidget {
  const RubbingListPage({
    super.key,
    required this.title,
    required this.type,
    required this.id,
    required this.repo,
  });

  final String title;
  final int type;
  final int id;
  final Repository repo;

  @override
  State<RubbingListPage> createState() => _RubbingListPageState();
}

class _RubbingListPageState extends State<RubbingListPage> {
  late Future<RubbingPage> _page;
  int _pageNo = 1;
  static const int _perPage = 18;

  @override
  void initState() {
    super.initState();
    _page = _load(1);
  }

  Future<RubbingPage> _load(int pageNo) => widget.repo.sortContent(
    page: pageNo,
    type: widget.type,
    id: widget.id,
    perPage: _perPage,
  );

  void _refresh() => setState(() => _page = _load(_pageNo));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
            tooltip: '刷新',
          ),
        ],
      ),
      body: FutureBuilder<RubbingPage>(
        future: _page,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const AppLoadingIndicator();
          }
          if (snap.hasError || !snap.hasData) {
            return Center(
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
                      fontSize: 13,
                      color: AppTheme.inkLight,
                    ),
                  ),
                  TextButton(onPressed: _refresh, child: const Text('重试')),
                ],
              ),
            );
          }
          final data = snap.data!;
          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Row(
                  children: <Widget>[
                    Text(
                      '共 ${data.total} 本 · 第 ${data.currentPage} 页',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.inkLight,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      onPressed: data.currentPage > 1
                          ? () => setState(() {
                              _pageNo = data.currentPage - 1;
                              _page = _load(_pageNo);
                            })
                          : null,
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      onPressed: data.currentPage * _perPage < data.total
                          ? () => setState(() {
                              _pageNo = data.currentPage + 1;
                              _page = _load(_pageNo);
                            })
                          : null,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 150,
                    mainAxisExtent: 150,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: data.items.length,
                  itemBuilder: (context, i) {
                    final r = data.items[i];
                    return InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RubbingBrowsePage(
                            rubbingId: r.id,
                            title: r.title,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          RubbingImage(
                            url: ApiClient.imageUrl(r.pic),
                            width: 110,
                            height: 110,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            r.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.ink,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
