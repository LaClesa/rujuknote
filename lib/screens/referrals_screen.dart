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
                    onPressed: () => _start(context, urgent: true),
                  ),
                  const SizedBox(height: 12),
                  BigButton(
                    label: 'New referral',
                    secondary: true,
                    onPressed: () => _start(context, urgent: false),
                  ),
                  if (unreadable > 0) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Saved records that cannot be read: $unreadable. They have been '
                      'left unchanged on this phone. Do not clear app data; ask for '
                      'technical help.',
                      style: const TextStyle(
                        color: AppTokens.text,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const _SectionTitle('Unfinished'),
                  if (orderedDrafts.isEmpty) const _EmptyNote('No unfinished referrals.'),
                  for (final referral in orderedDrafts)
                    _ReferralTile(
                      referral: referral,
                      onTap: () => context.push('/referral/${referral.id}/patient'),
                    ),
                  const _SectionTitle('Shared'),
                  if (shared.isEmpty) const _EmptyNote('No shared referrals.'),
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
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: const TextStyle(
              color: AppTokens.text,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.message);

  final String message;

  @override
  Widget build(BuildContext context) =>
      Text(message, style: const TextStyle(color: AppTokens.muted, fontSize: 16));
}

class _ReferralTile extends StatelessWidget {
  const _ReferralTile({required this.referral, required this.onTap});

  final Referral referral;
  final VoidCallback onTap;

  String _or(String value, String fallback) =>
      value.trim().isEmpty ? fallback : value.trim();

  @override
  Widget build(BuildContext context) {
    final sharedAt = referral.sharedAt;
    final editedSinceShare = referral.status == ReferralStatus.shared &&
        sharedAt != null &&
        referral.updatedAt.compareTo(sharedAt) > 0;
    final timeLabel = referral.status == ReferralStatus.shared && sharedAt != null
        ? 'Shared ${formatDisplayTime(sharedAt)}'
        : 'Edited ${formatDisplayTime(referral.updatedAt)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppTokens.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: referral.urgent ? AppTokens.text : AppTokens.border,
            width: referral.urgent ? 2 : 1,
          ),
          borderRadius: AppTokens.radius,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: AppTokens.radius,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: AppTokens.touchTarget),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (referral.urgent)
                  const Text(
                    'URGENT',
                    style: TextStyle(color: AppTokens.text, fontWeight: FontWeight.w700),
                  ),
                Text(
                  _or(referral.patient.name, 'Name not recorded'),
                  style: const TextStyle(
                    color: AppTokens.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  _or(referral.reason, 'Reason not recorded'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppTokens.text, fontSize: 16),
                ),
                Text(
                  'To: ${_or(referral.destination, 'not recorded')}',
                  style: const TextStyle(color: AppTokens.muted, fontSize: 16),
                ),
                Text(
                  timeLabel,
                  style: const TextStyle(
                    color: AppTokens.muted,
                    fontFamily: AppTokens.fontMono,
                    fontSize: 14,
                  ),
                ),
                if (editedSinceShare)
                  const Text(
                    'Changed after sharing. Share again to send the changes.',
                    style: TextStyle(color: AppTokens.text, fontWeight: FontWeight.w700),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
