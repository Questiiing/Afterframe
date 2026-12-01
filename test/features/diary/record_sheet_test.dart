import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tonkatsu_box/features/diary/widgets/record_sheet.dart';

import '../../helpers/pump_app.dart';

void main() {
  late SharedPreferences prefs;
  late List<WatchRecord> records;
  late bool failSave;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    records = <WatchRecord>[];
    failSave = false;
  });

  Future<void> open(WidgetTester tester, String id, {String? initial}) async {
    await tester.pumpApp(
      Builder(
        builder: (BuildContext context) => TextButton(
          onPressed: () => showRecordSheet(
            context,
            title: '修改这次观看',
            draftId: id,
            initialNote: initial,
            onSave: (WatchRecord record) async {
              if (failSave) throw StateError('write failed');
              records.add(record);
            },
          ),
          child: const Text('写短评'),
        ),
      ),
      wrapInScaffold: true,
      prefs: prefs,
    );
    await tester.tap(find.text('写短评'));
    await tester.pumpAndSettle();
  }

  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await prefs.reload();
  }

  testWidgets(
    'expanded draft survives teardown and only clears on a successful save',
    (WidgetTester tester) async {
      await open(tester, 'entry:1', initial: '原短评');
      expect(find.text('短评'), findsOneWidget);
      final Finder field = find.byType(TextField);
      final double compact = tester.getSize(field).height;
      await tester.tap(find.byTooltip('放大输入框'));
      await tester.pumpAndSettle();
      expect(tester.getSize(field).height, greaterThan(compact * 2));
      final String longNote = '长影评\n' * 300;
      await tester.enterText(field, longNote);
      await tester.pumpAndSettle();
      expect(find.text('草稿已保存'), findsOneWidget);
      await restart(tester);
      expect(records, isEmpty);
      await open(tester, 'entry:2');
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      await restart(tester);
      await open(tester, 'entry:1', initial: '原短评');
      expect(find.text('已恢复草稿'), findsOneWidget);
      expect(tester.widget<TextField>(field).controller!.text, longNote);
      failSave = true;
      final Finder save = find.text('保存这次观看');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(records, isEmpty);
      expect(find.textContaining('观看记录保存失败'), findsOneWidget);
      expect(prefs.getKeys(), hasLength(1));
      failSave = false;
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(records.single.note, longNote.trim());
      await prefs.reload();
      expect(prefs.getKeys(), isEmpty);
    },
  );

  testWidgets('clearing an existing note is restored as an empty draft', (
    WidgetTester tester,
  ) async {
    await open(tester, 'entry:1', initial: '原短评');
    await tester.enterText(find.byType(TextField), '');
    await restart(tester);
    await open(tester, 'entry:1', initial: '原短评');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
    await tester.tap(find.byTooltip('放大输入框'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '继续写');
    await tester.tap(find.byTooltip('收起输入框'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '继续写',
    );
  });
}
