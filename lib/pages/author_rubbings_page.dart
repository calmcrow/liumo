// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/remote_api.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'rubbing_browse_page.dart';
import 'video_player_page.dart';

/// 单个书家的碑帖列表页。
/// 点击碑帖卡片进碑帖详情；「单字」进单字网格；「示范」进视频。
class AuthorRubbingsPage extends StatefulWidget {
  const AuthorRubbingsPage({
    super.key,
    required this.authorName,
    this.authorId = 0,
  });
  final String authorName;
  final int authorId;

  @override
  State<AuthorRubbingsPage> createState() => _AuthorRubbingsPageState();
}

class _AuthorRubbingsPageState extends State<AuthorRubbingsPage> {
  Future<List<Rubbing>>? _all;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final repo = context.read<AppState>().repo;
    if (widget.authorId > 0) {
      _all = repo.authorRubbings(widget.authorId);
    } else {
      // 没有 id 时退回精选过滤（兼容旧入口）
      _all = repo.sortContent(type: 1, perPage: 200).then((p) => p.items);
    }
  }

  void _reload() => setState(_load);

  void _openBrowse(Rubbing r) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RubbingBrowsePage(rubbingId: r.id, title: r.title),
      ),
    );
  }

  void _openVideo(Rubbing r) {
    late final BuildContext dialogContext;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        dialogContext = context;
        return const Center(child: AppLoadingIndicator());
      },
    );
    final repo = context.read<AppState>().repo;
    void closeLoading() {
      if (dialogContext.mounted &&
          ModalRoute.of(dialogContext)?.isCurrent == true) {
        Navigator.of(dialogContext).pop();
      }
    }

    repo
        .words(r.id)
        .then((list) {
          if (!mounted) return;
          closeLoading();
          if (list.isEmpty) return;
          final w = list.first;
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VideoPlayerPage(
                rubbingId: r.id.toString(),
                wordsId: w.wid.toString(),
                word: w.word,
                repo: repo,
              ),
            ),
          );
        })
        .catchError((_) {
          if (!mounted) return;
          closeLoading();
        });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.authorName)),
      body: AsyncView<List<Rubbing>>(
        future: _all!,
        onRetry: _reload,
        builder: (items) {
          final matched = widget.authorId > 0
              ? items
              : items
                    .where(
                      (r) =>
                          r.author == widget.authorName ||
                          r.author.contains(widget.authorName),
                    )
                    .toList();
          if (matched.isEmpty) {
            return Center(
              child: Text(
                '暂无「${widget.authorName}」的碑帖',
                style: const TextStyle(color: AppTheme.inkLight, fontSize: 13),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: matched.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final r = matched[i];
              return InkWell(
                onTap: () => _openBrowse(r),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: <Widget>[
                      RubbingImage(
                        url: ApiClient.imageUrl(r.pic),
                        width: 78,
                        height: 92,
                        radius: 8,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              r.title,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              r.author.isEmpty ? widget.authorName : r.author,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.inkLight,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                if (r.wordCount > 0)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: RoundAction(
                                      label: '单字',
                                      onTap: () => _openBrowse(r),
                                    ),
                                  ),
                                if (r.hasVideo > 0)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: RoundAction(
                                      label: '示范',
                                      onTap: () => _openVideo(r),
                                    ),
                                  ),
                                if (r.wordCount == 0 && r.hasVideo == 0)
                                  const Text(
                                    '暂无可浏览内容',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.inkLight,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
