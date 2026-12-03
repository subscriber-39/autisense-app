import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

const routineOnlineMessage =
    'Could not verify the day online. Your participation is saved. Check your connection and retry.';

class RoutineFinalizationFailure extends StateError {
  RoutineFinalizationFailure(super.message);
}

class RoutineConnectionFailure extends RoutineFinalizationFailure {
  RoutineConnectionFailure() : super(routineOnlineMessage);
}

class RoutineAuthorizationFailure extends RoutineFinalizationFailure {
  RoutineAuthorizationFailure()
    : super(
        'Your signed-in account could not verify this routine. Your participation is saved. Sign in again and retry.',
      );
}

class RoutineIneligibleFailure extends RoutineFinalizationFailure {
  RoutineIneligibleFailure(int day, String eligibleDate, {int? previousDay})
    : super(
        previousDay == null
            ? 'Day $day is eligible on $eligibleDate. Your participation is saved; retry on or after that date.'
            : 'Day $day cannot finish until Day $previousDay is verified online. Your participation is saved; retry after Day $previousDay.',
      );
}

class RoutineTimeAnchor {
  const RoutineTimeAnchor(
    this.at,
    this.firstDay,
    this.offsetMinutes,
    this.zone,
  );
  final DateTime at;
  final int firstDay, offsetMinutes;
  final String zone;
  static tz.Location location(String zone) =>
      zone == 'UTC' ? tz.UTC : tz.getLocation(zone);

  DateTime get startCivilDate {
    zones.initializeTimeZones();
    final local = tz.TZDateTime.from(at, location(zone));
    return DateTime.utc(local.year, local.month, local.day);
  }

  DateTime civilOpening(String date) {
    final civil = DateTime.parse(date);
    zones.initializeTimeZones();
    return tz.TZDateTime(
      location(zone),
      civil.year,
      civil.month,
      civil.day,
    ).toUtc();
  }
}

abstract interface class RoutineTimeAuthority {
  Future<RoutineTimeAnchor> anchor(
    String owner,
    String key,
    int firstDay, {
    ({String cycleId, String baselineSessionId})? binding,
  });
  Future<DateTime> finalize(
    String owner,
    String key,
    int day,
    DateTime civilOpening,
  );
}

class FirestoreRoutineTimeAuthority implements RoutineTimeAuthority {
  FirestoreRoutineTimeAuthority(this.db);
  final FirebaseFirestore db;
  static const timeout = Duration(seconds: 10);
  static const _server = GetOptions(source: Source.server);

  DocumentReference<Map<String, dynamic>> _ref(String owner, String key) {
    final parts = owner.split('/');
    if (parts.length != 2 || parts.any((part) => part.isEmpty)) {
      throw ArgumentError('A parent and child are required');
    }
    return db.doc('parents/${parts[0]}/children/${parts[1]}/routine_time/$key');
  }

  // A server-source snapshot can still incorporate local pending mutations.
  // Neither it nor any cached data can authorize a local finalization.
  static DateTime confirmedTimestamp(
    Object? value, {
    required bool fromCache,
    required bool hasPendingWrites,
  }) {
    if (fromCache || hasPendingWrites || value is! Timestamp) {
      throw StateError(routineOnlineMessage);
    }
    return value.toDate().toUtc();
  }

  DateTime _timestamp(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    String field,
  ) => confirmedTimestamp(
    snapshot.data()?[field],
    fromCache: snapshot.metadata.isFromCache,
    hasPendingWrites: snapshot.metadata.hasPendingWrites,
  );

  Never _throwFirebase(FirebaseException error) {
    if (error.code == 'permission-denied' || error.code == 'unauthenticated') {
      throw RoutineAuthorizationFailure();
    }
    throw RoutineConnectionFailure();
  }

  @override
  Future<RoutineTimeAnchor> anchor(
    String owner,
    String key,
    int firstDay, {
    ({String cycleId, String baselineSessionId})? binding,
  }) async {
    final ref = _ref(owner, key);
    final bindingRef = binding == null
        ? null
        : ref.parent.parent!
              .collection('routine_bindings')
              .doc(binding.cycleId);
    try {
      var snapshot = await ref.get(_server).timeout(timeout);
      if (!snapshot.exists) {
        final zone = (await FlutterTimezone.getLocalTimezone().timeout(timeout))
            .identifier;
        zones.initializeTimeZones();
        final location = RoutineTimeAnchor.location(zone);
        // The server supplies the instant. This offset chooses the cycle's
        // fixed calendar boundary and is frozen by its create-only rule.
        final offset = tz.TZDateTime.now(location).timeZoneOffset.inMinutes;
        await db.runTransaction<void>((tx) async {
          final current = await tx.get(ref);
          if (!current.exists) {
            if (bindingRef != null) {
              final assigned = await tx.get(bindingRef);
              if (assigned.exists) {
                throw StateError(
                  'This routine is already linked to a screening.',
                );
              }
              tx.set(bindingRef, {'timingKey': key});
            }
            tx.set(ref, {
              'anchoredAt': FieldValue.serverTimestamp(),
              'firstDay': firstDay,
              'offsetMinutes': offset,
              'zone': zone,
              if (binding != null) ...{
                'cycleId': binding.cycleId,
                'baselineSessionId': binding.baselineSessionId,
              },
            });
          }
        }, timeout: timeout);
        snapshot = await ref.get(_server).timeout(timeout);
      }
      final at = _timestamp(snapshot, 'anchoredAt');
      final data = snapshot.data()!;
      if (binding != null &&
          (data['cycleId'] != binding.cycleId ||
              data['baselineSessionId'] != binding.baselineSessionId)) {
        throw RoutineAuthorizationFailure();
      }
      return RoutineTimeAnchor(
        at,
        data['firstDay'] as int,
        data['offsetMinutes'] as int,
        data['zone'] as String,
      );
    } on FirebaseException catch (error) {
      _throwFirebase(error);
    } on RoutineFinalizationFailure {
      rethrow;
    } catch (_) {
      throw RoutineConnectionFailure();
    }
  }

  @override
  Future<DateTime> finalize(
    String owner,
    String key,
    int day,
    DateTime civilOpening,
  ) async {
    final ref = _ref(owner, key).collection('days').doc('$day');
    try {
      // Transaction retries and a previous successful write whose reply was
      // lost both reuse the same immutable day document.
      await db.runTransaction<void>((tx) async {
        final current = await tx.get(ref);
        if (!current.exists) {
          tx.set(ref, {
            'day': day,
            'finalizedAt': FieldValue.serverTimestamp(),
            'civilOpening': Timestamp.fromDate(civilOpening),
          });
        }
      }, timeout: timeout);
      return _timestamp(await ref.get(_server).timeout(timeout), 'finalizedAt');
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        try {
          final anchor = await ref.parent.parent!.get(_server).timeout(timeout);
          final firstDay = anchor.data()?['firstDay'];
          if (firstDay is int && day > firstDay) {
            final previous = await ref.parent
                .doc('${day - 1}')
                .get(_server)
                .timeout(timeout);
            if (!previous.exists) {
              throw RoutineIneligibleFailure(
                day,
                _civilDate(civilOpening),
                previousDay: day - 1,
              );
            }
          }
          throw RoutineIneligibleFailure(day, _civilDate(civilOpening));
        } on RoutineIneligibleFailure {
          rethrow;
        } on FirebaseException catch (diagnosticError) {
          _throwFirebase(diagnosticError);
        } catch (_) {
          throw RoutineConnectionFailure();
        }
      }
      _throwFirebase(error);
    } on RoutineFinalizationFailure {
      rethrow;
    } catch (_) {
      throw RoutineConnectionFailure();
    }
  }

  static String _civilDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
