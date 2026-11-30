// =============================================================
// 药安心 · 登录 / 注册页
// 职责：账号密码登录、手机号验证码登录；注册选择身份、填写手机号与姓名，
//       并需勾选安全协议校验。
// =============================================================

import 'dart:async';
import 'package:flutter/material.dart';

import '../api_service.dart';
import '../config.dart';
import '../models.dart';
import '../theme.dart';
import 'elder_page.dart';
import 'child_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  bool _isLogin = true; // true 登录 / false 注册
  bool _useSms = false; // true 验证码登录 / false 密码登录
  String _role = 'elder';
  bool _agreed = false; // 安全协议勾选
  bool _obscurePass = true; // 密码是否隐藏
  bool _obscureConfirm = true; // 确认密码是否隐藏
  int _countdown = 0; // 获取验证码倒计时
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _userCtrl.dispose();
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  /// 弹窗修改后端服务器地址（两台手机都指向跑后端的那台电脑）
  Future<void> _showServerSetting() async {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    final ctrl = TextEditingController(text: baseUrl);
    final input = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('服务器地址'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '填写运行后端那台电脑的局域网地址，例如 http://192.168.1.5:8000。\n'
                '手机需要和这台电脑连在同一个 WiFi 下。',
                style: TextStyle(color: c.subText, fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: '后端地址',
                  hintText: 'http://192.168.1.5:8000',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (input == null) return;
    await saveServerUrl(input);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('服务器地址已设为 $baseUrl')),
    );
  }

  /// 发送验证码（请求后端发送）。
  Future<void> _sendCode() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.length != 11) {
      _toast('请输入正确的 11 位手机号');
      return;
    }
    await ApiService.instance.sendSmsCode(phone);
    setState(() => _countdown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_countdown > 0) {
        setState(() => _countdown--);
      } else {
        _timer?.cancel();
      }
    });
    if (mounted) _toast('验证码已发送');
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// 弹出用户协议与隐私政策说明。
  void _showAgreement() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('用户协议与隐私政策'),
        content: const SingleChildScrollView(
          child: Text(
            '一、用户协议\n'
            '1. 药安心为家庭用药提醒工具，帮助老人按时服药、子女远程关注用药情况。\n'
            '2. 请如实填写姓名、手机号等信息；紧急电话请填写可及时联系到的家人。\n'
            '3. 药品用量与提醒说明由录入人负责核对，本应用不替代医生医嘱。\n\n'
            '二、隐私政策\n'
            '1. 账号、药品与服药记录仅用于本应用的提醒与家庭绑定功能。\n'
            '2. 数据按账号保存在服务端，按安全规范存储，不会向无关第三方披露。\n'
            '3. 您可以在设置中修改称呼、紧急电话，或退出登录清除本机登录状态。',
            style: TextStyle(height: 1.6, fontSize: 14),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('我知道了'),
          ),
        ],
      ),
    );
  }

  /// 提交登录或注册。
  Future<void> _submit() async {
    if (!_agreed) {
      _toast('请先勾选同意用户协议与隐私条款');
      return;
    }

    final api = ApiService.instance;

    if (_isLogin) {
      AppAccount? acc;
      if (_useSms) {
        acc = await api.loginByPhoneCode(
            _phoneCtrl.text.trim(), _codeCtrl.text.trim());
      } else {
        acc = await api.loginByPassword(
            _userCtrl.text.trim(), _passCtrl.text.trim());
      }
      if (!mounted) return;
      if (acc != null) {
        _gotoHome(acc.role);
      } else {
        _toast(_useSms ? '验证码错误或账号不存在' : '用户名或密码错误');
      }
    } else {
      final username = _userCtrl.text.trim();
      final pass = _passCtrl.text.trim();
      final confirm = _confirmCtrl.text.trim();
      final phone = _phoneCtrl.text.trim();
      final name = _nameCtrl.text.trim();
      if (username.isEmpty || pass.isEmpty || phone.isEmpty || name.isEmpty) {
        _toast('请填写完整注册信息');
        return;
      }
      if (username.length < 3) {
        _toast('用户名至少 3 个字符');
        return;
      }
      if (pass.length < 6) {
        _toast('密码至少 6 位');
        return;
      }
      if (confirm != pass) {
        _toast('两次输入的密码不一致');
        return;
      }
      if (phone.length != 11 || !RegExp(r'^1\d{10}$').hasMatch(phone)) {
        _toast('请输入正确的 11 位手机号');
        return;
      }
      final err = await api.register(
        username: username,
        password: pass,
        role: _role,
        realName: name,
        phone: phone,
      );
      if (!mounted) return;
      if (err != null) {
        _toast(err);
        return;
      }
      final acc = await api.loginByPassword(username, pass);
      if (acc != null) _gotoHome(acc.role);
    }
  }

  void _gotoHome(String role) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => role == 'elder' ? const ElderPage() : const ChildPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 32),
              const Icon(Icons.medication, color: Color(0xFF2E9E5B), size: 64),
              const SizedBox(height: 16),
              Text('药安心',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: c.text, fontSize: 32, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),

              // 登录 / 注册 切换
              Row(children: [
                _tabButton(_isLogin, '登录', () => setState(() => _isLogin = true)),
                _tabButton(!_isLogin, '注册', () => setState(() => _isLogin = false)),
              ]),
              const SizedBox(height: 20),

              if (_isLogin)
                Row(children: [
                  _tabButton(!_useSms, '密码登录',
                      () => setState(() => _useSms = false)),
                  _tabButton(_useSms, '验证码登录',
                      () => setState(() => _useSms = true)),
                ]),
              const SizedBox(height: 16),

              if (!_useSms || !_isLogin)
                _field(c, _userCtrl, '用户名', Icons.person),
              if (!_useSms || !_isLogin) const SizedBox(height: 14),
              if (!_useSms || !_isLogin)
                _passwordField(c, _passCtrl, '密码', _obscurePass,
                    () => setState(() => _obscurePass = !_obscurePass)),
              if (!_isLogin) const SizedBox(height: 14),
              if (!_isLogin)
                _passwordField(c, _confirmCtrl, '确认密码', _obscureConfirm,
                    () => setState(() => _obscureConfirm = !_obscureConfirm)),
              if (!_isLogin) const SizedBox(height: 14),
              if (!_isLogin) _field(c, _nameCtrl, '姓名 / 称呼', Icons.badge),
              const SizedBox(height: 14),
              _field(c, _phoneCtrl, '手机号', Icons.phone,
                  keyboard: TextInputType.phone),

              if (_useSms && _isLogin) ...[
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: _field(c, _codeCtrl, '验证码', Icons.shield)),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _countdown > 0 ? null : _sendCode,
                    child: Text(_countdown > 0 ? '${_countdown}s' : '获取验证码'),
                  ),
                ]),
              ],

              if (!_isLogin) ...[
                const SizedBox(height: 18),
                Text('选择身份', style: TextStyle(color: c.subText, fontSize: 16)),
                Row(children: [
                  Expanded(child: _roleTile('elder', '老人端', c)),
                  Expanded(child: _roleTile('child', '子女端', c)),
                ]),
              ],

              const SizedBox(height: 18),
              Row(children: [
                Checkbox(
                  value: _agreed,
                  activeColor: Colors.green,
                  onChanged: (v) => setState(() => _agreed = v ?? false),
                ),
                Expanded(
                  child: InkWell(
                    onTap: _showAgreement,
                    child: Text.rich(
                      TextSpan(
                        style: TextStyle(color: c.subText, fontSize: 14),
                        children: const [
                          TextSpan(text: '我已阅读并同意'),
                          TextSpan(
                            text: '《用户协议》',
                            style: TextStyle(color: Colors.green),
                          ),
                          TextSpan(text: '和'),
                          TextSpan(
                            text: '《隐私政策》',
                            style: TextStyle(color: Colors.green),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 12),

              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E9E5B),
                  minimumSize: const Size(double.infinity, 56),
                ),
                onPressed: _submit,
                child: Text(_isLogin ? '登录' : '注册',
                    style: const TextStyle(fontSize: 20, color: Colors.white)),
              ),

              // 服务器地址入口：两台手机分别指向同一台电脑，数据才能互通
              TextButton.icon(
                onPressed: _showServerSetting,
                icon: const Icon(Icons.dns_outlined,
                    size: 16, color: Colors.grey),
                label: Text(
                  '服务器：$baseUrl',
                  style: TextStyle(color: c.subText, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabButton(bool active, String label, VoidCallback onTap) {
    return Expanded(
      child: TextButton(
        onPressed: onTap,
        child: Text(label,
            style: TextStyle(
                fontSize: 18,
                fontWeight: active ? FontWeight.bold : FontWeight.normal,
                color: active ? Colors.green : Colors.grey)),
      ),
    );
  }

  Widget _roleTile(String value, String label, AppColors c) {
    return RadioListTile<String>(
      dense: true,
      title: Text(label, style: TextStyle(color: c.text)),
      value: value,
      groupValue: _role,
      activeColor: Colors.green,
      onChanged: (v) => setState(() => _role = v!),
    );
  }

  Widget _field(AppColors c, TextEditingController ctrl, String label, IconData icon,
      {bool obscure = false, TextInputType? keyboard}) {
    return TextField(
      controller: ctrl,
      obscureText: obscure,
      keyboardType: keyboard,
      style: TextStyle(color: c.text, fontSize: 18),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: c.hint),
        labelStyle: TextStyle(color: c.hint),
        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: c.divider)),
        focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.green)),
      ),
    );
  }

  /// 密码输入框：带明文/隐藏切换的小眼睛按钮。
  Widget _passwordField(AppColors c, TextEditingController ctrl, String label,
      bool obscure, VoidCallback onToggle) {
    return TextField(
      controller: ctrl,
      obscureText: obscure,
      keyboardType: TextInputType.visiblePassword,
      style: TextStyle(color: c.text, fontSize: 18),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(Icons.lock, color: c.hint),
        suffixIcon: IconButton(
          icon: Icon(obscure ? Icons.visibility : Icons.visibility_off,
              color: c.hint),
          onPressed: onToggle,
        ),
        labelStyle: TextStyle(color: c.hint),
        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: c.divider)),
        focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.green)),
      ),
    );
  }
}
