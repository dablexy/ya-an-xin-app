// =============================================================
// 药安心 · 冒烟测试
// 作用：仅验证应用入口能正常构建出启动页，不依赖账号与本地数据。
// =============================================================

import 'package:flutter_test/flutter_test.dart';

import 'package:ya_an_xin/main.dart';

void main() {
  testWidgets('启动页能正常展示品牌名称', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    // 启动页展示 APP 名称
    expect(find.text('药安心'), findsOneWidget);
  });
}
