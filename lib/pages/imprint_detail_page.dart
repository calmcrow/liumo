// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/remote_api.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'imprint_roll_page.dart';

/// 印谱详情页：印谱简介 + 卷列表（每卷一张页图，点击全屏看图）。
class ImprintDetailPage extends StatefulWidget {
  const ImprintDetailPage({
    super.key,
    required this.imprintId,
    required this.title,
  });
  final int imprintId;
  final String title;

  @override
  State<ImprintDetailPage> createState() => _ImprintDetailPageState();
}

class _ImprintDetailPageState extends State<ImprintDetailPage> {
  late final Repository _repo;
  late Future<ImprintDetail>? _future;

  @override
  void initState() {
    super.initState();
    _repo = context.read<AppState>().repo;
    _future = _repo.imprintDetail(widget.imprintId);
  }

  void _reload() {
    setState(() {
      _future = _repo.imprintDetail(widget.imprintId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: AsyncView<ImprintDetail>(
        future: _future,
        onRetry: _reload,
        builder: (d) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              if (d.synopsis.isNotEmpty)
                Text(
                  d.synopsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.inkLight,
                    height: 1.7,
                  ),
                ),
              if (d.synopsis.isNotEmpty) const SizedBox(height: 16),
              Text(
                '共 ${d.rolls.length} 卷',
                style: const TextStyle(fontSize: 13, color: AppTheme.inkLight),
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 160,
                  mainAxisExtent: 180,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: d.rolls.length,
                itemBuilder: (context, i) {
                  final roll = d.rolls[i];
                  return InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ImprintRollPage(
                          rollId: roll.id,
                          title: roll.title,
                          imprintTitle: d.title,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: RubbingImage(
                            url: ApiClient.imageUrl(roll.cover),
                            radius: 8,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          roll.title,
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
            ],
          );
        },
      ),
    );
  }
}
