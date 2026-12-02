> Local-only pending deletion change (2026-11-17): server tombstones now block
> child recreation/updates and descendant access during/after recursive deletion.
> These paired rules and the new trusted function have NOT been deployed. See
> FIFTEEN_DAY_AND_DELETION_FIX.md before any activation. Client deletion remains off.

# Firestore authorization rules

## Build 15 deployment verified

Published to `autism-care-app-a7c34` on November 29, 2026 at 1:39:39 a.m.
Central Standard Time after 79 Firestore security tests and nine guarded
emulator tests passed. Live readback matched the tested source byte for
byte. The project remains on Spark with billing disabled.
[Live readback and rollback evidence](docs/verification/build15/production-after-metadata.json).

The latest proposal requires a server-validated screening baseline and an
immutable cycle binding for verified timers. See the
[cycle binding audit](docs/verification/build15/security-approval-cycle-binding-review.md).

Every `postcycle~` draft write requires either an owned, server-validated
Day 15 receipt for its verified cycle or an administrator-issued legacy
grant tied to the exact parent, child, historical cycle, and session. Owners
can read their historical assessments and drafts. Completed reassessments are
immutable. See the [eligibility policy and deployment review](docs/verification/build15/legacy-eligibility-review.md).

## Current AutiSense reconciliation deployment

Published after **40 passing security tests**, with explicit user authorization. Live ruleset: `17fb34cc-1a27-4170-869a-90c23eaee93f`. Readback matched the tested snapshot and local file byte-for-byte; SHA-256 `005e6d056a483d564eadd4e03e08838f96de9dd0029ee25293f7526d6fc2ec0f`. Command: `firebase deploy --only firestore:rules --project autism-care-app-a7c34 --non-interactive`.

Necessary compatibility changes accept `autisense_screening_10x4_v1` alongside historical `development-v1`, require current records to keep ML scores null (`unscored-v1`), prevent changing a saved session's questionnaire version, validate ordered unique current answer numbers, and accept child ages 2 through 6. Existing parent/child/session ownership and completed-record immutability remain. Exact question text, domain/response types and project rubric validation occur in the application; the bounded server checks are not a clinical authenticity guarantee. The earlier Phase 5 deployment below is historical.

## Phase 5 deployment verified

Deployed on September 9, 2026 at the explicit user request, after rerunning all 36 security tests (36 passed, 0 failed). Command: `firebase deploy --only firestore:rules --project autism-care-app-a7c34 --non-interactive`. Live ruleset: `ed7816f9-85ce-417b-ad3f-f32df98cc397`. Readback matched both the tested snapshot and local `firestore.rules` byte-for-byte. SHA-256: `566670685489011b4b6ec1db8f8d1eefb3b09a4e079c0cc12952b4a300d08831`. Application code and the rules file were unchanged during this deployment.

The canonical rules below now include an optional reviewed assessment-version hook. A trusted administrator must publish `approved: true` and a matching `version` at `parents/{uid}/children/{childId}/exercise_content/assessment` before that child can save a non-development assessment version. Parents cannot write this registry. Existing ownership, immutable history, and payload validation remain enforced. All 36 local security tests pass.

Before this deployment, live rules still used the Phase 4 ruleset recorded below. The only local/live difference was the reviewed-assessment version hook. Earlier Phase 5 handoff documents describe the original undeployed status; the verified deployment above supersedes that status.

## Confirmed root cause

The live default Firestore release in `autism-care-app-a7c34` was inspected on September 9, 2026. It contained a catch-all `allow read, write: if false;`. That denies the first `parents/{Firebase Auth UID}` read before parent creation can even be attempted. Firebase Authentication itself is working. The previous recommendations in this document matched the paths but were never published, and firebase.json had no Firestore rules deployment entry.

## Actual application contract

Phase 4 adds child-owned exercise catalogs (parent read-only), immutable cycles, append-only daily completions, immutable baseline/post-cycle reflections, and notification preferences. Exact paths are listed in [PHASE_4.md](PHASE_4.md#firestore-structure-and-security). All new access requires the matching parent UID and an existing owned child; no global authenticated-user grant is added. The original permission-denied diagnosis and Phase 3 deployment below are historical records.

**Current Phase 4 deployment:** published September 9, 2026 to `autism-care-app-a7c34` after 35 passing security tests and configured-project review. Live readback exactly matched `firestore.rules`; ruleset `0df7a88f-95dc-489b-a469-10f25ccb6bdf`. Command: `firebase deploy --only firestore:rules --project autism-care-app-a7c34 --non-interactive`.

Phase 3 adds `parents/{parentId}/children/{childId}/screening_sessions/{sessionId}/ml_results/questionnaire`. New completed sessions may use `classifierVersion: unscored-v1` with null score/severity; legacy development-scored sessions remain supported. Questionnaire inference and its result are separate from answer completion.

ML results require a matching completed session and existing owned child. Owners can read/list/create results and retry identical writes; changing or deleting an existing result is denied. IDs, questionnaire version, model metadata, confidence, development flags, and allowed fields are validated. Photo fields and unknown fields are denied. Facial and combined-result collections remain denied because facial-health inference is intentionally unavailable. No changes to Firebase Auth were made.

Phase 3 deployment: all 26 security tests passed, the configured live project was reviewed, and the rules were published. Readback confirmed exact equality with `firestore.rules`; deployed ruleset is `453c0db0-8252-4b46-b5ce-79076c1d957d`. The rebuilt Android app restored the existing account and loaded the existing child and screening history. The verification section below records the original permission-denied fix.

| Operation | Actual path | Authorization |
| --- | --- | --- |
| ensureParent: get, transaction get/create | parents/{user.uid} | signed-in UID must equal document ID; missing own document may be read to bootstrap registration |
| watchChildren: collection snapshots | parents/{uid}/children | only that parent; parent document must exist |
| saveChild: document set | parents/{child.parentId}/children/{child.id} | path and payload ownership/ID must match |
| watchSessions: collection snapshots | parents/{uid}/children/{childId}/screening_sessions | only that parent, with a matching existing child |
| saveSession: document set | parents/{session.parentId}/children/{session.childId}/screening_sessions/{session.sessionId} | parent, child and session IDs must match the path |

`AppState` supplies the signed-in Firebase UID, assigns it to child profiles, and rejects mismatched session owners. `FirebaseFirestoreService` uses the default database. No application path or Auth code needs changing.

## Exact rules to publish

`firestore.rules` is the canonical deployable file. The block below is identical and checked by the emulator test suite. Paste the whole block into Firebase Console > Firestore Database > (default) > Rules, or deploy the file with the CLI command below.

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    function owner(parentId) {
      return request.auth != null && request.auth.uid == parentId;
    }
    function parentExists(parentId) {
      return exists(/databases/$(database)/documents/parents/$(parentId));
    }
    // Server tombstones prevent offline queued writes resurrecting deleted data.
    function childWritable(parentId, childId) {
      return !exists(/databases/$(database)/documents/parents/$(parentId)/child_deletions/$(childId));
    }
    function ownsChild(parentId, childId) {
      let path = /databases/$(database)/documents/parents/$(parentId)/children/$(childId);
      return owner(parentId) && parentExists(parentId) && childWritable(parentId,childId) && exists(path)
        && get(path).data.parentId == parentId && get(path).data.id == childId;
    }
    function validParent(parentId) {
      let d = request.resource.data;
      return d.keys().hasAll(['uid', 'fullName', 'email', 'phone', 'createdAt'])
        && d.keys().hasOnly(['uid', 'fullName', 'email', 'phone', 'createdAt'])
        && d.uid == parentId
        && d.fullName is string && d.fullName.size() > 0
        && d.email is string && d.phone is string
        && d.createdAt is timestamp;
    }
    function validChild(parentId, childId) {
      let d = request.resource.data;
      return d.keys().hasAll(['id', 'parentId', 'fullName', 'dateOfBirth',
          'ageYears', 'ageMonths', 'gender', 'familyAsdHistory',
          'previousDiagnosis', 'primaryLanguage', 'medicalConditions',
          'createdAt', 'updatedAt'])
        && d.keys().hasOnly(['id', 'parentId', 'fullName', 'dateOfBirth',
          'ageYears', 'ageMonths', 'gender', 'familyAsdHistory',
          'previousDiagnosis', 'primaryLanguage', 'medicalConditions',
          'createdAt', 'updatedAt', 'archived'])
        && (!('archived' in d) || d.archived is bool)
        && d.id == childId && d.parentId == parentId
        && d.fullName is string && d.fullName.size() > 0
        && d.dateOfBirth is timestamp && d.dateOfBirth <= request.time
        && d.ageYears is int && d.ageYears >= 2 && d.ageYears <= 6
        && d.ageMonths is int && d.ageMonths >= 0 && d.ageMonths <= 11
        && d.gender in ['male', 'female', 'other']
        && d.familyAsdHistory in ['yes', 'no', 'unknown']
        && d.previousDiagnosis in ['yes', 'no', 'unknown']
        && d.primaryLanguage in ['urdu', 'english', 'other']
        && d.medicalConditions is string && d.medicalConditions.size() <= 300
        && d.createdAt is timestamp && d.updatedAt is timestamp;
    }
    function validSession(parentId, childId, sessionId) {
      let d = request.resource.data;
      return d.keys().hasAll(['sessionId', 'childId', 'parentId', 'startedAt',
          'completedAt', 'isComplete', 'currentQuestionIndex', 'answers',
          'totalScore', 'provisionalSeverity', 'questionnaireVersion', 'classifierVersion'])
        && d.keys().hasOnly(['sessionId', 'childId', 'parentId', 'startedAt',
          'completedAt', 'isComplete', 'currentQuestionIndex', 'answers',
          'totalScore', 'provisionalSeverity', 'questionnaireVersion', 'classifierVersion'])
        && d.sessionId == sessionId && d.childId == childId && d.parentId == parentId
        && d.startedAt is timestamp && d.isComplete is bool
        && d.currentQuestionIndex is int
        && d.currentQuestionIndex >= 0 && d.currentQuestionIndex < 40
        && d.answers is list && d.answers.size() <= 40
        && d.questionnaireVersion in ['development-v1', 'autisense_screening_10x4_v1']
        && d.classifierVersion in ['development-v1', 'unscored-v1', 'questionnaire-ml-v1', 'questionnaire-ensemble-v1']
        && (d.questionnaireVersion == 'development-v1' || (d.classifierVersion in ['unscored-v1', 'questionnaire-ml-v1', 'questionnaire-ensemble-v1'] && validCurrentAnswers(d.answers)))
        && (!(d.classifierVersion in ['questionnaire-ml-v1', 'questionnaire-ensemble-v1']) || d.questionnaireVersion == 'autisense_screening_10x4_v1')
        && ((!d.isComplete && d.completedAt == null
            && d.totalScore == null && d.provisionalSeverity == null)
          || (d.isComplete && d.answers.size() == 40
            && d.currentQuestionIndex == 39 && d.completedAt is timestamp
            && ((d.classifierVersion == 'development-v1'
              && d.totalScore is int && d.totalScore >= 0 && d.totalScore <= 40
              && d.provisionalSeverity in ['No ASD Indicators', 'Mild', 'Moderate', 'Severe'])
              || (d.classifierVersion in ['unscored-v1', 'questionnaire-ml-v1', 'questionnaire-ensemble-v1'] && d.totalScore == null
                && d.provisionalSeverity == null))));
    }
    function validCurrentAnswers(a) {
      let size = a.size();
      return (size <= 0 || (a[0].questionNumber == 1))
        && (size <= 1 || (a[1].questionNumber == 2))
        && (size <= 2 || (a[2].questionNumber == 3))
        && (size <= 3 || (a[3].questionNumber == 4))
        && (size <= 4 || (a[4].questionNumber == 5))
        && (size <= 5 || (a[5].questionNumber == 6))
        && (size <= 6 || (a[6].questionNumber == 7))
        && (size <= 7 || (a[7].questionNumber == 8))
        && (size <= 8 || (a[8].questionNumber == 9))
        && (size <= 9 || (a[9].questionNumber == 10))
        && (size <= 10 || (a[10].questionNumber == 11))
        && (size <= 11 || (a[11].questionNumber == 12))
        && (size <= 12 || (a[12].questionNumber == 13))
        && (size <= 13 || (a[13].questionNumber == 14))
        && (size <= 14 || (a[14].questionNumber == 15))
        && (size <= 15 || (a[15].questionNumber == 16))
        && (size <= 16 || (a[16].questionNumber == 17))
        && (size <= 17 || (a[17].questionNumber == 18))
        && (size <= 18 || (a[18].questionNumber == 19))
        && (size <= 19 || (a[19].questionNumber == 20))
        && (size <= 20 || (a[20].questionNumber == 21))
        && (size <= 21 || (a[21].questionNumber == 22))
        && (size <= 22 || (a[22].questionNumber == 23))
        && (size <= 23 || (a[23].questionNumber == 24))
        && (size <= 24 || (a[24].questionNumber == 25))
        && (size <= 25 || (a[25].questionNumber == 26))
        && (size <= 26 || (a[26].questionNumber == 27))
        && (size <= 27 || (a[27].questionNumber == 28))
        && (size <= 28 || (a[28].questionNumber == 29))
        && (size <= 29 || (a[29].questionNumber == 30))
        && (size <= 30 || (a[30].questionNumber == 31))
        && (size <= 31 || (a[31].questionNumber == 32))
        && (size <= 32 || (a[32].questionNumber == 33))
        && (size <= 33 || (a[33].questionNumber == 34))
        && (size <= 34 || (a[34].questionNumber == 35))
        && (size <= 35 || (a[35].questionNumber == 36))
        && (size <= 36 || (a[36].questionNumber == 37))
        && (size <= 37 || (a[37].questionNumber == 38))
        && (size <= 38 || (a[38].questionNumber == 39))
        && (size <= 39 || (a[39].questionNumber == 40));
    }
    function completedSession(parentId, childId, sessionId) {
      let path = /databases/$(database)/documents/parents/$(parentId)/children/$(childId)/screening_sessions/$(sessionId);
      return ownsChild(parentId, childId) && exists(path)
        && get(path).data.isComplete == true
        && get(path).data.parentId == parentId && get(path).data.childId == childId
        && get(path).data.sessionId == sessionId;
    }
    function validMLResult(parentId, childId, sessionId, resultId) {
      let session = get(/databases/$(database)/documents/parents/$(parentId)/children/$(childId)/screening_sessions/$(sessionId)).data;
      return session.classifierVersion == 'questionnaire-ensemble-v1'
        ? validEnsembleResult(parentId, childId, sessionId, resultId, session)
        : session.classifierVersion == 'questionnaire-ml-v1'
        ? validDomainMLResult(parentId, childId, sessionId, resultId, session)
        : validLegacyMLResult(parentId, childId, sessionId, resultId);
    }
    function validEnsemblePrediction(d, hash) {
      return d is map
        && d.keys().hasOnly(['riskScore','predictedClass','modelArtifactHash','inferenceStatus'])
        && d.riskScore is int && d.riskScore >= 0 && d.riskScore <= 10
        && d.modelArtifactHash == hash && d.inferenceStatus == 'success'
        // Display score and source-table class are distinct; never recalculate the ensemble class here.
        && d.predictedClass in ['Low','Mild','Moderate','Severe'];
    }
    function validEnsembleResult(p,c,s,id,session) {
      let d = request.resource.data;
      return id == 'questionnaire'
        && d.keys().hasOnly(['id','sessionId','childId','parentId','createdAt','questionnaireVersion','resultMethod','domains'])
        && d.id == id && d.sessionId == s && d.childId == c && d.parentId == p
        && d.createdAt is timestamp && d.resultMethod == 'questionnaire_ensemble'
        && d.questionnaireVersion == 'autisense_screening_10x4_v1'
        && session.questionnaireVersion == d.questionnaireVersion && session.answers.size() == 40
        && d.domains is map && d.domains.keys().hasOnly(['social','speech','cognitive','motor'])
        && validEnsemblePrediction(d.domains.social, 'edd770d3edde63899ed5111f00ea7dfa311da29e7aa272c815bc878aa04102d1')
        && validEnsemblePrediction(d.domains.speech, '593118af7d9885c1dc9d3c552f278445428bdc6a8812e4078fddfcd0cc40f2c3')
        && validEnsemblePrediction(d.domains.cognitive, 'db997eb0b8bbc238d4559802ffd47123b6413caf8115d4daddb13f77c615cc40')
        && validEnsemblePrediction(d.domains.motor, 'd920461fd07c1d4ef17ecfb44f7e04478212ca2bad1cbf26e0f2de901902f7e7');
    }
    function validDomainPrediction(d, hash) {
      let score = d.riskScore;
      return d is map
        && d.keys().hasOnly(['riskScore','predictedClass','modelArtifactHash','inferenceStatus'])
        && d.riskScore is int && d.riskScore >= 0 && d.riskScore <= 10
        && d.modelArtifactHash == hash && d.inferenceStatus == 'success'
        && d.predictedClass == (score <= 2 ? 'Low' : score <= 5 ? 'Mild' : score <= 7 ? 'Moderate' : 'Severe');
    }
    function validDomainMLResult(p,c,s,id,session) {
      let d = request.resource.data;
      let a = session.answers;
      return id == 'questionnaire'
        && d.keys().hasOnly(['id','sessionId','childId','parentId','createdAt','questionnaireVersion','resultMethod','domains'])
        && d.id == id && d.sessionId == s && d.childId == c && d.parentId == p
        && d.createdAt is timestamp && d.resultMethod == 'questionnaire_ml'
        && d.questionnaireVersion == 'autisense_screening_10x4_v1'
        && session.questionnaireVersion == d.questionnaireVersion && a.size() == 40
        && d.domains is map
        && d.domains.keys().hasOnly(['social','speech','cognitive','motor'])
        && validDomainPrediction(d.domains.social, '251d05901e580d7f45c4c7a16458744fd57b002e67b57f9c5be06c4e2cd6e19f')
        && validDomainPrediction(d.domains.speech, '734e585dcff3a29e9e3af747d4e1a9febb58df13e65e47b2ffb98dc7562ba321')
        && validDomainPrediction(d.domains.cognitive, 'fdaee3adbbedc9d1eae97f6c03263cdcf403dba75b960a4cdddeed243cb96124')
        && validDomainPrediction(d.domains.motor, '63896af0f041f7c23885e50164c0a3cdc37eb7764a46cc6e3141103de4b8f312');
    }
    function validLegacyMLResult(parentId, childId, sessionId, resultId) {
      let d = request.resource.data;
      let session = get(/databases/$(database)/documents/parents/$(parentId)/children/$(childId)/screening_sessions/$(sessionId)).data;
      return resultId == 'questionnaire'
        && d.keys().hasAll(['id', 'parentId', 'childId', 'sessionId', 'modelName', 'modelVersion',
          'predictedSeverity', 'confidenceScore', 'isDevelopmentResult', 'createdAt',
          'questionnaireVersion', 'metadataVersion', 'confidenceInterpretation', 'developmentScore'])
        && d.keys().hasOnly(['id', 'parentId', 'childId', 'sessionId', 'modelName', 'modelVersion',
          'predictedSeverity', 'confidenceScore', 'isDevelopmentResult', 'createdAt',
          'questionnaireVersion', 'metadataVersion', 'confidenceInterpretation', 'developmentScore'])
        && d.id == resultId && d.parentId == parentId && d.childId == childId && d.sessionId == sessionId
        && d.modelName is string && d.modelName.size() > 0 && d.modelName.size() <= 120
        && d.modelVersion is string && d.modelVersion.size() > 0 && d.modelVersion.size() <= 80
        && d.metadataVersion is string && d.metadataVersion.size() > 0 && d.metadataVersion.size() <= 80
        && d.questionnaireVersion == session.questionnaireVersion
        && d.predictedSeverity in ['No ASD Indicators', 'Mild', 'Moderate', 'Severe']
        && d.isDevelopmentResult is bool && d.createdAt is timestamp
        && ((d.isDevelopmentResult && d.confidenceScore == null
            && d.confidenceInterpretation == 'not-provided'
            && d.modelVersion == 'development-v1'
            && d.developmentScore is int && d.developmentScore >= 0 && d.developmentScore <= 40)
          || (!d.isDevelopmentResult && d.developmentScore == null
            && d.confidenceScore is number && d.confidenceScore >= 0 && d.confidenceScore <= 1
            && d.confidenceInterpretation == 'model-probability-not-calibrated'));
    }
    function cyclePath(p, c, id) {
      return /databases/$(database)/documents/parents/$(p)/children/$(c)/exercise_cycles/$(id);
    }
    function cycleOwned(p, c, id) {
      return ownsChild(p,c) && exists(cyclePath(p,c,id))
        && get(cyclePath(p,c,id)).data.parentId == p && get(cyclePath(p,c,id)).data.childId == c;
    }
    function dayDone(p,c,id,day) {
      let path = /databases/$(database)/documents/parents/$(p)/children/$(c)/exercise_cycles/$(id)/days/$(day);
      return exists(path) && get(path).data.completions.size() == get(cyclePath(p,c,id)).data.exerciseIds[day].size();
    }
    function validScheduleDay(d, n) {
      let key=string(n+1);
      let ids=d.exerciseIds[key];
      let items=d.schedule[key];
      return ids is list && ids.size() in [2,3,4] && ids.toSet().size() == ids.size()
        && items is list && items.size() == ids.size();
    }
    function validUnlock(start,end) {
      return end >= start + duration.value(23,'h') && end <= start + duration.value(25,'h');
    }
    function validCycle(p,c,id) {
      let d=request.resource.data;
      return d.keys().hasAll(['cycleId','cycleNumber','childId','parentId','phaseLevel','startDate','endDate','zoneId','createdAt','previousCycleId','contentVersion','schedule','exerciseIds','unlockAt'])
        && d.keys().hasOnly(['cycleId','cycleNumber','childId','parentId','phaseLevel','startDate','endDate','zoneId','createdAt','previousCycleId','contentVersion','schedule','exerciseIds','unlockAt'])
        && d.cycleNumber is int && d.cycleNumber >= 1 && d.cycleNumber <= 10000
        && id == 'cycle-' + string(d.cycleNumber) && d.cycleId == id && d.parentId == p && d.childId == c
        && d.phaseLevel is int && d.phaseLevel >= 1 && d.phaseLevel <= 20
        && d.startDate is string && d.startDate.matches('[0-9]{4}-[0-9]{2}-[0-9]{2}')
        && d.endDate is string && d.endDate.matches('[0-9]{4}-[0-9]{2}-[0-9]{2}')
        && d.zoneId is string && d.zoneId.size() > 0 && d.zoneId.size() <= 80
        && d.contentVersion is string && d.contentVersion.size() > 0 && d.contentVersion.size() <= 80
        && d.createdAt == request.time && d.schedule is map && d.schedule.size() == 15
        && d.exerciseIds is map && d.exerciseIds.size() == 15 && d.unlockAt is list && d.unlockAt.size() == 16
        && d.schedule.keys().hasOnly(['1','2','3','4','5','6','7','8','9','10','11','12','13','14','15'])
        && d.exerciseIds.keys().hasOnly(['1','2','3','4','5','6','7','8','9','10','11','12','13','14','15'])
        && d.unlockAt[0] is timestamp && d.unlockAt[0] <= request.time
        && d.unlockAt[0] > request.time - duration.value(25,'h')
        && validScheduleDay(d,0)
        && validUnlock(d.unlockAt[0],d.unlockAt[1])
        && validUnlock(d.unlockAt[1],d.unlockAt[2])
        && validUnlock(d.unlockAt[2],d.unlockAt[3])
        && validUnlock(d.unlockAt[3],d.unlockAt[4])
        && validUnlock(d.unlockAt[4],d.unlockAt[5])
        && validUnlock(d.unlockAt[5],d.unlockAt[6])
        && validUnlock(d.unlockAt[6],d.unlockAt[7])
        && validUnlock(d.unlockAt[7],d.unlockAt[8])
        && validUnlock(d.unlockAt[8],d.unlockAt[9])
        && validUnlock(d.unlockAt[9],d.unlockAt[10])
        && validUnlock(d.unlockAt[10],d.unlockAt[11])
        && validUnlock(d.unlockAt[11],d.unlockAt[12])
        && validUnlock(d.unlockAt[12],d.unlockAt[13])
        && validUnlock(d.unlockAt[13],d.unlockAt[14])
        && validUnlock(d.unlockAt[14],d.unlockAt[15])
        && ((d.cycleNumber == 1 && d.previousCycleId == null && d.phaseLevel == 1)
          || (d.cycleNumber > 1 && d.previousCycleId == 'cycle-' + string(d.cycleNumber-1)
            && exists(cyclePath(p,c,d.previousCycleId))
            && d.phaseLevel == get(cyclePath(p,c,d.previousCycleId)).data.phaseLevel
            && exists(/databases/$(database)/documents/parents/$(p)/children/$(c)/assessments/$(d.previousCycleId))));
    }
    function completionValue(m,key) {
      return !(key in m) || (m[key] is timestamp && m[key] <= request.time);
    }
    function validExerciseDay(p,c,id,day) {
      let d=request.resource.data;
      let cycle=get(cyclePath(p,c,id)).data;
      let n=d.dayNumber;
      let ids=cycle.exerciseIds[string(n)];
      return d.keys().hasAll(['dayNumber','completions']) && d.keys().hasOnly(['dayNumber','completions'])
        && n is int && n >= 1 && n <= 15 && day == string(n)
        && validScheduleDay(cycle,n-1)
        && (n == 1 || request.time >= cycle.unlockAt[n-1] || dayDone(p,c,id,string(n-1)))
        && d.completions is map && d.completions.size() >= 1 && d.completions.keys().hasOnly(ids)
        && completionValue(d.completions,ids[0]) && completionValue(d.completions,ids[1])
        && (ids.size() < 3 || completionValue(d.completions,ids[2]))
        && (ids.size() < 4 || completionValue(d.completions,ids[3]));
    }
    function validAssessment(p,c,id) {
      let d=request.resource.data;
      return d.keys().hasAll(['cycleId','version','answers','createdAt'])
        && d.keys().hasOnly(['cycleId','version','answers','createdAt'])
        && d.cycleId == id && approvedAssessmentVersion(p,c,d.version) && d.createdAt == request.time
        && d.answers is list && d.answers.size() == 10
        && d.answers[0] is int && d.answers[0] >= 0 && d.answers[0] <= 3
        && d.answers[1] is int && d.answers[1] >= 0 && d.answers[1] <= 3
        && d.answers[2] is int && d.answers[2] >= 0 && d.answers[2] <= 3
        && d.answers[3] is int && d.answers[3] >= 0 && d.answers[3] <= 3
        && d.answers[4] is int && d.answers[4] >= 0 && d.answers[4] <= 3
        && d.answers[5] is int && d.answers[5] >= 0 && d.answers[5] <= 3
        && d.answers[6] is int && d.answers[6] >= 0 && d.answers[6] <= 3
        && d.answers[7] is int && d.answers[7] >= 0 && d.answers[7] <= 3
        && d.answers[8] is int && d.answers[8] >= 0 && d.answers[8] <= 3
        && d.answers[9] is int && d.answers[9] >= 0 && d.answers[9] <= 3
        && ((id == 'baseline' && exists(cyclePath(p,c,'cycle-1'))
            && request.time < get(cyclePath(p,c,'cycle-1')).data.unlockAt[1]
            && !exists(/databases/$(database)/documents/parents/$(p)/children/$(c)/assessments/cycle-1)
            && !exists(/databases/$(database)/documents/parents/$(p)/children/$(c)/exercise_cycles/cycle-1/days/1))
          || (id != 'baseline' && (request.time >= get(cyclePath(p,c,id)).data.unlockAt[15] || dayDone(p,c,id,'15'))));
    }
    function approvedAssessmentVersion(p,c,version) {
      let catalog = /databases/$(database)/documents/parents/$(p)/children/$(c)/exercise_content/assessment;
      return version == 'development-v1' || (version is string && version.size() > 0 && version.size() <= 80
        && exists(catalog) && get(catalog).data.approved == true && get(catalog).data.version == version);
    }
    function validNotifications() {
      let d=request.resource.data;
      return d.keys().hasAll(['daily','assessment','milestone','insufficient','hour','minute'])
        && d.keys().hasOnly(['daily','assessment','milestone','insufficient','hour','minute'])
        && d.daily is bool && d.assessment is bool && d.milestone is bool && d.insufficient is bool
        && d.hour is int && d.hour >= 0 && d.hour <= 23 && d.minute is int && d.minute >= 0 && d.minute <= 59;
    }
    match /parents/{parentId} {
      allow get: if owner(parentId);
      allow list: if false;
      allow create: if owner(parentId) && validParent(parentId);
      allow update: if owner(parentId) && validParent(parentId)
        && request.resource.data.createdAt == resource.data.createdAt;
      allow delete: if false;
      match /children/{childId} {
        allow read: if owner(parentId) && parentExists(parentId);
        allow create: if owner(parentId) && parentExists(parentId) && childWritable(parentId,childId)
          && validChild(parentId, childId);
        allow update: if owner(parentId) && parentExists(parentId) && childWritable(parentId,childId) && validChild(parentId, childId)
          && request.resource.data.createdAt == resource.data.createdAt
          // Old/stale full-document writes cannot silently unarchive a profile.
          && (request.resource.data.get('archived', false) == resource.data.get('archived', false)
            || (request.resource.data.keys().hasAll(['archived'])
              && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['archived'])));
        allow delete: if false;
        match /exercise_content/{contentId} {
          allow read: if ownsChild(parentId,childId);
          // Content is published by a trusted administrator after review.
          allow write: if false;
        }
        function timingAnchorPath(key) {
          return /databases/$(database)/documents/parents/$(parentId)/children/$(childId)/routine_time/$(key);
        }
        function routineBindingPath(cycleId) {
          return /databases/$(database)/documents/parents/$(parentId)/children/$(childId)/routine_bindings/$(cycleId);
        }
        function legacyGrantPath(cycleId) {
          return /databases/$(database)/documents/parents/$(parentId)/children/$(childId)/legacy_assessment_grants/$(cycleId);
        }
        function validRoutineBaseline(sessionId) {
          let baseline = get(/databases/$(database)/documents/parents/$(parentId)/children/$(childId)/screening_sessions/$(sessionId)).data;
          return baseline.sessionId == sessionId && baseline.parentId == parentId && baseline.childId == childId
            && baseline.isComplete == true && baseline.questionnaireVersion == 'autisense_screening_10x4_v1'
            && baseline.completedAt is timestamp && baseline.completedAt <= request.time
            && baseline.answers.size() == 40 && validCurrentAnswers(baseline.answers);
        }
        match /routine_bindings/{cycleId} {
          function validBinding() {
            let binding = request.resource.data;
            let key = binding.timingKey;
            return cycleId.matches('routine-[1-9][0-9]*')
              && binding.keys().hasOnly(['timingKey'])
              && key is string && key.matches('v_[0-9a-f]{64}')
              && !exists(legacyGrantPath(cycleId))
              && !exists(timingAnchorPath(key))
              && getAfter(timingAnchorPath(key)).data.cycleId == cycleId
              && getAfter(timingAnchorPath(key)).data.anchoredAt == request.time;
          }
          allow get: if ownsChild(parentId, childId);
          allow create: if ownsChild(parentId, childId) && validBinding();
        }
        match /routine_time/{key} {
          function validVerifiedAnchor(d) {
            return d.keys().hasOnly(['anchoredAt','offsetMinutes','firstDay','zone','cycleId','baselineSessionId'])
              && d.firstDay == 1 && d.cycleId is string && d.cycleId.matches('routine-[1-9][0-9]*')
              && d.baselineSessionId is string && d.baselineSessionId.size() > 0
              && validRoutineBaseline(d.baselineSessionId)
              && !exists(routineBindingPath(d.cycleId))
              && getAfter(routineBindingPath(d.cycleId)).data.timingKey == key;
          }
          function previousDay(n) {
            let previous = string(n - 1);
            return exists(/databases/$(database)/documents/parents/$(parentId)/children/$(childId)/routine_time/$(key)/days/$(previous));
          }
          function validAnchor() {
            let d = request.resource.data;
            return key.matches('[vl]_[0-9a-f]{64}')
              && d.anchoredAt == request.time
              && d.offsetMinutes is int && d.offsetMinutes >= -720 && d.offsetMinutes <= 840
              && d.zone is string && d.zone.size() > 0 && d.zone.size() <= 80
              && d.firstDay is int && d.firstDay >= 1 && d.firstDay <= 15
              && (key.matches('l_.*')
                ? d.keys().hasOnly(['anchoredAt','offsetMinutes','firstDay','zone'])
                : validVerifiedAnchor(d));
          }
          function validDay(dayId) {
            let d = request.resource.data;
            let a = get(timingAnchorPath(key)).data;
            let n = d.day;
            let offset = a.offsetMinutes * 60000;
            let millisIntoDay = (a.anchoredAt.toMillis() + offset) % 86400000;
            let opens = a.anchoredAt + duration.value(24 * (n - a.firstDay), 'h')
              - duration.value(millisIntoDay, 'ms');
            return d.keys().hasOnly(['day','finalizedAt','civilOpening'])
              && n is int && n >= a.firstDay && n <= 15 && dayId == string(n)
              && d.finalizedAt == request.time
              && d.civilOpening is timestamp && d.civilOpening <= request.time
              && request.time >= opens
              && (n == a.firstDay || previousDay(n));
          }
          allow get: if ownsChild(parentId, childId);
          allow create: if ownsChild(parentId, childId) && validAnchor();
          match /days/{dayId} {
            allow get: if ownsChild(parentId, childId);
            allow create: if ownsChild(parentId, childId) && validDay(dayId);
          }
        }
        match /exercise_cycles/{cycleId} {
          allow read: if ownsChild(parentId,childId);
          allow create: if ownsChild(parentId,childId) && validCycle(parentId,childId,cycleId);
          allow update, delete: if false;
          match /days/{dayId} {
            allow read: if cycleOwned(parentId,childId,cycleId);
            allow create: if cycleOwned(parentId,childId,cycleId) && validExerciseDay(parentId,childId,cycleId,dayId)
              && request.resource.data.completions.size() == 1;
            allow update: if cycleOwned(parentId,childId,cycleId) && validExerciseDay(parentId,childId,cycleId,dayId)
              && request.resource.data.dayNumber == resource.data.dayNumber
              && request.resource.data.completions.diff(resource.data.completions).changedKeys().size() == 0
              && request.resource.data.completions.diff(resource.data.completions).removedKeys().size() == 0
              && request.resource.data.completions.diff(resource.data.completions).addedKeys().size() <= 1;
            allow delete: if false;
          }
        }
        match /assessments/{cycleId} {
          allow read: if ownsChild(parentId,childId);
          allow create: if ownsChild(parentId,childId) && (cycleId == 'baseline' || cycleOwned(parentId,childId,cycleId)) && validAssessment(parentId,childId,cycleId);
          allow update, delete: if false;
        }
        match /notification_preferences/{preferenceId} {
          allow read: if ownsChild(parentId,childId);
          allow create, update: if ownsChild(parentId,childId) && preferenceId == 'current' && validNotifications();
          allow delete: if false;
        }
        match /legacy_assessment_grants/{cycleId} {
          allow get: if ownsChild(parentId, childId);
          allow write: if false;
        }
        match /screening_sessions/{sessionId} {
          function isReassessment() {
            // Dot-all keeps malformed IDs with line breaks in the reserved namespace.
            return sessionId.matches('(?s)postcycle~.*');
          }
          function verifiedDay15(key) {
            let anchor = get(timingAnchorPath(key)).data;
            let receipt = get(/databases/$(database)/documents/parents/$(parentId)/children/$(childId)/routine_time/$(key)/days/15).data;
            return anchor.firstDay == 1 && anchor.cycleId is string
              && get(routineBindingPath(anchor.cycleId)).data.timingKey == key
              && receipt.day == 15 && receipt.finalizedAt is timestamp;
          }
          function legacyGrantMatches(cycleId) {
            let grant = get(legacyGrantPath(cycleId)).data;
            return grant.parentId == parentId && grant.childId == childId
              && grant.cycleId == cycleId && grant.sessionId == sessionId
              && !exists(routineBindingPath(cycleId));
          }
          function assessmentEligible() {
            let parts = sessionId.split('~');
            return request.resource.data.questionnaireVersion == 'autisense_screening_10x4_v1'
              && request.resource.data.classifierVersion == 'questionnaire-ensemble-v1'
              && parts.size() == 4 && (
              (parts[1].matches('v_[0-9a-f]{64}') && parts[2] == '1'
                && parts[3] == 'v1' && verifiedDay15(parts[1]))
              || (parts[1].matches('routine-[1-9][0-9]*') && parts[2].matches('[0-9]+')
                && parts[3].matches('[-A-Za-z0-9_=]+') && legacyGrantMatches(parts[1])));
          }
          allow read: if ownsChild(parentId, childId);
          allow create: if ownsChild(parentId, childId)
            && (!isReassessment() || assessmentEligible())
            && validSession(parentId, childId, sessionId);
          allow update: if ownsChild(parentId, childId) && validSession(parentId, childId, sessionId)
            && request.resource.data.startedAt == resource.data.startedAt
            && (request.resource.data.classifierVersion == resource.data.classifierVersion
              || (resource.data.questionnaireVersion == 'development-v1'
                && !(request.resource.data.classifierVersion in ['questionnaire-ml-v1', 'questionnaire-ensemble-v1'])))
              && request.resource.data.questionnaireVersion == resource.data.questionnaireVersion
            && (isReassessment()
              ? (!resource.data.isComplete && assessmentEligible())
              : (!resource.data.isComplete || request.resource.data == resource.data));
          allow delete: if false;
          match /ml_results/{resultId} {
            allow read: if completedSession(parentId, childId, sessionId);
            allow create: if completedSession(parentId, childId, sessionId)
              && validMLResult(parentId, childId, sessionId, resultId);
            // A timed-out acknowledged write can be retried without changing history.
            allow update: if completedSession(parentId, childId, sessionId)
              && validMLResult(parentId, childId, sessionId, resultId)
              && request.resource.data == resource.data;
            allow delete: if false;
          }
        }
      }
    }
  }
}
```

## Deployment

Run from the existing autism_care_app directory:

```powershell
firebase deploy --only firestore:rules --project autism-care-app-a7c34
```

firebase.json points to firestore.rules and preserves the FlutterFire platform configuration. The explicit project ID avoids deployment to an unrelated CLI default. This command deploys rules only, not Auth, indexes, Functions or application data.

### Original deployment verification - September 9, 2026

- Published successfully to `autism-care-app-a7c34` after the 19 Firestore emulator security tests passed. The CLI compiled and released the rules to the default `cloud.firestore` release.
- Read the live release back through the Firebase Rules API and confirmed its rules content exactly matches `firestore.rules`.
- The Android emulator initially showed the signed-in parent `permission-denied` error. Tapping Retry after deployment successfully loaded Home with the existing account and the child-registration empty state.
- Force-stopped and relaunched the Android app: it restored the existing session and reached Home without an account error.
- `flutter analyze`: no issues. `flutter test`: all 44 tests passed.
- No Dart, Firebase Auth, or Firestore repository paths changed. No production test accounts, children, or screening sessions were created; the app's normal parent-profile initialization ran on Retry.

## Least privilege and limitations

- No global authenticated-user grant and no public grant. Unknown paths are denied.
- Parents cannot list the parents collection. A direct read of a missing own parent document is allowed so ensureParent can create it.
- Children and sessions can be listed only within the owning parent's path. Sessions additionally require a real child with matching ownership metadata.
- Create/update are supported. Delete stays denied because the current app has no deletion flow; this also prevents orphaning child/session collections.
- Payload schema, enums, IDs and immutable creation dates are enforced. Completed sessions allow identical retry writes but cannot be reopened or modified.
- Scores remain unvalidated development data supplied by the client. These rules do not clinically validate scores or validate every answer inside the list.
- Ownership checks are based on authenticated UID and document path, never email or a caller-supplied role.

## Rules tests

```powershell
npm ci --prefix tests/firestore
firebase emulators:exec --only firestore --project demo-autism-care-rules "npm --prefix tests/firestore test"
flutter analyze
flutter test
```

Rules tests use @firebase/rules-unit-testing and the real local Firestore rules evaluator, not a Dart fake. They refuse to run without the loopback emulator. The demo project ID prevents production fallback. Cases cover first-parent creation, own CRUD operations supported by the app, denied cross-parent access at every level, collection queries, forged IDs, orphan/mismatched children, schemas, completion retries and denied deletes/unknown paths. No production test accounts or child profiles are created by these tests.

Reference: https://firebase.google.com/docs/rules/unit-tests
++ b/firestore.rules
