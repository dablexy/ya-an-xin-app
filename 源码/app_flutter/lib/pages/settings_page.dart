// =============================================================
// 药安心 · 设置页
// 职责：修改称呼、紧急联系人电话、切换白天/黑夜主题；老人端进入绑定请求；
//       退出登录。
// =============================================================

import 'package:flutter/material.dart';

import '../api_service.dart';
import '../theme.dart';
import 'child_page.dart';
import 'login_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _api = ApiService.instance;
  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;
  late String _theme;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: _api.current?.realName ?? '');
    _phoneCtrl = TextEditingController(text: _api.emergencyPhone);
    _theme = _api.themeMode;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  /// 保存称呼与紧急电话。
  Future<void> _save() async {
    await _api.updateProfile(realName: _nameCtrl.text.trim());
    if (_api.current?.role == 'elder') {
      await _api.saveEmergencyPhone(_phoneCtrl.text.trim());
    }
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('设置已保存 ✓')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    final isElder = _api.current?.role == 'elder';

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        iconTheme: IconThemeData(color: c.text),
        title: Text('设置', style: TextStyle(color: c.text)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 称呼
            Text(isElder ? '老人称呼' : '子女称呼',
                style: TextStyle(color: c.subText, fontSize: 18)),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              style: TextStyle(color: c.text, fontSize: 20),
              decoration: InputDecoration(
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: c.divider)),
                focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.green)),
              ),
            ),
            const SizedBox(height: 24),

            // 老人端：紧急联系人电话
            if (isElder) ...[
              Text('紧急联系人电话（SOS 拨打）',
                  style: TextStyle(color: c.subText, fontSize: 18)),
              const SizedBox(height: 8),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                style: TextStyle(color: c.text, fontSize: 20),
                decoration: InputDecoration(
                  hintText: '例如：13800138000',
                  hintStyle: TextStyle(color: c.hint),
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: c.divider)),
                  focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.green)),
                ),
              ),
              const SizedBox(height: 24),
              // 老人端：绑定请求入口
              ListTile(
                leading: Icon(Icons.person_add, color: c.subText),
                title: Text('家人绑定请求', style: TextStyle(color: c.text)),
                subtitle: Text('查看子女发来的绑定邀请', style: TextStyle(color: c.hint)),
                trailing: Icon(Icons.chevron_right, color: c.hint),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const BindingIncomingPage()),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // 主题切换
            Text('显示模式', style: TextStyle(color: c.subText, fontSize: 18)),
            const SizedBox(height: 8),
            _themeTile('autoTime', '自动（按白天/黑夜时间切换）', c),
            _themeTile('system', '跟随系统', c),
            _themeTile('light', '浅色（白天）', c),
            _themeTile('dark', '深色（黑夜）', c),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 60,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E9E5B),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _save,
                child: const Text('保存',
                    style: TextStyle(fontSize: 20, color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  await _api.logout();
                  if (!mounted) return;
                  nav.pushReplacement(
                    MaterialPageRoute(builder: (_) => const LoginPage()),
                  );
                },
                child: const Text('退出登录', style: TextStyle(color: Colors.red, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 主题选项单条。
  Widget _themeTile(String value, String label, AppColors c) {
    return RadioListTile<String>(
      dense: true,
      title: Text(label, style: TextStyle(color: c.text)),
      value: value,
      groupValue: _theme,
      activeColor: Colors.green,
      onChanged: (v) async {
        final value = v!;
        setState(() => _theme = value);
        await _api.setThemeMode(value);
        themeNotifier.value = value;
      },
    );
  }
}
