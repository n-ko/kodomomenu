import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '子ども献立メーカー',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.teal),
      home: const HomePage(),
    );
  }
}

enum Mode { cook, buy }

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Mode _mode = Mode.cook;
  bool _loading = false;
  String _result = '';

  static const endpoint = 'https://recommend-fzyxpwzj4a-an.a.run.app';
  static const bool kTestMode =
      bool.fromEnvironment('TEST_MODE', defaultValue: false);
  static const String kTestToken =
      String.fromEnvironment('TEST_TOKEN', defaultValue: '');

// 1日に3回までに制限する
// SharedPreferencesで保存
  Future<bool> _canUse() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now()
        .toLocal()
        .toIso8601String()
        .substring(0, 10); // YYYY-MM-DD
    final savedDate = prefs.getString('reqDate');
    int count = prefs.getInt('reqCount') ?? 0;
    if (savedDate != today) {
      await prefs.setString('reqDate', today);
      await prefs.setInt('reqCount', 0);
      count = 0;
    }
    return count < 3;
  }

// 1回使うたびにカウントを増やす
  Future<void> _bumpCount() async {
    final prefs = await SharedPreferences.getInstance();
    final count = (prefs.getInt('reqCount') ?? 0) + 1;
    await prefs.setInt('reqCount', count);
  }

  Future<String> _deviceId() async {
    final p = await SharedPreferences.getInstance();
    var id = p.getString('deviceId');
    if (id == null) {
      id = const Uuid().v4();
      await p.setString('deviceId', id);
    }
    return id;
  }

// APIにリクエストを送る
  Future<void> _request() async {
    final id = await _deviceId();
    final headers = {'Content-Type': 'application/json'};
    if (kTestMode && kTestToken.isNotEmpty) {
      headers['x-test-token'] = kTestToken; // 認証用
    }

    final body = {
      'mode': _mode == Mode.cook ? 'cook' : 'buy',
      'uid': id,
      if (kTestMode) 'test': true, // テスト時のみ付与
    };

    final resp = await http.post(
      Uri.parse(endpoint),
      headers: headers,
      body: jsonEncode(body),
    );

    if (!await _canUse()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('今日は3回までです。明日また使ってね。')),
        );
      }
      return;
    }

    setState(() => _loading = true);
    try {
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        setState(() => _result = (data['summary'] as String?) ?? '');
        await _bumpCount();
      } else {
        setState(() => _result = 'サーバーでエラーが発生しました（${resp.statusCode}）。');
      }
    } catch (e) {
      setState(() => _result = '通信に失敗しました: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('子ども献立メーカー')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('入力を選んで「提案して」を押すだけ', style: TextStyle(fontSize: 16)),
                const SizedBox(height: 12),
                SegmentedButton<Mode>(
                  segments: const [
                    ButtonSegment(value: Mode.cook, label: Text('つくる')),
                    ButtonSegment(value: Mode.buy, label: Text('つくらない')),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => setState(() => _mode = s.first),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _loading ? null : _request,
                  icon: const Icon(Icons.restaurant_menu),
                  label: Text(_loading ? '生成中…' : '提案して'),
                ),
                const SizedBox(height: 16),
                if (_result.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(_result),
                    ),
                  ),
                const Spacer(),
                const Text('※1日3回まで（端末ごと）')
              ],
            ),
          ),
        ),
      ),
    );
  }
}
