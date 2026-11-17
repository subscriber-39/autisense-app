const {test}=require('node:test');const assert=require('node:assert/strict');
const {initializeApp}=require('firebase-admin/app');const {getFirestore}=require('firebase-admin/firestore');
if(process.env.FIRESTORE_EMULATOR_HOST!=='127.0.0.1:8085' || !process.env.GCLOUD_PROJECT?.startsWith('demo-'))throw Error('Demo emulators only');
initializeApp({projectId:process.env.GCLOUD_PROJECT});const db=getFirestore();
const base='http://127.0.0.1:5001/demo-autism-care-rules/us-central1/deleteChild';
async function account(){const r=await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=emulator',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({returnSecureToken:true})});return r.json();}
async function call(token,data){return fetch(base,{method:'POST',headers:{'Content-Type':'application/json',...(token?{Authorization:`Bearer ${token}`}:{})},body:JSON.stringify({data})});}
test('Actual callable rejects missing auth and accepts only owner deletion',async()=>{
 const a=await account(),b=await account();
 const path=`parents/${a.localId}/children/callable-child`;
 await db.doc(`parents/${a.localId}`).set({uid:a.localId});await db.doc(path).set({id:'callable-child',parentId:a.localId});await db.doc(`${path}/screening_sessions/s`).set({synthetic:true});
 assert.equal((await call(null,{childId:'callable-child',confirmPermanent:true})).status,401);
 assert.equal((await call(b.idToken,{childId:'callable-child',confirmPermanent:true})).status,403);
 assert.equal((await db.doc(path).get()).exists,true);
 const response=await call(a.idToken,{childId:'callable-child',confirmPermanent:true});assert.equal(response.status,200);assert.equal((await response.json()).result.deleted,true);assert.equal((await db.doc(path).get()).exists,false);
 assert.equal((await call(a.idToken,{childId:'callable-child',confirmPermanent:true})).status,200);
 await db.terminate();
});
