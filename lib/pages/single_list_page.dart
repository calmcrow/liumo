// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../core/remote_api.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'word_detail_page.dart';

/// 按部首/结构查询的字图列表页（对齐官方「按部首/结构查询」）。
/// 网格三列显示字图 + 碑帖名 + 书家，点击进单字详情。
class SingleListPage extends StatefulWidget {
  const SingleListPage({
    super.key,
    required this.title,
    required this.repo,
    this.radical,
    this.structure,
  });
  final String title;
  final Repository repo;
  final String? radical;
  final String? structure;

  @override
  State<SingleListPage> createState() => _SingleListPageState();
}

class _SingleListPageState extends State<SingleListPage> {
  Future<List<SingleWord>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = widget.repo.singleList(
      radical: widget.radical,
      structure: widget.structure,
    );
  }

  void _reload() => setState(_load);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: AsyncView<List<SingleWord>>(
        future: _future!,
        onRetry: _reload,
        builder: (list) {
          if (list.isEmpty) {
            return Center(
              child: Text(
                '${widget.title} 暂无收录的单字',
                style: const TextStyle(color: AppTheme.inkLight, fontSize: 13),
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 0.75,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final sw = list[i];
              return InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => WordDetailPage(
                        word: sw.word,
                        hdPic: sw.pic,
                        repo: widget.repo,
                      ),
                    ),
                  );
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: RubbingImage(
                          url: ApiClient.imageUrl(sw.pic),
                          radius: 8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      sw.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: AppTheme.ink),
                    ),
                    Text(
                      sw.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.inkLight,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
