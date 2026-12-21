// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../data/static_data.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import 'jizi_result_page.dart';

class JiziPage extends StatefulWidget {
  const JiziPage({super.key});
  @override
  State<JiziPage> createState() => _JiziPageState();
}

class _JiziPageState extends State<JiziPage> {
  final _text = TextEditingController();
  String _category = StaticData.jiziCategories.first;
  String _script = StaticData.scripts.first;
  List<JiziWork> _works = const <JiziWork>[];

  @override
  void initState() {
    super.initState();
    _reloadWorks();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _reloadWorks() {
    setState(() => _works = context.read<AppState>().store.works());
  }

  void _clearPunctuation() {
    final cleaned = _text.text.replaceAll(
      RegExp(r'''[.,!?;:，。！？；：、"'\n\r]'''),
      '',
    );
    _text.text = cleaned;
  }

  void _splitLines() {
    final chars = _text.text.replaceAll(RegExp(r'\s'), '').split('');
    _text.text = chars.join('\n');
  }

  void _simplify() {
    _text.text = StaticData.simplify(_text.text);
  }

  void _generate() {
    final input = _text.text.replaceAll(RegExp(r'\s'), '').trim();
    if (input.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请先输入要集字的内容')));
      return;
    }
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => JiziResultPage(
              text: input,
              script: _script,
              category: _category,
              repo: context.read<AppState>().repo,
            ),
          ),
        )
        .then((_) => _reloadWorks());
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: <Widget>[
        ChipRow(
          items: StaticData.jiziCategories,
          selected: _category,
          onChanged: (v) => setState(() => _category = v),
        ),
        ChipRow(
          items: StaticData.scripts,
          selected: _script,
          onChanged: (v) => setState(() => _script = v),
        ),
        PaperCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _text,
                maxLines: 9,
                maxLength: 200,
                decoration: const InputDecoration(
                  hintText: '写下想要集字创作的内容',
                  border: InputBorder.none,
                  counterText: '',
                ),
                style: const TextStyle(
                  fontSize: 17,
                  height: 1.6,
                  color: AppTheme.ink,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '${_text.text.length}/200',
                  style: const TextStyle(
                    color: AppTheme.inkLight,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: <Widget>[
              Expanded(child: _smallButton('清除标点', _clearPunctuation)),
              const SizedBox(width: 8),
              Expanded(child: _smallButton('分行', _splitLines)),
              const SizedBox(width: 8),
              Expanded(child: _smallButton('繁 → 简', _simplify)),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: _generate,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.gold,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('生成集字', style: TextStyle(fontSize: 13)),
                ),
              ),
            ],
          ),
        ),
        const SectionTitle(title: '我的集字'),
        _worksGrid(),
      ],
    );
  }

  Widget _smallButton(String label, VoidCallback onTap) => OutlinedButton(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: BorderSide(color: Colors.grey.shade200),
      padding: const EdgeInsets.symmetric(vertical: 12),
    ),
    child: Text(
      label,
      style: const TextStyle(fontSize: 12, color: AppTheme.ink),
    ),
  );

  Widget _worksGrid() {
    if (_works.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Container(
          height: 180,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Icon(Icons.add, size: 40, color: AppTheme.goldDark),
              const SizedBox(height: 10),
              const Text('新建集字', style: TextStyle(color: AppTheme.inkLight)),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  context.read<AppState>().tab = 0;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('在输入框写内容后点「生成集字」')),
                  );
                },
                child: const Text('去首页输入'),
              ),
            ],
          ),
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisExtent: 150,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: _works.length + 1,
      itemBuilder: (context, i) {
        if (i == _works.length) {
          return InkWell(
            onTap: () {
              context.read<AppState>().tab = 0;
            },
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(Icons.add, color: AppTheme.goldDark),
                  SizedBox(height: 6),
                  Text(
                    '新建集字',
                    style: TextStyle(fontSize: 12, color: AppTheme.inkLight),
                  ),
                ],
              ),
            ),
          );
        }
        final w = _works[i];
        return InkWell(
          onLongPress: () async {
            await context.read<AppState>().store.deleteWork(w.id);
            _reloadWorks();
          },
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            padding: const EdgeInsets.all(6),
            child: Column(
              children: <Widget>[
                Expanded(
                  child: GridView.count(
                    crossAxisCount: 3,
                    physics: const NeverScrollableScrollPhysics(),
                    children: w.imageUrls
                        .take(9)
                        .map((url) => RubbingImage(url: url, radius: 4))
                        .toList(),
                  ),
                ),
                Text(
                  w.text.length > 10 ? '${w.text.substring(0, 10)}…' : w.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: AppTheme.ink),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
