import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models.dart';
import '../core/state.dart';

/// 结果卡片页：贴纸 + 英文名 + 多语言 + 例句 + 发音 + 保存。
class ResultPage extends ConsumerWidget {
  final String photoPath;
  final String stickerPath;
  final RecognizeOutcome outcome;
  final String? cutoutWarning;
  final bool viewOnly; // 从贴纸墙查看时禁止保存/重拍

  const ResultPage({
    super.key,
    required this.photoPath,
    required this.stickerPath,
    required this.outcome,
    this.cutoutWarning,
    this.viewOnly = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = outcome.result;
    final settings = ref.watch(settingsProvider);
    final saving = ValueNotifier<bool>(false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('新词汇'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 贴纸
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.file(
                    File(stickerPath),
                    height: 240,
                    width: 240,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Container(
                      height: 240,
                      width: 240,
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.image_outlined,
                          size: 64, color: Colors.grey),
                    ),
                  ),
                ),
              ),
            ),
            if (cutoutWarning != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(cutoutWarning!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12, color: Colors.orange.shade800)),
              ),
            if (outcome.warning != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(outcome.warning!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12, color: Colors.orange.shade800)),
              ),
            const SizedBox(height: 24),

            // 英文名 + Mock 徽标
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: Text(
                    r.english.isEmpty ? '未识别' : r.english,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 40, fontWeight: FontWeight.w800),
                  ),
                ),
                if (r.isMock)
                  Container(
                    margin: const EdgeInsets.only(left: 8, top: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade100,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.shade300),
                    ),
                    child: const Text('[示例]',
                        style: TextStyle(fontSize: 12, color: Colors.brown)),
                  ),
              ],
            ),
            if (r.phonetic.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(r.phonetic,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 18, color: Colors.grey)),
              ),
            const SizedBox(height: 20),

            // 多语言译名
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final lang in settings.langs)
                  if (r.translations[lang] != null)
                    Chip(
                      avatar: Text(lang.toUpperCase(),
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade800)),
                      label: Text(r.translations[lang]!,
                          style: const TextStyle(fontSize: 16)),
                    ),
              ],
            ),
            const SizedBox(height: 20),

            // 例句
            if (r.example['en'] != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('例句',
                          style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600)),
                      const SizedBox(height: 8),
                      Text(r.example['en']!,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w500)),
                      if (r.example['zh'] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(r.example['zh']!,
                              style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.grey.shade700)),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 24),

            // 操作
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => ref
                        .read(ttsServiceProvider)
                        .speak(r.english, 'en'),
                    icon: const Icon(Icons.volume_up),
                    label: const Text('发音'),
                  ),
                ),
                if (!viewOnly) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: saving,
                      builder: (context, isSaving, _) =>
                          FilledButton.icon(
                        onPressed: isSaving
                            ? null
                            : () async {
                                saving.value = true;
                                try {
                                  await ref
                                      .read(wordsProvider.notifier)
                                      .add(WordEntry(
                                        english: r.english,
                                        phonetic: r.phonetic,
                                        translations: r.translations,
                                        example: r.example,
                                        photoPath: photoPath,
                                        stickerPath: stickerPath,
                                        confidence: r.confidence,
                                        modelUsed: r.modelUsed,
                                        isMock: r.isMock,
                                        createdAt: DateTime.now(),
                                      ));
                                  if (context.mounted) {
                                    Navigator.of(context)
                                        .popUntil((route) => route.isFirst);
                                  }
                                } finally {
                                  saving.value = false;
                                }
                              },
                        icon: const Icon(Icons.bookmark_add),
                        label: const Text('存入贴纸墙'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (!viewOnly)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('重拍一张'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
