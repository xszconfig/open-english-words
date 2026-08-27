import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openenglish_words/core/fireworks.dart';
import 'package:openenglish_words/core/trophy_spotlight.dart';

void main() {
  testWidgets('庆典动画：持续渲染不崩溃，点击触发 onDone', (tester) async {
    var done = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FireworksOverlay(onDone: () => done++),
      ),
    ));
    // 动画循环推进（覆盖彩纸球开场 + 彩带落地 + 礼花发射阶段）
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(FireworksOverlay));
    await tester.pump();
    expect(done, 1);
  });

  testWidgets('庆典动画：自定义文案展示', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FireworksOverlay(onDone: () {}, caption: '🎆 答对啦！点一下继续'),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('🎆 答对啦！点一下继续'), findsOneWidget);
  });

  testWidgets('满分聚光灯：渲染奖杯与光束不崩溃，点击触发 onDone', (tester) async {
    var done = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TrophySpotlightOverlay(
          onDone: () => done++,
          caption: '🎆 满分！你是单词小天才！点一下收工',
        ),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('🏆'), findsOneWidget);

    await tester.tap(find.byType(TrophySpotlightOverlay));
    await tester.pump();
    expect(done, 1);
  });
}
