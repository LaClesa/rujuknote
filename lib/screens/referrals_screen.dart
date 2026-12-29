import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/referral_store.dart';
import '../models/referral.dart';
import '../widgets/common.dart';

class ReferralsScreen extends StatelessWidget {
  const ReferralsScreen({super.key, required this.store});

  final ReferralStore store;

  void _start(BuildContext context, {required bool urgent}) {
    final referral = store.createReferral(urgent: urgent);
    context.push('/referral/${referral.id}/patient');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppTokens.background,
        appBar: AppBar(title: const Text('RujukNote')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final all = store.referrals;
              final drafts = all.where((r) => r.status == ReferralStatus.draft).toList();
              final orderedDrafts = [
                ...drafts.where((r) => r.urgent),
                ...drafts.where((r) => !r.urgent),
              ];
              final shared = all.where((r) => r.status == ReferralStatus.shared).toList();
              final unreadable = store.unreadableKeys.length;

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SaveErrorBanner(store: store),
                  BigButton(
                    label: 'Urgent referral',
                    icon: Icons.bolt,
                    onPressed: () => _start(context, urgent: true),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: () => _start(context, urgent: false),
                      icon: const Icon(Icons.add),
                      label: const Text('New referral'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppTokens.accent,
                        minimumSize: const Size(double.infinity, AppTokens.touchTarget),
                        shape: const RoundedRectangleBorder(borderRadius: AppTokens.radius),
                        textStyle: const TextStyle(
                          fontFamily: AppTokens.fontBody,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (unreadable > 0) ...[
                    _IssuePanel(
                      icon: Icons.error_outline,
                      color: AppTokens.danger,
                      message:
                          'Saved records that cannot be read: $unreadable. They have been '
                          'left unchanged on this phone. Do not clear app data; ask for '
                          'technical help.',
                    ),
                  ],
                  _SectionTitle('Unfinished', count: orderedDrafts.length),
                  if (orderedDrafts.isEmpty)
                    const _EmptyNote(
                      icon: Icons.inbox_outlined,
                      message: 'No unfinished referrals.',
                    ),
                  for (final referral in orderedDrafts)
                    _ReferralTile(
                      referral: referral,
                      onTap: () => context.push('/referral/${referral.id}/patient'),
                    ),
                  _SectionTitle('Shared', count: shared.length),
                  if (shared.isEmpty)
                    const _EmptyNote(
                      icon: Icons.send_outlined,
                      message: 'No shared referrals.',
                    ),
                  for (final referral in shared)
                    _ReferralTile(
                      referral: referral,
                      onTap: () => context.push('/referral/${referral.id}/send'),
                    ),
                ],
              );
            },
          ),
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Semantics(
          header: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: AppTokens.fontDisplay,
                  color: AppTokens.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$count',
                style: const TextStyle(
                  fontFamily: AppTokens.fontMono,
                  color: AppTokens.muted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: AppTokens.muted, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: AppTokens.muted, fontSize: 15),
              ),
            ),
          ],
        ),
      );
}

class _IssuePanel extends StatelessWidget {
  const _IssuePanel({required this.icon, required this.color, required this.message});

  final IconData icon;
  final Color color;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          border: Border.all(color: color),
          borderRadius: AppTokens.radius,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 15),
              ),
            ),
          ],
        ),
      );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: AppTokens.radius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 14),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ],
        ),
      );
}

class _ReferralTile extends StatelessWidget {
  const _ReferralTile({required this.referral, required this.onTap});

  final Referral referral;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sharedAt = referral.sharedAt;
    final editedSinceShare = referral.status == ReferralStatus.shared &&
        sharedAt != null &&
        referral.updatedAt.compareTo(sharedAt) > 0;
    final timeLabel = referral.status == ReferralStatus.shared && sharedAt != null
        ? 'Shared ${formatDisplayTime(sharedAt)}'
        : 'Edited ${formatDisplayTime(referral.updatedAt)}';

    // A draft left untouched for a day signals it needs follow-up, distinct
    // from a fresh, unremarkable draft ("routine") or a flagged urgent one.
    final createdAt = DateTime.tryParse('${referral.createdAt}Z');
    final isStaleDraft = referral.status == ReferralStatus.draft &&
        !referral.urgent &&
        createdAt != null &&
        DateTime.now().toUtc().difference(createdAt).inHours >= 24;

    final Widget? statusPill = referral.urgent
        ? const _Pill(icon: Icons.bolt, label: 'URGENT', color: AppTokens.danger)
        : isStaleDraft
            ? const _Pill(icon: Icons.schedule, label: 'FOLLOW-UP', color: AppTokens.warning)
            : referral.status == ReferralStatus.draft
                ? const _Pill(
                    icon: Icons.check_circle_outline,
                    label: 'ROUTINE',
                    color: AppTokens.success,
                  )
                : null;

    final nameMissing = referral.patient.name.trim().isEmpty;
    final reasonMissing = referral.reason.trim().isEmpty;
    final destinationMissing = referral.destination.trim().isEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppTokens.radius,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: AppTokens.touchTarget),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTokens.surface,
              border: Border.all(color: AppTokens.border),
              borderRadius: AppTokens.radius,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (statusPill != null) ...[
                  statusPill,
                  const SizedBox(height: 8),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (nameMissing) ...[
                      const Icon(Icons.warning_amber_rounded, color: AppTokens.warning, size: 18),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        nameMissing ? 'Name not recorded' : referral.patient.name.trim(),
                        style: TextStyle(
                          fontFamily: AppTokens.fontDisplay,
                          color: nameMissing ? AppTokens.warning : AppTokens.text,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (reasonMissing) ...[
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.warning_amber_rounded, color: AppTokens.warning, size: 15),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        reasonMissing ? 'Reason not recorded' : referral.reason.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTokens.fontBody,
                          color: reasonMissing ? AppTokens.warning : AppTokens.text,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      destinationMissing ? Icons.warning_amber_rounded : Icons.local_hospital_outlined,
                      color: destinationMissing ? AppTokens.warning : AppTokens.muted,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        destinationMissing ? 'Destination not recorded' : referral.destination.trim(),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTokens.fontBody,
                          color: destinationMissing ? AppTokens.warning : AppTokens.muted,
                          fontWeight: destinationMissing ? FontWeight.w600 : FontWeight.w400,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.schedule, color: AppTokens.muted, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      timeLabel,
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontFamily: AppTokens.fontMono,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                if (editedSinceShare) ...[
                  const SizedBox(height: 8),
                  const _Pill(
                    icon: Icons.sync_problem,
                    label: 'Changed after sharing',
                    color: AppTokens.warning,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
