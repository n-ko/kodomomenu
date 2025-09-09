import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class DeviceService {
  // デバイスIDを取得、なければ新規作成して保存
  // SharedPreferencesで保存
  // UUIDを使う
  static Future<String> deviceId() async {
    final p = await SharedPreferences.getInstance();
    var id = p.getString('deviceId');
    if (id == null) {
      id = const Uuid().v4();
      await p.setString('deviceId', id);
    }
    return id;
  }
}
