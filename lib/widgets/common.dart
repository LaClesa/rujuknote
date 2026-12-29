import 'package:flutter/material.dart';

import '../data/referral_store.dart';
import '../models/referral.dart';

abstract final class AppTokens {
  static const Color background = Color(0xFFF6F6F2);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFF858C89);
  static const Color text = Color(0xFF151918);
  static const Color muted = Color(0xFF4A524F);
  static const Color accent = Color(0xFF0B5D55);
  // These apply only if declared under flutter.fonts in pubspec.yaml;
  // otherwise the platform font is used.
  static const String fontBody = 'Atkinson Hyperlegible';
  static const String fontMono = 'IBM Plex Mono';
  static const BorderRadius radius = BorderRadius.all(Radius.circular(4));
  static const double touchTarget = 56;
}

class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool secondary;

  /// Must be false inside a Row, which gives its children unbounded width.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    const minimum = Size(AppTokens.touchTarget, AppTokens.touchTarget);
    const shape = RoundedRectangleBorder(borderRadius: AppTokens.radius);
    const textStyle = TextStyle(
      fontFamily: AppTokens.fontBody,
      fontSize: 18,
      fontWeight: FontWeight.w700,
    );
    final child = Text(label, textAlign: TextAlign.center);
    final Widget button = secondary
        ? OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              backgroundColor: AppTokens.surface,
              foregroundColor: AppTokens.accent,
              side: const BorderSide(color: AppTokens.border),
              minimumSize: minimum,
              shape: shape,
              textStyle: textStyle,
            ),
            child: child,
          )
        : FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: AppTokens.accent,
              foregroundColor: AppTokens.surface,
              minimumSize: minimum,
              shape: shape,
              textStyle: textStyle,
            ),
            child: child,
          );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class SaveErrorBanner extends StatelessWidget {
  const SaveErrorBanner({super.key, required this.store});

  final ReferralStore store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (!store.hasSaveError) return const SizedBox.shrink();
          return Semantics(
            liveRegion: true,
            child: Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTokens.surface,
                border: Border.all(color: AppTokens.text, width: 3),
                borderRadius: AppTokens.radius,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'NOT SAVED. Recent changes are only in memory and will be lost '
                    'if the app closes.',
                    style: TextStyle(
                      color: AppTokens.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  BigButton(label: 'Try saving again', onPressed: store.retryFailedWrites),
                ],
              ),
            ),
          );
        },
      );
}

class StepHeader extends StatelessWidget {
  const StepHeader({
    super.key,
    required this.step,
    required this.title,
    this.totalSteps = 3,
  });

  final int step;
  final int totalSteps;
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Step $step of $totalSteps',
              style: const TextStyle(
                color: AppTokens.muted,
                fontFamily: AppTokens.fontMono,
                fontSize: 14,
              ),
            ),
            Semantics(
              header: true,
              child: Text(
                title,
                style: const TextStyle(
                  color: AppTokens.text,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
}

// Read as UTC so a daylight saving gap on the device cannot move the hour.
DateTime? _parseWallClock(LocalDateTime? value) =>
    value == null ? null : DateTime.tryParse('${value}Z');

String formatDisplayTime(LocalDateTime value) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final parsed = _parseWallClock(value);
  if (parsed == null) return value;
  return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}, ${value.substring(11)}';
}

class TimePickerField extends StatelessWidget {
  const TimePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;

  /// Null means the time is not known.
  final LocalDateTime? value;
  final ValueChanged<LocalDateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final current = _parseWallClock(value) ?? now;
    final first = DateTime(now.year - 1, now.month, now.day);
    final last = DateTime(now.year, now.month, now.day);
    var initial = DateTime(current.year, current.month, current.day);
    // showDatePicker asserts if the initial date is outside its range.
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;

    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: label,
    );
    if (date == null || !context.mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
      helpText: label,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time == null || !context.mounted) return;

    onChanged(toLocalDateTime(
      DateTime.utc(date.year, date.month, date.day, time.hour, time.minute),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final selected = value;
    final isFuture =
        selected != null && selected.compareTo(toLocalDateTime(DateTime.now())) > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppTokens.muted, fontSize: 16)),
        Text(
          selected == null ? 'Time not known' : formatDisplayTime(selected),
          style: const TextStyle(
            color: AppTokens.text,
            fontFamily: AppTokens.fontMono,
            fontSize: 18,
          ),
        ),
        if (isFuture)
          const Text(
            'This time is in the future. Check the date.',
            style: TextStyle(color: AppTokens.text, fontWeight: FontWeight.w700),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            BigButton(
              label: 'Now',
              secondary: true,
              expand: false,
              onPressed: () => onChanged(toLocalDateTime(DateTime.now())),
            ),
            BigButton(
              label: 'Choose time',
              secondary: true,
              expand: false,
              onPressed: () => _pick(context),
            ),
            if (selected != null)
              BigButton(
                label: 'Time not known',
                secondary: true,
                expand: false,
                onPressed: () => onChanged(null),
              ),
          ],
        ),
      ],
    );
  }
}
