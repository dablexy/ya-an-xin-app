// =============================================================
// 药安心 · 药品图片组件（方案B：本地 / 网络图片通用）
// 作用：同一段代码既读手机本地图片，也能显示后端返回的网络图，
//       页面不用再判断路径类型。
// =============================================================

import 'dart:io';

import 'package:flutter/material.dart';

import '../config.dart';

class MedImage extends StatelessWidget {
  /// 图片路径：本地文件路径，或后端返回的 /uploads/xxx 网络地址
  final String? path;

  final double? width;
  final double? height;
  final BoxFit fit;

  /// 无图 / 加载失败时显示的兜底图标
  final IconData fallbackIcon;

  const MedImage({
    super.key,
    this.path,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.fallbackIcon = Icons.medication,
  });

  @override
  Widget build(BuildContext context) {
    final url = resolveImageUrl(path);

    // 没有图片：直接显示兜底图标
    if (url.isEmpty) {
      return Icon(fallbackIcon, color: Colors.grey);
    }

    // 网络图片（完整 http 地址）
    if (url.startsWith('http')) {
      return Image.network(
        url,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => Icon(fallbackIcon, color: Colors.grey),
      );
    }

    // 本地文件路径
    return Image.file(
      File(url),
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => Icon(fallbackIcon, color: Colors.grey),
    );
  }
}
