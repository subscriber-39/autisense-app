const {initializeApp}=require('firebase-admin/app');
const {getFirestore,FieldValue}=require('firebase-admin/firestore');
const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {deleteOwnedChild}=require('./delete-child.cjs');
initializeApp();
const options={region:'us-central1',timeoutSeconds:540,memory:'256MiB',maxInstances:2};
exports.deleteChild=onCall(options,async request=>{
 if(process.env.CHILD_DELETION_ENABLED!=='true')throw new HttpsError('failed-precondition','Child deletion is not available.');
 return deleteOwnedChild({db:getFirestore(),auth:request.auth,data:request.data,timestamp:()=>FieldValue.serverTimestamp(),error:(c,m)=>new HttpsError(c,m)});
});
// Emulator test configuration reload.
