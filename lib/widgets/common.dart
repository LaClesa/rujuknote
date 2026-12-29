import 'package:flutter/material.dart';

import '../data/referral_store.dart';
import '../models/referral.dart';

abstract final class AppTokens {
  static const Color background = Color(0xFFF3F6F4);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFD8DEDA);
  static const Color text = Color(0xFF16211C);
  static const Color muted = Color(0xFF5B6B62);
  static const Color accent = Color(0xFF0C7C66);
  static const Color onAccent = Color(0xFFFFFFFF);
  static const Color success = Color(0xFF1F8A4C);
  static const Color warning = Color(0xFFB2560B);
  static const Color danger = Color(0xFFC0392B);

  // Named fonts are not bundled (see pubspec.yaml), so TextStyle falls back to
  // the platform default when a device does not already provide them.
  static const String fontDisplay = 'Manrope';
  static const String fontBody = 'Inter';
  static const String fontMono = 'IBM Plex Mono';

  static const BorderRadius radius = BorderRadius.all(Radius.circular(10));
  static const double touchTarget = 56;
  static const double space = 8;
}

enum _StatusTone { success, warning, danger }

/// A tinted pill: the tone colour at ~12% opacity behind an icon and a word.
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.icon, required this.label, required this.tone});

  final IconData icon;
  final String label;
  final _StatusTone tone;

  Color get _color => switch (tone) {
        _StatusTone.success => AppTokens.success,
        _StatusTone.warning => AppTokens.warning,
        _StatusTone.danger => AppTokens.danger,
      };

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space * 2,
          vertical: AppTokens.space,
        ),
        decoration: BoxDecoration(
          color: _color.withValues(alpha: 0.12),
          borderRadius: AppTokens.radius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: _color),
            const SizedBox(width: AppTokens.space),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: AppTokens.fontBody,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _color,
                ),
              ),
            ),
          ],
        ),
      );
}

class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
    this.expand = true,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool secondary;

  /// Must be false inside a Row, which gives its children unbounded width.
  final bool expand;

  /// Optional leading icon. Omitted by default so existing call sites are unaffected.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    const minimum = Size(AppTokens.touchTarget, AppTokens.touchTarget);
    const shape = RoundedRectangleBorder(borderRadius: AppTokens.radius);
    final textStyle = TextStyle(
      fontFamily: AppTokens.fontBody,
      fontSize: 18,
      fontWeight: FontWeight.w700,
    );
    final label_ = icon == null
        ? Text(label, textAlign: TextAlign.center)
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: AppTokens.space),
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ],
          );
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
            child: label_,
          )
        : FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: AppTokens.accent,
              foregroundColor: AppTokens.onAccent,
              minimumSize: minimum,
              shape: shape,
              textStyle: textStyle,
            ),
            child: label_,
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
              margin: const EdgeInsets.only(bottom: AppTokens.space * 2),
              padding: const EdgeInsets.all(AppTokens.space * 2),
              decoration: BoxDecoration(
                color: AppTokens.surface,
                border: Border.all(color: AppTokens.danger, width: 1.5),
                borderRadius: AppTokens.radius,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _StatusBadge(
                    icon: Icons.cloud_off,
                    label: 'Not saved',
                    tone: _StatusTone.danger,
                  ),
                  const SizedBox(height: AppTokens.space),
                  const Text(
                    'Recent changes are only in memory and will be lost '
                    'if the app closes.',
                    style: TextStyle(
                      fontFamily: AppTokens.fontBody,
                      color: AppTokens.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppTokens.space * 2),
                  BigButton(
                    label: 'Try saving again',
                    icon: Icons.refresh,
                    onPressed: store.retryFailedWrites,
                  ),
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
        padding: const EdgeInsets.only(bottom: AppTokens.space * 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'STEP $step OF $totalSteps',
              style: TextStyle(
                color: AppTokens.muted,
                fontFamily: AppTokens.fontMono,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: AppTokens.space),
            Semantics(
              header: true,
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: AppTokens.fontDisplay,
                  color: AppTokens.text,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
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
    return Container(
      padding: const EdgeInsets.all(AppTokens.space * 2),
      decoration: BoxDecoration(
        color: AppTokens.surface,
        border: Border.all(color: AppTokens.border),
        borderRadius: AppTokens.radius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTokens.fontBody,
              color: AppTokens.muted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppTokens.space),
          Row(
            children: [
              Icon(
                Icons.schedule,
                size: 18,
                color: selected == null ? AppTokens.muted : AppTokens.accent,
              ),
              const SizedBox(width: AppTokens.space),
              Expanded(
                child: Text(
                  selected == null ? 'Time not known' : formatDisplayTime(selected),
                  style: TextStyle(
                    color: selected == null ? AppTokens.muted : AppTokens.text,
                    fontFamily: selected == null ? AppTokens.fontBody : AppTokens.fontMono,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (isFuture) ...[
            const SizedBox(height: AppTokens.space),
            const _StatusBadge(
              icon: Icons.warning_amber,
              label: 'Future date, check this',
              tone: _StatusTone.warning,
            ),
          ],
          const SizedBox(height: AppTokens.space * 2),
          Wrap(
            spacing: AppTokens.space,
            runSpacing: AppTokens.space,
            children: [
              BigButton(
                label: 'Now',
                icon: Icons.bolt,
                secondary: true,
                expand: false,
                onPressed: () => onChanged(toLocalDateTime(DateTime.now())),
              ),
              BigButton(
                label: 'Choose time',
                icon: Icons.edit_calendar_outlined,
                secondary: true,
                expand: false,
                onPressed: () => _pick(context),
              ),
              if (selected != null)
                BigButton(
                  label: 'Time not known',
                  icon: Icons.help_outline,
                  secondary: true,
                  expand: false,
                  onPressed: () => onChanged(null),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
