import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../config.dart';
import '../data/referral_store.dart';
import '../logic/handover.dart';
import '../logic/phone.dart';
import '../models/referral.dart';
import '../services/share_service.dart';
import '../widgets/common.dart';

class SendScreen extends StatefulWidget {
  const SendScreen({
    super.key,
    required this.store,
    required this.referralId,
    required this.shareService,
  });

  final ReferralStore store;
  final String referralId;
  final ShareService shareService;

  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  final _phone = TextEditingController(text: AppConfig.receivingWhatsAppNumber);
  ShareOutcome? _outcome;
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<bool> _confirmIncomplete(int count) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: AppTokens.radius),
        title: const Text('Share with gaps?'),
        content: Text('Items missing or to check: $count.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Go back'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Share anyway'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _share() async {
    final referral = widget.store.byId(widget.referralId);
    if (referral == null || _busy) return;
    setState(() {
      _busy = true;
      _outcome = null;
    });

    // An urgent referral is never held back by a question.
    final issues = validateReferral(referral);
    if (!referral.urgent && issues.isNotEmpty) {
      final proceed = await _confirmIncomplete(issues.length);
      if (!mounted) return;
      if (!proceed) {
        setState(() => _busy = false);
        return;
      }
    }

    final outcome = await widget.shareService.share(
      buildHandover(referral),
      phone: _phone.text,
    );
    // Recorded even if the screen has closed, because the text has already left.
    if (outcome.handedOff) {
      unawaited(widget.store.update(
        widget.referralId,
        (current) => current.copyWith(
          status: ReferralStatus.shared,
          sharedAt: toLocalDateTime(DateTime.now()),
        ),
      ));
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _outcome = outcome;
    });
  }

  void _markUnsent() {
    unawaited(widget.store.update(
      widget.referralId,
      (current) => current.copyWith(status: ReferralStatus.draft),
    ));
    setState(() => _outcome = null);
  }

  String _issueText(ValidationIssue issue, Referral referral) {
    final id = issue.entryId;
    if (id == null) return issue.message;
    final entry = referral.entries.firstWhere((entry) => entry.id == id);
    final name = entry.description.trim().isEmpty ? 'Entry' : entry.description.trim();
    return '$name: ${issue.message}';
  }

  Widget _panel({required Widget child, double borderWidth = 1}) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTokens.surface,
          border: Border.all(
            color: borderWidth > 1 ? AppTokens.text : AppTokens.border,
            width: borderWidth,
          ),
          borderRadius: AppTokens.radius,
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Review and send')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: widget.store,
            builder: (context, _) {
              final referral = widget.store.byId(widget.referralId);
              if (referral == null) return const SizedBox.shrink();
              final issues = validateReferral(referral);
              final outcome = _outcome;
              final usesWhatsApp = buildWhatsAppUri(
                    _phone.text,
                    AppConfig.defaultCountryCode,
                    'check',
                  ) !=
                  null;

              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SaveErrorBanner(store: widget.store),
                    const StepHeader(step: 3, title: 'Check the handover'),
                    if (issues.isNotEmpty) ...[
                      _panel(
                        borderWidth: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Missing or to check',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                            for (final issue in issues)
                              Text(
                                '- ${_issueText(issue, referral)}',
                                style: const TextStyle(fontSize: 16),
                              ),
                            if (referral.urgent)
                              const Text(
                                'You can still share now.',
                                style: TextStyle(color: AppTokens.muted, fontSize: 16),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        BigButton(
                          label: 'Edit patient',
                          secondary: true,
                          expand: false,
                          // go, not push: a second copy of a form would hold stale values.
                          onPressed: () =>
                              context.go('/referral/${widget.referralId}/patient'),
                        ),
                        BigButton(
                          label: 'Edit care',
                          secondary: true,
                          expand: false,
                          onPressed: () =>
                              context.go('/referral/${widget.referralId}/care'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _panel(
                      child: SelectableText(
                        buildHandover(referral),
                        style: const TextStyle(
                          color: AppTokens.text,
                          fontFamily: AppTokens.fontMono,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Receiving WhatsApp number',
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      usesWhatsApp
                          ? 'This contains patient details. Check the number.'
                          : 'No usable number. The share menu will open instead.',
                      style: const TextStyle(color: AppTokens.muted, fontSize: 16),
                    ),
                    const SizedBox(height: 16),
                    BigButton(
                      label: referral.urgent ? 'Share urgent handover' : 'Share handover',
                      onPressed: _busy ? null : _share,
                    ),
                    if (outcome != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          outcome.message,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                    if (referral.status == ReferralStatus.shared) ...[
                      const SizedBox(height: 12),
                      BigButton(
                        label: 'Not sent: move to unfinished',
                        secondary: true,
                        onPressed: _busy ? null : _markUnsent,
                      ),
                    ],
                    const SizedBox(height: 12),
                    BigButton(
                      label: 'All referrals',
                      secondary: true,
                      onPressed: () => context.go('/'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
}
