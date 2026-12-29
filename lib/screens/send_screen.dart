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
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warning_amber, color: AppTokens.warning),
            SizedBox(width: 8),
            Flexible(child: Text('Share with gaps?')),
          ],
        ),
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
                      _IssuesPanel(referral: referral, issues: issues),
                      const SizedBox(height: 16),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _CompactAction(
                          icon: Icons.person_outline,
                          label: 'Edit patient',
                          // go, not push: a second copy of a form would hold stale values.
                          onPressed: () =>
                              context.go('/referral/${widget.referralId}/patient'),
                        ),
                        _CompactAction(
                          icon: Icons.medical_services_outlined,
                          label: 'Edit care',
                          onPressed: () =>
                              context.go('/referral/${widget.referralId}/care'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _HandoverPreview(text: buildHandover(referral)),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Receiving WhatsApp number',
                        prefixIcon: Icon(Icons.chat_bubble_outline),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline, color: AppTokens.muted, size: 16),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            usesWhatsApp
                                ? 'This contains patient details. Check the number.'
                                : 'No usable number. The share menu will open instead.',
                            style: const TextStyle(color: AppTokens.muted, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _busy ? null : _share,
                        icon: const Icon(Icons.send),
                        label: Text(
                          referral.urgent ? 'Share urgent handover' : 'Share handover',
                        ),
                      ),
                    ),
                    if (outcome != null) ...[
                      const SizedBox(height: 16),
                      _OutcomeBanner(outcome: outcome),
                    ],
                    if (referral.status == ReferralStatus.shared) ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _markUnsent,
                          icon: const Icon(Icons.undo),
                          label: const Text('Not sent: move to unfinished'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => context.go('/'),
                        icon: const Icon(Icons.inbox_outlined),
                        label: const Text('All referrals'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
}

class _CompactAction extends StatelessWidget {
  const _CompactAction({required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(AppTokens.touchTarget, AppTokens.touchTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppTokens.radius),
        ),
      );
}

class _IssuesPanel extends StatelessWidget {
  const _IssuesPanel({required this.referral, required this.issues});

  final Referral referral;
  final List<ValidationIssue> issues;

  String _issueText(ValidationIssue issue) {
    final id = issue.entryId;
    if (id == null) return issue.message;
    final entry = referral.entries.firstWhere((entry) => entry.id == id);
    final name = entry.description.trim().isEmpty ? 'Entry' : entry.description.trim();
    return '$name: ${issue.message}';
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTokens.warning.withValues(alpha: 0.12),
          border: Border.all(color: AppTokens.warning),
          borderRadius: AppTokens.radius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber, color: AppTokens.warning, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Missing or to check (${issues.length})',
                    style: TextStyle(
                      fontFamily: AppTokens.fontDisplay,
                      color: AppTokens.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final issue in issues)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '- ${_issueText(issue)}',
                  style: const TextStyle(color: AppTokens.text, fontSize: 15),
                ),
              ),
            if (referral.urgent) ...[
              const SizedBox(height: 4),
              const Text(
                'You can still share now.',
                style: TextStyle(color: AppTokens.muted, fontSize: 15),
              ),
            ],
          ],
        ),
      );
}

class _HandoverPreview extends StatelessWidget {
  const _HandoverPreview({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTokens.surface,
          border: Border.all(color: AppTokens.border),
          borderRadius: AppTokens.radius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.description_outlined, color: AppTokens.muted, size: 16),
                SizedBox(width: 4),
                Text(
                  'HANDOVER TEXT',
                  style: TextStyle(
                    color: AppTokens.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              text,
              style: TextStyle(
                color: AppTokens.text,
                fontFamily: AppTokens.fontMono,
                fontSize: 15,
              ),
            ),
          ],
        ),
      );
}

class _OutcomeBanner extends StatelessWidget {
  const _OutcomeBanner({required this.outcome});

  final ShareOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (outcome) {
      ShareOutcome.whatsAppOpened || ShareOutcome.shareSheetUsed => (
          Icons.check_circle,
          AppTokens.success,
        ),
      ShareOutcome.copied => (Icons.info, AppTokens.warning),
      ShareOutcome.cancelled => (Icons.info_outline, AppTokens.muted),
      ShareOutcome.failed => (Icons.error, AppTokens.danger),
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: AppTokens.radius,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  outcome.message,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
