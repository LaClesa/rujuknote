import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../data/referral_store.dart';
import '../models/referral.dart';
import '../widgets/common.dart';

class PatientScreen extends StatefulWidget {
  const PatientScreen({super.key, required this.store, required this.referralId});

  final ReferralStore store;
  final String referralId;

  @override
  State<PatientScreen> createState() => _PatientScreenState();
}

class _PatientScreenState extends State<PatientScreen> {
  final _name = TextEditingController();
  final _identifier = TextEditingController();
  final _age = TextEditingController();
  final _gravida = TextEditingController();
  final _para = TextEditingController();
  final _abortus = TextEditingController();
  final _weeks = TextEditingController();
  final _allergies = TextEditingController();
  final _reason = TextEditingController();
  final _destination = TextEditingController();
  final _facility = TextEditingController();
  final _clinician = TextEditingController();

  List<TextEditingController> get _controllers => [
        _name,
        _identifier,
        _age,
        _gravida,
        _para,
        _abortus,
        _weeks,
        _allergies,
        _reason,
        _destination,
        _facility,
        _clinician,
      ];

  @override
  void initState() {
    super.initState();
    // The router only builds this screen for a referral that exists.
    final referral = widget.store.byId(widget.referralId)!;
    final patient = referral.patient;
    _name.text = patient.name;
    _identifier.text = patient.identifier;
    _age.text = patient.ageYears?.toString() ?? '';
    _gravida.text = patient.gravida?.toString() ?? '';
    _para.text = patient.para?.toString() ?? '';
    _abortus.text = patient.abortus?.toString() ?? '';
    _weeks.text = patient.gestationalWeeks?.toString() ?? '';
    _allergies.text = patient.allergies;
    _reason.text = referral.reason;
    _destination.text = referral.destination;
    _facility.text = referral.referringFacility;
    _clinician.text = referral.referringClinician;
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save(String _) {
    unawaited(widget.store.update(
      widget.referralId,
      (current) => current.copyWith(
        // Built whole, not with copyWith, so that an emptied number becomes null.
        patient: Patient(
          name: _name.text,
          identifier: _identifier.text,
          ageYears: int.tryParse(_age.text),
          gravida: int.tryParse(_gravida.text),
          para: int.tryParse(_para.text),
          abortus: int.tryParse(_abortus.text),
          gestationalWeeks: int.tryParse(_weeks.text),
          allergies: _allergies.text,
        ),
        reason: _reason.text,
        destination: _destination.text,
        referringFacility: _facility.text,
        referringClinician: _clinician.text,
      ),
    ));
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int? digits,
    int maxLines = 1,
    TextCapitalization capitalization = TextCapitalization.sentences,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          onChanged: _save,
          minLines: 1,
          maxLines: maxLines,
          textCapitalization: capitalization,
          keyboardType: digits == null ? null : TextInputType.number,
          inputFormatters: digits == null
              ? null
              : [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(digits),
                ],
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final urgent = widget.store.byId(widget.referralId)?.urgent ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(urgent ? 'Urgent referral' : 'Referral')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SaveErrorBanner(store: widget.store),
              const StepHeader(step: 1, title: 'Patient and reason'),
              _field(_name, 'Patient name', capitalization: TextCapitalization.words),
              _field(_age, 'Age in years', digits: 3),
              _field(_reason, 'Reason for referral', maxLines: 4),
              _field(_destination, 'Referring to (hospital)',
                  capitalization: TextCapitalization.words),
              _field(_weeks, 'Gestation in weeks', digits: 2),
              _field(_gravida, 'Gravida', digits: 2),
              _field(_para, 'Para', digits: 2),
              _field(_abortus, 'Abortus', digits: 2),
              _field(_allergies, 'Allergies (write none only if asked and none)',
                  maxLines: 3),
              _field(_identifier, 'Record or national ID number',
                  capitalization: TextCapitalization.none),
              _field(_facility, 'Referring facility',
                  capitalization: TextCapitalization.words),
              _field(_clinician, 'Referred by', capitalization: TextCapitalization.words),
              const SizedBox(height: 8),
              BigButton(
                label: 'Next: care given',
                onPressed: () => context.push('/referral/${widget.referralId}/care'),
              ),
              if (urgent) ...[
                const SizedBox(height: 12),
                BigButton(
                  label: 'Skip to send',
                  secondary: true,
                  onPressed: () => context.push('/referral/${widget.referralId}/send'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
