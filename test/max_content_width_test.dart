import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:healthy_lifestyle_stage9/app/max_content_width.dart';

void main() {
  const probe = Key('probe');

  Future<void> pumpAt(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: MediaQueryData(size: size),
          child: const MaxContentWidth(child: SizedBox.expand(key: probe)),
        ),
      ),
    );
  }

  testWidgets('wide screens get a centered column of the max width',
      (tester) async {
    await pumpAt(tester, const Size(1400, 900));

    final box = tester.getRect(find.byKey(probe));
    expect(box.width, MaxContentWidth.maxWidth);
    expect(box.height, 900);
    expect(box.center.dx, 700);
  });

  testWidgets('phones are untouched: the child fills the whole width',
      (tester) async {
    await pumpAt(tester, const Size(390, 800));

    final box = tester.getRect(find.byKey(probe));
    expect(box.width, 390);
    expect(box.left, 0);
    expect(box.height, 800);
  });

  testWidgets('the child sees the column width in MediaQuery', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    double? seen;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(1400, 900)),
          child: MaxContentWidth(
            child: Builder(builder: (context) {
              seen = MediaQuery.of(context).size.width;
              return const SizedBox.expand();
            }),
          ),
        ),
      ),
    );

    expect(seen, MaxContentWidth.maxWidth);
  });
}
