// =============================================================
// 药安心 · 主题配色
// 职责：提供明暗两套配色与全局主题模式通知，页面统一从这里取色。
// =============================================================

import 'package:flutter/material.dart';

/// 全局主题模式通知：设置页切换主题后，通知主界面刷新。
/// 取值：'system' 跟随系统 / 'light' 浅色 / 'dark' 深色 / 'autoTime' 按时间自动
final ValueNotifier<String> themeNotifier = ValueNotifier('autoTime');

/// 配色辅助：根据当前明暗模式返回对应颜色，切换白天/黑夜时界面跟着变。
class AppColors {
  final bool dark;
  AppColors(this.dark);

  Color get background => dark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F6F8);
  Color get card => dark ? const Color(0xFF242424) : Colors.white;
  Color get primaryCard => dark ? const Color(0xFF1E5B33) : const Color(0xFFE8F5EC);
  Color get text => dark ? Colors.white : Colors.black87;
  Color get subText => dark ? Colors.white70 : Colors.black54;
  Color get hint => dark ? Colors.white38 : Colors.black38;
  Color get divider => dark ? Colors.white24 : Colors.black12;
}
