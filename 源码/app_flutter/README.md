# 药安心 · 连后端版（前端）

Flutter 前端工程，通过 HTTP 调用 Flask + MySQL 后端；后端启动方式见上级目录 `说明.md`。

## 运行步骤

1. 先按上级目录 `说明.md` 启动后端。
2. 打开 `lib/config.dart`，确认 `baseUrl` 指向后端实际地址。
3. 拉取依赖：`flutter pub get`
4. 运行调试：`flutter run`
5. 打包安卓安装包：`flutter build apk --release`
   （源码在中文路径下可能导致 AOT 编译崩溃，可先复制到全英文路径目录再打包。）

## 主要目录

- `lib/config.dart`：后端接口地址
- `lib/api_service.dart`：接口请求、登录态与缓存
- `lib/models.dart`：数据模型
- `lib/pages/`：老人端、子女端、日历、健康趋势、登录、设置等页面
