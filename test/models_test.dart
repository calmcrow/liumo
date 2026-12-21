// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:liumo/core/api_client.dart';
import 'package:liumo/models/models.dart';

void main() {
  group('ApiImage', () {
    test('encodes non-ASCII path segments and preserves URL structure', () {
      expect(
        ApiImage.encodeUrl('https://example.com/碑帖/a 1.jpg?x=1'),
        'https://example.com/%E7%A2%91%E5%B8%96/a 1.jpg?x=1',
      );
    });

    test('handles null and already absolute URLs', () {
      expect(ApiImage.encodeUrl(null), isEmpty);
      expect(ApiImage.encodeUrl('/字.jpg'), '/%E5%AD%97.jpg');
    });
  });

  group('model parsing', () {
    test('accepts numeric strings and does not use category as author', () {
      final rubbing = Rubbing.fromJson(<String, dynamic>{
        'id': '42',
        'ruTitle': '灵飞经',
        'ahthor_name': '简牍',
        'ru_auther_name': '钟绍京',
        'word_one_count': '685',
        'is_one_video': '1',
      });
      expect(rubbing.id, 42);
      expect(rubbing.author, '钟绍京');
      expect(rubbing.wordCount, 685);
      expect(rubbing.hasVideo, 1);
    });

    test('keeps page picture variants distinct', () {
      final page = RubbingPageImage.fromJson(<String, dynamic>{
        'id': '7',
        'sort': '2',
        'pic': 'https://example.com/page.jpg?old=1',
        'wide': '1200',
        'high': '800',
      });
      expect(page.id, 7);
      expect(page.pic, contains('1500x'));
      expect(page.picFast, contains('750x'));
      expect(page.wide / page.high, 1.5);
    });

    test('parses local works with stable timestamps', () {
      final original = JiziWork(
        id: 'work',
        text: '书',
        script: '楷',
        imageUrls: const <String>['image'],
        createdAt: DateTime.fromMillisecondsSinceEpoch(1234),
      );
      final restored = JiziWork.fromJson(original.toJson());
      expect(restored.id, original.id);
      expect(restored.createdAt, original.createdAt);
      expect(restored.imageUrls, original.imageUrls);
    });
  });

  test('coordinate bounds include neighbouring page boundaries', () {
    final bounds = PageCoordBounds.fromWords(
      <WordCoord>[
        WordCoord(id: 1, name: '一', x1: 10, x2: 20, y1: 5, y2: 30),
        WordCoord(id: 2, name: '二', x1: 5, x2: 30, y1: 2, y2: 20),
      ],
      leftBoundary: 0,
      rightBoundary: 40,
    );
    expect(bounds.minX, 0);
    expect(bounds.maxX, 40);
    expect(bounds.maxY, closeTo(30.45, 0.0001));
  });
}
