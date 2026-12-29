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
    errorBuilder: (context, state) => const _NotFoundScreen(),
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => ReferralsScreen(store: widget.store),
        // Nested so that Back still reaches the list after context.go.
        routes: [
          _referralRoute(
            'patient',
            (id) => PatientScreen(key: ValueKey(id), store: widget.store, referralId: id),
          ),
          _referralRoute(
            'care',
            (id) => CareScreen(key: ValueKey(id), store: widget.store, referralId: id),
          ),
          _referralRoute(
            'send',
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

  GoRoute _referralRoute(String step, Widget Function(String id) build) => GoRoute(
        path: 'referral/:id/$step',
        builder: (context, state) {
          final id = state.pathParameters['id'];
          if (id == null || widget.store.byId(id) == null) {
            return const _NotFoundScreen();
          }
          return build(id);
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
    return ThemeData(
      useMaterial3: true,
      fontFamily: AppTokens.fontBody,
      // Every role is set or falls back to these, so no default Material tint shows.
      colorScheme: const ColorScheme.light(
        primary: AppTokens.accent,
        onPrimary: AppTokens.surface,
        secondary: AppTokens.accent,
        onSecondary: AppTokens.surface,
        surface: AppTokens.surface,
        onSurface: AppTokens.text,
        onSurfaceVariant: AppTokens.muted,
        outline: AppTokens.border,
        error: AppTokens.text,
        onError: AppTokens.surface,
        surfaceTint: Colors.transparent,
      ),
      scaffoldBackgroundColor: AppTokens.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppTokens.surface,
        foregroundColor: AppTokens.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: AppTokens.border)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppTokens.surface,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: AppTokens.accent, width: 2),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(AppTokens.touchTarget, AppTokens.touchTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppTokens.radius),
        ),
      ),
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

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Not found')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This referral or page could not be found on this phone.',
                  style: TextStyle(fontSize: 18),
                ),
                const SizedBox(height: 16),
                BigButton(label: 'All referrals', onPressed: () => context.go('/')),
              ],
            ),
          ),
        ),
      );
}
