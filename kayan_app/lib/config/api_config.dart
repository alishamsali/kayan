class ApiConfig {
  // ─── اختار الـ URL المناسب لبيئتك ───────────────────────────────────────
  //
  // ✅ جهاز أندرويد حقيقي على نفس الـ WiFi:
  //    استخدم IP الكمبيوتر على الشبكة (ابحث عنه بـ ipconfig)
  //    الـ IPs المتاحة على هذا الجهاز:
  //      192.168.100.2  ← الأرجح WiFi/Ethernet الحقيقي
  //      192.168.159.1  ← VMware/Virtual adapter
  //      192.168.139.1  ← VMware/Virtual adapter
  //
  // ✅ محاكي Android Studio (Emulator):
  //    استخدم: http://10.0.2.2:5000/api
  //
  // ✅ Flutter Web / Chrome على نفس الجهاز:
  //    استخدم: http://localhost:5000/api
  //
  // ─────────────────────────────────────────────────────────────────────────

  static const String _serverIp = '192.168.100.2'; // ← غيّر هذا لو اتصلت من emulator
  static const int    _serverPort = 5000;

  static const String baseUrl =
      'http://$_serverIp:$_serverPort/api';

  // للمحاكي: غيّر baseUrl لـ:
  //   'http://10.0.2.2:$_serverPort/api'

  static const String deviceId           = 'WEB_DEV_DEVICE_ALI';
  static const String defaultAdminSecret = 'kayan_admin_2026';
}
