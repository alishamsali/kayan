import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';
import '../theme/kayan_theme.dart';
import '../widgets/stat_card.dart';

// ─── Helper ─────────────────────────────────────────────────────────────────
String _fmt(dynamic v) => v?.toString() ?? '-';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  final _secretCtrl = TextEditingController(text: ApiConfig.defaultAdminSecret);
  final _searchCtrl = TextEditingController();

  Map<String, dynamic>? _stats;
  List<dynamic> _employees  = [];
  List<dynamic> _attendance = [];
  List<dynamic> _branches   = [];   // used in Branches tab
  List<dynamic> _branchLive = [];   // used in Overview
  List<dynamic> _notifications = [];
  List<dynamic> _allEmployees  = []; // flat list cached for notification picker

  String _statusFilter = 'all';
  bool _loading       = false;
  bool _authenticated = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _secretCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── snack ──────────────────────────────────────────────────
  void _snack(String msg, {bool ok = false, bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor:
          ok ? Colors.green.shade700 : err ? Colors.red.shade700 : null,
    ));
  }

  // ── login ──────────────────────────────────────────────────
  Future<void> _connect() async {
    final secret = _secretCtrl.text.trim();
    if (secret.isEmpty) { _snack('أدخل مفتاح الإدارة', err: true); return; }
    ApiService.adminSecret = secret;
    setState(() => _loading = true);
    try {
      final r = await ApiService.post('/admin/login', {'admin_secret': secret});
      if (r.statusCode != 200) {
        _snack(ApiService.messageFrom(r), err: true);
        return;
      }
      setState(() => _authenticated = true);
      await _loadAll();
      _snack('تم الدخول للوحة الإدارة', ok: true);
    } catch (_) {
      _snack('تعذّر الاتصال بالسيرفر', err: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── load all ───────────────────────────────────────────────
  Future<void> _loadAll() async {
    await Future.wait([
      _loadStats(),
      _loadBranchLive(),
      _loadEmployees(),
      _loadAttendance(),
      _loadBranches(),
      _loadNotifications(),
    ]);
  }

  Future<void> _loadStats() async {
    final r = await ApiService.get('/admin/stats', admin: true);
    if (r.statusCode == 200) setState(() => _stats = ApiService.decodeMap(r));
  }

  Future<void> _loadBranchLive() async {
    final r = await ApiService.get('/admin/branches/live', admin: true);
    if (r.statusCode == 200) {
      setState(() => _branchLive = ApiService.decodeList(r) ?? []);
    }
  }

  Future<void> _loadEmployees() async {
    final q = Uri(queryParameters: {
      if (_statusFilter != 'all') 'status': _statusFilter,
      if (_searchCtrl.text.trim().isNotEmpty) 'search': _searchCtrl.text.trim(),
    });
    final r = await ApiService.get(
      '/admin/employees${q.query.isEmpty ? '' : '?${q.query}'}',
      admin: true,
    );
    if (r.statusCode == 200) {
      setState(() {
        _employees = ApiService.decodeList(r) ?? [];
        _allEmployees = _employees;
      });
    }
  }

  Future<void> _loadAttendance() async {
    final r = await ApiService.get('/admin/attendance?limit=100', admin: true);
    if (r.statusCode == 200) {
      setState(() => _attendance = ApiService.decodeList(r) ?? []);
    }
  }

  Future<void> _loadBranches() async {
    final r = await ApiService.get('/branches');
    if (r.statusCode == 200) {
      setState(() => _branches = ApiService.decodeList(r) ?? []);
    }
  }

  Future<void> _loadNotifications() async {
    final r = await ApiService.get('/admin/notifications', admin: true);
    if (r.statusCode == 200) {
      setState(() => _notifications = ApiService.decodeList(r) ?? []);
    }
  }

  // ── employee actions ───────────────────────────────────────
  Future<void> _setStatus(int id, String status) async {
    final r = await ApiService.patch('/admin/employees/$id/status', {'status': status});
    _snack(ApiService.messageFrom(r), ok: r.statusCode == 200, err: r.statusCode != 200);
    await _loadAll();
  }

  Future<void> _deleteEmployee(int id) async {
    final r = await ApiService.delete('/admin/employees/$id');
    _snack(ApiService.messageFrom(r), ok: r.statusCode == 200, err: r.statusCode != 200);
    await _loadAll();
  }

  // ── colors ─────────────────────────────────────────────────
  Color _statusColor(String? s) {
    switch (s) {
      case 'approved': return Colors.green;
      case 'rejected': return Colors.red;
      case 'pending':  return Colors.orange;
      default:         return Colors.grey;
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  DIALOGS
  // ══════════════════════════════════════════════════════════════════════════

  // ── Employee detail / actions ──────────────────────────────
  void _showEmployeeDetail(Map<String, dynamic> emp) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
              left: 24, right: 24, top: 24,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_fmt(emp['full_name']),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const Divider(),
              _detailRow('المستخدم', emp['username']),
              _detailRow('الهاتف', emp['phone_number']),
              _detailRow('البطاقة', emp['national_id']),
              _detailRow('الوظيفة', emp['job_title']),
              _detailRow('الفرع', emp['branch_name']),
              _detailRow('القسم', emp['department_name']),
              _detailRow('الجهاز', emp['device_id']),
              _detailRow('الحالة', emp['status']),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _actionBtn('قبول', Colors.green, () {
                  Navigator.pop(ctx);
                  _setStatus(int.parse(_fmt(emp['id'])), 'approved');
                }),
                _actionBtn('رفض', Colors.red, () {
                  Navigator.pop(ctx);
                  _setStatus(int.parse(_fmt(emp['id'])), 'rejected');
                }),
                _actionBtn('حذف', Colors.grey.shade700, () {
                  Navigator.pop(ctx);
                  _confirmDelete(
                    'حذف الموظف',
                    'هل تريد حذف ${_fmt(emp['full_name'])} نهائياً؟',
                    () => _deleteEmployee(int.parse(_fmt(emp['id']))),
                  );
                }),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionBtn(String label, Color color, VoidCallback onTap) {
    return ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(backgroundColor: color),
      child: Text(label, style: const TextStyle(color: Colors.white)),
    );
  }

  Widget _detailRow(String label, dynamic v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.w600)),
          Expanded(child: Text(_fmt(v))),
        ]),
      );

  // ── Confirm delete dialog ──────────────────────────────────
  Future<void> _confirmDelete(String title, String msg, VoidCallback onConfirm) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok == true) onConfirm();
  }

  // ── Add Employee Dialog ────────────────────────────────────
  void _showAddEmployeeDialog() {
    final fnCtrl  = TextEditingController();
    final phCtrl  = TextEditingController();
    final niCtrl  = TextEditingController();
    final unCtrl  = TextEditingController();
    final pwCtrl  = TextEditingController();
    final jbCtrl  = TextEditingController();
    int? branchId, deptId;
    final loading = ValueNotifier(false);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('إضافة موظف جديد', textDirection: TextDirection.rtl),
          content: SingleChildScrollView(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _tf(fnCtrl, 'الاسم الكامل'),
                _tf(phCtrl, 'رقم الهاتف', type: TextInputType.phone),
                _tf(niCtrl, 'الرقم القومي (14 رقم)', type: TextInputType.number),
                _tf(unCtrl, 'اسم المستخدم'),
                _tf(pwCtrl, 'كلمة المرور', obscure: true),
                _tf(jbCtrl, 'المسمى الوظيفي'),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  decoration: const InputDecoration(labelText: 'الفرع'),
                  items: _branches.map<DropdownMenuItem<int>>((b) => DropdownMenuItem(
                        value: b['id'] as int,
                        child: Text(_fmt(b['name'])),
                      )).toList(),
                  onChanged: (v) => branchId = v,
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ValueListenableBuilder<bool>(
              valueListenable: loading,
              builder: (_, busy, __) => ElevatedButton(
                onPressed: busy ? null : () async {
                  loading.value = true;
                  final r = await ApiService.post(
                    '/admin/employees',
                    {
                      'full_name': fnCtrl.text.trim(),
                      'phone_number': phCtrl.text.trim(),
                      'national_id': niCtrl.text.trim(),
                      'username': unCtrl.text.trim(),
                      'password': pwCtrl.text.trim(),
                      'job_title': jbCtrl.text.trim(),
                      if (branchId != null) 'branch_id': branchId,
                      if (deptId != null) 'department_id': deptId,
                    },
                    admin: true,
                  );
                  loading.value = false;
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _snack(ApiService.messageFrom(r),
                      ok: r.statusCode == 201, err: r.statusCode != 201);
                  if (r.statusCode == 201) await _loadAll();
                },
                child: const Text('إضافة'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Add Branch Dialog ──────────────────────────────────────
  void _showAddBranchDialog({Map<String, dynamic>? existing}) {
    final nameCtrl   = TextEditingController(text: _fmt(existing?['name'] == '-' ? '' : existing?['name']));
    final latCtrl    = TextEditingController(text: existing?['latitude']?.toString() ?? '');
    final lngCtrl    = TextEditingController(text: existing?['longitude']?.toString() ?? '');
    final radCtrl    = TextEditingController(
        text: existing?['geofence_radius_meters']?.toString() ?? '300');
    final isEdit     = existing != null;
    final loading    = ValueNotifier(false);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'تعديل الفرع' : 'إضافة فرع جديد',
            textDirection: TextDirection.rtl),
        content: SingleChildScrollView(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _tf(nameCtrl, 'اسم الفرع'),
              _tf(latCtrl, 'خط العرض latitude', type: TextInputType.numberWithOptions(decimal: true)),
              _tf(lngCtrl, 'خط الطول longitude', type: TextInputType.numberWithOptions(decimal: true)),
              _tf(radCtrl, 'نصف القطر (متر)', type: TextInputType.number),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ValueListenableBuilder<bool>(
            valueListenable: loading,
            builder: (_, busy, __) => ElevatedButton(
              onPressed: busy ? null : () async {
                loading.value = true;
                final body = {
                  'name': nameCtrl.text.trim(),
                  'latitude': double.tryParse(latCtrl.text),
                  'longitude': double.tryParse(lngCtrl.text),
                  'geofence_radius_meters': int.tryParse(radCtrl.text) ?? 300,
                };
                final r = isEdit
                    ? await ApiService.put('/admin/branches/${existing!['id']}', body)
                    : await ApiService.post('/admin/branches', body, admin: true);
                loading.value = false;
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                _snack(ApiService.messageFrom(r),
                    ok: r.statusCode == 200 || r.statusCode == 201,
                    err: r.statusCode != 200 && r.statusCode != 201);
                await _loadAll();
              },
              child: Text(isEdit ? 'حفظ' : 'إضافة'),
            ),
          ),
        ],
      ),
    );
  }

  // ── Branch today detail ────────────────────────────────────
  Future<void> _showBranchToday(Map<String, dynamic> branch) async {
    final r = await ApiService.get('/admin/branches/${branch['id']}/today', admin: true);
    if (!mounted) return;
    if (r.statusCode != 200) { _snack('فشل جلب التفاصيل', err: true); return; }
    final data = ApiService.decodeMap(r)!;
    final present = data['present'] as List? ?? [];
    final absent  = data['absent'] as List? ?? [];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${_fmt(branch['name'])} — اليوم',
            textDirection: TextDirection.rtl),
        content: SingleChildScrollView(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _sectionHeader('✅ حاضر (${present.length})', Colors.green),
                ...present.map((e) => ListTile(
                      dense: true,
                      leading: const Icon(Icons.check_circle, color: Colors.green, size: 18),
                      title: Text(_fmt(e['full_name'])),
                      subtitle: Text('${_fmt(e['job_title'])} — ${_fmt(e['method'])}'),
                    )),
                if (present.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('لا أحد حضر بعد', textAlign: TextAlign.center),
                  ),
                const SizedBox(height: 8),
                _sectionHeader('❌ غائب (${absent.length})', Colors.red),
                ...absent.map((e) => ListTile(
                      dense: true,
                      leading: const Icon(Icons.cancel, color: Colors.red, size: 18),
                      title: Text(_fmt(e['full_name'])),
                      subtitle: Text(_fmt(e['job_title'])),
                    )),
                if (absent.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('الجميع حضر 🎉', textAlign: TextAlign.center),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
        ],
      ),
    );
  }

  Widget _sectionHeader(String text, Color color) => Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
      );

  // ── Send Notification Dialog ───────────────────────────────
  void _showSendNotificationDialog() {
    final titleCtrl = TextEditingController();
    final bodyCtrl  = TextEditingController();
    int? selectedEmpId;
    final loading   = ValueNotifier(false);
    final toAll     = ValueNotifier(true);

    // Load all approved employees for picker
    final allApproved = _allEmployees
        .where((e) => e['status'] == 'approved')
        .toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('إرسال إشعار', textDirection: TextDirection.rtl),
          content: SingleChildScrollView(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _tf(titleCtrl, 'عنوان الإشعار'),
                _tf(bodyCtrl, 'نص الإشعار', maxLines: 3),
                const SizedBox(height: 8),
                ValueListenableBuilder<bool>(
                  valueListenable: toAll,
                  builder: (_, all, __) => Column(children: [
                    SwitchListTile(
                      value: all,
                      title: const Text('إرسال للجميع'),
                      onChanged: (v) {
                        toAll.value = v;
                        if (v) selectedEmpId = null;
                        setLocal(() {});
                      },
                    ),
                    if (!all)
                      DropdownButtonFormField<int>(
                        decoration: const InputDecoration(labelText: 'اختر موظفاً'),
                        items: allApproved.map<DropdownMenuItem<int>>((e) =>
                            DropdownMenuItem(
                              value: e['id'] as int,
                              child: Text('${_fmt(e['full_name'])} (${_fmt(e['branch_name'])})'),
                            )).toList(),
                        onChanged: (v) => selectedEmpId = v,
                      ),
                  ]),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ValueListenableBuilder<bool>(
              valueListenable: loading,
              builder: (_, busy, __) => ElevatedButton(
                onPressed: busy ? null : () async {
                  loading.value = true;
                  final body = <String, dynamic>{
                    'title': titleCtrl.text.trim(),
                    'body': bodyCtrl.text.trim(),
                    if (!toAll.value && selectedEmpId != null)
                      'employee_id': selectedEmpId,
                  };
                  final r = await ApiService.post('/admin/notifications', body, admin: true);
                  loading.value = false;
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _snack(ApiService.messageFrom(r),
                      ok: r.statusCode == 201, err: r.statusCode != 201);
                  if (r.statusCode == 201) await _loadNotifications();
                },
                child: const Text('إرسال'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Text field helper ──────────────────────────────────────
  Widget _tf(TextEditingController c, String label,
      {TextInputType? type, bool obscure = false, int maxLines = 1}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: type,
          obscureText: obscure,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label, isDense: true),
        ),
      );

  // ══════════════════════════════════════════════════════════════════════════
  //  BUILD
  // ══════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    if (!_authenticated) return _loginView();

    final empStats = _stats?['employees'] as Map<String, dynamic>?;

    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة تحكم الإدارة'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard),   text: 'نظرة عامة'),
            Tab(icon: Icon(Icons.people),       text: 'الموظفون'),
            Tab(icon: Icon(Icons.access_time),  text: 'الحضور'),
            Tab(icon: Icon(Icons.location_city),text: 'الفروع'),
            Tab(icon: Icon(Icons.notifications),text: 'الإشعارات'),
          ],
        ),
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: TabBarView(
          controller: _tabs,
          children: [
            _tabOverview(empStats),
            _tabEmployees(),
            _tabAttendance(),
            _tabBranches(),
            _tabNotifications(),
          ],
        ),
      ),
    );
  }

  // ── LOGIN VIEW ─────────────────────────────────────────────
  Widget _loginView() => Scaffold(
        appBar: AppBar(title: const Text('لوحة الإدارة')),
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              const Icon(Icons.admin_panel_settings, size: 72, color: KayanTheme.primary),
              const SizedBox(height: 24),
              TextField(
                controller: _secretCtrl,
                decoration: const InputDecoration(
                    labelText: 'مفتاح الإدارة',
                    prefixIcon: Icon(Icons.key)),
                obscureText: true,
                onSubmitted: (_) => _connect(),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loading ? null : _connect,
                style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 52)),
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('دخول لوحة التحكم'),
              ),
            ]),
          ),
        ),
      );

  // ══════════════════════════════════════════════════════════════════════════
  //  TAB 0 — OVERVIEW
  // ══════════════════════════════════════════════════════════════════════════
  Widget _tabOverview(Map<String, dynamic>? empStats) {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Stats cards
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.3,
            children: [
              StatCard(
                  label: 'إجمالي الموظفين',
                  value: '${empStats?['total'] ?? 0}',
                  icon: Icons.groups),
              StatCard(
                  label: 'قيد المراجعة',
                  value: '${empStats?['pending'] ?? 0}',
                  icon: Icons.hourglass_top,
                  color: Colors.orange),
              StatCard(
                  label: 'مفعّلون',
                  value: '${empStats?['approved'] ?? 0}',
                  icon: Icons.verified_user,
                  color: Colors.green),
              StatCard(
                  label: 'حضور اليوم',
                  value: '${_stats?['attendance_today'] ?? 0}',
                  icon: Icons.fingerprint,
                  color: KayanTheme.primaryDark),
            ],
          ),
          const SizedBox(height: 20),
          // Branch live cards
          const Text('الفروع الحية',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          if (_branchLive.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('لا توجد فروع مضبوطة بعد', textAlign: TextAlign.center),
              ),
            )
          else
            ..._branchLive.map((b) {
              final total   = b['total_employees'] ?? 0;
              final present = b['present_today'] ?? 0;
              final absent  = b['absent_today'] ?? 0;
              final ratio   = total > 0 ? present / total : 0.0;

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _showBranchToday(b),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          const Icon(Icons.location_city, color: KayanTheme.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_fmt(b['name']),
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                          Text('$total موظف',
                              style: TextStyle(color: Colors.grey.shade600)),
                        ]),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: ratio.toDouble(),
                          backgroundColor: Colors.red.shade100,
                          color: Colors.green,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(children: [
                              const Icon(Icons.check_circle, color: Colors.green, size: 16),
                              const SizedBox(width: 4),
                              Text('حاضر: $present',
                                  style: const TextStyle(color: Colors.green)),
                            ]),
                            Row(children: [
                              const Icon(Icons.cancel, color: Colors.red, size: 16),
                              const SizedBox(width: 4),
                              Text('غائب: $absent',
                                  style: const TextStyle(color: Colors.red)),
                            ]),
                            const Text('اضغط للتفاصيل →',
                                style: TextStyle(color: KayanTheme.primary, fontSize: 12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  TAB 1 — EMPLOYEES
  // ══════════════════════════════════════════════════════════════════════════
  Widget _tabEmployees() {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                  hintText: 'بحث...', prefixIcon: Icon(Icons.search), isDense: true),
              onSubmitted: (_) => _loadEmployees(),
            ),
          ),
          IconButton(onPressed: _loadEmployees, icon: const Icon(Icons.search)),
          IconButton(
            icon: const Icon(Icons.person_add, color: KayanTheme.primary),
            tooltip: 'إضافة موظف',
            onPressed: _showAddEmployeeDialog,
          ),
        ]),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: ['all', 'pending', 'approved', 'rejected'].map((s) {
            final labels = {
              'all': 'الكل', 'pending': 'معلق',
              'approved': 'مقبول', 'rejected': 'مرفوض'
            };
            return Padding(
              padding: const EdgeInsets.only(left: 8),
              child: FilterChip(
                label: Text(labels[s]!),
                selected: _statusFilter == s,
                onSelected: (_) {
                  setState(() => _statusFilter = s);
                  _loadEmployees();
                },
              ),
            );
          }).toList(),
        ),
      ),
      Expanded(
        child: _employees.isEmpty
            ? const Center(child: Text('لا يوجد موظفون'))
            : ListView.builder(
                itemCount: _employees.length,
                itemBuilder: (_, i) {
                  final emp    = _employees[i] as Map<String, dynamic>;
                  final status = emp['status']?.toString() ?? '';
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    child: ListTile(
                      onTap: () => _showEmployeeDetail(emp),
                      leading: CircleAvatar(
                        backgroundColor: _statusColor(status).withValues(alpha: 0.2),
                        child: Icon(Icons.person, color: _statusColor(status)),
                      ),
                      title: Text(_fmt(emp['full_name'])),
                      subtitle: Text(
                          '${_fmt(emp['username'])} · ${_fmt(emp['branch_name'])} · $status'),
                      trailing: const Icon(Icons.chevron_left),
                    ),
                  );
                },
              ),
      ),
    ]);
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  TAB 2 — ATTENDANCE
  // ══════════════════════════════════════════════════════════════════════════
  Widget _tabAttendance() {
    return RefreshIndicator(
      onRefresh: _loadAttendance,
      child: _attendance.isEmpty
          ? const Center(child: Text('لا سجلات حضور بعد'))
          : ListView.builder(
              itemCount: _attendance.length,
              itemBuilder: (_, i) {
                final a = _attendance[i] as Map<String, dynamic>;
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  child: ListTile(
                    leading: Icon(
                      a['method'] == 'biometric' ? Icons.fingerprint : Icons.gps_fixed,
                      color: KayanTheme.primary,
                    ),
                    title: Text(_fmt(a['employee_name'])),
                    subtitle: Text(
                      '${_fmt(a['branch_name'])} · ${_fmt(a['check_in_at'])}\n'
                      'المسافة: ${_fmt(a['distance_meters'])}م · ${_fmt(a['method'])}',
                    ),
                    isThreeLine: true,
                  ),
                );
              },
            ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  TAB 3 — BRANCHES
  // ══════════════════════════════════════════════════════════════════════════
  Widget _tabBranches() {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: ElevatedButton.icon(
          icon: const Icon(Icons.add_location_alt),
          label: const Text('إضافة فرع جديد'),
          style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 48)),
          onPressed: _showAddBranchDialog,
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _loadBranches,
          child: _branches.isEmpty
              ? const Center(child: Text('لا توجد فروع'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _branches.length,
                  itemBuilder: (_, i) {
                    final b = _branches[i] as Map<String, dynamic>;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const Icon(Icons.location_city, color: KayanTheme.primary),
                        title: Text(_fmt(b['name']),
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          'Lat: ${_fmt(b['latitude'])} · Lng: ${_fmt(b['longitude'])}\n'
                          'نصف القطر: ${b['geofence_radius_meters'] ?? 300} م',
                        ),
                        isThreeLine: true,
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) async {
                            if (v == 'edit') {
                              _showAddBranchDialog(existing: b);
                            } else if (v == 'delete') {
                              _confirmDelete(
                                'حذف الفرع',
                                'هل تريد حذف فرع "${_fmt(b['name'])}" نهائياً؟',
                                () async {
                                  final r = await ApiService.delete('/admin/branches/${b['id']}');
                                  _snack(ApiService.messageFrom(r),
                                      ok: r.statusCode == 200, err: r.statusCode != 200);
                                  await _loadAll();
                                },
                              );
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'edit', child: Text('تعديل')),
                            const PopupMenuItem(value: 'delete', child: Text('حذف', style: TextStyle(color: Colors.red))),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    ]);
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  TAB 4 — NOTIFICATIONS
  // ══════════════════════════════════════════════════════════════════════════
  Widget _tabNotifications() {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: ElevatedButton.icon(
          icon: const Icon(Icons.send),
          label: const Text('إرسال إشعار جديد'),
          style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 48)),
          onPressed: _showSendNotificationDialog,
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _loadNotifications,
          child: _notifications.isEmpty
              ? const Center(child: Text('لا إشعارات مرسلة بعد'))
              : ListView.builder(
                  itemCount: _notifications.length,
                  itemBuilder: (_, i) {
                    final n       = _notifications[i] as Map<String, dynamic>;
                    final empName = n['employee_name'] as String?;
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: KayanTheme.primary.withValues(alpha: 0.15),
                          child: const Icon(Icons.notifications, color: KayanTheme.primary),
                        ),
                        title: Text(_fmt(n['title']),
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          '${_fmt(n['body'])}\nإلى: ${empName ?? 'الجميع'} · ${_fmt(n['created_at'])}',
                        ),
                        isThreeLine: true,
                      ),
                    );
                  },
                ),
        ),
      ),
    ]);
  }
}
