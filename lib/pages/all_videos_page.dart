// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/remote_api.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'word_detail_page.dart';

/// All demonstration videos (the "more" target of the home video row).
class AllVideosPage extends StatelessWidget {
  const AllVideosPage({super.key, required this.videos});
  final Future<List<TeacherVideo>> videos;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('示范视频')),
      body: AsyncView<List<TeacherVideo>>(
        future: videos,
        builder: (list) => list.isEmpty
            ? const Center(
                child: Text(
                  '暂无示范视频',
                  style: TextStyle(color: AppTheme.inkLight),
                ),
              )
            : GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisExtent: 200,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final v = list[i];
                  return InkWell(
                    onTap: () => _open(context, v),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: RubbingImage(
                                  url: ApiClient.imageUrl(v.pic),
                                  radius: 10,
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
                        const SizedBox(height: 6),
                        Text(
                          v.title.isEmpty ? v.name : v.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.ink,
                          ),
                        ),
                        Text(
                          v.name,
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
              ),
      ),
    );
  }

  Future<void> _open(BuildContext context, TeacherVideo v) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: AppLoadingIndicator()),
    );
    try {
      final repo = context.read<AppState>().repo;
      final words = await repo
          .words(v.rubbingId)
          .catchError((_) => <WordItem>[]);
      if (!context.mounted) return;
      Navigator.of(context).pop();
      if (words.isEmpty) return;
      final w = words.first;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => WordDetailPage(
            word: w.word,
            hdPic: w.hdPic,
            emptyPic: w.emptyPic,
            repo: repo,
            rubbingId: v.rubbingId.toString(),
            wordsId: w.wid.toString(),
            allWords: words,
            rubbingTitle: v.name,
          ),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      Navigator.of(context).pop();
    }
  }
}
