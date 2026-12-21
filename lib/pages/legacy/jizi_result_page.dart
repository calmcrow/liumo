// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../data/repository.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';

/// 生成集字：按书体从公开接口找单字图；这里以「精选碑帖」的字库为近似来源。
/// 说明：原 App 的书体筛选依赖更复杂的字库索引，本本地版用可用的公开字图拼版。
class JiziResultPage extends StatefulWidget {
  const JiziResultPage({
    super.key,
    required this.text,
    required this.script,
    required this.category,
    required this.repo,
  });

  final String text;
  final String script;
  final String category;
  final Repository repo;

  @override
  State<JiziResultPage> createState() => _JiziResultPageState();
}

class _JiziResultPageState extends State<JiziResultPage> {
  late final Future<List<WordItem>> _words;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    // 灵飞经（id=76）字库较全，作为本地版默认集字字库。
    _words = widget.repo.words(76);
  }

  Future<void> _save(List<WordItem> words) async {
    final chars = widget.text.split('');
    final byChar = <String, WordItem>{};
    for (final w in words) {
      byChar.putIfAbsent(w.word, () => w);
    }
    final urls = chars
        .map((c) => byChar[c]?.pic ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    if (urls.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('当前字库没有匹配的字，换个内容试试')));
      return;
    }
    await context.read<AppState>().store.saveWork(
      JiziWork(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        text: widget.text,
        script: widget.script,
        imageUrls: urls,
        createdAt: DateTime.now(),
        title: '${widget.category}·${widget.script}书',
      ),
    );
    if (!mounted) return;
    setState(() => _saved = true);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('已保存到本地「我的集字」')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('生成集字'),
        actions: <Widget>[
          TextButton(
            onPressed: _saved
                ? null
                : () async {
                    final words = await _words;
                    if (mounted) await _save(words);
                  },
            child: Text(
              _saved ? '已保存' : '保存',
              style: TextStyle(
                color: _saved ? AppTheme.inkLight : AppTheme.goldDark,
              ),
            ),
          ),
        ],
      ),
      body: AsyncView<List<WordItem>>(
        future: _words,
        builder: (words) {
          final byChar = <String, WordItem>{};
          for (final w in words) {
            byChar.putIfAbsent(w.word, () => w);
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Text(
                '${widget.category} · ${widget.script}书 · ${widget.text.length} 字',
                style: const TextStyle(color: AppTheme.inkLight, fontSize: 13),
              ),
              const SizedBox(height: 12),
              ...widget.text.split('').map((c) {
                final w = byChar[c];
                return ListTile(
                  leading: SizedBox(
                    width: 48,
                    height: 48,
                    child: w == null
                        ? const Icon(
                            Icons.help_outline,
                            color: AppTheme.inkLight,
                          )
                        : RubbingImage(url: w.pic, radius: 6),
                  ),
                  title: Text(
                    c,
                    style: const TextStyle(fontSize: 22, color: AppTheme.ink),
                  ),
                  subtitle: Text(
                    w == null ? '字库暂无此字' : '灵飞经 · 单字图',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.inkLight,
                    ),
                  ),
                );
              }),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _saved ? null : () => _save(words),
                icon: const Icon(Icons.save_outlined),
                label: Text(_saved ? '已保存' : '保存到我的集字'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.gold,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
