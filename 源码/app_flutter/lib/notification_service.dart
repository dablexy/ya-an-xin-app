// =============================================================
// 药安心 · 本机通知服务
// 职责：初始化通知渠道、发送本机通知栏提醒。
// 远程推送（APP 未打开也能提醒、跨设备推送）需要后端推送通道配合；
// 当前先实现本机通知栏提醒，推送 token 已在 ApiService 提供保存接口。
// =============================================================

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );
    // 建立"服药提醒"通知渠道（Android 13+ 按渠道展示）
    const channel = AndroidNotificationChannel(
      'med_reminder',
      '服药提醒',
      description: '到点提醒老人按时服药',
      importance: Importance.high,
    );
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.createNotificationChannel(channel);
    // Android 13+ 运行时申请通知权限，否则通知栏提醒可能发不出来
    await androidImpl?.requestNotificationsPermission();
  }

  /// 发送一条本机通知栏提醒（类似 QQ/微信的顶部通知）。
  static Future<void> showReminder(String title, String body) async {
    await _plugin.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'med_reminder',
          '服药提醒',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}
