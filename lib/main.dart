import 'dart:async';

import 'package:flutter/material.dart';

import 'app.dart';
import 'data/demo_data.dart';
import 'data/referral_store.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _start();
}

Future<void> _start() async {
  try {
    final store = await ReferralStore.open();
    // A first run opens on sample referrals instead of an empty list.
    if (store.referrals.isEmpty && store.unreadableKeys.isEmpty) {
      try {
        await installDemoData(store);
      } catch (error) {
        debugPrint('Sample data not loaded: ${error.runtimeType}');
      }
    }
    runApp(RujukNoteApp(store: store));
  } catch (error) {
    // The error type only: platform messages could echo stored patient data.
    debugPrint('Storage unavailable: ${error.runtimeType}');
    runApp(const _StorageErrorApp());
  }
}

/// Shown instead of the app, because accepting notes that cannot be saved
/// would lose them without the midwife knowing.
class _StorageErrorApp extends StatelessWidget {
  const _StorageErrorApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'RujukNote',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: AppTokens.fontBody,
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
        ),
        home: Scaffold(
          backgroundColor: AppTokens.background,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppTokens.surface,
                          borderRadius: AppTokens.radius,
                          border: Border.all(color: AppTokens.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppTokens.danger.withValues(alpha: 0.12),
                                borderRadius: AppTokens.radius,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.save_alt, color: AppTokens.danger, size: 16),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Storage unavailable',
                                    style: TextStyle(
                                      fontFamily: AppTokens.fontBody,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppTokens.danger,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Saved referrals cannot be opened on this phone right now. '
                              'Do not delay the transfer: write the handover on paper or '
                              'phone the hospital.',
                              style: TextStyle(
                                fontFamily: AppTokens.fontBody,
                                fontSize: 18,
                                height: 1.4,
                                color: AppTokens.text,
                              ),
                            ),
                            const SizedBox(height: 24),
                            BigButton(label: 'Try again', onPressed: () => unawaited(_start())),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
