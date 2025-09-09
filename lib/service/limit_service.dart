// 1日に3回までに制限する
// SharedPreferencesで保存
import 'package:shared_preferences/shared_preferences.dart';

class LimitService {
  // 1日に3回までに制限する
  // SharedPreferencesで保存
  // trueなら使用可能
  // 日付が変わったらカウントをリセット

  static Future<bool> canUse() async {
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

  // カウントを増やす
  // SharedPreferencesで保存
  // 呼び出す前にcanUse()で確認すること
  static Future<void> bumpCount() async {
    final prefs = await SharedPreferences.getInstance();
    final count = (prefs.getInt('reqCount') ?? 0) + 1;
    await prefs.setInt('reqCount', count);
  }
}
