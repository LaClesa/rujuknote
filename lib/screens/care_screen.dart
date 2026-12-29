import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/referral_store.dart';
import '../logic/handover.dart';
import '../models/referral.dart';
import '../widgets/common.dart';

enum _Unsaved { add, discard }

class CareScreen extends StatefulWidget {
  const CareScreen({super.key, required this.store, required this.referralId});

  final ReferralStore store;
  final String referralId;

  @override
  State<CareScreen> createState() => _CareScreenState();
}

class _CareScreenState extends State<CareScreen> {
  final _description = TextEditingController();
  final _dose = TextEditingController();
  final _route = TextEditingController();
  final _scroll = ScrollController();

  CareKind _kind = CareKind.intervention;
  LocalDateTime? _occurredAt;
  CareEntry? _editing;
  String? _descriptionError;

  @override
  void dispose() {
    _description.dispose();
    _dose.dispose();
    _route.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _dirty {
    final original = _editing;
    if (original == null) {
      return _description.text.trim().isNotEmpty ||
          _dose.text.trim().isNotEmpty ||
          _route.text.trim().isNotEmpty ||
          _occurredAt != null;
    }
    return original.kind != _kind ||
        original.description != _description.text ||
        original.dose != _dose.text ||
        original.route != _route.text ||
        original.occurredAt != _occurredAt;
  }

  void _clearForm() {
    setState(() {
      _description.clear();
      _dose.clear();
      _route.clear();
      _occurredAt = null;
      _editing = null;
      _descriptionError = null;
    });
  }

  CareEntry _voided(CareEntry entry, LocalDateTime at) => CareEntry(
        id: entry.id,
        kind: entry.kind,
        description: entry.description,
        dose: entry.dose,
        route: entry.route,
        occurredAt: entry.occurredAt,
        recordedAt: entry.recordedAt,
        replacesId: entry.replacesId,
        voidedAt: at,
      );

  bool _commit() {
    final description = _description.text.trim();
    if (description.isEmpty) {
      setState(() => _descriptionError = 'Write what was seen or done');
      return false;
    }
    final replaced = _editing;
    final moment = DateTime.now();
    final now = toLocalDateTime(moment);
    final isIntervention = _kind == CareKind.intervention;
    final entry = CareEntry(
      id: moment.microsecondsSinceEpoch.toRadixString(36),
      kind: _kind,
      description: description,
      dose: isIntervention ? _dose.text.trim() : '',
      route: isIntervention ? _route.text.trim() : '',
      occurredAt: _occurredAt,
      recordedAt: now,
      replacesId: replaced?.id,
      voidedAt: null,
    );
    unawaited(widget.store.update(
      widget.referralId,
      (current) => current.copyWith(entries: [
        for (final existing in current.entries)
          if (existing.id == replaced?.id) _voided(existing, now) else existing,
        entry,
      ]),
    ));
    _clearForm();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(replaced == null ? 'Entry added' : 'Correction saved'),
    ));
    return true;
  }

  void _correct(CareEntry entry) {
    setState(() {
      _editing = entry;
      _kind = entry.kind;
      _description.text = entry.description;
      _dose.text = entry.dose;
      _route.text = entry.route;
      _occurredAt = entry.occurredAt;
      _descriptionError = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _withdraw(CareEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: AppTokens.radius),
        title: const Row(
          children: [
            Icon(Icons.delete_outline, color: AppTokens.danger, size: 20),
            SizedBox(width: 8),
            Expanded(child: Text('Withdraw this entry?')),
          ],
        ),
        content: Text(
          '${entry.description}. It will be left out of the handover. '
          'Use this only for something recorded by mistake.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final now = toLocalDateTime(DateTime.now());
    unawaited(widget.store.update(
      widget.referralId,
      (current) => current.copyWith(entries: [
        for (final existing in current.entries)
          if (existing.id == entry.id) _voided(existing, now) else existing,
      ]),
    ));
  }

  Future<_Unsaved?> _askAboutUnsaved({required bool canAdd}) => showDialog<_Unsaved>(
        context: context,
        builder: (context) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: AppTokens.radius),
          title: const Row(
            children: [
              Icon(Icons.edit_note, color: AppTokens.warning, size: 20),
              SizedBox(width: 8),
              Expanded(child: Text('This entry is not saved')),
            ],
          ),
          content: const Text('What you typed is not yet part of the record.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Stay here'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(_Unsaved.discard),
              child: const Text('Discard it'),
            ),
            if (canAdd)
              TextButton(
                onPressed: () => Navigator.of(context).pop(_Unsaved.add),
                child: const Text('Save it'),
              ),
          ],
        ),
      );

  Future<void> _review() async {
    if (_dirty) {
      final choice = await _askAboutUnsaved(canAdd: true);
      if (choice == null || !mounted) return;
      if (choice == _Unsaved.add) {
        if (!_commit()) return;
      } else {
        _clearForm();
      }
    }
    if (mounted) unawaited(context.push('/referral/${widget.referralId}/send'));
  }

  Future<void> _leave() async {
    final choice = await _askAboutUnsaved(canAdd: false);
    if (choice != _Unsaved.discard || !mounted) return;
    _clearForm();
    context.pop();
  }

  Widget _kindButton(CareKind kind, String label) => Semantics(
        selected: _kind == kind,
        child: BigButton(
          label: label,
          secondary: _kind != kind,
          expand: true,
          onPressed: () => setState(() => _kind = kind),
        ),
      );

  Widget _field(
    TextEditingController controller,
    String label, {
    String? error,
    int maxLines = 1,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextField(
          controller: controller,
          minLines: 1,
          maxLines: maxLines,
          onChanged: (_) => setState(() => _descriptionError = null),
          decoration: InputDecoration(labelText: label, errorText: error),
        ),
      );

  Widget _entryCard(CareEntry entry) {
    final occurred = entry.occurredAt;
    final isIntervention = entry.kind == CareKind.intervention;
    final occurredMs = occurred == null ? null : parseLocalDateTime(occurred);
    final recordedMs = parseLocalDateTime(entry.recordedAt);
    final isLate = occurredMs != null &&
        recordedMs != null &&
        recordedMs - occurredMs >= lateEntryMinutes * 60000;
    final isCorrected = entry.replacesId != null;
    final isBeingEdited = _editing?.id == entry.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTokens.surface,
        border: Border.all(color: isBeingEdited ? AppTokens.accent : AppTokens.border),
        borderRadius: AppTokens.radius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  occurred == null ? 'Time not known' : formatDisplayTime(occurred),
                  style: TextStyle(
                    fontFamily: AppTokens.fontMono,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppTokens.text,
                  ),
                ),
              ),
              _pill(
                icon: isIntervention ? Icons.medical_services_outlined : Icons.visibility_outlined,
                label: isIntervention ? 'Intervention' : 'Observation',
                color: isIntervention ? AppTokens.accent : AppTokens.muted,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(entry.description, style: const TextStyle(fontSize: 18, color: AppTokens.text)),
          if (isIntervention) ...[
            const SizedBox(height: 4),
            Text(
              'Dose: ${entry.dose.isEmpty ? 'not recorded' : entry.dose}  \u00b7  '
              'Route: ${entry.route.isEmpty ? 'not recorded' : entry.route}',
              style: const TextStyle(fontSize: 15, color: AppTokens.muted),
            ),
          ],
          if (occurred == null || isLate || isCorrected) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (occurred == null)
                  _pill(icon: Icons.help_outline, label: 'Time not known', color: AppTokens.warning),
                if (isLate)
                  _pill(icon: Icons.schedule, label: 'Entered later', color: AppTokens.warning),
                if (isCorrected)
                  _pill(icon: Icons.history_edu, label: 'Corrected entry', color: AppTokens.accent),
              ],
            ),
          ],
          const SizedBox(height: 16),
          if (isBeingEdited)
            _pill(icon: Icons.edit, label: 'Being corrected above', color: AppTokens.accent)
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                BigButton(
                  label: 'Correct',
                  secondary: true,
                  expand: false,
                  // Loading another entry would overwrite what is being typed.
                  onPressed: _dirty ? null : () => _correct(entry),
                ),
                BigButton(
                  label: 'Withdraw',
                  secondary: true,
                  expand: false,
                  onPressed: () => _withdraw(entry),
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_dirty,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) unawaited(_leave());
        },
        child: Scaffold(
          appBar: AppBar(title: const Text('Care before transfer')),
          body: SafeArea(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SaveErrorBanner(store: widget.store),
                  const StepHeader(step: 2, title: 'What was seen and done'),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTokens.surface,
                      border: Border.all(color: AppTokens.border),
                      borderRadius: AppTokens.radius,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _editing == null ? Icons.add_circle_outline : Icons.edit_note,
                              size: 18,
                              color: AppTokens.accent,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _editing == null ? 'Add an entry' : 'Correct entry',
                              style: TextStyle(
                                fontFamily: AppTokens.fontDisplay,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTokens.text,
                              ),
                            ),
                          ],
                        ),
                        if (_editing != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppTokens.warning.withValues(alpha: 0.12),
                              borderRadius: AppTokens.radius,
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.info_outline, size: 16, color: AppTokens.warning),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Correcting an entry. The original is kept on this phone.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppTokens.warning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(child: _kindButton(CareKind.intervention, 'Intervention')),
                            const SizedBox(width: 8),
                            Expanded(child: _kindButton(CareKind.observation, 'Observation')),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _field(
                          _description,
                          _kind == CareKind.intervention
                              ? 'What was done or given'
                              : 'What was seen, with reading',
                          error: _descriptionError,
                          maxLines: 4,
                        ),
                        if (_kind == CareKind.intervention) ...[
                          _field(_dose, 'Dose'),
                          _field(_route, 'Route (for example IM, IV, oral)'),
                        ],
                        TimePickerField(
                          label: 'When it happened',
                          value: _occurredAt,
                          onChanged: (value) => setState(() => _occurredAt = value),
                        ),
                        const SizedBox(height: 16),
                        BigButton(
                          label: _editing == null ? 'Add to record' : 'Save correction',
                          onPressed: _commit,
                        ),
                        if (_editing != null) ...[
                          const SizedBox(height: 8),
                          BigButton(
                            label: 'Cancel correction',
                            secondary: true,
                            onPressed: _clearForm,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  ListenableBuilder(
                    listenable: widget.store,
                    builder: (context, _) {
                      final referral = widget.store.byId(widget.referralId);
                      final entries = orderEntries(referral?.entries ?? const []);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.history, size: 18, color: AppTokens.muted),
                              const SizedBox(width: 8),
                              Text(
                                'Care given so far',
                                style: TextStyle(
                                  fontFamily: AppTokens.fontDisplay,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.text,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                entries.length == 1 ? '1 entry' : '${entries.length} entries',
                                style: TextStyle(
                                  fontFamily: AppTokens.fontMono,
                                  fontSize: 13,
                                  color: AppTokens.muted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (entries.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: AppTokens.surface,
                                border: Border.all(color: AppTokens.border),
                                borderRadius: AppTokens.radius,
                              ),
                              child: const Column(
                                children: [
                                  Icon(Icons.inbox_outlined, color: AppTokens.muted, size: 32),
                                  SizedBox(height: 8),
                                  Text(
                                    'Nothing recorded yet.',
                                    style: TextStyle(color: AppTokens.muted, fontSize: 15),
                                  ),
                                ],
                              ),
                            )
                          else
                            for (final entry in entries) _entryCard(entry),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  BigButton(
                    label: 'Next: review and send',
                    secondary: true,
                    onPressed: _review,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

Widget _pill({required IconData icon, required String label, required Color color}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppTokens.radius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTokens.fontBody,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
