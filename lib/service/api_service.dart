import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kodomo_menu/screen/homepage.dart';

class ApiService {
  static const endpoint = 'https://recommend-fzyxpwzj4a-an.a.run.app';
  static const bool kTestMode =
      bool.fromEnvironment('TEST_MODE', defaultValue: false);
  static const String kTestToken =
      String.fromEnvironment('TEST_TOKEN', defaultValue: '');

  static Future<String> fetchRecommendation(Mode mode, String uid) async {
    //final id = await DeviceService.deviceId();
    final headers = {'Content-Type': 'application/json'};
    if (kTestMode && kTestToken.isNotEmpty) {
      headers['x-test-token'] = kTestToken; // 認証用
    }

    final body = {
      'mode': mode == Mode.cook ? 'cook' : 'buy',
      'uid': uid,
      if (kTestMode) 'test': true, // テスト時のみ付与
    };

    final resp = await http.post(
      Uri.parse(endpoint),
      headers: headers,
      body: jsonEncode(body),
    );
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      return (data['summary'] as String?) ?? '';
      //await LimitService.bumpCount();
    } else {
      throw Exception('サーバーでエラーが発生しました（${resp.statusCode}）');
    }
  }
}
