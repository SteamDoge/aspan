// SPDX-License-Identifier: AGPL-3.0-only
// Copyright (C) 2026 ASpan contributors.

import 'package:flutter/material.dart';

import '../motion.dart';

/// Lazy retained pages, keyed by identity.
class PageHost extends StatefulWidget {
  final Map<String, WidgetBuilder> pages;
  final String selected;
  const PageHost({super.key, required this.pages, required this.selected});
  @override
  State<PageHost> createState() => _PageHostState();
}

class _PageHostState extends State<PageHost>
    with SingleTickerProviderStateMixin {
  final Set<String> visited = {};

  /// The page still fading out; it takes no input and then goes offstage.
  String? leaving;
  late final AnimationController transition =
      AnimationController(vsync: this, value: 1, duration: Motion.navigation)
        ..addStatusListener((status) {
          if (status.isCompleted) setState(() => leaving = null);
        });
  late final Animation<double> arrive = transition.drive(
    CurveTween(curve: Motion.arrive),
  );
  late final Animation<double> leave = ReverseAnimation(transition)
      .drive(CurveTween(curve: Motion.depart));
  late final Animation<Offset> rise = arrive.drive(
    Tween(begin: const Offset(0, .012), end: Offset.zero),
  );

  @override
  void didUpdateWidget(PageHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected &&
        !MediaQuery.disableAnimationsOf(context)) {
      leaving = oldWidget.selected;
      transition.forward(from: 0);
    }
  }

  @override
  void dispose() {
    transition.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    visited.add(widget.selected);
    visited.removeWhere((id) => !widget.pages.containsKey(id));
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final MapEntry(key: id, value: builder) in widget.pages.entries)
          if (visited.contains(id)) _page(id, builder, widget.selected == id),
      ],
    );
  }

  Widget _page(String id, WidgetBuilder builder, bool selected) {
    final shown = selected || leaving == id;
    return Offstage(
      key: ValueKey(id),
      offstage: !shown,
      child: IgnorePointer(
        ignoring: !selected,
        child: ExcludeSemantics(
          excluding: !selected,
          child: TickerMode(
            enabled: shown,
            child: FocusScope(
              canRequestFocus: selected,
              child: FadeTransition(
                opacity: selected ? arrive : leave,
                child: SlideTransition(
                  position: selected
                      ? rise
                      : const AlwaysStoppedAnimation(Offset.zero),
                  child: RepaintBoundary(child: Builder(builder: builder)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
