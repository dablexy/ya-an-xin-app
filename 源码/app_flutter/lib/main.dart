// =============================================================
// 药安心 · 应用入口
// 职责：初始化数据层与本地通知、配置白天/黑夜主题、启动页跳转。
// 页面拆分：登录 pages/login_page.dart、老人端 pages/elder_page.dart、
//          子女端 pages/child_page.dart、设置 pages/settings_page.dart、
//          日历 pages/calendar_page.dart。
// =============================================================

import 'dart:async';

import 'package:flutter/material.dart';

import 'api_service.dart';
import 'config.dart';
import 'notification_service.dart';
import 'theme.dart';
import 'pages/login_page.dart';
import 'pages/elder_page.dart';
import 'pages/child_page.dart';

/// 主题刷新计时器：autoTime 模式下每分钟触发一次重建，跨过 6:00/18:00 自动切换深浅。
final ValueNotifier<int> _themeTick = ValueNotifier(0);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 先读本机保存的服务器地址，再初始化数据层（数据层建依赖请求要用到它）
  await loadServerUrl();
  await ApiService.instance.load();
  themeNotifier.value = ApiService.instance.themeMode;
  await NotificationService.init();
  Timer.periodic(const Duration(minutes: 1), (_) => _themeTick.value++);
  runApp(const MyApp());
}

/// 根据主题模式字符串解析 Flutter 的 ThemeMode。
/// autoTime：早6点到晚18点用浅色，其余用深色。
ThemeMode _resolveThemeMode(String mode) {
  switch (mode) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    case 'system':
      return ThemeMode.system;
    default:
      final h = DateTime.now().hour;
      return (h >= 6 && h < 18) ? ThemeMode.light : ThemeMode.dark;
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: themeNotifier,
      builder: (_, mode, __) {
        return ValueListenableBuilder<int>(
          valueListenable: _themeTick,
          builder: (_, __, ___) {
            return MaterialApp(
              title: '药安心',
              debugShowCheckedModeBanner: false,
              themeMode: _resolveThemeMode(mode),
              theme: _lightTheme(),
              darkTheme: _darkTheme(),
              home: const SplashPage(),
            );
          },
        );
      },
    );
  }

  ThemeData _lightTheme() => ThemeData(
        brightness: Brightness.light,
        primarySwatch: Colors.green,
        scaffoldBackgroundColor: const Color(0xFFF5F6F8),
        useMaterial3: true,
      );

  ThemeData _darkTheme() => ThemeData(
        brightness: Brightness.dark,
        primarySwatch: Colors.green,
        scaffoldBackgroundColor: const Color(0xFF1A1A1A),
        useMaterial3: true,
      );
}

/// 启动页：展示品牌 Logo，短暂停留后按登录状态进入对应端。
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await Future.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    final acc = ApiService.instance.current;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => acc == null
            ? const LoginPage()
            : acc.role == 'elder'
                ? const ElderPage()
                : const ChildPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    return Scaffold(
      backgroundColor: c.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: const Color(0xFF2E9E5B),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.medication, color: Colors.white, size: 56),
            ),
            const SizedBox(height: 24),
            Text('药安心',
                style: TextStyle(
                    color: c.text, fontSize: 36, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('长辈健康用药守护',
                style: TextStyle(color: c.subText, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}
