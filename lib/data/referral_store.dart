import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/referral.dart';

/// One preference key per referral, so a damaged record cannot take the others
/// with it and a save never rewrites another patient's data.
class ReferralStore extends ChangeNotifier {
  ReferralStore._(this._preferences, this._clock) {
    _load();
  }

  static const String keyPrefix = 'rujuknote.referral.';

  static Future<ReferralStore> open({
    SharedPreferences? preferences,
    DateTime Function()? clock,
  }) async =>
      ReferralStore._(
        preferences ?? await SharedPreferences.getInstance(),
        clock ?? DateTime.now,
      );

  final SharedPreferences _preferences;
  final DateTime Function() _clock;
  final Random _random = Random();
  final Map<String, Referral> _records = {};
  final Set<String> _unreadableKeys = {};
  final Set<String> _unwritten = {};
  final Set<String> _failed = {};
  Future<void> _queue = Future<void>.value();

  /// Newest first.
  List<Referral> get referrals => _records.values.toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  /// Records that could not be parsed. They stay on disk exactly as found.
  Set<String> get unreadableKeys => Set.unmodifiable(_unreadableKeys);

  bool get hasSaveError => _failed.isNotEmpty;

  Referral? byId(String id) => _records[id];

  Referral createReferral({required bool urgent}) {
    final now = _clock();
    String id;
    do {
      id = '${now.microsecondsSinceEpoch.toRadixString(36)}-'
          '${_random.nextInt(0x7fffffff).toRadixString(36)}';
    } while (_records.containsKey(id) || _unreadableKeys.contains('$keyPrefix$id'));

    final stamp = toLocalDateTime(now);
    unawaited(save(Referral(
      id: id,
      urgent: urgent,
      createdAt: stamp,
      updatedAt: stamp,
      referringFacility: AppConfig.facilityName,
      referringClinician: AppConfig.midwifeName,
    )));
    return _records[id]!;
  }

  /// The new value is readable through [byId] as soon as this is called. The
  /// future completes after the disk write was attempted; it never throws for a
  /// failed write, which is reported through [hasSaveError] instead.
  Future<void> save(Referral referral) {
    if (_unreadableKeys.contains('$keyPrefix${referral.id}')) {
      throw StateError('Refusing to overwrite an unreadable record');
    }
    _records[referral.id] = referral.copyWith(updatedAt: toLocalDateTime(_clock()));
    _unwritten.add(referral.id);
    notifyListeners();
    return _enqueue(referral.id);
  }

  /// Applies [change] to the latest value, so that a screen holding an older
  /// copy cannot undo edits made since it was built.
  Future<void> update(String id, Referral Function(Referral current) change) {
    final current = _records[id];
    if (current == null) {
      return Future<void>.error(StateError('No referral with id $id'));
    }
    return save(change(current));
  }

  Future<void> retryFailedWrites() =>
      Future.wait(_failed.toList().map(_enqueue));

  /// Completes when every write requested so far has been attempted.
  Future<void> flush() => _queue;

  // Writes run one at a time so an older value can never land after a newer one.
  Future<void> _enqueue(String id) => _queue = _queue.then((_) => _write(id));

  Future<void> _write(String id) async {
    // An earlier queued write may already have stored the latest value.
    if (!_unwritten.contains(id)) return;
    final record = _records[id]!;
    var written = false;
    try {
      written = await _preferences.setString(
        '$keyPrefix$id',
        jsonEncode(record.toJson()),
      );
    } catch (error) {
      // The error type only: the message could echo patient data into logs.
      debugPrint('Referral write failed: ${error.runtimeType}');
    }

    final changed = written ? _failed.remove(id) : _failed.add(id);
    if (written && identical(_records[id], record)) _unwritten.remove(id);
    if (changed) notifyListeners();
  }

  void _load() {
    for (final key in _preferences.getKeys()) {
      if (!key.startsWith(keyPrefix)) continue;
      try {
        final raw = _preferences.get(key) as String;
        final referral = Referral.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        // A mismatched id would make the next save write to a different key.
        if ('$keyPrefix${referral.id}' != key) {
          throw const FormatException('Record id does not match its key');
        }
        _records[referral.id] = referral;
      } catch (_) {
        // Catches Errors too: wrong JSON shapes surface as TypeError.
        _unreadableKeys.add(key);
      }
    }
  }
}
