import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rujuknote/data/referral_store.dart';
import 'package:rujuknote/models/referral.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ControlledPreferences extends Fake implements SharedPreferences {
  final Map<String, String> disk = {};
  final List<String> writes = [];
  bool refuseWrites = false;
  bool throwOnWrite = false;
  Completer<void>? gate;
  int active = 0;
  int maxActive = 0;

  @override
  Set<String> getKeys() => disk.keys.toSet();

  @override
  Object? get(String key) => disk[key];

  @override
  Future<bool> setString(String key, String value) async {
    active++;
    if (active > maxActive) maxActive = active;
    try {
      await gate?.future;
      if (throwOnWrite) throw const FileSystemException('disk full');
      if (refuseWrites) return false;
      disk[key] = value;
      writes.add(value);
      return true;
    } finally {
      active--;
    }
  }
}

/// Edits through JSON so the tests depend only on the stored shape.
Referral _edit(Referral referral, Map<String, Object?> changes) {
  final json = jsonDecode(jsonEncode(referral.toJson())) as Map<String, dynamic>;
  return Referral.fromJson({...json, ...changes});
}

Object? _field(String stored, String name) =>
    (jsonDecode(stored) as Map<String, dynamic>)[name];

Map<String, dynamic> _fixtureReferral() {
  final golden = jsonDecode(
    File('fixtures/handover_cases.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final first = (golden['handover'] as List).first as Map<String, dynamic>;
  return first['referral'] as Map<String, dynamic>;
}

void main() {
  late SharedPreferences preferences;
  late DateTime now;

  Future<ReferralStore> openStore([SharedPreferences? override]) =>
      ReferralStore.open(preferences: override ?? preferences, clock: () => now);

  // Drops the in-memory cache so that only what was actually written is read.
  Future<ReferralStore> reopen() async {
    await preferences.reload();
    return openStore();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    now = DateTime(2026, 12, 28, 9, 0);
  });

  test('a new referral is readable at once and survives a reload', () async {
    final store = await openStore();
    final created = store.createReferral(urgent: true);
    expect(store.byId(created.id), isNotNull);
    await store.flush();

    final reloaded = (await reopen()).byId(created.id)!;
    expect(reloaded.urgent, isTrue);
    expect(reloaded.createdAt, '2026-12-28T09:00');
    expect(reloaded.toJson()['status'], 'draft');
    expect(store.hasSaveError, isFalse);
  });

  test('patient details and care entries survive a reload', () async {
    final store = await openStore();
    final fixture = _fixtureReferral();
    await store.save(Referral.fromJson(fixture));

    final reloaded = (await reopen()).byId(fixture['id'] as String)!;
    expect(
      jsonDecode(jsonEncode(reloaded.toJson())),
      {...fixture, 'updatedAt': '2026-12-28T09:00'},
    );
  });

  test('lists the most recently updated referral first', () async {
    final store = await openStore();
    final first = store.createReferral(urgent: false);
    now = DateTime(2026, 12, 28, 9, 5);
    final second = store.createReferral(urgent: true);
    expect(store.referrals.map((r) => r.id), [second.id, first.id]);

    now = DateTime(2026, 12, 28, 9, 10);
    await store.update(first.id, (current) => current);
    expect((await reopen()).referrals.map((r) => r.id), [first.id, second.id]);
  });

  test('rapid successive edits each build on the latest value', () async {
    final store = await openStore();
    final id = store.createReferral(urgent: true).id;

    final saves = [
      store.update(id, (current) => _edit(current, {'destination': 'District Hospital'})),
      for (var i = 0; i < 20; i++)
        store.update(id, (current) => _edit(current, {'reason': 'edit $i'})),
    ];
    await Future.wait(saves);

    final reloaded = (await reopen()).byId(id)!;
    expect(reloaded.destination, 'District Hospital');
    expect(reloaded.reason, 'edit 19');
  });

  test('writes never overlap and the newest value lands last', () async {
    final controlled = _ControlledPreferences()..gate = Completer<void>();
    final store = await openStore(controlled);
    final id = store.createReferral(urgent: true).id;
    // Lets the first write start, so that the edits arrive while it is in flight.
    await Future<void>.delayed(Duration.zero);
    expect(controlled.active, 1);

    for (var i = 0; i < 5; i++) {
      unawaited(store.update(id, (current) => _edit(current, {'reason': 'edit $i'})));
    }
    expect(store.byId(id)!.reason, 'edit 4');
    controlled.gate!.complete();
    await store.flush();

    expect(controlled.maxActive, 1);
    expect(_field(controlled.writes.last, 'reason'), 'edit 4');
  });

  test('updating an unknown referral fails without writing', () async {
    final store = await openStore();
    await expectLater(store.update('missing', (current) => current), throwsStateError);
    expect(preferences.getKeys(), isEmpty);
  });

  for (final throws in [false, true]) {
    final kind = throws ? 'throwing' : 'refused';

    test('a $kind write is reported, kept in memory and can be retried', () async {
      final controlled = _ControlledPreferences()
        ..throwOnWrite = throws
        ..refuseWrites = !throws;
      final store = await openStore(controlled);
      final id = store.createReferral(urgent: true).id;
      await store.flush();

      expect(store.hasSaveError, isTrue);
      expect(store.byId(id), isNotNull);
      expect(controlled.disk, isEmpty);

      controlled
        ..throwOnWrite = false
        ..refuseWrites = false;
      await store.retryFailedWrites();

      expect(store.hasSaveError, isFalse);
      expect((await openStore(controlled)).byId(id), isNotNull);
    });
  }

  test('corrupt records are preserved and do not hide good ones', () async {
    final mismatched = jsonEncode(_fixtureReferral());
    final damaged = <String, Object>{
      '${ReferralStore.keyPrefix}truncated': '{"schemaVersion": 1, "id": ',
      '${ReferralStore.keyPrefix}array': '[1, 2]',
      '${ReferralStore.keyPrefix}empty-object': '{}',
      '${ReferralStore.keyPrefix}number': 7,
      '${ReferralStore.keyPrefix}mismatched': mismatched,
    };
    final good = jsonEncode(_fixtureReferral());
    SharedPreferences.setMockInitialValues({
      ...damaged,
      '${ReferralStore.keyPrefix}r-complete': good,
      'unrelated.setting': 'ignored',
    });
    preferences = await SharedPreferences.getInstance();

    final store = await openStore();
    expect(store.unreadableKeys, damaged.keys.toSet());
    expect(store.referrals.map((r) => r.id), ['r-complete']);

    store.createReferral(urgent: true);
    await store.flush();
    await preferences.reload();
    for (final entry in damaged.entries) {
      expect(preferences.get(entry.key), entry.value, reason: entry.key);
    }
  });

  test('refuses to overwrite an unreadable record', () async {
    const key = '${ReferralStore.keyPrefix}r-complete';
    SharedPreferences.setMockInitialValues({key: 'not json'});
    preferences = await SharedPreferences.getInstance();
    final store = await openStore();

    expect(() => store.save(Referral.fromJson(_fixtureReferral())), throwsStateError);
    await store.flush();
    await preferences.reload();
    expect(preferences.getString(key), 'not json');
  });
}
