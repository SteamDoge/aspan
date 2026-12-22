// SPDX-License-Identifier: AGPL-3.0-only
// Copyright (C) 2026 ASpan contributors.

import 'package:aspan/design.dart';
import 'package:aspan/navigation.dart';
import 'package:aspan/navigation/liquid_navigation_dock.dart';
import 'package:aspan/navigation/navigation_destination.dart';
import 'package:aspan/navigation/page_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Frame-by-frame values of the motion shared with AQ: each check pins the
/// state at one moment, so a different duration or curve fails.

void main() {
  const ms = Duration(milliseconds: 1);
  const box = SizedBox.expand(key: ValueKey('box'));

  Future<void> show(WidgetTester tester, Widget body) => tester.pumpWidget(
    MaterialApp(
      theme: spanTheme(Brightness.light),
      home: Scaffold(body: body),
    ),
  );
  Finder id(String value) => find.byKey(ValueKey(value), skipOffstage: false);
  T above<T extends Widget>(WidgetTester tester, Finder of) => tester.widget<T>(
    find.ancestor(of: of, matching: find.byType(T, skipOffstage: false)).first,
  );

  /// Everything that fades [of], multiplied.
  double opacity(WidgetTester tester, Finder of) => tester
      .widgetList<FadeTransition>(
        find.ancestor(
          of: of,
          matching: find.byType(FadeTransition, skipOffstage: false),
        ),
      )
      .fold(1, (all, fade) => all * fade.opacity.value);

  testWidgets('a highlight slides 7/8 of the way in half the time', (
    tester,
  ) async {
    Widget at(int index) => SizedBox(
      width: 300,
      height: 40,
      child: SlidingHighlight(index: index, count: 3, child: box),
    );
    await show(tester, at(0));
    await show(tester, at(2));
    await tester.pump(ms * 110);
    expect(tester.getTopLeft(id('box')).dx, closeTo(200 * .875, .5));
    await tester.pump(ms * 110);
    expect(tester.getTopLeft(id('box')).dx, 200);
  });

  testWidgets('rows slide to new places and a new one fades in', (
    tester,
  ) async {
    Widget rows(List<String> ids) => Align(
      alignment: Alignment.topCenter,
      child: MotionReflowColumn(
        children: [
          for (final id in ids) SizedBox(key: ValueKey(id), height: 40),
        ],
      ),
    );
    await show(tester, rows(['a', 'c']));
    expect(above<Opacity>(tester, id('a')).opacity, 1);
    await show(tester, rows(['a', 'b', 'c']));
    expect(tester.getTopLeft(id('c')).dy, 40);
    expect(above<Opacity>(tester, id('b')).opacity, 0);
    await tester.pump(ms * 110);
    expect(tester.getTopLeft(id('c')).dy, closeTo(75, .1));
    expect(above<Opacity>(tester, id('b')).opacity, closeTo(.770, .002));
    await tester.pump(ms * 110);
    expect(tester.getTopLeft(id('c')).dy, 80);
    await show(tester, rows(['c']));
    expect(id('a'), findsNothing);
    expect(tester.getTopLeft(id('c')).dy, 80);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(id('c')).dy, 0);
  });

  testWidgets('pages swap with hardly any overlap', (tester) async {
    Widget host(String selected) => PageHost(
      selected: selected,
      pages: {
        for (final id in ['a', 'b']) id: (_) => SizedBox(key: ValueKey('p$id')),
      },
    );
    await show(tester, host('a'));
    expect(id('pb'), findsNothing);
    await show(tester, host('b'));
    await tester.pump(ms * 44);
    expect(opacity(tester, id('pa')), closeTo(.333, .002));
    expect(opacity(tester, id('pb')), 0);
    await tester.pump(ms * 22);
    expect(opacity(tester, id('pa')), closeTo(0, .001));
    expect(opacity(tester, id('pb')), closeTo(.337, .002));
    await tester.pump(ms * 155);
    await tester.pump();
    expect(opacity(tester, id('pb')), 1);
    expect(above<Offstage>(tester, id('pa')).offstage, isTrue);
  });

  testWidgets('a pushed page slides a quarter width and fades', (tester) async {
    await show(tester, const SizedBox());
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => box));
    await tester.pump();
    await tester.pump(ms * 70);
    expect(tester.getTopLeft(id('box')).dx, closeTo(800 * .25 * .229, 1));
    expect(opacity(tester, id('box')), closeTo(1 / 3, .002));
    await tester.pump(ms * 210);
    expect(tester.getTopLeft(id('box')).dx, 0);
    navigator.pop();
    await tester.pump();
    await tester.pump(ms * 230);
    await tester.pump();
    expect(id('box'), findsNothing);
  });

  testWidgets('dialogs and menus settle from slightly smaller', (tester) async {
    await show(tester, const SizedBox());
    final context = tester.element(find.byType(Scaffold));
    double scale() => above<ScaleTransition>(tester, id('box')).scale.value;

    showMotionDialog<void>(context: context, builder: (_) => box);
    await tester.pump();
    expect(scale(), .94);
    await tester.pump(ms * 110);
    expect(scale(), closeTo(.9925, .0002));
    expect(opacity(tester, id('box')), closeTo(.684, .002));
    await tester.pumpAndSettle();
    expect(scale(), 1);
    Navigator.pop(context);
    await tester.pumpAndSettle();

    showContextMenu<int>(
      context,
      const Offset(9, 9),
      sections: const [
        [MenuAction(1, 'item', Icons.add)],
      ],
    );
    await tester.pump();
    final item = find.text('item');
    double menuScale() => above<ScaleTransition>(tester, item).scale.value;
    expect(menuScale(), .92);
    await tester.pump(ms * 80);
    expect(menuScale(), closeTo(.99, .0002));
    // The route's own linear fade multiplies the eased one.
    expect(opacity(tester, item), closeTo(.5 * .875, .002));
    await tester.pumpAndSettle();
  });

  testWidgets('button content gives while held', (tester) async {
    await show(
      tester,
      Center(
        child: TextButton(onPressed: () {}, child: const Text('go')),
      ),
    );
    final full = tester.getRect(find.text('go')).width;
    final hold = await tester.startGesture(tester.getCenter(find.text('go')));
    await tester.pump();
    await tester.pump(ms * 200);
    await tester.pump(ms * 200);
    expect(tester.getRect(find.text('go')).width, closeTo(full * .94, .01));
    await hold.up();
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('go')).width, full);
  });

  testWidgets('the dock lens follows the spring', (tester) async {
    var selected = 'a';
    await show(
      tester,
      StatefulBuilder(
        builder: (context, update) => Center(
          child: LiquidNavigationDock(
            items: const [
              SpanDestination(id: 'a', name: 'A', icon: Icons.home),
              SpanDestination(id: 'b', name: 'B', icon: Icons.search),
              SpanDestination(id: 'c', name: 'C', icon: Icons.person),
            ],
            selected: selected,
            onOpen: (id) => update(() => selected = id),
          ),
        ),
      ),
    );
    double lens() => tester.getCenter(id('navigation-glass-lens')).dx;
    final from = lens();
    await tester.tap(id('nav-b'));
    await tester.pump();
    expect(selected, 'b');
    await tester.pump(ms * 120);
    final early = lens();
    await tester.pump(ms * 104);
    final over = lens();
    await tester.pumpAndSettle();
    final way = lens() - from;
    expect((early - from) / way, closeTo(.833, .01));
    expect((over - from) / way, closeTo(1.047, .01));
  });

  testWidgets('reduced motion arrives at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    Widget at(int index, List<double> heights) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 300,
          height: 40,
          child: SlidingHighlight(index: index, count: 3, child: box),
        ),
        MotionReflowColumn(
          children: [for (final height in heights) SizedBox(height: height)],
        ),
      ],
    );
    await show(tester, at(0, [40]));
    await show(tester, at(2, [40, 40]));
    expect(tester.getTopLeft(id('box')).dx, 200);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long list slides sorted rows and builds only visible ones', (
    tester,
  ) async {
    final built = <int>{};
    Widget list(List<int> ids) => CustomScrollView(
      slivers: [
        MotionReflowSliver(
          rows: [
            for (final id in ids)
              (
                ValueKey(id),
                (_) {
                  built.add(id);
                  return SizedBox(key: ValueKey('r$id'), height: 40);
                },
              ),
          ],
        ),
      ],
    );
    double top(int i) => tester.getTopLeft(id('r$i')).dy;
    double shown(int i) => above<Opacity>(tester, id('r$i')).opacity;
    final many = List.generate(2000, (i) => i);
    await show(tester, list(many));
    expect(built.length, lessThan(60));
    expect(shown(0), 1);

    // 0 and 1 trade places; 5000 appears between them and the rest.
    await show(tester, list([1, 0, 5000, ...many.skip(2)]));
    expect((top(1), top(0), top(2)), (40, 0, 80));
    expect((shown(1), shown(5000)), (1, 0));
    await tester.pump(ms * 110);
    expect(top(1), closeTo(5, .1));
    expect(top(0), closeTo(35, .1));
    expect(top(2), closeTo(115, .1));
    expect(shown(5000), closeTo(.770, .002));
    // An unrelated rebuild halfway changes nothing.
    await show(tester, list([1, 0, 5000, ...many.skip(2)]));
    expect(shown(5000), closeTo(.770, .002));
    await tester.pump(ms * 110);
    expect((top(1), top(0), top(5000), top(2)), (0, 40, 80, 120));

    // A removed row is gone at once and the others close up.
    await show(tester, list([1, 0, ...many.skip(2)]));
    expect(id('r5000'), findsNothing);
    expect(top(2), 120);
    await tester.pumpAndSettle();
    expect(top(2), 80);

    // Rows that scrolling builds later do not fade, even just added ones.
    await show(tester, list([...many, for (var i = 0; i < 9; i++) 6000 + i]));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -90000));
    await tester.pump();
    expect(shown(6008), 1);
    await tester.pumpAndSettle();
  });

  testWidgets('a panel unfolds rows from its top edge', (tester) async {
    Widget panel(bool open) => SingleChildScrollView(
      child: Panel(
        dividerIndent: -1,
        children: [
          const SizedBox(height: 40),
          if (open) const SizedBox(key: ValueKey('more'), height: 80),
        ],
      ),
    );
    double height() => tester.getSize(find.byType(Panel)).height;
    await show(tester, panel(false));
    await show(tester, panel(true));
    expect(height(), 40);
    await tester.pump(ms * 110);
    expect(height(), closeTo(40 + 80 * .875, .1));
    await tester.pump(ms * 110);
    expect(height(), 120);
    await show(tester, panel(false));
    expect(id('more'), findsNothing);
    expect(height(), 120);
    await tester.pumpAndSettle();
    expect(height(), 40);
  });

  testWidgets('segments and the rail move one selection', (tester) async {
    Widget body(int index) => Row(
      children: [
        SpanNavigation(rail: true, selected: index, onSelected: (_) {}),
        SizedBox(
          width: 300,
          child: SlidingSegments(
            value: index,
            options: const [(0, 'x'), (1, 'y'), (2, 'z')],
            onChanged: (_) {},
          ),
        ),
      ],
    );
    final rail = id('rail-highlight');
    final segment = find.descendant(
      of: find.byType(SlidingHighlight).last,
      matching: find.byType(DecoratedBox),
    );
    await show(tester, body(0));
    final (y, x) = (tester.getTopLeft(rail).dy, tester.getTopLeft(segment).dx);
    await show(tester, body(2));
    await tester.pump(ms * 110);
    final (y1, x1) = (
      tester.getTopLeft(rail).dy,
      tester.getTopLeft(segment).dx,
    );
    await tester.pump(ms * 110);
    final (y2, x2) = (
      tester.getTopLeft(rail).dy,
      tester.getTopLeft(segment).dx,
    );
    expect(y2 - y, greaterThan(100));
    expect((y1 - y) / (y2 - y), closeTo(.875, .001));
    expect(x2 - x, closeTo(200, 2));
    expect((x1 - x) / (x2 - x), closeTo(.875, .001));
    // The selection sits exactly behind the chosen item.
    expect(
      tester.getCenter(rail),
      tester.getCenter(find.byKey(const ValueKey('nav-profile'))),
    );
    expect(tester.getCenter(segment).dx, tester.getCenter(find.text('z')).dx);
  });
}
