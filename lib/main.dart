import 'dart:async';

import 'package:flutter/material.dart';

import 'app.dart';
import 'data/referral_store.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _start();
}

Future<void> _start() async {
  try {
    final store = await ReferralStore.open();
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
            onPrimary: AppTokens.surface,
            surface: AppTokens.surface,
            onSurface: AppTokens.text,
            outline: AppTokens.border,
            surfaceTint: Colors.transparent,
          ),
          scaffoldBackgroundColor: AppTokens.background,
        ),
        home: Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Saved referrals cannot be opened on this phone right now. '
                    'Do not delay the transfer: write the handover on paper or '
                    'phone the hospital.',
                    style: TextStyle(fontSize: 18),
                  ),
                  const SizedBox(height: 16),
                  BigButton(label: 'Try again', onPressed: () => unawaited(_start())),
                ],
              ),
            ),
          ),
        ),
      );
}
