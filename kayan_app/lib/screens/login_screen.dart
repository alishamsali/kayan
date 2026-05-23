import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../services/biometric_service.dart';
import '../services/device_service.dart';
import '../theme/kayan_theme.dart';
import 'employee_home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  bool _enableBiometric = false;
  bool _biometricAvailable = false;

  @override
  void initState() {
    super.initState();
    _initBiometric();
  }

  Future<void> _initBiometric() async {
    final avail = await BiometricService.isAvailable();
    final enabled = await BiometricService.isEnabled();
    if (mounted) {
      setState(() {
        _biometricAvailable = avail;
        _enableBiometric = enabled;
      });
    }
  }

  void _snack(String msg, {bool ok = false, bool err = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: ok ? Colors.green.shade700 : err ? Colors.red.shade700 : null,
    ));
  }

  Future<void> _login({String? user, String? pass, String authMethod = 'password'}) async {
    final username = user ?? _usernameController.text;
    final password = pass ?? _passwordController.text;

    if (username.isEmpty || password.isEmpty) {
      _snack('برجاء إدخال اسم المستخدم والرقم السري', err: true);
      return;
    }

    setState(() => _loading = true);
    try {
      final deviceId = await DeviceService.getDeviceId();
      final r = await ApiService.post('/auth/login', {
        'username': username,
        'password': password,
        'device_id': deviceId,
        'auth_method': authMethod,
      });

      final data = ApiService.decodeMap(r);
      if (r.statusCode == 200) {
        if (_enableBiometric && authMethod == 'password') {
          await BiometricService.saveCredentials(username, password);
        }
        final emp = data?['employee'] as Map<String, dynamic>?;
        if (emp != null && mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => EmployeeHomeScreen(employee: emp)),
          );
        }
      } else {
        _snack(ApiService.messageFrom(r), err: true);
      }
    } catch (e) {
      _snack('فشل الاتصال: $e', err: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _biometricLogin() async {
    final creds = await BiometricService.loadCredentials();
    if (creds == null) {
      _snack('فعّل الدخول بالبصمة بعد تسجيل دخول ناجح مرة واحدة', err: true);
      return;
    }
    final ok = await BiometricService.authenticate();
    if (!ok) return;
    await _login(user: creds.username, pass: creds.password, authMethod: 'biometric');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تسجيل الدخول')),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: KayanTheme.surface,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.fingerprint, size: 64, color: KayanTheme.primary),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _usernameController,
                decoration: const InputDecoration(
                  labelText: 'اسم المستخدم',
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordController,
                decoration: const InputDecoration(
                  labelText: 'الرقم السري',
                  prefixIcon: Icon(Icons.lock),
                ),
                obscureText: true,
              ),
              if (_biometricAvailable) ...[
                const SizedBox(height: 12),
                SwitchListTile(
                  title: const Text('تفعيل الدخول بالبصمة لاحقاً'),
                  value: _enableBiometric,
                  onChanged: (v) async {
                    setState(() => _enableBiometric = v);
                    if (!v) await BiometricService.clearCredentials();
                  },
                ),
              ],
              if (kIsWeb)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'البصمة متاحة على تطبيق الموبايل (Android/iOS). على الويب استخدم كلمة المرور.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loading ? null : () => _login(),
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 52)),
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('دخول', style: TextStyle(fontSize: 18)),
              ),
              if (_biometricAvailable && _enableBiometric) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _loading ? null : _biometricLogin,
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('دخول بالبصمة / Face ID'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 52),
                    foregroundColor: KayanTheme.primary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
