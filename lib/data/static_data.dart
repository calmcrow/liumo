// SPDX-License-Identifier: GPL-3.0-or-later

// 静态兜底数据：宫格配置、书体、名家、印谱/合辑、字典部首索引。
// 这些名称取自截图，仅作 UI 展示；不含账号/社交/课程入口。

class StaticData {
  static const scripts = <String>['楷', '行', '草', '隶', '篆'];
  static const jiziCategories = <String>['诗文', '名句', '对联', '作品'];

  /// 首页功能宫格：保留可离线/本地实现的功能。
  static const homeEntries = <HomeEntry>[
    HomeEntry('字典', 'dictionary'),
    HomeEntry('碑帖', 'stele'),
    HomeEntry('集字', 'jizi'),
  ];

  static const masters = <String>['王羲之', '颜真卿', '赵孟頫', '柳公权', '欧阳询', '褚遂良'];

  static const sealBooks = <String>[
    '飞鸿堂印谱',
    '学山堂印谱',
    '赖古堂印谱',
    '印史',
    '秦汉印统',
    '秦汉印钮',
  ];

  static const compilations = <String>[
    '获奖作品集',
    '集字作品',
    '扇面',
    '春联',
    '福字',
    '四字吉语',
  ];

  /// 简易繁→简映射（仅覆盖常用集字场景，不是完整转换表）。
  static const Map<String, String> traditionalToSimplified = <String, String>{
    '書': '书',
    '國': '国',
    '學': '学',
    '東': '东',
    '時': '时',
    '實': '实',
    '體': '体',
    '對': '对',
    '聯': '联',
    '詩': '诗',
    '詞': '词',
    '句': '句',
    '風': '风',
    '雲': '云',
    '龍': '龙',
    '鳳': '凤',
    '蘭': '兰',
    '亭': '亭',
    '義': '义',
    '獻': '献',
    '經': '经',
    '練': '练',
    '習': '习',
    '畫': '画',
    '寫': '写',
    '讀': '读',
    '樂': '乐',
    '慶': '庆',
    '歸': '归',
    '還': '还',
    '過': '过',
    '進': '进',
    '與': '与',
    '無': '无',
    '爲': '为',
    '會': '会',
  };

  /// 部首索引（示例，可按需扩充）。
  static const Map<String, List<String>> radicals = <String, List<String>>{
    '一': ['一', '二', '三', '上', '下'],
    '丨': ['中', '十', '千'],
    '丶': ['主', '永', '文'],
    '彳': ['行', '徐', '得'],
    '木': ['木', '林', '森'],
    '水': ['永', '水', '江'],
  };

  /// 结构索引（示例）。
  static const Map<String, List<String>> structures = <String, List<String>>{
    '独体': ['永', '人', '之'],
    '左右': ['林', '得', '江'],
    '上下': ['兰', '亭', '字'],
    '包围': ['国', '园', '图'],
  };

  static String simplify(String text) {
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(traditionalToSimplified[ch] ?? ch);
    }
    return buffer.toString();
  }
}

class HomeEntry {
  const HomeEntry(this.label, this.key, {this.note = ''});
  final String label;
  final String key;
  final String note;
}
