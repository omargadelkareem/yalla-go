import 'package:get_storage/get_storage.dart';

class RiderSession {
  RiderSession._();
  static final _box = GetStorage();
  static String? phoneKey;
  static String? phone;
  static String? name;
  static bool get hasUser => phoneKey?.isNotEmpty == true && phone?.isNotEmpty == true;
  static bool get onboardingSeen => _box.read<bool>('onboardingSeen') ?? false;
  static void hydrate() {
    final data = _box.read('riderSession');
    if (data is Map) {
      phoneKey = data['key'] as String?;
      phone = data['phone'] as String?;
      name = data['name'] as String?;
    }
  }
  static Future<void> markOnboardingSeen() => _box.write('onboardingSeen', true);
  static Future<void> setUser({required String key, required String phoneNumber, required String riderName}) async {
    await _box.write('riderSession', {'key': key, 'phone': phoneNumber, 'name': riderName});
    phoneKey = key;
    phone = phoneNumber;
    name = riderName;
  }
  static Future<void> logout() async {
    await _box.remove('riderSession');
    phoneKey = null;
    phone = null;
    name = null;
  }
}
