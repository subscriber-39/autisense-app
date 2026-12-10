import '../support/services/personalized_activity_routine.dart';
import '../support/services/app_open_streak.dart';
import '../services/child_deletion_service.dart';
import '../services/child_local_cleanup.dart';
import '../services/child_archive_service.dart';
import '../data/screening_questions.dart';
import '../services/local_child_photos.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/services/ai_inference_service.dart';
import '../ai/models/ensemble_models.dart';
import '../support/services/support_repository.dart';

import '../core/constants/app_strings.dart';
import '../core/startup/initial_snapshot.dart';
import '../core/startup/startup_diagnostics.dart';
import '../models/child_profile.dart';
import '../models/screening_session.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/screening_service.dart';
import '../services/service_error.dart';

class AppState extends ChangeNotifier {
  late final photos = LocalChildPhotos(
    currentOwner: () => _disposed ? null : user?.uid,
    directory: photoDirectory,
  );
  AppState({
    required this.authService,
    required this.store,
    ScreeningService? screeningService,
    AIInferenceService? aiInference,
    SupportRepository? supportRepository,
    this.photoDirectory,
    this.archiveStore,
    PersonalizedRoutineStore? personalizedRoutines,
    AppOpenStreakStore? streaks,
    this.writeTimeout = const Duration(seconds: 12),
    this.startupTimeout = const Duration(seconds: 12),
  }) : streaks = streaks ?? AppOpenStreakStore(),
       screeningService = screeningService ?? ScreeningService(),
       aiInference = aiInference ?? AIInferenceService(),
       personalizedRoutines =
           personalizedRoutines ?? PersonalizedRoutineStore(),
       supportRepository = supportRepository ?? UnavailableSupportRepository() {
    PersonalizedRoutineStore.revision.addListener(_routineChanged);
  }
  final AppOpenStreakStore streaks;
  final _childStreaks = <String, int>{};
  int get childStreak => _childStreaks[selectedChild?.id] ?? 0;
  int personalizedCompletedCount = 0;
  final PersonalizedRoutineStore personalizedRoutines;
  int _localMetricAttempt = 0;
  Future<bool> recordChildVisit(DateTime now) async {
    final owner = user?.uid, child = selectedChild?.id, epoch = _epoch;
    if (owner == null || child == null) return false;
    try {
      final count = await streaks.record(owner, child, now);
      if (!_disposed && epoch == _epoch && _childStreaks[child] != count) {
        _childStreaks[child] = count;
        _emit();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  void _routineChanged() {
    unawaited(refreshRoutineMetrics());
  }

  Future<void> refreshRoutineMetrics() async {
    final attempt = ++_localMetricAttempt;
    final child = selectedChild, uid = user?.uid;
    personalizedCompletedCount = 0;
    if (uid == null || child == null) return;
    try {
      final records = await PersonalizedRoutineStore().load('$uid/${child.id}');
      if (!_disposed &&
          attempt == _localMetricAttempt &&
          user?.uid == uid &&
          selectedChild?.id == child.id) {
        personalizedCompletedCount = records.fold(
          0,
          (n, r) => n + r.completedActivities,
        );
        _emit();
      }
    } catch (_) {
      /* Detailed routine UI surfaces storage failures with Retry. */
    }
  }

  final SupportRepository supportRepository;
  final Future<Directory> Function()? photoDirectory;
  final ChildArchiveStore? archiveStore;
  final AIInferenceService aiInference;
  final AuthService authService;
  final FirestoreService store;
  final ScreeningService screeningService;
  final Duration writeTimeout;
  final Duration startupTimeout;
  StreamSubscription<AuthUser?>? _authSubscription;
  StreamSubscription<StoreSnapshot<ChildProfile>>? _childSubscription;
  StreamSubscription<StoreSnapshot<ScreeningSession>>? _sessionSubscription;
  bool _disposed = false,
      _authenticating = false,
      authReady = false,
      loadingParent = false,
      loadingChildren = false,
      loadingSessions = false,
      saving = false,
      fromCache = false,
      pendingWrites = false;
  int _epoch = 0,
      _selectionEpoch = 0,
      _authEpoch = 0,
      _childEpoch = 0,
      _parentAttempt = 0;
  String? authError, parentError, dataError, sessionError, saveError;
  AppLanguage _language = AppLanguage.english;
  ThemeMode themeMode = ThemeMode.system;
  int _preferenceRevision = 0;
  Future<void> restorePreferences() async {
    final revision = _preferenceRevision;
    try {
      final prefs = await timedStartup(
        'Preferences restore',
        () =>
            SharedPreferences.getInstance().timeout(const Duration(seconds: 3)),
      );
      if (_disposed || revision != _preferenceRevision) return;
      _language = prefs.getString('care.language') == 'ur'
          ? AppLanguage.urdu
          : AppLanguage.english;
      themeMode =
          ThemeMode.values
              .where((v) => v.name == prefs.getString('care.theme'))
              .firstOrNull ??
          ThemeMode.system;
      _emit();
    } catch (error, stack) {
      startupFailure('Preferences restore (defaults retained)', error, stack);
    }
  }

  void setThemeMode(ThemeMode value) {
    _preferenceRevision++;
    themeMode = value;
    unawaited(
      SharedPreferences.getInstance()
          .then((p) => p.setString('care.theme', value.name))
          .catchError((Object _) => false),
    );
    _emit();
  }

  AuthUser? _user;
  final List<ChildProfile> _children = [];
  final List<ScreeningSession> _sessions = [];
  final Map<String, ScreeningSession> _unsaved = {};
  int _screeningResultRevision = 0;
  int get screeningResultRevision => _screeningResultRevision;

  // A result can be saved after the completed-session snapshot has already
  // mounted a landing card. Invalidate that card's earlier null result read.
  void screeningResultReady(ScreeningSession session) {
    if (_disposed ||
        _user?.uid != session.parentId ||
        selectedChild?.id != session.childId) {
      return;
    }
    _screeningResultRevision++;
    _emit();
  }

  String? _selectedChildId;
  AppLanguage get language => _language;
  AuthUser? get user => _user;
  bool get loggedIn => _user != null;
  List<ChildProfile> get children =>
      List.unmodifiable(_children.where((c) => !c.archived));
  List<ChildProfile> get archivedChildren =>
      List.unmodifiable(_children.where((c) => c.archived));
  List<ScreeningSession> get sessions => List.unmodifiable(_sessions);
  ChildProfile? get selectedChild =>
      children.where((c) => c.id == _selectedChildId).firstOrNull;
  ScreeningSession? get activeSession => _sessions
      .where(
        (s) =>
            !PersonalizedRoutine.isAssessmentSessionId(s.sessionId) &&
            s.questionnaireVersion == ScreeningQuestions.version &&
            (!s.isComplete || _unsaved.containsKey(s.sessionId)),
      )
      .firstOrNull;
  bool get hasUnconfirmedSave =>
      _unsaved.values.any((s) => s.childId == _selectedChildId);
  bool isScreeningSavePending(String id) => _unsaved.containsKey(id);
  ScreeningSession? sessionById(String id) =>
      _sessions.where((s) => s.sessionId == id).firstOrNull;
  void _emit() {
    if (!_disposed) notifyListeners();
  }

  void start() {
    if (_disposed || _authSubscription != null) return;
    final attempt = ++_authEpoch;
    final watch = Stopwatch()..start();
    var first = true;
    startupLog('Auth: awaiting first authStateChanges event');
    _authSubscription =
        withInitialSnapshotDeadline(
          () => authService.authChanges,
          startupTimeout,
          'Session restoration',
        ).listen(
          (user) {
            if (_disposed || attempt != _authEpoch) return;
            startupLog(
              'Auth event: ${user == null ? 'signed out' : 'signed in'}',
            );
            if (first) {
              first = false;
              startupLog('Auth restore: ${watch.elapsedMilliseconds} ms');
            }
            if (!_authenticating) {
              unawaited(_acceptUser(user));
            }
          },
          onError: (Object error, StackTrace stack) {
            if (_disposed || attempt != _authEpoch) return;
            startupFailure('Session restoration', error, stack);
            authError = startupError('Session restoration', error);
            _emit();
          },
        );
  }

  void retryAuth() {
    if (_disposed) return;
    _authEpoch++;
    final previous = _authSubscription;
    _authSubscription = null;
    // Do not make the new listener depend on a potentially slow cancellation.
    unawaited(previous?.cancel());
    authReady = false;
    authError = null;
    start();
    _emit();
  }

  void setLanguage(AppLanguage language) {
    _preferenceRevision++;
    _language = language;
    unawaited(
      SharedPreferences.getInstance()
          .then(
            (p) => p.setString(
              'care.language',
              language == AppLanguage.urdu ? 'ur' : 'en',
            ),
          )
          .catchError((Object _) => false),
    );
    _emit();
  }

  Future<void> authenticate({
    required bool register,
    required String email,
    required String password,
    String name = '',
    String? phone,
  }) async {
    if (_authenticating) return;
    _authenticating = true;
    try {
      final user = register
          ? await authService.register(
              name: name,
              email: email,
              password: password,
              phone: phone,
            )
          : await authService.signIn(email: email, password: password);
      await _acceptUser(user);
    } finally {
      _authenticating = false;
    }
  }

  Future<void> _acceptUser(AuthUser? user) async {
    if (_disposed) return;
    if (_user?.uid == user?.uid && authReady) {
      authError = null;
      _emit();
      return;
    }
    final epoch = ++_epoch;
    _selectionEpoch++;
    unawaited(_childSubscription?.cancel());
    unawaited(_sessionSubscription?.cancel());
    _children.clear();
    _sessions.clear();
    _unsaved.clear();
    _selectedChildId = null;
    dataError = null;
    sessionError = null;
    saveError = null;
    parentError = null;
    authError = null;
    fromCache = false;
    pendingWrites = false;
    saving = false;
    _user = user;
    _childStreaks.clear();
    personalizedCompletedCount = 0;
    authReady = true;
    loadingParent = user != null;
    loadingChildren = false;
    loadingSessions = false;
    _emit();
    if (user != null) await _loadParent(epoch);
  }

  Future<void> _loadParent(int epoch) async {
    final attempt = ++_parentAttempt;
    startupLog('Parent profile load begin');
    try {
      // Adopt late success on the original future, before applying the UI
      // deadline. Epoch/attempt guards reject logout and superseded retries.
      final pending =
          timedStartup('Parent load', () => store.ensureParent(_user!)).then((
            parent,
          ) {
            if (_disposed || epoch != _epoch || attempt != _parentAttempt) {
              return;
            }
            _user = parent;
            loadingParent = false;
            parentError = null;
            startupLog('Parent profile ready; subscribing to children');
            unawaited(_retryPendingChildCleanup());
            _watchChildren();
            _emit();
          });
      await pending.timeout(writeTimeout);
      return; // Success (including late success) emits from the guarded callback.
    } catch (error, stack) {
      if (_disposed || epoch != _epoch || attempt != _parentAttempt) return;
      startupFailure('Parent profile loading', error, stack);
      loadingParent = false;
      parentError =
          'Your account is signed in. ${startupError('Parent profile loading', error)}';
    }
    _emit();
  }

  Future<void> retryParent() async {
    if (_user == null) {
      retryAuth();
      return;
    }
    if (loadingParent) return;
    loadingParent = true;
    parentError = null;
    _emit();
    await _loadParent(_epoch);
  }

  void _watchChildren() {
    unawaited(_childSubscription?.cancel());
    final uid = _user!.uid, epoch = _epoch;
    final attempt = ++_childEpoch;
    final watch = Stopwatch()..start();
    var first = true;
    loadingChildren = true;
    dataError = null;
    _childSubscription =
        withInitialSnapshotDeadline(
          () => store.watchChildren(uid),
          startupTimeout,
          'Child profile loading',
        ).listen(
          (snapshot) {
            if (_disposed || epoch != _epoch || attempt != _childEpoch) return;
            if (first) {
              first = false;
              startupLog('Child load: ${watch.elapsedMilliseconds} ms');
            }
            if (loadingChildren || dataError != null) {
              startupLog(
                'Child snapshot received (${snapshot.items.length} profiles, cached=${snapshot.fromCache})',
              );
            }
            _children
              ..clear()
              ..addAll(snapshot.items.where((c) => c.parentId == uid));
            loadingChildren = false;
            dataError = null;
            fromCache = snapshot.fromCache;
            pendingWrites = snapshot.pendingWrites;
            if (!children.any((c) => c.id == _selectedChildId)) {
              _selectedChildId = children.firstOrNull?.id;
              _watchSessions();
            }
            _emit();
          },
          onError: (Object error, StackTrace stack) {
            if (epoch != _epoch || _disposed || attempt != _childEpoch) return;
            startupFailure('Child profile loading', error, stack);
            loadingChildren = false;
            dataError = startupError('Child profile loading', error);
            _emit();
          },
        );
  }

  void retryData() {
    if (_user == null) return;
    _watchChildren();
    _watchSessions();
    _emit();
  }

  void _watchSessions() {
    unawaited(refreshRoutineMetrics());
    unawaited(_sessionSubscription?.cancel());
    final selection = ++_selectionEpoch;
    final watch = Stopwatch()..start();
    var first = true;
    _sessions.clear();
    sessionError = null;
    final child = selectedChild;
    loadingSessions = child != null;
    if (child == null) return;
    final epoch = _epoch;
    _sessionSubscription =
        withInitialSnapshotDeadline(
          () => store.watchSessions(_user!.uid, child.id),
          startupTimeout,
          'Screening history loading',
        ).listen(
          (snapshot) {
            if (_disposed || epoch != _epoch || selection != _selectionEpoch) {
              return;
            }
            if (first) {
              first = false;
              startupLog('History load: ${watch.elapsedMilliseconds} ms');
            }
            final merged = {
              for (final s in snapshot.items.where(
                (s) => s.parentId == _user!.uid && s.childId == child.id,
              ))
                s.sessionId: s,
              for (final s in _unsaved.values.where(
                (s) => s.childId == child.id,
              ))
                s.sessionId: s,
            };
            _sessions
              ..clear()
              ..addAll(merged.values)
              ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
            loadingSessions = false;
            sessionError = null;
            fromCache = snapshot.fromCache;
            pendingWrites = snapshot.pendingWrites;
            _emit();
          },
          onError: (Object error, StackTrace stack) {
            if (_disposed || epoch != _epoch || selection != _selectionEpoch) {
              return;
            }
            loadingSessions = false;
            startupFailure('Screening history loading', error, stack);
            sessionError = startupError('Screening history loading', error);
            _emit();
          },
        );
  }

  Future<void> addChild(ChildProfile child) async {
    if (!ChildProfile.isEligible(child.dateOfBirth, DateTime.now())) {
      throw ArgumentError(AppStrings.ageError);
    }
    final uid = _user!.uid, epoch = _epoch;
    final owned = child.ownedBy(uid);
    await store.saveChild(owned).timeout(writeTimeout);
    if (_disposed || epoch != _epoch) return;
    if (!_children.any((c) => c.id == owned.id)) _children.add(owned);
    selectChild(owned.id);
    _emit();
  }

  void selectChild(String id) {
    if (children.any((c) => c.id == id) && id != _selectedChildId) {
      _selectedChildId = id;
      _watchSessions();
      _emit();
    }
  }

  bool _deletingChild = false;
  bool _archivingChild = false;
  Future<void> archiveChild(
    ChildProfile child, {
    required bool archived,
  }) async {
    final uid = user?.uid, epoch = _epoch;
    if (uid == null ||
        child.parentId != uid ||
        _archivingChild ||
        !_children.any((c) => c.id == child.id)) {
      throw StateError('Archive unavailable');
    }
    _archivingChild = true;
    try {
      await (archiveStore ?? FirebaseChildArchiveStore()).setArchived(
        uid,
        child.id,
        archived,
      );
      if (_disposed || epoch != _epoch || user?.uid != uid) return;
      // The snapshot remains the shared source of truth across devices.
      // Do not remove local photos, participation, history or routine files.
      retryData();
    } finally {
      _archivingChild = false;
    }
  }

  Future<void> deleteChild(ChildProfile child) async {
    final owner = user?.uid;
    if (!childDeletionEnabled ||
        owner == null ||
        child.parentId != owner ||
        _deletingChild) {
      throw StateError('Secure deletion unavailable');
    }
    _deletingChild = true;
    try {
      final cleanup = ChildLocalCleanup();
      await cleanup.remember(owner, child.id);
      await ChildDeletionService().delete(owner, child.id);
      await cleanup.clear(
        owner,
        child.id,
        photos,
        () => !_disposed && user?.uid == owner,
      );
      if (_disposed || user?.uid != owner) return;
      _children.removeWhere((c) => c.id == child.id);
      _unsaved.removeWhere((_, s) => s.childId == child.id);
      if (_selectedChildId == child.id) {
        _selectedChildId = _children.firstOrNull?.id;
        _watchSessions();
      }
      _emit();
    } finally {
      _deletingChild = false;
    }
  }

  Future<void> _retryPendingChildCleanup() async {
    if (!childDeletionEnabled || user == null) return;
    final owner = user!.uid;
    try {
      final cleanup = ChildLocalCleanup();
      for (final child in await cleanup.pending(owner)) {
        if (_disposed || user?.uid != owner) return;
        await ChildDeletionService().delete(owner, child);
        await cleanup.clear(
          owner,
          child,
          photos,
          () => !_disposed && user?.uid == owner,
        );
      }
    } catch (_) {
      /* Journal retained for the next authenticated retry. */
    }
  }

  Future<void> updateChild(ChildProfile child) async {
    final original = _children.where((c) => c.id == child.id).firstOrNull;
    final uid = _user?.uid, epoch = _epoch;
    if (uid == null ||
        original == null ||
        original.parentId != uid ||
        child.parentId != uid) {
      throw StateError('Child owner mismatch');
    }
    if (child.fullName.trim().isEmpty ||
        !ChildProfile.isEligible(child.dateOfBirth, DateTime.now())) {
      throw ArgumentError(AppStrings.ageError);
    }
    final updated = ChildProfile(
      id: original.id,
      parentId: uid,
      createdAt: original.createdAt,
      updatedAt: DateTime.now(),
      fullName: child.fullName.trim(),
      dateOfBirth: child.dateOfBirth,
      gender: child.gender,
      familyHistory: original.familyHistory,
      previousDiagnosis: original.previousDiagnosis,
      primaryLanguage: original.primaryLanguage,
      medicalConditions: original.medicalConditions,
    );
    await store.saveChild(updated).timeout(writeTimeout);
    if (_disposed || epoch != _epoch) return;
    final index = _children.indexWhere((c) => c.id == updated.id);
    if (index != -1) _children[index] = updated;
    // IDs, selected child, session streams and intervention records stay attached.
    _emit();
  }

  Future<int> countCycleAssessments(
    String parentId,
    String childId,
    List<ScreeningSession> sessions, {
    PersonalizedRoutineStore? routineStore,
  }) async {
    final routines = await (routineStore ?? PersonalizedRoutineStore()).load(
      '$parentId/$childId',
    );
    final eligibleIds = {
      for (final routine in routines)
        if (routine.complete) ...routine.assessmentSessionIds,
    };
    final candidates = sessions
        .where(
          (s) =>
              s.parentId == parentId &&
              s.childId == childId &&
              s.isComplete &&
              !isScreeningSavePending(s.sessionId) &&
              eligibleIds.contains(s.sessionId),
        )
        .toList();
    if (candidates.isEmpty) return 0;
    final results = await Future.wait(
      candidates
          .where(
            (s) =>
                ActivityTopicMatching.eligible(s, '$parentId/$childId') &&
                s.classifierVersion == EnsembleModels.sessionMethod,
          )
          .map((session) async {
            final result = await store
                .loadMLResult(session)
                .timeout(writeTimeout);
            return result != null &&
                    result.isDomainML &&
                    result.sessionId == session.sessionId &&
                    result.parentId == parentId &&
                    result.childId == childId &&
                    result.metadataVersion == session.classifierVersion &&
                    result.questionnaireVersion == session.questionnaireVersion
                ? session.sessionId
                : null;
          }),
    );
    return results.whereType<String>().toSet().length;
  }

  Future<ScreeningSession> startCycleAssessment(
    PersonalizedRoutine routine,
    PersonalizedRoutineStore routines, {
    DateTime? now,
  }) async {
    final child = selectedChild;
    final uid = user?.uid;
    if (child == null || uid == null || routine.owner != '$uid/${child.id}') {
      throw StateError('Select the child who owns this routine.');
    }
    final activeEpoch = _epoch;
    final saved = (await routines.load(routine.owner))
        .where((r) => r.id == routine.id)
        .firstOrNull;
    if (saved == null ||
        !saved.assessmentSessionIds.contains(routine.assessmentSessionId) ||
        !saved.assessmentEligible(now ?? DateTime.now()) ||
        activeEpoch != _epoch ||
        child.id != selectedChild?.id ||
        saving ||
        loadingSessions ||
        sessionError != null) {
      throw StateError('Finish all 15 days before starting the assessment.');
    }
    final baseline = sessionById(saved.snapshot['baselineSessionId'] as String);
    if (baseline == null ||
        isScreeningSavePending(baseline.sessionId) ||
        !ActivityTopicMatching.eligible(baseline, routine.owner)) {
      throw StateError('The original screening could not be verified.');
    }
    final existingSessions = saved.assessmentSessionIds
        .map(sessionById)
        .whereType<ScreeningSession>()
        .toList();
    final existing =
        existingSessions.where((session) => !session.isComplete).firstOrNull ??
        existingSessions.firstOrNull;
    var session =
        existing ??
        ScreeningSession(
          sessionId: saved.assessmentSessionId,
          childId: child.id,
          parentId: uid,
          startedAt: now ?? DateTime.now(),
          questionnaireVersion: baseline.questionnaireVersion,
          classifierVersion: EnsembleModels.sessionMethod,
        );
    if (!await canOpenAssessment(session)) {
      // A pre-trusted-time draft may use the reserved postcycle namespace but
      // have no administrator-created legacy grant. Preserve that record and
      // start a fresh, deterministic owned questionnaire instead.
      if (saved.verifiedKey == null &&
          session.sessionId == saved.restrictedLegacyAssessmentSessionId) {
        session =
            sessionById(saved.assessmentSessionId) ??
            ScreeningSession(
              sessionId: saved.assessmentSessionId,
              childId: child.id,
              parentId: uid,
              startedAt: now ?? DateTime.now(),
              questionnaireVersion: baseline.questionnaireVersion,
              classifierVersion: EnsembleModels.sessionMethod,
            );
      } else {
        throw const AssessmentEligibilityException();
      }
    }
    if (activeEpoch != _epoch || child.id != selectedChild?.id) {
      throw const AssessmentEligibilityException();
    }
    final persisted = sessionById(session.sessionId);
    if (persisted == null) {
      await _save(session);
    } else if (isScreeningSavePending(persisted.sessionId)) {
      await retrySave(persisted.sessionId);
    }
    return session;
  }

  Future<bool> canOpenAssessment(ScreeningSession session) async {
    final backend = store;
    if (!session.sessionId.startsWith('postcycle~') ||
        (session.isComplete && !isScreeningSavePending(session.sessionId)) ||
        backend is! AssessmentEligibilityReader) {
      return true;
    }
    try {
      return await (backend as AssessmentEligibilityReader)
          .canOpenAssessment(session)
          .timeout(writeTimeout);
    } on Exception {
      return false;
    }
  }

  Future<ScreeningSession> startScreening() async {
    if (saving ||
        loadingSessions ||
        sessionError != null ||
        selectedChild == null) {
      throw StateError('Screening is not ready');
    }
    if (activeSession != null) return activeSession!;
    if (!ChildProfile.isEligible(selectedChild!.dateOfBirth, DateTime.now())) {
      throw ArgumentError(AppStrings.ageError);
    }
    final session = ScreeningSession(
      sessionId: store.newId(),
      childId: selectedChild!.id,
      parentId: _user!.uid,
      startedAt: DateTime.now(),
      classifierVersion: EnsembleModels.sessionMethod,
    );
    await _save(session);
    return session;
  }

  Future<void> answer(String sessionId, bool response) async {
    if (saving) return;
    if (_unsaved.containsKey(sessionId)) {
      throw StateError('Retry the pending save first');
    }
    final session = sessionById(sessionId)!;
    await _save(screeningService.answer(session, response));
  }

  Future<void> back(String sessionId) async {
    if (saving || _unsaved.containsKey(sessionId)) return;
    final session = sessionById(sessionId)!;
    if (session.questionnaireVersion == ScreeningQuestions.version &&
        session.currentQuestionIndex > 0 &&
        !session.isComplete) {
      await _save(
        session.copyWith(
          currentQuestionIndex: session.currentQuestionIndex - 1,
        ),
      );
    }
  }

  Future<void> retrySave(String id) async {
    if (saving) return;
    final session = _unsaved[id];
    if (session != null) await _save(session);
  }

  Future<void> _save(ScreeningSession session) async {
    if (session.parentId != _user?.uid) {
      throw StateError('Session owner mismatch');
    }
    final epoch = _epoch;
    saving = true;
    saveError = null;
    _unsaved[session.sessionId] = session;
    _sessions.removeWhere((s) => s.sessionId == session.sessionId);
    _sessions.insert(0, session);
    _emit();
    try {
      await store.saveSession(session).timeout(writeTimeout);
      if (_disposed || epoch != _epoch) return;
      _unsaved.remove(session.sessionId);
    } catch (error) {
      if (!_disposed && epoch == _epoch) {
        saveError = serviceError(error);
      }
      rethrow;
    } finally {
      if (!_disposed && epoch == _epoch) {
        saving = false;
        _emit();
      }
    }
  }

  Future<void> logout() async {
    await authService.signOut();
    await _acceptUser(null);
  }

  @override
  void dispose() {
    PersonalizedRoutineStore.revision.removeListener(_routineChanged);
    _disposed = true;
    photos.dispose();
    _epoch++;
    unawaited(_authSubscription?.cancel());
    unawaited(_childSubscription?.cancel());
    unawaited(_sessionSubscription?.cancel());
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState? state, required super.child})
    : super(notifier: state);
  static AppState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier;
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
