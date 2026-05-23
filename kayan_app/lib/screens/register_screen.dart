import 'package:flutter/material.dart';
import 'dart:convert';
import '../services/api_service.dart';
import '../services/device_service.dart';
import '../theme/kayan_theme.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _nationalIdController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _jobTitleController = TextEditingController();

  List branches = [];
  List departments = [];
  String? selectedBranchId;
  String? selectedDepartmentId;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    fetchBranchesAndDepartments();
  }

  Future<void> fetchBranchesAndDepartments() async {
    try {
      final branchResponse = await ApiService.get('/branches');
      final deptResponse = await ApiService.get('/departments');

      if (branchResponse.statusCode == 200 && deptResponse.statusCode == 200) {
        setState(() {
          branches = json.decode(branchResponse.body);
          departments = json.decode(deptResponse.body);
        });
      } else {
        final failed = branchResponse.statusCode != 200 ? branchResponse : deptResponse;
        String msg = 'فشل جلب البيانات من السيرفر';
        try {
          final data = json.decode(failed.body) as Map<String, dynamic>;
          msg = data['message']?.toString() ?? msg;
        } catch (_) {}
        if (mounted) _showSnack(msg, isError: true);
      }
    } catch (e) {
      if (mounted) {
        _showSnack('فشل جلب الفروع والأقسام: $e', isError: true);
      }
    }
  }

  void _showSnack(String message, {bool isError = false, bool isSuccess = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isSuccess
            ? Colors.green.shade700
            : isError
                ? Colors.red.shade700
                : null,
      ),
    );
  }

  Future<void> registerEmployee() async {
    if (_nationalIdController.text.length != 14) {
      _showSnack('رقم البطاقة يجب أن يكون 14 رقم بالظبط', isError: true);
      return;
    }

    if (selectedBranchId == null || selectedDepartmentId == null) {
      _showSnack('برجاء اختيار الفرع والقسم أولاً', isError: true);
      return;
    }

    setState(() => _loading = true);

    try {
      final deviceId = await DeviceService.getDeviceId();
      final response = await ApiService.post('/employee-register', {
        'full_name': _fullNameController.text,
        'phone_number': _phoneController.text,
        'national_id': _nationalIdController.text,
        'username': _usernameController.text,
        'password': _passwordController.text,
        'job_title': _jobTitleController.text,
        'branch_id': int.parse(selectedBranchId!),
        'department_id': int.parse(selectedDepartmentId!),
        'device_id': deviceId,
      });

      final body = response.body.trim();
      if (body.isEmpty || body.startsWith('<')) {
        _showSnack('رد غير متوقع من السيرفر — تأكد أن السيرفر يعمل', isError: true);
        return;
      }

      final responseData = json.decode(body) as Map<String, dynamic>;
      final message = responseData['message']?.toString() ?? 'تمت العملية';

      if (response.statusCode == 201) {
        _showSnack(message, isSuccess: true);
        _clearForm();
      } else {
        _showSnack(message, isError: true);
      }
    } catch (e) {
      _showSnack('فشل الاتصال بالسيرفر: $e', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _clearForm() {
    _fullNameController.clear();
    _phoneController.clear();
    _nationalIdController.clear();
    _usernameController.clear();
    _passwordController.clear();
    _jobTitleController.clear();
    setState(() {
      selectedBranchId = null;
      selectedDepartmentId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تسجيل موظف جديد')),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(
              children: [
                TextField(
                  controller: _fullNameController,
                  decoration: const InputDecoration(labelText: 'الاسم الرباعي'),
                ),
                TextField(
                  controller: _phoneController,
                  decoration: const InputDecoration(labelText: 'رقم التليفون'),
                  keyboardType: TextInputType.phone,
                ),
                TextField(
                  controller: _nationalIdController,
                  decoration: const InputDecoration(labelText: 'رقم البطاقة (14 رقم)'),
                  keyboardType: TextInputType.number,
                  maxLength: 14,
                ),
                TextField(
                  controller: _jobTitleController,
                  decoration: const InputDecoration(labelText: 'المسمى الوظيفي'),
                ),
                const SizedBox(height: 15),
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'الفرع'),
                  value: selectedBranchId,
                  items: branches.map((branch) {
                    return DropdownMenuItem<String>(
                      value: branch['id'].toString(),
                      child: Text(branch['name'].toString()),
                    );
                  }).toList(),
                  onChanged: (val) => setState(() => selectedBranchId = val),
                ),
                const SizedBox(height: 15),
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'القسم'),
                  value: selectedDepartmentId,
                  items: departments.map((dept) {
                    return DropdownMenuItem<String>(
                      value: dept['id'].toString(),
                      child: Text(dept['name'].toString()),
                    );
                  }).toList(),
                  onChanged: (val) => setState(() => selectedDepartmentId = val),
                ),
                TextField(
                  controller: _usernameController,
                  decoration: const InputDecoration(labelText: 'اسم المستخدم'),
                ),
                TextField(
                  controller: _passwordController,
                  decoration: const InputDecoration(labelText: 'الرقم السري'),
                  obscureText: true,
                ),
                const SizedBox(height: 30),
                ElevatedButton(
                  onPressed: _loading ? null : registerEmployee,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: KayanTheme.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text(
                          'إرسال البيانات للمراجعة',
                          style: TextStyle(fontSize: 18, color: Colors.white),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
