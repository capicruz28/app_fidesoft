import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

class DeviceTokenStorage {
  DeviceTokenStorage._();

  static const _key = 'marcacion_device_token';
  static const _secure = FlutterSecureStorage();

  static Future<String> getOrCreate() async {
    var token = await _secure.read(key: _key);
    if (token == null || token.isEmpty) {
      token = const Uuid().v4();
      await _secure.write(key: _key, value: token);
    }
    return token;
  }
}
