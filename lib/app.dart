import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'data/referral_store.dart';
import 'screens/care_screen.dart';
import 'screens/patient_screen.dart';
import 'screens/referrals_screen.dart';
import 'screens/send_screen.dart';
import 'services/share_service.dart';
import 'widgets/common.dart';

class RujukNoteApp extends StatefulWidget {
  const RujukNoteApp({super.key, required this.store, this.shareService});

  final ReferralStore store;
  final ShareService? shareService;

  @override
  State<RujukNoteApp> createState() => _RujukNoteAppState();
}

class _RujukNoteAppState extends State<RujukNoteApp> {
  late final ShareService _shareService = widget.shareService ?? ShareService();

  // Held in state so that a rebuild does not reset navigation.
  late final GoRouter _router = GoRouter(
    errorBuilder: (context, state) => const _AppShell(
      referralId: null,
      activeStep: null,
      child: _NotFoundScreen(),
    ),
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => _AppShell(
          referralId: null,
          activeStep: null,
          child: ReferralsScreen(store: widget.store),
        ),
        // Nested so that Back still reaches the list after context.go.
        routes: [
          _referralRoute(
            'patient',
            _Step.patient,
            (id) => PatientScreen(key: ValueKey(id), store: widget.store, referralId: id),
          ),
          _referralRoute(
            'care',
            _Step.care,
            (id) => CareScreen(key: ValueKey(id), store: widget.store, referralId: id),
          ),
          _referralRoute(
            'send',
            _Step.send,
            (id) => SendScreen(
              key: ValueKey(id),
              store: widget.store,
              referralId: id,
              shareService: _shareService,
            ),
          ),
        ],
      ),
    ],
  );

  GoRoute _referralRoute(String step, _Step appStep, Widget Function(String id) build) => GoRoute(
        path: 'referral/:id/$step',
        builder: (context, state) {
          final id = state.pathParameters['id'];
          if (id == null || widget.store.byId(id) == null) {
            return const _AppShell(
              referralId: null,
              activeStep: null,
              child: _NotFoundScreen(),
            );
          }
          return _AppShell(
            referralId: id,
            activeStep: appStep,
            child: build(id),
          );
        },
      );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  static ThemeData _theme() {
    const inputBorder = OutlineInputBorder(
      borderRadius: AppTokens.radius,
      borderSide: BorderSide(color: AppTokens.border),
    );
    const displayStyle = TextStyle(fontFamily: AppTokens.fontDisplay, color: AppTokens.text);
    const bodyStyle = TextStyle(fontFamily: AppTokens.fontBody, color: AppTokens.text);
    return ThemeData(
      useMaterial3: true,
      fontFamily: AppTokens.fontBody,
      // Every role is set or falls back to these, so no default Material tint shows.
      colorScheme: const ColorScheme.light(
        primary: AppTokens.accent,
        onPrimary: AppTokens.onAccent,
        secondary: AppTokens.accent,
        onSecondary: AppTokens.onAccent,
        surface: AppTokens.surface,
        onSurface: AppTokens.text,
        onSurfaceVariant: AppTokens.muted,
        outline: AppTokens.border,
        error: AppTokens.danger,
        onError: AppTokens.onAccent,
        surfaceTint: Colors.transparent,
      ),
      scaffoldBackgroundColor: AppTokens.background,
      textTheme: TextTheme(
        displaySmall: displayStyle.copyWith(fontSize: 32, fontWeight: FontWeight.w800, height: 1.15),
        headlineMedium: displayStyle.copyWith(fontSize: 24, fontWeight: FontWeight.w700, height: 1.2),
        titleLarge: displayStyle.copyWith(fontSize: 18, fontWeight: FontWeight.w700, height: 1.3),
        bodyLarge: bodyStyle.copyWith(fontSize: 15, height: 1.4),
        bodyMedium: bodyStyle.copyWith(fontSize: 13, height: 1.4, color: AppTokens.muted),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppTokens.surface,
        foregroundColor: AppTokens.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: displayStyle.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
        shape: const Border(bottom: BorderSide(color: AppTokens.border)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppTokens.surface,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: AppTokens.accent, width: 2),
        ),
        labelStyle: bodyStyle.copyWith(fontSize: 15, color: AppTokens.muted),
        errorStyle: bodyStyle.copyWith(fontSize: 13, color: AppTokens.danger),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppTokens.accent,
          textStyle: bodyStyle.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
          minimumSize: const Size(AppTokens.touchTarget, AppTokens.touchTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppTokens.radius),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTokens.accent,
          foregroundColor: AppTokens.onAccent,
          disabledBackgroundColor: AppTokens.border,
          disabledForegroundColor: AppTokens.muted,
          elevation: 0,
          textStyle: bodyStyle.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: AppTokens.onAccent),
          minimumSize: const Size(double.infinity, AppTokens.touchTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppTokens.radius),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTokens.text,
          side: const BorderSide(color: AppTokens.border),
          textStyle: bodyStyle.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
          minimumSize: const Size(double.infinity, AppTokens.touchTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppTokens.radius),
        ),
      ),
      dividerTheme: const DividerThemeData(color: AppTokens.border, space: 1, thickness: 1),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
        title: 'RujukNote',
        debugShowCheckedModeBanner: false,
        theme: _theme(),
        routerConfig: _router,
      );
}

/// The step a referral flow is on. Null means the referrals list, not a referral.
enum _Step { patient, care, send }

/// The shell every route sits in: a centred phone-width column over the app
/// background, with the bottom nav that steps through one referral.
class _AppShell extends StatelessWidget {
  const _AppShell({required this.child, required this.referralId, required this.activeStep});

  final Widget child;
  final String? referralId;
  final _Step? activeStep;

  void _goStep(BuildContext context, _Step step) {
    final id = referralId;
    if (id == null) return;
    final path = switch (step) {
      _Step.patient => 'patient',
      _Step.care => 'care',
      _Step.send => 'send',
    };
    context.go('/referral/$id/$path');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppTokens.background,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: child,
          ),
        ),
        bottomNavigationBar: _BottomNav(
          activeStep: activeStep,
          stepsEnabled: referralId != null,
          onHome: () => context.go('/'),
          onStep: (step) => _goStep(context, step),
        ),
      );
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.activeStep,
    required this.stepsEnabled,
    required this.onHome,
    required this.onStep,
  });

  final _Step? activeStep;
  final bool stepsEnabled;
  final VoidCallback onHome;
  final void Function(_Step step) onStep;

  // Align with heightFactor 1, not Center: in the bottomNavigationBar slot a
  // Center takes the whole screen height and leaves the body none.
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SafeArea(
            top: false,
            child: Container(
              decoration: const BoxDecoration(
                color: AppTokens.surface,
                border: Border(top: BorderSide(color: AppTokens.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _NavItem(
                      icon: Icons.inbox_outlined,
                      selectedIcon: Icons.inbox,
                      label: 'Referrals',
                      selected: activeStep == null,
                      enabled: true,
                      onTap: onHome,
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      icon: Icons.person_outline,
                      selectedIcon: Icons.person,
                      label: 'Patient',
                      selected: activeStep == _Step.patient,
                      enabled: stepsEnabled,
                      onTap: () => onStep(_Step.patient),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      icon: Icons.medical_services_outlined,
                      selectedIcon: Icons.medical_services,
                      label: 'Care',
                      selected: activeStep == _Step.care,
                      enabled: stepsEnabled,
                      onTap: () => onStep(_Step.care),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      icon: Icons.send_outlined,
                      selectedIcon: Icons.send,
                      label: 'Send',
                      selected: activeStep == _Step.send,
                      enabled: stepsEnabled,
                      onTap: () => onStep(_Step.send),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = !enabled
        ? AppTokens.muted.withValues(alpha: 0.4)
        : selected
            ? AppTokens.accent
            : AppTokens.muted;
    return Semantics(
      selected: selected,
      button: true,
      enabled: enabled,
      label: label,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTokens.touchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              // min: the bottom bar is offered the whole screen height, and a
              // max-size column took all of it, leaving the page no room.
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(selected ? selectedIcon : icon, color: color, size: 22),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppTokens.fontBody,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Not found')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.search_off, color: AppTokens.muted, size: 40),
                const SizedBox(height: 16),
                Text(
                  'This referral or page could not be found on this phone.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'It may have been removed, or the link points to a device this is not on.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTokens.muted, fontSize: 15),
                ),
                const SizedBox(height: 24),
                BigButton(label: 'All referrals', onPressed: () => context.go('/')),
              ],
            ),
          ),
        ),
      );
}
