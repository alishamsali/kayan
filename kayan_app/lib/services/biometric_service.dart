import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BiometricService {
  static final _auth = LocalAuthentication();

  static Future<bool> isAvailable() async {
    if (kIsWeb) return false;
    try {
      return await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate({String reason = 'تأكيد الهوية لتسجيل الدخول'}) async {
    if (kIsWeb) return false;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  static Future<void> saveCredentials(String username, String password) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bio_username', username);
    await prefs.setString('bio_password', password);
    await prefs.setBool('bio_enabled', true);
  }

  static Future<void> clearCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('bio_username');
    await prefs.remove('bio_password');
    await prefs.setBool('bio_enabled', false);
  }

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('bio_enabled') ?? false;
  }

  static Future<({String username, String password})?> loadCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('bio_enabled') ?? false)) return null;
    final u = prefs.getString('bio_username');
    final p = prefs.getString('bio_password');
    if (u == null || p == null) return null;
    return (username: u, password: p);
  }
}
