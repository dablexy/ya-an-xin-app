// =============================================================
// 药安心 · 网络互联版 后端地址配置
// 作用：决定 APP 连哪台"服务器"（跑后端的电脑）。
//
// 说明：
//   1. 打包时写入的默认地址是 kDefaultBaseUrl（电脑局域网 IP + 端口，末尾不加斜杠）。
//   2. 手机和电脑连同一个 WiFi 时，两台手机都指向电脑的局域网地址，即可互相看到数据。
//   3. 电脑换网络后 IP 会变：不必重新打包，直接在 APP 登录页点"服务器设置"改一下即可。
// =============================================================

import 'package:shared_preferences/shared_preferences.dart';

/// 打包时写入的默认后端地址（电脑局域网 IP + 端口，末尾不要加斜杠）
const String kDefaultBaseUrl = 'http://10.218.57.245:8000';

/// 本机偏好里保存服务器地址的键
const String kServerUrlKey = 'server_base_url';

/// 当前运行时生效的后端地址（登录页改完立即生效）
String baseUrl = kDefaultBaseUrl;

/// 规整用户输入的地址：去首尾空格、缺协议自动补 http://、去掉结尾多余斜杠
String normalizeUrl(String input) {
  var u = input.trim();
  if (u.isEmpty) return kDefaultBaseUrl;
  if (!u.startsWith('http://') && !u.startsWith('https://')) {
    u = 'http://$u';
  }
  while (u.endsWith('/')) {
    u = u.substring(0, u.length - 1);
  }
  return u;
}

/// 启动时读一次本机保存的服务器地址，没存过就用默认值
Future<void> loadServerUrl() async {
  final sp = await SharedPreferences.getInstance();
  final saved = (sp.getString(kServerUrlKey) ?? '').trim();
  if (saved.isNotEmpty) baseUrl = normalizeUrl(saved);
}

/// 保存新的服务器地址到本机，并立即生效
Future<void> saveServerUrl(String input) async {
  final sp = await SharedPreferences.getInstance();
  baseUrl = normalizeUrl(input);
  await sp.setString(kServerUrlKey, baseUrl);
}

/// 把后端返回的相对图片地址（/uploads/xxx）拼成可访问的完整 URL；
/// 已经是完整 http 地址的原样返回。
String resolveImageUrl(String? path) {
  if (path == null || path.isEmpty) return '';
  if (path.startsWith('http')) return path;
  if (path.startsWith('/')) return '$baseUrl$path';
  return path;
}
