// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/remote_api.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'word_detail_page.dart';

/// 碑帖详情：封面 + 单字列表。收藏为本地。
/// 单字列表用懒加载网格（划到哪加载到哪，不分页）。
class SteleDetailPage extends StatefulWidget {
  const SteleDetailPage({
    super.key,
    required this.rubbingId,
    required this.title,
  });
  final int rubbingId;
  final String title;

  @override
  State<SteleDetailPage> createState() => _SteleDetailPageState();
}

class _SteleDetailPageState extends State<SteleDetailPage> {
  late final Future<RubbingDetail> _detail;
  late final Future<List<WordItem>> _wordsFuture;

  List<WordItem> _all = const <WordItem>[];

  @override
  void initState() {
    super.initState();
    final repo = context.read<AppState>().repo;
    _detail = repo.rubbingDetail(widget.rubbingId);
    _wordsFuture = repo.words(widget.rubbingId).then((list) {
      _all = list;
      return list;
    });
  }

  /// 收藏/取消收藏：同时缓存碑帖标题与封面，供首页「我的碑帖」离线展示。
  Future<void> _toggleFavorite() async {
    final state = context.read<AppState>();
    try {
      await state.toggleFavoriteRubbing(
        widget.rubbingId,
        title: _detailInfo?['title'] ?? widget.title,
        pic: _detailInfo?['pic'] ?? '',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('保存收藏失败，请重试')));
      }
    }
  }

  Map<String, String>? _detailInfo;

  /// 网络失败后重试（DNS 抖动时点一下即可）。
  void _retry() {
    final repo = context.read<AppState>().repo;
    setState(() {
      _detail = repo.rubbingDetail(widget.rubbingId);
      _wordsFuture = repo.words(widget.rubbingId).then((list) {
        _all = list;
        return list;
      });
    });
  }

  void _openWord(WordItem word) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WordDetailPage(
          word: word.word,
          hdPic: word.hdPic,
          emptyPic: word.emptyPic,
          repo: context.read<AppState>().repo,
          rubbingId: widget.rubbingId.toString(),
          wordsId: word.wid.toString(),
          rubbingTitle: widget.title,
          allWords: _all,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fav = context.watch<AppState>().isFavorite(
      'rubbing:${widget.rubbingId}',
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: <Widget>[
          IconButton(
            icon: Icon(fav ? Icons.star : Icons.star_border),
            color: fav ? AppTheme.goldDark : AppTheme.ink,
            tooltip: '本地收藏',
            onPressed: _toggleFavorite,
          ),
        ],
      ),
      body: ListView(
        children: <Widget>[
          AsyncView<RubbingDetail>(
            future: _detail,
            onRetry: _retry,
            builder: (detail) {
              _detailInfo = <String, String>{
                'title': detail.info.title.isEmpty
                    ? widget.title
                    : detail.info.title,
                'pic': detail.info.pic,
              };
              return PaperCard(
                child: Row(
                  children: <Widget>[
                    RubbingImage(
                      url: ApiClient.imageUrl(detail.info.pic),
                      width: 96,
                      height: 110,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            detail.info.title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            detail.info.author.isEmpty
                                ? '佚名'
                                : detail.info.author,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppTheme.inkLight,
                            ),
                          ),
                          if (detail.introduce.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                detail.introduce,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.inkLight,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SectionTitle(title: '单字'),
          AsyncView<List<WordItem>>(
            future: _wordsFuture,
            onRetry: _retry,
            builder: (_) => _wordGrid(),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _wordGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisExtent: 104,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemBuilder: (context, i) {
        final w = _all[i];
        return InkWell(
          onTap: () => _openWord(w),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (w.pic.isNotEmpty)
                  RubbingImage(url: w.pic, width: 52, height: 52, radius: 6)
                else
                  const Icon(
                    Icons.help_outline,
                    color: AppTheme.inkLight,
                    size: 40,
                  ),
                const SizedBox(height: 4),
                Text(
                  w.word.isEmpty ? '字' : w.word,
                  style: const TextStyle(fontSize: 13, color: AppTheme.ink),
                ),
              ],
            ),
          ),
        );
      },
      itemCount: _all.length,
    );
  }
}
