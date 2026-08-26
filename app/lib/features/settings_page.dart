import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_db.dart';
import '../core/config.dart';
import '../core/state.dart';

/// 设置页：API Key、模型档位、目标语言、Mock 开关、发音测试。
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late final TextEditingController _keyCtrl;
  int quizCount = 5;

  @override
  void initState() {
    super.initState();
    _keyCtrl = TextEditingController(
        text: ref.read(settingsProvider).apiKey);
    _loadQuizCount();
  }

  Future<void> _loadQuizCount() async {
    final v = int.tryParse(
            await AppDb.instance.getSetting('quiz_count') ?? '5') ??
        5;
    if (mounted) setState(() => quizCount = v);
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final hasBuiltin = AppConfig.builtinApiKey.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _section('识别（GLM 智谱）'),
          TextField(
            controller: _keyCtrl,
            obscureText: true,
            decoration: InputDecoration(
              labelText: 'API Key',
              hintText: hasBuiltin ? '已内置（构建时注入），留空则使用内置 key' : '粘贴你的 GLM API Key',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: const Icon(Icons.check),
                onPressed: () => notifier.update(
                    s.copyWith(apiKey: _keyCtrl.text.trim())),
              ),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: s.model,
            decoration: const InputDecoration(
              labelText: '模型档位',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: AppConfig.glmFlashModel,
                child: Text('glm-4v-flash（免费，默认）'),
              ),
              DropdownMenuItem(
                value: AppConfig.glmProModel,
                child: Text('glm-4.5v（更准，少量费用）'),
              ),
            ],
            onChanged: (v) {
              if (v != null) notifier.update(s.copyWith(model: v));
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('强制示例模式（不调用 API）'),
            subtitle: Text(
                hasBuiltin || s.apiKey.isNotEmpty
                    ? '当前已配置 key，正常走真实识别'
                    : '未配置 key 时自动使用示例模式'),
            value: s.mockOnly,
            onChanged: (v) => notifier.update(s.copyWith(mockOnly: v)),
          ),

          _section('目标语言'),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final e in AppConfig.allLangs.entries)
                FilterChip(
                  label: Text('${e.value}（${e.key}）'),
                  selected: s.langs.contains(e.key),
                  onSelected: (on) {
                    final next = [...s.langs];
                    if (on) {
                      if (!next.contains(e.key)) next.add(e.key);
                    } else {
                      next.remove(e.key);
                    }
                    notifier.update(s.copyWith(langs: next));
                  },
                ),
            ],
          ),

          _section('发音'),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.volume_up),
                  label: const Text('试听 "banana"'),
                  onPressed: () =>
                      ref.read(ttsServiceProvider).speak('banana', 'en'),
                ),
              ),
            ],
          ),

          _section('单词测验'),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 5, label: Text('每次 5 题')),
              ButtonSegment(value: 10, label: Text('每次 10 题')),
            ],
            selected: {quizCount},
            onSelectionChanged: (v) async {
              setState(() => quizCount = v.first);
              await AppDb.instance.setSetting('quiz_count', '${v.first}');
            },
          ),

          _section('关于'),
          const Text(
            '拍照 → 抠图贴纸 → GLM-V 识别多语言单词 → 贴纸墙。\n'
            '抠图与发音完全在本地完成；识别时照片会临时发送给智谱 AI，'
            '处理完即弃，不保存到任何服务器。\n\n'
            'OpenEnglishWords v0.1.0',
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 12),
        child: Text(title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );
}
