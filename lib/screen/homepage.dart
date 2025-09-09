import 'package:flutter/material.dart';
import 'package:kodomo_menu/service/api_service.dart';
import 'package:kodomo_menu/service/device_service.dart';
import 'package:kodomo_menu/service/limit_service.dart';
import 'package:kodomo_menu/widget/loading_button.dart';
import 'package:kodomo_menu/widget/mode_selector.dart';
import 'package:kodomo_menu/widget/result_card.dart';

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

  Future<void> request() async {
    if (!await LimitService.canUse()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('今日は3回までです。明日また使ってね。')),
        );
      }
      return;
    }

    setState(() => _loading = true);
    try {
      final id = await DeviceService.deviceId();
      final result = await ApiService.fetchRecommendation(_mode, id);

      if (mounted) setState(() => _result = result);
      await LimitService.bumpCount();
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
                const Text('調理するときは「つくる」、調理したくないときは「つくらない」を選んでね',
                    style: TextStyle(fontSize: 16)),
                const SizedBox(height: 12),
                SizedBox(
                    width: 300,
                    child: ModeSelector(
                      mode: _mode,
                      onModeChanged: (newMode) {
                        setState(() {
                          _mode = newMode;
                          _result = '';
                        });
                      },
                    )),
                const SizedBox(height: 16),
                LoadingButton(loading: _loading, onPressed: request),
                const SizedBox(height: 16),
                if (_result.isNotEmpty) ResultCard(result: _result),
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
