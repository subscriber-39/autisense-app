import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import { before, after, beforeEach, test } from 'node:test';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, collection, getDoc, getDocs, setDoc, updateDoc, deleteDoc, runTransaction, writeBatch, serverTimestamp, Timestamp, setLogLevel } from 'firebase/firestore';

const projectId = 'demo-autism-care-rules';
const rules = readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8');
const host = process.env.FIRESTORE_EMULATOR_HOST;
if (host !== '127.0.0.1:8085') throw new Error('Tests require the isolated local Firestore emulator on 127.0.0.1:8085.');
setLogLevel('silent');
let env;
const date = Timestamp.fromDate(new Date('2026-09-01T12:00:00Z'));
const parent = (uid) => ({ uid, fullName: 'Test Parent', email: `${uid}@example.com`, phone: '', createdAt: date });
// Same field names, timestamp values and enum strings as the Dart serializers.
const child = (uid, id='child-a') => ({ id, parentId:uid, fullName:'Test Child', dateOfBirth:Timestamp.fromDate(new Date('2023-01-01T00:00:00Z')), ageYears:3, ageMonths:8, gender:'male', familyAsdHistory:'unknown', previousDiagnosis:'no', primaryLanguage:'urdu', medicalConditions:'', createdAt:date, updatedAt:date });
const session = (uid, childId='child-a', sessionId='session-a') => ({ sessionId, childId, parentId:uid, startedAt:date, completedAt:null, isComplete:false, currentQuestionIndex:0, answers:[], totalScore:null, provisionalSeverity:null, questionnaireVersion:'development-v1', classifierVersion:'development-v1' });
const parentPath = (uid) => `parents/${uid}`;
const childPath = (uid, id='child-a') => `${parentPath(uid)}/children/${id}`;
const sessionPath = (uid, childId='child-a', id='session-a') => `${childPath(uid,childId)}/screening_sessions/${id}`;
const currentVersion='autisense_screening_10x4_v1';
const domainHashes = {
 social:'251d05901e580d7f45c4c7a16458744fd57b002e67b57f9c5be06c4e2cd6e19f',
 speech:'734e585dcff3a29e9e3af747d4e1a9febb58df13e65e47b2ffb98dc7562ba321',
 cognitive:'fdaee3adbbedc9d1eae97f6c03263cdcf403dba75b960a4cdddeed243cb96124',
 motor:'63896af0f041f7c23885e50164c0a3cdc37eb7764a46cc6e3141103de4b8f312',
};
const mlSession = (uid='parent-a') => ({...session(uid), questionnaireVersion:currentVersion,
 classifierVersion:'questionnaire-ml-v1', isComplete:true, completedAt:date,
 currentQuestionIndex:39, answers:currentAnswers()});
const domainResult = (uid='parent-a') => ({id:'questionnaire',sessionId:'session-a',childId:'child-a',parentId:uid,
 createdAt:date,questionnaireVersion:currentVersion,resultMethod:'questionnaire_ml',
 domains:Object.fromEntries(Object.keys(domainHashes).map((domain,i)=>[domain,{
   riskScore:[9,7,7,5][i],predictedClass:['Severe','Moderate','Moderate','Mild'][i],
   modelArtifactHash:domainHashes[domain],inferenceStatus:'success'}]))});
const currentAnswers=()=>Array.from({length:40},(_,i)=>({questionNumber:i+1,domain:['social','speech','cognitive','motor'][Math.floor(i/10)],questionText:`Security fixture ${i+1}`,response:false,answeredAt:date}));
const ensembleHashes = {
 social:'edd770d3edde63899ed5111f00ea7dfa311da29e7aa272c815bc878aa04102d1',
 speech:'593118af7d9885c1dc9d3c552f278445428bdc6a8812e4078fddfcd0cc40f2c3',
 cognitive:'db997eb0b8bbc238d4559802ffd47123b6413caf8115d4daddb13f77c615cc40',
 motor:'d920461fd07c1d4ef17ecfb44f7e04478212ca2bad1cbf26e0f2de901902f7e7',
};
const ensembleSession=()=>({...mlSession(),classifierVersion:'questionnaire-ensemble-v1'});
const ensembleResult=()=>({...domainResult(),resultMethod:'questionnaire_ensemble',domains:Object.fromEntries(Object.entries(domainResult().domains).map(([k,v])=>[k,{...v,modelArtifactHash:ensembleHashes[k]}]))});
const db = (uid) => env.authenticatedContext(uid).firestore();
async function seed() {
  await env.withSecurityRulesDisabled(async (context) => {
    for (const uid of ['parent-a','parent-b']) {
      const store=context.firestore();
      await setDoc(doc(store,parentPath(uid)),parent(uid));
      await setDoc(doc(store,childPath(uid)),child(uid));
      await setDoc(doc(store,sessionPath(uid)),session(uid));
    }
  });
}
before(async()=>{ env=await initializeTestEnvironment({projectId, firestore:{host:'127.0.0.1',port:8085,rules}}); });
beforeEach(async()=>{await env.clearFirestore();});
after(async()=>{await env?.cleanup();});

const verifiedTimingKey = 'v_' + 'a'.repeat(64);
const legacyTimingKey = 'l_' + 'b'.repeat(64);
const timePath = (key=verifiedTimingKey, uid='parent-a', childId='child-a') =>
  `${childPath(uid,childId)}/routine_time/${key}`;
const anchorData = (firstDay=1) => ({
  anchoredAt: serverTimestamp(), offsetMinutes: 0, firstDay, zone: 'UTC',
});
const timingDay = (day) => ({day, finalizedAt: serverTimestamp(), civilOpening: date});
const verifiedCycle = 'routine-1';
const baselineId = 'routine-baseline';
const bindingPath = (cycle=verifiedCycle, p='parent-a', c='child-a') =>
  `${childPath(p,c)}/routine_bindings/${cycle}`;
const verifiedAnchor = (overrides={}) => ({...anchorData(),cycleId:verifiedCycle,baselineSessionId:baselineId,...overrides});
const bindTimer = (store, {key=verifiedTimingKey,p='parent-a',c='child-a',anchor=verifiedAnchor()}={}) =>
  writeBatch(store).set(doc(store,bindingPath(anchor.cycleId,p,c)),{timingKey:key})
    .set(doc(store,timePath(key,p,c)),anchor).commit();
const saveBaseline = (store, p='parent-a', c='child-a', overrides={}) =>
  setDoc(doc(store,sessionPath(p,c,baselineId)),{...mlSession(p),sessionId:baselineId,childId:c,...overrides});

test('A verified timer cannot be created without an owned screening and an immutable cycle binding',async()=>{
  await seed();
  const store=db('parent-a');
  await assertFails(setDoc(doc(store,timePath()),anchorData()));
  await assertFails(bindTimer(store));
  await assertSucceeds(saveBaseline(db('parent-b'),'parent-b'));
  await assertFails(bindTimer(store));
  await assertSucceeds(saveBaseline(store,'parent-a','child-a',{isComplete:false,completedAt:null}));
  await assertFails(bindTimer(store));
  await assertSucceeds(updateDoc(doc(store,sessionPath('parent-a','child-a',baselineId)),{
    isComplete:true,completedAt:date,
  }));
  await assertFails(setDoc(doc(store,timePath()),verifiedAnchor()));
  await assertFails(setDoc(doc(store,bindingPath()),{timingKey:verifiedTimingKey}));
  await assertSucceeds(bindTimer(store));
  const anotherKey=`v_${'3'.repeat(64)}`;
  await assertFails(bindTimer(store,{key:anotherKey}));
  await assertFails(updateDoc(doc(store,bindingPath()),{timingKey:anotherKey}));
  await assertFails(deleteDoc(doc(store,bindingPath())));
  await assertFails(getDoc(doc(db('parent-b'),bindingPath())));
});

test('Routine timing anchors require server time and are immutable, child-scoped, and minimal', async()=>{
  await seed();
  const store=db('parent-a'), ref=doc(store,timePath());
  await assertSucceeds(saveBaseline(store));
  await assertFails(bindTimer(env.unauthenticatedContext().firestore()));
  await assertFails(bindTimer(db('parent-b')));
  await assertFails(bindTimer(store,{c:'missing'}));
  await assertFails(bindTimer(store,{anchor:verifiedAnchor({anchoredAt:date})}));
  await assertFails(bindTimer(store,{anchor:verifiedAnchor({offsetMinutes:841})}));
  await assertFails(bindTimer(store,{anchor:verifiedAnchor({notes:'Must remain local'})}));
  await assertFails(bindTimer(store,{anchor:verifiedAnchor({firstDay:15})}));
  await assertSucceeds(bindTimer(store));
  await assertFails(getDoc(doc(db('parent-b'),timePath())));
  await assertSucceeds(getDoc(ref));
  await assertFails(updateDoc(ref,{offsetMinutes:60}));
  await assertFails(deleteDoc(ref));
});

test('Routine receipts reject device clock jumps, future civil dates, duplicates and child-path replay', async()=>{
  await seed();
  const store=db('parent-a'), path=timePath();
  await assertSucceeds(saveBaseline(store));
  await assertSucceeds(bindTimer(store));
  const first=doc(store,`${path}/days/1`);
  await assertFails(setDoc(first,{...timingDay(1),finalizedAt:date}));
  await assertFails(setDoc(first,{...timingDay(1),civilOpening:Timestamp.fromMillis(Date.now()+86400000)}));
  await assertFails(setDoc(first,{...timingDay(1),response:'Participated'}));
  await assertSucceeds(setDoc(first,timingDay(1)));
  await assertFails(setDoc(first,timingDay(1)));
  await assertFails(deleteDoc(first));
  await env.withSecurityRulesDisabled(async ctx=>{
    await setDoc(doc(ctx.firestore(),childPath('parent-a','sibling')),child('parent-a','sibling'));
    await setDoc(doc(ctx.firestore(),`${path}/days/14`),{...timingDay(14),finalizedAt:date});
  });
  await assertFails(setDoc(doc(store,`${path}/days/15`),timingDay(15)));
  await assertFails(getDoc(doc(db('parent-b'),`${path}/days/1`)));
  await assertFails(setDoc(doc(store,`${timePath(verifiedTimingKey,'parent-a','sibling')}/days/1`),timingDay(1)));
});

test('Overdue verified days can finish without consecutive attendance, and only verified Day 15 opens protected screening', async()=>{
  await seed();
  const store=db('parent-a'), path=timePath();
  const id=`postcycle~${verifiedTimingKey}~1~v1`;
  const ref=doc(store,sessionPath('parent-a','child-a',id));
  const draft={...session('parent-a','child-a',id),questionnaireVersion:currentVersion,classifierVersion:'questionnaire-ensemble-v1'};
  await assertFails(setDoc(ref,draft));
  await assertSucceeds(saveBaseline(store));
  await env.withSecurityRulesDisabled(async ctx=>{
    await setDoc(doc(ctx.firestore(),path),verifiedAnchor({anchoredAt:Timestamp.fromMillis(Date.now()-20*86400000)}));
  });
  await assertFails(setDoc(doc(store,`${path}/days/15`),timingDay(15)));
  for(let day=1; day<=15; day++) await assertSucceeds(setDoc(doc(store,`${path}/days/${day}`),timingDay(day)));
  await assertFails(setDoc(doc(store,sessionPath('parent-a','child-a',id+'duplicate')),{...draft,sessionId:id+'duplicate'}));
  await assertFails(setDoc(ref,draft));
  await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),bindingPath()),{timingKey:verifiedTimingKey}));
  await assertFails(setDoc(ref,{...draft,classifierVersion:'unscored-v1'}));
  await assertSucceeds(setDoc(ref,draft));
  await assertSucceeds(updateDoc(ref,completion));
  await assertFails(updateDoc(ref,completion));
  assert.equal((await getDoc(doc(store,sessionPath('parent-a')))).exists(),true);
});

test('Legacy anchor can start at next unfinished day without backfilling old timestamps', async()=>{
  await seed();
  const store=db('parent-a'), path=timePath(legacyTimingKey);
  await assertSucceeds(setDoc(doc(store,path),anchorData(8)));
  await assertFails(setDoc(doc(store,`${path}/days/7`),timingDay(7)));
  await assertSucceeds(setDoc(doc(store,`${path}/days/8`),timingDay(8)));
  await assertFails(updateDoc(doc(store,path),{firstDay:15}));
});

test('Production gate: a fresh legacy-shaped reassessment cannot bypass verified Day 15', async()=>{
  await seed();
  const store=db('parent-a');
  // No old routine, assessment, timing anchor, day receipt, or legacy grant
  // exists for this isolated child. The ID shape alone is client-controlled.
  const id='postcycle~routine-1~1795867200000000~c2Vzc2lvbi1h';
  const draft={...session('parent-a','child-a',id),
    questionnaireVersion:currentVersion, classifierVersion:'questionnaire-ensemble-v1'};
  await assertFails(setDoc(doc(store,sessionPath('parent-a','child-a',id)),draft));
});

const legacyAssessmentId='postcycle~routine-1~1795867200000000~c2Vzc2lvbi1h';
const legacyGrantPath=(parentId='parent-a', childId='child-a')=>
  `${childPath(parentId,childId)}/legacy_assessment_grants/routine-1`;
const legacyGrant={parentId:'parent-a',childId:'child-a',cycleId:'routine-1',sessionId:legacyAssessmentId};
const assessmentDraft=(id=legacyAssessmentId)=>({...session('parent-a','child-a',id),
  questionnaireVersion:currentVersion,classifierVersion:'questionnaire-ensemble-v1'});
const completion={answers:currentAnswers(),isComplete:true,currentQuestionIndex:39,completedAt:date};

test('Ordinary screenings cannot claim reassessment fields or switch to a reserved session ID',async()=>{
  await seed();
  const store=db('parent-a'),draft=assessmentDraft('ordinary-screening');
  const ref=doc(store,sessionPath('parent-a','child-a',draft.sessionId));
  await assertFails(setDoc(ref,{...draft,assessmentType:'postcycle'}));
  await assertSucceeds(setDoc(ref,draft));
  await assertFails(setDoc(ref,{cycleId:verifiedCycle},{merge:true}));
  await assertFails(updateDoc(ref,{sessionId:legacyAssessmentId}));
  await assertFails(writeBatch(store).set(ref,{assessmentType:'postcycle'},{merge:true}).commit());
  await assertSucceeds(updateDoc(ref,completion));
});

test('Every reserved reassessment prefix is protected, including malformed IDs with line breaks',async()=>{
  await seed();
  const store=db('parent-a');
  for(const id of ['postcycle~', 'postcycle~\n', legacyAssessmentId+'\n', legacyAssessmentId+'\r\n']) {
    const ref=doc(store,sessionPath('parent-a','child-a',id));
    await assertFails(setDoc(ref,assessmentDraft(id)));
    await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),ref.path),assessmentDraft(id)));
    await assertFails(updateDoc(ref,completion));
  }
});

test('Clients cannot create, edit, delete, or batch an eligibility grant',async()=>{
  await seed();
  const store=db('parent-a'),grant=doc(store,legacyGrantPath());
  const ref=doc(store,sessionPath('parent-a','child-a',legacyAssessmentId));
  await assertFails(setDoc(grant,legacyGrant));
  await assertFails(writeBatch(store).set(grant,legacyGrant).set(ref,assessmentDraft()).commit());
  await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),grant.path),legacyGrant));
  await assertSucceeds(getDoc(grant));
  await assertFails(getDoc(doc(db('parent-b'),grant.path)));
  await assertFails(getDocs(collection(store,`${childPath('parent-a')}/legacy_assessment_grants`)));
  await assertFails(updateDoc(grant,{sessionId:'forged'}));
  await assertFails(setDoc(grant,{cycleId:'routine-2'},{merge:true}));
  await assertFails(deleteDoc(grant));
});

test('A legacy grant must match every scope field and the exact session',async()=>{
  await seed();
  const store=db('parent-a'),ref=doc(store,sessionPath('parent-a','child-a',legacyAssessmentId));
  for (const mismatch of [{parentId:'parent-b'},{childId:'sibling'},{cycleId:'routine-2'},
    {sessionId:legacyAssessmentId+'x'}]) {
    await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),legacyGrantPath()),{...legacyGrant,...mismatch}));
    await assertFails(setDoc(ref,assessmentDraft()));
  }
  await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),legacyGrantPath()),legacyGrant));
  await assertSucceeds(setDoc(ref,assessmentDraft()));
  await assertSucceeds(setDoc(ref,{answers:currentAnswers().slice(0,39),currentQuestionIndex:39},{merge:true}));
  await assertFails(updateDoc(ref,{...completion,answers:currentAnswers().slice(0,39)}));
  await assertSucceeds(updateDoc(ref,completion));
  await assertFails(setDoc(ref,{...assessmentDraft(),...completion}));
  await assertFails(writeBatch(store).update(ref,{completedAt:Timestamp.fromMillis(date.toMillis()+1)}).commit());
  const alternative=legacyAssessmentId.replace('1795867200000000','1795867200000001');
  await assertFails(setDoc(doc(store,sessionPath('parent-a','child-a',alternative)),assessmentDraft(alternative)));
});

test('Existing unverified drafts and completed history stay readable; unverified writes stay denied',async()=>{
  await seed();
  const store=db('parent-a'),ref=doc(store,sessionPath('parent-a','child-a',legacyAssessmentId));
  const completedId=legacyAssessmentId.replace('routine-1','routine-2');
  const completed=doc(store,sessionPath('parent-a','child-a',completedId));
  await env.withSecurityRulesDisabled(async ctx=>{
    await setDoc(doc(ctx.firestore(),ref.path),assessmentDraft());
    await setDoc(doc(ctx.firestore(),completed.path),{...assessmentDraft(completedId),...completion});
  });
  assert.equal((await assertSucceeds(getDoc(ref))).data().isComplete,false);
  assert.equal((await assertSucceeds(getDoc(completed))).data().isComplete,true);
  await assertFails(getDoc(doc(db('parent-b'),completed.path)));
  await assertFails(setDoc(ref,{currentQuestionIndex:1},{merge:true}));
  await assertFails(updateDoc(ref,completion));
  await assertFails(writeBatch(store).update(ref,completion).commit());
  await assertFails(updateDoc(completed,completion));
});

test('Day 15 eligibility cannot be borrowed from another parent, child, or cycle',async()=>{
  await seed();
  const store=db('parent-a');
  const id=`postcycle~${verifiedTimingKey}~1~v1`;
  await env.withSecurityRulesDisabled(async ctx=>{
    const admin=ctx.firestore();
    for(const p of [timePath(verifiedTimingKey,'parent-b'),timePath(verifiedTimingKey,'parent-a','sibling'),
      timePath(`v_${'b'.repeat(64)}`),timePath(legacyTimingKey)]) {
      await setDoc(doc(admin,`${p}/days/15`),{...timingDay(15),finalizedAt:date});
    }
  });
  await assertFails(setDoc(doc(store,sessionPath('parent-a','child-a',id)),assessmentDraft(id)));
  const legacyTimingId=`postcycle~${legacyTimingKey}~1~v1`;
  await assertFails(setDoc(doc(store,sessionPath('parent-a','child-a',legacyTimingId)),assessmentDraft(legacyTimingId)));
  await assertFails(setDoc(doc(store,sessionPath('parent-a','child-a','postcycle~bogus')),assessmentDraft('postcycle~bogus')));
});

test('Spark archive and restore preserve child, history, sibling and parent',async()=>{
 await seed();const store=db('parent-a'),ref=doc(store,childPath('parent-a'));
 await setDoc(doc(store,childPath('parent-a','sibling')),child('parent-a','sibling'));
 for(const archived of [true,false,true]){
  await assertSucceeds(runTransaction(store,async tx=>{await tx.get(ref);tx.update(ref,{archived});}));
  assert.equal((await getDoc(ref)).data().archived,archived);
  assert.equal((await getDoc(doc(store,sessionPath('parent-a')))).exists(),true);
  assert.equal((await getDoc(doc(store,childPath('parent-a','sibling')))).exists(),true);
  assert.equal((await getDoc(doc(store,parentPath('parent-a')))).exists(),true);
 }
});
test('Archive ownership: foreign and unauthenticated archive/restore denied',async()=>{
 await seed();
 for(const store of [db('parent-b'),env.unauthenticatedContext().firestore()]){
  await assertFails(updateDoc(doc(store,childPath('parent-a')),{archived:true}));
  await assertFails(updateDoc(doc(store,childPath('parent-a')),{archived:false}));
 }
});
test('Archive flag is boolean; no ownership mutation or arbitrary fields',async()=>{
 await seed();const ref=doc(db('parent-a'),childPath('parent-a'));
 for(const fields of [{archived:'yes'},{archived:null},{archived:true,parentId:'parent-b'},{archived:true,extra:1}])
  await assertFails(updateDoc(ref,fields));
});
test('Stale full profile replacement cannot silently unarchive; normal merged edit preserves archive',async()=>{
 await seed();const ref=doc(db('parent-a'),childPath('parent-a'));
 await assertSucceeds(updateDoc(ref,{archived:true}));
 await assertFails(setDoc(ref,child('parent-a')));
 await assertFails(updateDoc(ref,{archived:false,fullName:'Stale overwrite'}));
 await assertSucceeds(setDoc(ref,{fullName:'Owner edit'},{merge:true}));
 assert.equal((await getDoc(ref)).data().archived,true);
 await assertSucceeds(updateDoc(ref,{archived:false}));
});
test('Archive never grants permanent child or historical record deletion',async()=>{
 await seed();const store=db('parent-a');
 await assertSucceeds(updateDoc(doc(store,childPath('parent-a')),{archived:true}));
 await assertFails(deleteDoc(doc(store,childPath('parent-a'))));
 await assertFails(deleteDoc(doc(store,sessionPath('parent-a'))));
 await assertFails(setDoc(doc(store,`${childPath('parent-a')}/unknown_future_records/x`),{value:1}));
});

test('Documented rules exactly match the deployable source',()=>{
 const markdown=readFileSync(new URL('../../FIRESTORE_RULES.md',import.meta.url),'utf8');
 const block=markdown.match(/```javascript\r?\n([\s\S]*?)\r?\n```/)[1];
 assert.equal(block.replaceAll('\r','').trim(),rules.replaceAll('\r','').trim());
});
test('First signed-in parent can read missing document, transactionally create it, and update own metadata',async()=>{
 const ref=doc(db('parent-a'),parentPath('parent-a'));
 assert.equal((await assertSucceeds(getDoc(ref))).exists(),false);
 await assertSucceeds(runTransaction(ref.firestore,async tx=>{const existing=await tx.get(ref);if(!existing.exists())tx.set(ref,{...parent('parent-a'),createdAt:serverTimestamp()});}));
 await assertSucceeds(updateDoc(ref,{fullName:'Updated Parent',phone:'123'}));
 assert.equal((await assertSucceeds(getDoc(ref))).data().fullName,'Updated Parent');
});
test('Parent cannot read, create, update or delete another parent document',async()=>{
 await seed();const store=db('parent-b');
 await assertFails(getDoc(doc(store,parentPath('parent-a'))));
 await assertFails(setDoc(doc(store,parentPath('parent-c')),parent('parent-c')));
 await assertFails(updateDoc(doc(store,parentPath('parent-a')),{fullName:'Changed'}));
 await assertFails(deleteDoc(doc(store,parentPath('parent-a'))));
});
test('Parent document listing and unrelated collections are denied',async()=>{
 await seed();const store=db('parent-a');
 await assertFails(getDocs(collection(store,'parents')));
 await assertFails(setDoc(doc(store,'unrelated/document'),{value:1}));
 await assertFails(getDoc(doc(store,'unrelated/document')));
});
test('Parent UID cannot be forged inside own document and createdAt is immutable',async()=>{
 await seed();const ref=doc(db('parent-a'),parentPath('parent-a'));
 await assertFails(setDoc(ref,parent('parent-b')));
 await assertFails(updateDoc(ref,{createdAt:Timestamp.now()}));
});
test('Unauthenticated clients cannot access any parent, child or screening path',async()=>{
 await seed();const store=env.unauthenticatedContext().firestore();
 for(const [path,value] of [[parentPath('parent-a'),parent('parent-a')],[childPath('parent-a'),child('parent-a')],[sessionPath('parent-a'),session('parent-a')]]){
  await assertFails(getDoc(doc(store,path)));await assertFails(setDoc(doc(store,path),value));
 }
});
test('Owner can create, read, list and update children under their own parent',async()=>{
 await seed();const store=db('parent-a'),ref=doc(store,childPath('parent-a','child-new'));
 await assertSucceeds(setDoc(ref,child('parent-a','child-new')));
 await assertSucceeds(getDoc(ref));await assertSucceeds(getDocs(collection(store,'parents/parent-a/children')));
 await assertSucceeds(updateDoc(ref,{medicalConditions:'Test note',updatedAt:Timestamp.now()}));
});
test('Child reads, collection listeners/queries and writes cannot cross parent ownership',async()=>{
 await seed();const store=db('parent-b');
 await assertFails(getDoc(doc(store,childPath('parent-a'))));
 await assertFails(getDocs(collection(store,'parents/parent-a/children')));
 await assertFails(setDoc(doc(store,childPath('parent-a','new')),child('parent-a','new')));
 await assertFails(updateDoc(doc(store,childPath('parent-a')),{medicalConditions:'Changed'}));
});
test('A child document must match both its parent ID and document ID',async()=>{
 await seed();const ref=doc(db('parent-a'),childPath('parent-a','new'));
 await assertFails(setDoc(ref,child('parent-b','new')));
 await assertFails(setDoc(ref,child('parent-a','different')));
});
test('Child creation requires an existing parent',async()=>{
 await assertFails(setDoc(doc(db('parent-a'),childPath('parent-a')),child('parent-a')));
});
test('Child schema enforces enums, medical note length and immutable creation time',async()=>{
 await seed();const ref=doc(db('parent-a'),childPath('parent-a'));
 await assertFails(updateDoc(ref,{gender:'invalid'}));
 await assertFails(updateDoc(ref,{medicalConditions:'x'.repeat(301)}));
 await assertFails(updateDoc(ref,{createdAt:Timestamp.now()}));
});
test('Owner can create, read, list and autosave a session under their own child',async()=>{
 await seed();const store=db('parent-a'),ref=doc(store,sessionPath('parent-a','child-a','new'));
 const draft=session('parent-a','child-a','new');
 await assertSucceeds(setDoc(ref,draft));await assertSucceeds(getDoc(ref));
 await assertSucceeds(getDocs(collection(store,'parents/parent-a/children/child-a/screening_sessions')));
 draft.answers=[{questionNumber:1,domain:'social',questionText:'Development question',response:true,answeredAt:date}];draft.currentQuestionIndex=1;
 await assertSucceeds(setDoc(ref,draft));draft.currentQuestionIndex=0;await assertSucceeds(setDoc(ref,draft));
});
test('Screening reads, collection queries, creates and updates cannot cross parents',async()=>{
 await seed();const store=db('parent-b');
 await assertFails(getDoc(doc(store,sessionPath('parent-a'))));
 await assertFails(getDocs(collection(store,'parents/parent-a/children/child-a/screening_sessions')));
 await assertFails(setDoc(doc(store,sessionPath('parent-a','child-a','new')),session('parent-a','child-a','new')));
 await assertFails(updateDoc(doc(store,sessionPath('parent-a')),{currentQuestionIndex:1}));
});
test('Session fields must match its parent, child and document IDs',async()=>{
 await seed();const ref=doc(db('parent-a'),sessionPath('parent-a','child-a','new'));
 for(const mismatch of [{parentId:'parent-b'},{childId:'child-b'},{sessionId:'different'}])await assertFails(setDoc(ref,{...session('parent-a','child-a','new'),...mismatch}));
});
test('A session cannot be created for a child that exists only under another parent',async()=>{
 await seed();
 await env.withSecurityRulesDisabled(async ctx=>{
  await setDoc(doc(ctx.firestore(),childPath('parent-b','other-child')),child('parent-b','other-child'));
 });
 await assertFails(setDoc(doc(db('parent-a'),sessionPath('parent-a','other-child')),session('parent-a','other-child')));
});
test('Orphaned or ownership-mismatched child records cannot authorize sessions',async()=>{
 await seed();await env.withSecurityRulesDisabled(async ctx=>{
  await setDoc(doc(ctx.firestore(),childPath('parent-a','bad')),child('parent-b','bad'));
  await setDoc(doc(ctx.firestore(),sessionPath('parent-a','missing')),session('parent-a','missing'));
 });
 const store=db('parent-a');
 await assertFails(setDoc(doc(store,sessionPath('parent-a','bad')),session('parent-a','bad')));
 await assertFails(getDoc(doc(store,sessionPath('parent-a','missing'))));
 await assertFails(updateDoc(doc(store,sessionPath('parent-a','missing')),{currentQuestionIndex:1}));
});
test('Completion and identical retries are allowed, but results cannot be reopened or changed',async()=>{
 await seed();const ref=doc(db('parent-a'),sessionPath('parent-a'));
 const complete={...session('parent-a'),isComplete:true,currentQuestionIndex:39,completedAt:date,totalScore:0,provisionalSeverity:'No ASD Indicators',answers:Array.from({length:40},(_,i)=>({questionNumber:i+1,domain:['social','speech','cognitive','motor'][Math.floor(i/10)],questionText:`Development question ${i+1}`,response:false,answeredAt:date}))};
 await assertSucceeds(setDoc(ref,complete));await assertSucceeds(setDoc(ref,complete));
 await assertFails(setDoc(ref,session('parent-a')));await assertFails(updateDoc(ref,{totalScore:40,provisionalSeverity:'Severe'}));
});
test('Invalid score, premature completion and out-of-range progress are rejected',async()=>{
 await seed();const ref=doc(db('parent-a'),sessionPath('parent-a'));
 await assertFails(updateDoc(ref,{currentQuestionIndex:40}));
 await assertFails(updateDoc(ref,{isComplete:true,completedAt:date,totalScore:41,provisionalSeverity:'Severe'}));
 await assertFails(updateDoc(ref,{startedAt:Timestamp.now()}));
});
test('Deletion and arbitrary deeper subcollections remain denied for owners',async()=>{
 await seed();const store=db('parent-a');
 for(const path of [parentPath('parent-a'),childPath('parent-a'),sessionPath('parent-a')])await assertFails(deleteDoc(doc(store,path)));
 await assertFails(setDoc(doc(store,'parents/parent-a/private/data'),{value:1}));
 await assertFails(setDoc(doc(store,`${sessionPath('parent-a')}/private/data`),{value:1}));
});

const mlPath=(uid)=>`${sessionPath(uid)}/ml_results/questionnaire`;
const mlResult=(uid)=>({id:'questionnaire',parentId:uid,childId:'child-a',sessionId:'session-a',
 modelName:'Synthetic emulator fixture',modelVersion:'test-v1',predictedSeverity:'Mild',confidenceScore:0.7,
 isDevelopmentResult:false,createdAt:date,questionnaireVersion:'development-v1',metadataVersion:'test-v1',
 confidenceInterpretation:'model-probability-not-calibrated',developmentScore:null});
const completeUnscored=(uid)=>({...session(uid),isComplete:true,currentQuestionIndex:39,completedAt:date,
 classifierVersion:'unscored-v1',answers:Array.from({length:40},(_,i)=>({questionNumber:i+1,response:false}))});
async function seedComplete(){
 await seed();
 for(const uid of ['parent-a','parent-b']) await assertSucceeds(setDoc(doc(db(uid),sessionPath(uid)),completeUnscored(uid)));
}
test('Completion without scoring is allowed but cannot carry a fabricated severity',async()=>{
 await seed();const ref=doc(db('parent-a'),sessionPath('parent-a'));
 await assertFails(setDoc(ref,{...completeUnscored('parent-a'),totalScore:0,provisionalSeverity:'No ASD Indicators'}));
 await assertSucceeds(setDoc(ref,completeUnscored('parent-a')));
 await assertFails(updateDoc(ref,{isComplete:false}));
});
test('Owner can create, read, list and identically retry own nested ML result',async()=>{
 await seedComplete();const store=db('parent-a'),ref=doc(store,mlPath('parent-a'));
 await assertSucceeds(setDoc(ref,mlResult('parent-a')));
 await assertSucceeds(getDoc(ref));
 await assertSucceeds(getDocs(collection(store,`${sessionPath('parent-a')}/ml_results`)));
 await assertSucceeds(setDoc(ref,mlResult('parent-a')));
});
test('Cross-parent ML reads, queries, creates, updates and deletes are denied',async()=>{
 await seedComplete();await assertSucceeds(setDoc(doc(db('parent-a'),mlPath('parent-a')),mlResult('parent-a')));
 const store=db('parent-b'),ref=doc(store,mlPath('parent-a'));
 await assertFails(getDoc(ref));await assertFails(getDocs(collection(store,`${sessionPath('parent-a')}/ml_results`)));
 await assertFails(setDoc(ref,mlResult('parent-a')));await assertFails(updateDoc(ref,{confidenceScore:0.8}));
 await assertFails(deleteDoc(ref));
});
test('ML results require a completed matching session and existing owned child',async()=>{
 await seed();const store=db('parent-a');
 await assertFails(setDoc(doc(store,mlPath('parent-a')),mlResult('parent-a')));
 await assertFails(setDoc(doc(store,`${sessionPath('parent-a','missing')}/ml_results/questionnaire`),{...mlResult('parent-a'),childId:'missing'}));
 await assertFails(setDoc(doc(store,`${sessionPath('parent-a','child-a','missing')}/ml_results/questionnaire`),{...mlResult('parent-a'),sessionId:'missing'}));
});
test('ML payload cannot forge ownership, version, confidence, or store photo data',async()=>{
 await seedComplete();const ref=doc(db('parent-a'),mlPath('parent-a'));
 for(const change of [{id:'different'},{parentId:'parent-b'},{childId:'different'},{sessionId:'different'},
  {questionnaireVersion:'other'},{confidenceScore:1.1},{confidenceScore:-0.1},{confidenceScore:null},
  {photo:'bytes'},{imageBytes:[1,2,3]},{modelVersion:''},{isDevelopmentResult:'false'}]) {
  await assertFails(setDoc(ref,{...mlResult('parent-a'),...change}));
 }
});
test('Explicit development result has no claimed model confidence; saved results are immutable',async()=>{
 await seedComplete();const ref=doc(db('parent-a'),mlPath('parent-a'));
 const result={...mlResult('parent-a'),isDevelopmentResult:true,modelVersion:'development-v1',
  confidenceScore:null,confidenceInterpretation:'not-provided',developmentScore:8};
 await assertFails(setDoc(ref,{...result,confidenceScore:0.9}));
 await assertSucceeds(setDoc(ref,result));await assertSucceeds(setDoc(ref,result));
 await assertFails(updateDoc(ref,{developmentScore:9}));await assertFails(deleteDoc(ref));
});
test('Unauthenticated ML access and all facial/combined result writes remain denied',async()=>{
 await seedComplete();const guest=env.unauthenticatedContext().firestore();
 await assertFails(getDoc(doc(guest,mlPath('parent-a'))));await assertFails(setDoc(doc(guest,mlPath('parent-a')),mlResult('parent-a')));
 for(const uid of ['parent-a','parent-b']) for(const name of ['dl_results','combined_results']) {
  const ref=doc(db(uid),`${sessionPath('parent-a')}/${name}/result`);
  await assertFails(getDoc(ref));await assertFails(setDoc(ref,{parentId:'parent-a',confidenceScore:0.9}));
 }
});

const cyclePath=(uid,id='cycle-1')=>`parents/${uid}/children/child-a/exercise_cycles/${id}`;
const todayUtc=()=>{const n=new Date();return new Date(Date.UTC(n.getUTCFullYear(),n.getUTCMonth(),n.getUTCDate()));};
const cycleData=(uid)=>{
 const start=todayUtc();
 const items=Array.from({length:4},(_,i)=>({id:`exercise-${i+1}`,title:'Development card',domain:'Social',description:'Placeholder',minutes:5,videoUrl:null,development:true}));
 return {cycleId:'cycle-1',cycleNumber:1,parentId:uid,childId:'child-a',phaseLevel:1,
  startDate:start.toISOString().slice(0,10),endDate:new Date(+start+14*86400000).toISOString().slice(0,10),zoneId:'UTC',
  createdAt:serverTimestamp(),previousCycleId:null,contentVersion:'development-v1',schedule:Object.fromEntries(Array.from({length:15},(_,i)=>[`${i+1}`,items])),
  exerciseIds:Object.fromEntries(Array.from({length:15},(_,i)=>[`${i+1}`,items.map(e=>e.id)])),unlockAt:Array.from({length:16},(_,i)=>Timestamp.fromMillis(+start+i*86400000))};
};
async function createCycle(){await seed();await assertSucceeds(setDoc(doc(db('parent-a'),cyclePath('parent-a')),cycleData('parent-a')));}
const assessmentData=(id)=>({cycleId:id,version:'development-v1',answers:Array(10).fill(1),createdAt:serverTimestamp()});
test('Owner can create and query own immutable cycle plan; another parent cannot',async()=>{
 await createCycle();const owner=db('parent-a'),other=db('parent-b');
 await assertSucceeds(getDoc(doc(owner,cyclePath('parent-a'))));
 await assertSucceeds(getDocs(collection(owner,'parents/parent-a/children/child-a/exercise_cycles')));
 await assertFails(getDoc(doc(other,cyclePath('parent-a'))));
 await assertFails(setDoc(doc(other,cyclePath('parent-a')),cycleData('parent-a')));
 await assertFails(updateDoc(doc(owner,cyclePath('parent-a')),{phaseLevel:2}));
 await assertFails(deleteDoc(doc(owner,cyclePath('parent-a'))));
});
test('Cycle validates ownership, schedule cardinality, future unlock times and previous-cycle prerequisites',async()=>{
 await seed();const ref=doc(db('parent-a'),cyclePath('parent-a'));
 for(const change of [{parentId:'parent-b'},{childId:'other'},{cycleNumber:2},{schedule:[]},{phaseLevel:2},
   {unlockAt:Array(16).fill(Timestamp.fromDate(todayUtc()))},{photo:[1,2,3]}])await assertFails(setDoc(ref,{...cycleData('parent-a'),...change}));
});
test('Day one completion is owned, append-only, duplicate safe, and unlocks day two only when complete',async()=>{
 await createCycle();const store=db('parent-a'),first=doc(store,`${cyclePath('parent-a')}/days/1`),second=doc(store,`${cyclePath('parent-a')}/days/2`);
 await assertFails(setDoc(second,{dayNumber:2,completions:{'exercise-1':serverTimestamp()}}));
 let completions={};for(let i=1;i<=4;i++){
  completions={...completions,[`exercise-${i}`]:Timestamp.now()};
  await assertSucceeds(setDoc(first,{dayNumber:1,completions}));
 }
 await assertSucceeds(setDoc(first,{dayNumber:1,completions}));
 await assertFails(setDoc(first,{dayNumber:1,completions:{'exercise-1':Timestamp.now()}}));
 await assertSucceeds(setDoc(second,{dayNumber:2,completions:{'exercise-1':serverTimestamp()}}));
 await assertFails(setDoc(doc(db('parent-b'),`${cyclePath('parent-a')}/days/2`),{dayNumber:2,completions:{'exercise-1':serverTimestamp()}}));
 await assertFails(getDoc(doc(db('parent-b'),`${cyclePath('parent-a')}/days/1`)));
});
test('Completion rejects arbitrary exercise IDs, multiple additions, timestamps and out-of-range days',async()=>{
 await createCycle();const store=db('parent-a'),ref=doc(store,`${cyclePath('parent-a')}/days/1`);
 for(const completions of [{unknown:Timestamp.now()},{'exercise-1':'bad'},{'exercise-1':Timestamp.now(),'exercise-2':Timestamp.now()}])
   await assertFails(setDoc(ref,{dayNumber:1,completions}));
 await assertFails(setDoc(doc(store,`${cyclePath('parent-a')}/days/16`),{dayNumber:16,completions:{'exercise-1':serverTimestamp()}}));
});
test('Calendar day unlock does not require previous-day completion',async()=>{
 await createCycle();await env.withSecurityRulesDisabled(async ctx=>{
  const data=cycleData('parent-a');data.unlockAt=data.unlockAt.map(v=>Timestamp.fromMillis(v.toMillis()-86400000));
  await setDoc(doc(ctx.firestore(),cyclePath('parent-a')),data);
 });
 await assertSucceeds(setDoc(doc(db('parent-a'),`${cyclePath('parent-a')}/days/2`),{dayNumber:2,completions:{'exercise-1':serverTimestamp()}}));
});
test('Baseline precedes activity; post-cycle reflection stays locked until day 16 or day 15 completion',async()=>{
 await createCycle();const store=db('parent-a'),base='parents/parent-a/children/child-a/assessments';
 await assertSucceeds(setDoc(doc(store,`${base}/baseline`),assessmentData('baseline')));
 await assertFails(setDoc(doc(store,`${base}/cycle-1`),assessmentData('cycle-1')));
 await env.withSecurityRulesDisabled(async ctx=>{
  await setDoc(doc(ctx.firestore(),`${cyclePath('parent-a')}/days/15`),{dayNumber:15,completions:Object.fromEntries([1,2,3,4].map(i=>[`exercise-${i}`,Timestamp.now()]))});
 });
 await assertSucceeds(setDoc(doc(store,`${base}/cycle-1`),assessmentData('cycle-1')));
 await assertFails(updateDoc(doc(store,`${base}/cycle-1`),{answers:Array(10).fill(3)}));
 await assertFails(deleteDoc(doc(store,`${base}/cycle-1`)));
 await assertFails(getDoc(doc(db('parent-b'),`${base}/cycle-1`)));
});
test('Assessment rejects invalid scales, unknown fields and cross-parent creation',async()=>{
 await createCycle();const path='parents/parent-a/children/child-a/assessments/baseline';
 for(const change of [{answers:Array(10).fill(4)},{answers:[1]},{version:'unknown'},{score:30}])
   await assertFails(setDoc(doc(db('parent-a'),path),{...assessmentData('baseline'),...change}));
 await assertFails(setDoc(doc(db('parent-b'),path),assessmentData('baseline')));
});
test('Notification preferences are bounded, owner-scoped and never global',async()=>{
 await seed();const path='parents/parent-a/children/child-a/notification_preferences/current',ref=doc(db('parent-a'),path);
 const prefs={daily:true,assessment:false,milestone:false,insufficient:false,hour:19,minute:0};
 await assertSucceeds(setDoc(ref,prefs));await assertSucceeds(updateDoc(ref,{daily:false}));
 await assertFails(updateDoc(ref,{hour:24}));await assertFails(updateDoc(ref,{minute:60}));
 await assertFails(getDoc(doc(db('parent-b'),path)));await assertFails(setDoc(doc(db('parent-b'),path),prefs));
 await assertFails(setDoc(doc(env.unauthenticatedContext().firestore(),path),prefs));
});
test('Content publishing and fabricated milestone writes are denied to clients',async()=>{
 await seed();const store=db('parent-a');
 await assertFails(setDoc(doc(store,'parents/parent-a/children/child-a/exercise_content/phase-1'),{approved:true}));
 await assertFails(setDoc(doc(store,'parents/parent-a/children/child-a/milestones/30-day-streak'),{achieved:true}));
});
test('Reviewed assessment version requires a matching administrator-owned child catalog',async()=>{
 await createCycle();
 const catalog='parents/parent-a/children/child-a/exercise_content/assessment';
 const assessment='parents/parent-a/children/child-a/assessments/baseline';
 const value={...assessmentData('baseline'),version:'reviewed-test-v1'};
 await assertFails(setDoc(doc(db('parent-a'),assessment),value));
 await assertFails(setDoc(doc(db('parent-a'),catalog),{approved:true,version:value.version}));
 await env.withSecurityRulesDisabled(async ctx=>setDoc(doc(ctx.firestore(),catalog),{approved:true,version:value.version}));
 await assertFails(setDoc(doc(db('parent-b'),assessment),value));
 await assertFails(setDoc(doc(db('parent-a'),assessment),{...value,version:'other-version'}));
 await assertSucceeds(setDoc(doc(db('parent-a'),assessment),value));
});

test('Current 40-question session autosaves, completes once, and preserves ownership',async()=>{
 await seed();const ref=doc(db('parent-a'),sessionPath('parent-a','child-a','current'));
 const draft={...session('parent-a','child-a','current'),questionnaireVersion:currentVersion,classifierVersion:'unscored-v1'};
 await assertSucceeds(setDoc(ref,draft));
 await assertSucceeds(updateDoc(ref,{answers:currentAnswers().slice(0,1),currentQuestionIndex:1}));
 const completed={...draft,answers:currentAnswers(),isComplete:true,currentQuestionIndex:39,completedAt:date};
 await assertSucceeds(setDoc(ref,completed));await assertSucceeds(setDoc(ref,completed));
 await assertFails(updateDoc(ref,{answers:currentAnswers().map(a=>({...a,response:true}))}));
 await assertFails(getDoc(doc(db('parent-b'),ref.path)));
 await assertFails(setDoc(doc(db('parent-b'),ref.path),completed));
});

test('Current questionnaire rejects missing/duplicate/reordered answers and obsolete scoring',async()=>{
 await seed();const ref=doc(db('parent-a'),sessionPath('parent-a','child-a','current'));
 const complete={...session('parent-a','child-a','current'),questionnaireVersion:currentVersion,classifierVersion:'unscored-v1',answers:currentAnswers(),isComplete:true,currentQuestionIndex:39,completedAt:date};
 for(const answers of [currentAnswers().slice(0,39),Array(40).fill(currentAnswers()[0]),currentAnswers().reverse()]) await assertFails(setDoc(ref,{...complete,answers}));
 await assertFails(setDoc(ref,{...complete,classifierVersion:'development-v1',totalScore:1,provisionalSeverity:'Mild'}));
 await assertFails(setDoc(ref,{...complete,questionnaireVersion:'unapproved-version'}));
});

test('Questionnaire version cannot change on a saved draft; old records remain readable',async()=>{
 await seed();const ref=doc(db('parent-a'),sessionPath('parent-a'));
 await assertSucceeds(getDoc(ref));
 await assertFails(updateDoc(ref,{questionnaireVersion:currentVersion,classifierVersion:'unscored-v1'}));
});

test('Child age range accepts six-year-olds and rejects seven-year-olds',async()=>{
 await seed();const ref=doc(db('parent-a'),childPath('parent-a','age-boundary'));
 await assertSucceeds(setDoc(ref,{...child('parent-a','age-boundary'),ageYears:6,ageMonths:11,dateOfBirth:Timestamp.fromDate(new Date('2019-10-01T00:00:00Z'))}));
 await assertFails(updateDoc(ref,{ageYears:7}));await assertFails(updateDoc(ref,{ageYears:1}));
});

// Bidirectional ownership matrix uses the actual repository document paths.
const auditResources = [
 ['parent', uid=>parentPath(uid), uid=>parent(uid)],
 ['child', uid=>childPath(uid), uid=>child(uid)],
 ['screening and embedded questionnaire answers', uid=>sessionPath(uid), uid=>completeUnscored(uid)],
 ['ML result', uid=>mlPath(uid), uid=>mlResult(uid)],
 ['intervention cycle', uid=>cyclePath(uid), uid=>cycleData(uid)],
 ['progress day', uid=>`${cyclePath(uid)}/days/1`, ()=>({dayNumber:1,completions:{'exercise-1':date}})],
 ['assessment', uid=>`${childPath(uid)}/assessments/baseline`, ()=>assessmentData('baseline')],
];
for(const [name,path,value] of auditResources) test(`Audit ownership both directions: ${name}`,async()=>{
 await seedComplete();
 await env.withSecurityRulesDisabled(async ctx=>{
  for(const uid of ['parent-a','parent-b']) {
   await setDoc(doc(ctx.firestore(),cyclePath(uid)),cycleData(uid));
   await setDoc(doc(ctx.firestore(),path(uid)),value(uid));
  }
 });
 for(const [owner,other] of [['parent-a','parent-b'],['parent-b','parent-a']]) {
  await assertSucceeds(getDoc(doc(db(owner),path(owner))));
  const ref=doc(db(other),path(owner));
  await assertFails(getDoc(ref));
  await assertFails(getDocs(collection(db(other),path(owner).split('/').slice(0,-1).join('/'))));
  await assertFails(setDoc(ref,value(owner)));
  await assertFails(updateDoc(ref,{auditTamper:true}));
  await assertFails(deleteDoc(ref));
 }
});
test('Undeclared questionnaire/progress/result collections remain denied',async()=>{
 await seedComplete();
 for(const uid of ['parent-a','parent-b']) for(const name of ['questionnaire_records','progress_records','results']) {
  const ref=doc(db(uid),`${childPath('parent-a')}/${name}/record`);
  await assertFails(getDoc(ref)); await assertFails(setDoc(ref,{value:1}));
 }
});

test('New ML session completes, saves four-domain provenance, reloads, and only permits identical retries',async()=>{
 await seed();const store=db('parent-a'),ref=doc(store,sessionPath('parent-a'));
 const draft={...mlSession(),isComplete:false,completedAt:null,answers:[],currentQuestionIndex:0};
 await env.withSecurityRulesDisabled(async c=>setDoc(doc(c.firestore(),ref.path),draft));
 await assertFails(updateDoc(ref,{...mlSession(),answers:currentAnswers().slice(0,39)}));
 await assertSucceeds(setDoc(ref,mlSession()));
 const resultRef=doc(store,ref.path+'/ml_results/questionnaire');
 await assertSucceeds(setDoc(resultRef,domainResult()));
 assert.deepEqual((await assertSucceeds(getDoc(resultRef))).data().domains,domainResult().domains);
 await assertSucceeds(setDoc(resultRef,domainResult()));
 await assertFails(updateDoc(resultRef,{createdAt:Timestamp.now()}));
 await assertFails(deleteDoc(resultRef));
});
test('Historical session method cannot be changed and historical sessions cannot acquire new ML provenance',async()=>{
 await seed();const store=db('parent-a'),ref=doc(store,sessionPath('parent-a'));
 await assertFails(updateDoc(ref,{classifierVersion:'questionnaire-ml-v1'}));
 await env.withSecurityRulesDisabled(async c=>setDoc(doc(c.firestore(),ref.path),{...mlSession(),classifierVersion:'unscored-v1'}));
 await assertFails(setDoc(doc(store,ref.path+'/ml_results/questionnaire'),domainResult()));
});
test('ML provenance rejects unknown hash, missing domain, raw output, forged score/class and failed inference',async()=>{
 await seed();const store=db('parent-a'),ref=doc(store,sessionPath('parent-a')+'/ml_results/questionnaire');
 await env.withSecurityRulesDisabled(async c=>setDoc(doc(c.firestore(),sessionPath('parent-a')),mlSession()));
 for(const change of [d=>d.domains.social.modelArtifactHash='0'.repeat(64),
   d=>delete d.domains.motor,d=>d.rawProbabilities=[1,0,0,0],
   d=>d.domains.social.riskScore=0,d=>d.domains.social.predictedClass='Low',
   d=>d.domains.social.inferenceStatus='failed',d=>d.parentId='parent-b']){
   const value=domainResult();change(value);await assertFails(setDoc(ref,value));
 }
});
test('Every Severe domain is independently preserved by new ML rules',async()=>{
 await seed();const store=db('parent-a');const reverse=[[9],[4,7,10],[4,5,10],[1,3,5,7,9]];
 for(let severe=0;severe<4;severe++){
   const s=mlSession();s.answers=currentAnswers().map((a,i)=>({...a,response:!reverse[Math.floor(i/10)].includes(i%10+1)}));
   for(let q=0;q<8;q++)s.answers[severe*10+q].response=!s.answers[severe*10+q].response;
   const id='severe-'+severe;s.sessionId=id;
   await assertSucceeds(setDoc(doc(store,sessionPath('parent-a','child-a',id)),s));
   const r=domainResult();r.sessionId=id;
   Object.keys(r.domains).forEach((d,i)=>{r.domains[d].riskScore=i===severe?8:0;r.domains[d].predictedClass=i===severe?'Severe':'Low';});
   await assertSucceeds(setDoc(doc(store,sessionPath('parent-a','child-a',id)+'/ml_results/questionnaire'),r));
 }
});
test('New ML records and edited child profiles stay under parent ownership',async()=>{
 await seed();const store=db('parent-a');
 await env.withSecurityRulesDisabled(async c=>setDoc(doc(c.firestore(),sessionPath('parent-a')),mlSession()));
 const path=sessionPath('parent-a')+'/ml_results/questionnaire';
 await assertSucceeds(setDoc(doc(store,path),domainResult()));
 await assertFails(getDoc(doc(db('parent-b'),path)));
 await assertFails(setDoc(doc(db('parent-b'),path),domainResult()));
 await assertFails(deleteDoc(doc(db('parent-b'),path)));
 const childRef=doc(store,childPath('parent-a'));
 await assertSucceeds(updateDoc(childRef,{fullName:'Updated',dateOfBirth:Timestamp.fromDate(new Date('2022-09-15T00:00:00Z')),ageYears:4,ageMonths:0,gender:'female',updatedAt:Timestamp.now()}));
 assert.equal((await getDoc(doc(store,path))).data().resultMethod,'questionnaire_ml');
 await assertFails(updateDoc(childRef,{id:'another-child'}));
 await assertFails(updateDoc(childRef,{parentId:'parent-b'}));
 await assertFails(updateDoc(childRef,{ageYears:7}));
 await assertFails(deleteDoc(childRef));
});


test('Ensemble parent saves and reloads owned session/result with immutable retries',async()=>{
 await seed();const store=db('parent-a');const path=sessionPath('parent-a','child-a','ensemble');
 const session={...ensembleSession(),sessionId:'ensemble'};
 const result={...ensembleResult(),sessionId:'ensemble'};
 await assertSucceeds(setDoc(doc(store,path),session));
 await assertSucceeds(setDoc(doc(store,path+'/ml_results/questionnaire'),result));
 await assertSucceeds(setDoc(doc(store,path+'/ml_results/questionnaire'),result));
 assert.equal((await getDoc(doc(store,path+'/ml_results/questionnaire'))).data().resultMethod,'questionnaire_ensemble');
 await assertFails(updateDoc(doc(store,path+'/ml_results/questionnaire'),{'domains.social.predictedClass':'Low'}));
 await assertFails(updateDoc(doc(store,path),{classifierVersion:'questionnaire-ml-v1'}));
});
test('Ensemble cannot cross parent or child ownership boundaries',async()=>{
 await seed();const owner=db('parent-a'),other=db('parent-b');
 const path=sessionPath('parent-a','child-a','ensemble');
 await assertSucceeds(setDoc(doc(owner,path),{...ensembleSession(),sessionId:'ensemble'}));
 const result={...ensembleResult(),sessionId:'ensemble'};
 await assertSucceeds(setDoc(doc(owner,path+'/ml_results/questionnaire'),result));
 for(const target of [path,path+'/ml_results/questionnaire']){
  await assertFails(getDoc(doc(other,target)));
  await assertFails(setDoc(doc(other,target),target===path?{...ensembleSession(),sessionId:'ensemble'}:result));
 }
 await assertFails(setDoc(doc(owner,path+'/ml_results/questionnaire'),{...result,childId:'other-child'}));
 await assertFails(setDoc(doc(owner,childPath('parent-b')+'/screening_sessions/ensemble'),ensembleSession()));
});
test('Ensemble result cannot relabel a Build 7 completed session',async()=>{
 await seed();const store=db('parent-a');
 const path=sessionPath('parent-a','child-a','locked-build7');
 await assertSucceeds(setDoc(doc(store,path),{...mlSession(),sessionId:'locked-build7'}));
 await assertFails(setDoc(doc(store,path+'/ml_results/questionnaire'),{...ensembleResult(),sessionId:'locked-build7'}));
 await assertFails(updateDoc(doc(store,path),{classifierVersion:'questionnaire-ensemble-v1'}));
});
test('Ensemble requires 40 answers and locks draft method',async()=>{
 await seed();const store=db('parent-a');const path=sessionPath('parent-a','child-a','ensemble');
 const session={...ensembleSession(),sessionId:'ensemble'};
 await assertFails(setDoc(doc(store,path),{...session,answers:session.answers.slice(0,39)}));
 await assertSucceeds(setDoc(doc(store,path),{...session,isComplete:false,completedAt:null,answers:[],currentQuestionIndex:0}));
 await assertFails(setDoc(doc(store,path+'/ml_results/questionnaire'),{...ensembleResult(),sessionId:'ensemble'}));
 await assertFails(updateDoc(doc(store,path),{classifierVersion:'questionnaire-ml-v1'}));
 await assertSucceeds(setDoc(doc(store,path),session));
 await assertFails(setDoc(doc(store,path+'/ml_results/questionnaire'),{...domainResult(),sessionId:'ensemble'}));
});
for(const domain of Object.keys(ensembleHashes))test(`Ensemble ${domain} validates rebuilt hash, class, score and success`,async()=>{
 await seed();const store=db('parent-a');const path=sessionPath('parent-a','child-a','ensemble');
 await assertSucceeds(setDoc(doc(store,path),{...ensembleSession(),sessionId:'ensemble'}));
 const ref=doc(store,path+'/ml_results/questionnaire'),result={...ensembleResult(),sessionId:'ensemble'};
 for(const change of [{modelArtifactHash:domainHashes[domain]},{predictedClass:'Diagnosis'},{riskScore:11},{inferenceStatus:'failed'},{confidence:.9}]){
  await assertFails(setDoc(ref,{...result,domains:{...result.domains,[domain]:{...result.domains[domain],...change}}}));
 }
 await assertSucceeds(setDoc(ref,result));
});


test('Server deletion tombstone blocks writes, recreation and client tampering',async()=>{
 await seed();
 await env.withSecurityRulesDisabled(async context=>{await setDoc(doc(context.firestore(),'parents/parent-a/child_deletions/child-a'),{status:'deleting'});});
 const store=db('parent-a');
 await assertFails(updateDoc(doc(store,childPath('parent-a')),{fullName:'Changed'}));
 await assertFails(setDoc(doc(store,sessionPath('parent-a')),session('parent-a')));
 await assertFails(deleteDoc(doc(store,'parents/parent-a/child_deletions/child-a')));
 await assertFails(getDoc(doc(db('parent-b'),'parents/parent-a/child_deletions/child-a')));
 await env.withSecurityRulesDisabled(async context=>{await deleteDoc(doc(context.firestore(),childPath('parent-a')));});
 await assertFails(setDoc(doc(store,childPath('parent-a')),child('parent-a')));
});
