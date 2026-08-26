import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openenglish_words/core/fireworks.dart';

void main() {
  testWidgets('庆典动画：持续渲染不崩溃，点击触发 onDone', (tester) async {
    var done = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FireworksOverlay(onDone: () => done++),
      ),
    ));
    // 动画循环推进 1.5 秒（期间持续生成纸片与礼炮）
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(tester.takeException(), isNull);

    // 点击任意位置 → 结束
    await tester.tap(find.byType(FireworksOverlay));
    await tester.pump();
    expect(done, 1);
  });

  testWidgets('自定义文案展示', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FireworksOverlay(onDone: () {}, caption: '🎆 答对啦！点一下继续'),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('🎆 答对啦！点一下继续'), findsOneWidget);
  });
}
