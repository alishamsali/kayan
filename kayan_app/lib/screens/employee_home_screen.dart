import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/device_service.dart';
import '../services/location_service.dart';
import '../services/biometric_service.dart';
import '../theme/kayan_theme.dart';

class EmployeeHomeScreen extends StatefulWidget {
  final Map<String, dynamic> employee;
  const EmployeeHomeScreen({super.key, required this.employee});

  @override
  State<EmployeeHomeScreen> createState() => _EmployeeHomeScreenState();
}

class _EmployeeHomeScreenState extends State<EmployeeHomeScreen> {
  bool _loading = false;
  String? _lastCheckIn;
  List<dynamic> _notifications = [];
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _fetchNotifications();
  }

  void _snack(String msg, {bool ok = false, bool err = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: ok ? Colors.green.shade700 : err ? Colors.red.shade700 : null,
    ));
  }

  Future<void> _fetchNotifications() async {
    final empId = widget.employee['id'];
    // unread badge
    try {
      final br = await ApiService.get('/notifications/unread-count?employee_id=$empId');
      if (br.statusCode == 200) {
        final data = ApiService.decodeMap(br);
        if (mounted) setState(() => _unread = data?['unread'] ?? 0);
      }
    } catch (_) {}
  }

  Future<void> _openNotifications() async {
    final empId = widget.employee['id'];
    final r = await ApiService.get('/notifications/my?employee_id=$empId');
    if (!mounted) return;
    setState(() => _unread = 0); // clear badge after fetch
    final list = ApiService.decodeList(r) ?? [];
    setState(() => _notifications = list);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.75,
          child: Column(children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('الإشعارات',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            const Divider(height: 1),
            Expanded(
              child: list.isEmpty
                  ? const Center(child: Text('لا إشعارات بعد'))
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final n = list[i] as Map<String, dynamic>;
                        final unread = n['is_read'] == false || n['is_read'] == 0;
                        return ListTile(
                          tileColor: unread
                              ? KayanTheme.primary.withValues(alpha: 0.06)
                              : null,
                          leading: Icon(Icons.notifications,
                              color: unread ? KayanTheme.primary : Colors.grey),
                          title: Text(n['title']?.toString() ?? '',
                              style: TextStyle(
                                  fontWeight: unread ? FontWeight.bold : FontWeight.normal)),
                          subtitle: Text('${n['body']}\n${n['created_at'] ?? ''}'),
                          isThreeLine: true,
                        );
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _checkIn({bool biometric = false}) async {
    if (biometric) {
      final ok = await BiometricService.authenticate(reason: 'تأكيد البصمة لتسجيل الحضور');
      if (!ok) { _snack('لم تتم المصادقة البيومترية', err: true); return; }
    }

    setState(() => _loading = true);
    try {
      final pos      = await LocationService.getCurrentPosition();
      final deviceId = await DeviceService.getDeviceId();
      final r = await ApiService.post('/attendance/check-in', {
        'employee_id': widget.employee['id'],
        'device_id': deviceId,
        'latitude': pos.lat,
        'longitude': pos.lng,
        'auth_method': biometric ? 'biometric' : 'password',
      });

      final data = ApiService.decodeMap(r);
      if (r.statusCode == 200) {
        setState(() => _lastCheckIn = data?['checked_in_at']?.toString());
        _snack(data?['message']?.toString() ?? 'تم تسجيل الحضور', ok: true);
      } else {
        _snack(ApiService.messageFrom(r), err: true);
      }
    } catch (e) {
      _snack(e.toString(), err: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e      = widget.employee;
    final radius = e['branch_geofence_radius']?.toString() ?? '300';

    return Scaffold(
      appBar: AppBar(
        title: const Text('بوابة الموظف'),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined),
                tooltip: 'الإشعارات',
                onPressed: _openNotifications,
              ),
              if (_unread > 0)
                Positioned(
                  top: 8, right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Colors.red, shape: BoxShape.circle),
                    child: Text('$_unread',
                        style: const TextStyle(color: Colors.white, fontSize: 10)),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Welcome card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [KayanTheme.primary, KayanTheme.primaryDark]),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('مرحباً، ${e['full_name']}',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    '${e['branch_name'] ?? ''} · ${e['department_name'] ?? ''}',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              // Geofence info
              Card(
                child: ListTile(
                  leading: const Icon(Icons.location_on, color: KayanTheme.primary),
                  title: const Text('التحديد الجغرافي'),
                  subtitle: Text('يجب أن تكون داخل $radius م من موقع الفرع'),
                ),
              ),
              // Last check-in
              if (_lastCheckIn != null) ...[
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.check_circle, color: Colors.green),
                    title: const Text('آخر حضور'),
                    subtitle: Text(_lastCheckIn!),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loading ? null : () => _checkIn(biometric: false),
                icon: const Icon(Icons.gps_fixed),
                label: const Text('تسجيل حضور (موقع + جهاز)'),
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loading ? null : () => _checkIn(biometric: true),
                icon: const Icon(Icons.fingerprint),
                label: const Text('تسجيل حضور بالبصمة + الموقع'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: KayanTheme.primary,
                    minimumSize: const Size.fromHeight(52)),
              ),
              if (_loading) ...[
                const SizedBox(height: 24),
                const Center(child: CircularProgressIndicator()),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
