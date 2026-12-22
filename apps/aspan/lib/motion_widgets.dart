// SPDX-License-Identifier: AGPL-3.0-only
// Copyright (C) 2026 ASpan contributors.

import 'package:flutter/material.dart';

import 'motion.dart';
import 'palette.dart';

/// Slides a keyed row or tile from its previous slot to [slot]. Slots count
/// whole items (columns, rows), so nothing has to be measured; among items of
/// unequal size a slide starts slightly off. An [added] one fades in while the
/// others make room.
class MotionReflow extends StatelessWidget {
  final Offset slot;
  final bool added;
  final Widget child;
  const MotionReflow({
    super.key,
    required this.slot,
    this.added = false,
    required this.child,
  });
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Offset>(
    tween: Tween(end: slot),
    duration: Motion.duration(context, Motion.navigation),
    curve: Motion.curve,
    builder: (_, at, child) =>
        FractionalTranslation(translation: at - slot, child: child),
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: added ? 0 : 1, end: 1),
      duration: Motion.duration(context, Motion.navigation),
      curve: Motion.arrive,
      builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
      child: child,
    ),
  );
}

/// A column of similar rows that eases into changes: its height animates, and
/// rows with keys slide to their new places.
class MotionReflowColumn extends StatefulWidget {
  final List<Widget> children;
  final Widget? divider;
  const MotionReflowColumn({super.key, required this.children, this.divider});
  @override
  State<MotionReflowColumn> createState() => _MotionReflowColumnState();
}

class _MotionReflowColumnState extends State<MotionReflowColumn> {
  bool shown = false;
  @override
  void didUpdateWidget(MotionReflowColumn old) {
    super.didUpdateWidget(old);
    shown = true;
  }

  @override
  Widget build(BuildContext context) => AnimatedSize(
    // Never zero: that would request layout during layout and throw. With
    // reduced motion the framework shortens it by itself.
    duration: Motion.navigation,
    curve: Motion.curve,
    alignment: Alignment.topCenter,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in widget.children.indexed) ...[
          if (i > 0) ?widget.divider,
          MotionReflow(
            key: child.key == null ? null : ValueKey(child.key),
            slot: Offset(0, i.toDouble()),
            added: shown,
            child: child,
          ),
        ],
      ],
    ),
  );
}

/// [MotionReflowColumn] for lists of any length: a sliver that builds only the
/// rows in view. Every row comes with a key that stays with its content.
class MotionReflowSliver extends StatefulWidget {
  final List<(Key, WidgetBuilder)> rows;
  const MotionReflowSliver({super.key, required this.rows});
  @override
  State<MotionReflowSliver> createState() => _MotionReflowSliverState();
}

class _MotionReflowSliverState extends State<MotionReflowSliver> {
  late Map<Key, int> slots;

  /// Keys the current update brought in. Dropped after its frame, so rows
  /// built later by scrolling do not fade.
  Set<Key> added = const {};

  static Map<Key, int> slotsOf(MotionReflowSliver widget) => {
    for (final (i, (key, _)) in widget.rows.indexed) key: i,
  };

  @override
  void initState() {
    super.initState();
    slots = slotsOf(widget);
  }

  @override
  void didUpdateWidget(MotionReflowSliver old) {
    super.didUpdateWidget(old);
    final next = slotsOf(widget);
    added = next.keys.toSet()..removeAll(slots.keys);
    slots = next;
    WidgetsBinding.instance.addPostFrameCallback((_) => added = const {});
  }

  @override
  Widget build(BuildContext context) => SliverList.builder(
    itemCount: widget.rows.length,
    // Rows keep their state, and so slide, when sorted.
    findChildIndexCallback: (key) => slots[(key as ValueKey<Key>).value],
    itemBuilder: (context, i) {
      final (key, row) = widget.rows[i];
      return MotionReflow(
        key: ValueKey(key),
        slot: Offset(0, i.toDouble()),
        added: added.contains(key),
        child: row(context),
      );
    },
  );
}

/// Unfolds [child] from its top edge and folds it away when it becomes null.
/// The width stays, so only the height moves.
class MotionReveal extends StatelessWidget {
  final Widget? child;
  const MotionReveal({super.key, required this.child});
  @override
  Widget build(BuildContext context) => AnimatedSize(
    // Never zero; see [MotionReflowColumn].
    duration: Motion.navigation,
    curve: Motion.curve,
    alignment: Alignment.topCenter,
    child: child ?? const SizedBox(width: double.infinity),
  );
}

/// The selection behind [count] equal slots; it slides to slot [index].
class SlidingHighlight extends StatelessWidget {
  final int index, count;
  final Axis axis;
  final Widget child;
  const SlidingHighlight({
    super.key,
    required this.index,
    required this.count,
    this.axis = Axis.horizontal,
    required this.child,
  });
  @override
  Widget build(BuildContext context) {
    final at = count < 2 ? 0.0 : index / (count - 1) * 2 - 1;
    final horizontal = axis == Axis.horizontal;
    return AnimatedAlign(
      alignment: horizontal ? AlignmentDirectional(at, 0) : Alignment(0, at),
      duration: Motion.duration(context, Motion.navigation),
      curve: Motion.curve,
      child: FractionallySizedBox(
        widthFactor: horizontal ? 1 / count : 1,
        heightFactor: horizontal ? 1 : 1 / count,
        child: child,
      ),
    );
  }
}

/// One full-width row of equal options; the selection slides between them.
class SlidingSegments<T> extends StatelessWidget {
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  const SlidingSegments({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final colors = SpanColors.of(context);
    // The button keeps this much touch area above and below its track.
    final touch = theme.materialTapTargetSize == MaterialTapTargetSize.padded
        ? 4.0
        : 0.0;
    return Stack(
      children: [
        Positioned.fill(
          top: touch,
          bottom: touch,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.panel,
              border: Border.all(color: colors.line),
              borderRadius: BorderRadius.circular(10),
            ),
            child: SlidingHighlight(
              index: options.indexWhere((option) => option.$1 == value),
              count: options.length,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.soft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),
        ),
        // The framework button keeps semantics, focus and ink. Its own fills
        // and border must be clear, or they cover the sliding selection.
        SegmentedButton<T>(
          expandedInsets: EdgeInsets.zero,
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            backgroundColor: Colors.transparent,
            selectedBackgroundColor: Colors.transparent,
            foregroundColor: theme.colorScheme.onSurface,
            selectedForegroundColor: accent,
            side: BorderSide.none,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            visualDensity: VisualDensity.compact,
          ),
          segments: [
            for (final (id, label) in options)
              ButtonSegment(value: id, label: Text(label)),
          ],
          selected: {value},
          onSelectionChanged: (selection) => onChanged(selection.single),
        ),
      ],
    );
  }
}

/// An [InkWell] whose content gives a little while held.
class MotionPressable extends StatefulWidget {
  final VoidCallback? onTap, onLongPress;
  final double scale;
  final Widget child;
  const MotionPressable({
    super.key,
    this.onTap,
    this.onLongPress,
    required this.scale,
    required this.child,
  });
  @override
  State<MotionPressable> createState() => _MotionPressableState();
}

class _MotionPressableState extends State<MotionPressable> {
  final states = WidgetStatesController();
  @override
  void dispose() {
    states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InkWell(
    statesController: states,
    onTap: widget.onTap,
    onLongPress: widget.onLongPress,
    borderRadius: BorderRadius.circular(12),
    child: ListenableBuilder(
      listenable: states,
      builder: (context, child) =>
          Motion.press(context, states.value, child, widget.scale),
      child: widget.child,
    ),
  );
}

/// [showDialog], settling from slightly smaller as it fades in. Reduced
/// motion: it only fades. Every dialog opens through this.
Future<T?> showMotionDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showDialog<T>(
  context: context,
  animationStyle: const AnimationStyle(duration: Motion.navigation),
  builder: (context) => ScaleTransition(
    scale: (ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation)
        .drive(
          Tween(
            begin: MediaQuery.disableAnimationsOf(context) ? 1.0 : .94,
            end: 1.0,
          ).chain(CurveTween(curve: Motion.curve)),
        ),
    child: Builder(builder: builder),
  ),
);
