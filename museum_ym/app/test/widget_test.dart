import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:museum_ym/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('감상 기록과 테마 설정 저장', () async {
    SharedPreferences.setMockInitialValues({});
    final state = MuseumState(await SharedPreferences.getInstance());
    await state.save({'id': '1', 'title': '테스트'});
    expect(state.records.single['title'], '테스트');
    await state.setTheme(ThemeMode.dark);
    expect(state.theme, ThemeMode.dark);
    await state.remove('1');
    expect(state.records, isEmpty);
  });
  testWidgets('홈과 감상 기록 메뉴 표시', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = MuseumState(await SharedPreferences.getInstance());
    await tester.pumpWidget(MuseumApp(state: state));
    expect(find.text('MUSEUM_ym'), findsOneWidget);
    expect(find.text('오늘의 작품'), findsOneWidget);
    await tester.tap(find.text('감상 기록'));
    await tester.pumpAndSettle();
    expect(find.text('아직 저장한 감상 기록이 없습니다.'), findsOneWidget);
  });
}
