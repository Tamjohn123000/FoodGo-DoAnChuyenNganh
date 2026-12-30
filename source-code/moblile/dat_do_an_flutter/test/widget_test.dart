import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dat_do_an_flutter/screens/splash_screen.dart';

void main() {
  testWidgets('Kiem tra giao dien Splash FoodGo', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

    // Kiem tra cac thanh phan chinh cua giao dien Splash.
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('FoodGo'), findsOneWidget);
    expect(find.text('Ngon đến tận nhà'), findsOneWidget);

    // Khong goi pumpAndSettle vi thanh loading chay lap vo han.
    // Khong khoi tao ManHinhKhoiDong vi no co Future.delayed 3 giay
    // va cac lenh doc trang thai qua secure storage.
    await tester.pump(const Duration(milliseconds: 100));
  });
}
