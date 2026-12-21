// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/remote_api.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'video_player_page.dart';
import 'word_detail_page.dart';

/// 老师示范视频列表页：点「入驻名师」中的老师后打开。
/// 每个条目是该老师的一个示范视频（点击进视频播放页）。
class TeacherVideosPage extends StatefulWidget {
  const TeacherVideosPage({
    super.key,
    required this.teacherId,
    required this.teacherName,
    this.teacherTitle = '',
    this.avatar = '',
  });
  final int teacherId;
  final String teacherName;
  final String teacherTitle;
  final String avatar;

  @override
  State<TeacherVideosPage> createState() => _TeacherVideosPageState();
}

class _TeacherVideosPageState extends State<TeacherVideosPage> {
  Future<List<TeacherVideoItem>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = context.read<AppState>().repo.teacherVideos(widget.teacherId);
  }

  /// Video entries from the API carry no title, so resolve the rubbing's
  /// standard cover and title for each entry (cached in the repository).
  final Map<int, Rubbing> _meta = <int, Rubbing>{};
  final Set<int> _metaInFlight = <int>{};

  void _loadMeta(List<TeacherVideoItem> list) {
    final repo = context.read<AppState>().repo;
    for (final v in list) {
      // Skip entries already resolved or currently being fetched; failures
      // are retried on the next rebuild of this list.
      if (_meta.containsKey(v.rubbingId)) continue;
      if (!_metaInFlight.add(v.rubbingId)) continue;
      repo
          .rubbingMeta(v.rubbingId)
          .then((m) {
            if (!mounted) return;
            setState(() => _meta[v.rubbingId] = m);
          })
          .catchError((_) {})
          .whenComplete(() {
            _metaInFlight.remove(v.rubbingId);
          });
    }
  }

  void _reload() => setState(_load);

  /// Open the 大字页面 of the video's rubbing. Playing happens from there;
  /// this keeps the entry flow identical to the home demo-video row.
  Future<void> _openVideo(TeacherVideoItem v) async {
    if (v.direct) {
      // Direct-link courses (succinctly) still open the rubbing word page when
      // possible; fall back to the dedicated player when no rubbing is known.
      final words = v.rubbingId > 0
          ? await context.read<AppState>().repo.words(v.rubbingId)
          : const <WordItem>[];
      if (!mounted) return;
      if (words.isEmpty) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => VideoPlayerPage(
              rubbingId: '',
              wordsId: '',
              word: v.videoName,
              repo: context.read<AppState>().repo,
              directUrl: v.videoUrl,
              videoTitle: v.videoName,
            ),
          ),
        );
        return;
      }
      final w = words.first;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => WordDetailPage(
            word: w.word,
            hdPic: w.hdPic,
            emptyPic: w.emptyPic,
            repo: context.read<AppState>().repo,
            rubbingId: v.rubbingId.toString(),
            wordsId: w.wid.toString(),
            allWords: words,
            rubbingTitle: _meta[v.rubbingId]?.title ?? v.videoName,
          ),
        ),
      );
      return;
    }
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: AppLoadingIndicator()),
    );
    try {
      final repo = context.read<AppState>().repo;
      final list = await repo.words(v.rubbingId);
      if (!mounted) return;
      Navigator.of(context).pop();
      if (list.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('该碑帖暂无单字')));
        return;
      }
      final w = list.first;
      final meta =
          _meta[v.rubbingId] ??
          await repo
              .rubbingMeta(v.rubbingId)
              .catchError((_) => Rubbing(id: 0, title: ''));
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => WordDetailPage(
            word: w.word,
            hdPic: w.hdPic,
            emptyPic: w.emptyPic,
            repo: repo,
            rubbingId: v.rubbingId.toString(),
            wordsId: w.wid.toString(),
            allWords: list,
            rubbingTitle: meta.title.isEmpty ? w.word : meta.title,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('加载失败，请重试')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.teacherName} 的示范视频')),
      body: AsyncView<List<TeacherVideoItem>>(
        future: _future,
        onRetry: _reload,
        builder: (list) {
          _loadMeta(list);
          if (list.isEmpty) {
            return Center(
              child: Text(
                '暂无示范视频',
                style: const TextStyle(color: AppTheme.inkLight, fontSize: 13),
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 0.72,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final v = list[i];
              return InkWell(
                onTap: () => _openVideo(v),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            // Wait for the rubbing meta and load its cover
                            // exactly once; showing the video screenshot in
                            // between caused a visible double-image flicker.
                            child: _meta.containsKey(v.rubbingId)
                                ? RubbingImage(
                                    url: ApiClient.imageUrl(
                                      _meta[v.rubbingId]!.pic,
                                    ),
                                    radius: 8,
                                  )
                                : const ColoredBox(
                                    color: Color(0xFFEFEAE1),
                                    child: Center(
                                      child: Icon(
                                        Icons.auto_stories,
                                        color: AppTheme.gold,
                                        size: 28,
                                      ),
                                    ),
                                  ),
                          ),
                          const Center(
                            child: Icon(
                              Icons.play_circle_fill,
                              color: Colors.white70,
                              size: 44,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _meta[v.rubbingId]?.title ?? v.videoName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.ink,
                        ),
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
