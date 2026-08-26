import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openenglish_words/core/models.dart';
import 'package:openenglish_words/core/state.dart';
import 'package:openenglish_words/features/wall_page.dart';

/// 老功能回测：贴纸墙必须能在任何日期分布的词条下正常渲染。
///
/// 历史事故：旧日期分组标题曾用 DateFormat('M月d日 EEEE','zh_CN')，
/// 中文 locale 未初始化 → 渲染抛异常 → release 白屏。
void main() {
  WordEntry entry({required int daysAgo, required int id}) => WordEntry(
        id: id,
        english: 'house',
        phonetic: '',
        translations: const {'zh': '房子'},
        example: const {},
        photoPath: '/nonexistent/p.jpg',
        stickerPath: '/nonexistent/s.png',
        confidence: 0.9,
        modelUsed: '',
        isMock: false,
        createdAt: DateTime.now().subtract(Duration(days: daysAgo)),
      );

  Widget wrap(List<WordEntry> words) => ProviderScope(
        overrides: [
          wordsProvider.overrideWith(
              (ref) => WordsNotifier()..state = words),
        ],
        child: const MaterialApp(home: WallPage()),
      );

  testWidgets('回测：3 天前的词条能正常渲染分组标题（不白屏）', (tester) async {
    await tester.pumpWidget(wrap([entry(daysAgo: 3, id: 1)]));
    await tester.pump();

    expect(find.textContaining('周'), findsOneWidget);
    expect(find.text('今天'), findsNothing);
    expect(find.text('昨天'), findsNothing);
  });

  testWidgets('回测：今天/昨天/更早的混合词条都能渲染', (tester) async {
    // 放大视口，让所有日期分组的 Sliver 都被构建
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap([
      entry(daysAgo: 0, id: 1),
      entry(daysAgo: 1, id: 2),
      entry(daysAgo: 5, id: 3),
      entry(daysAgo: 30, id: 4),
    ]));
    await tester.pump();

    expect(find.text('今天'), findsOneWidget);
    expect(find.text('昨天'), findsOneWidget);
    expect(find.textContaining('周'), findsNWidgets(2));
  });

  testWidgets('回测：空贴纸墙显示引导文案', (tester) async {
    await tester.pumpWidget(wrap(const []));
    await tester.pump();
    expect(find.text('贴纸墙还是空的'), findsOneWidget);
  });
}
