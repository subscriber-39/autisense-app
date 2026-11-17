// Authenticated owner-derived path only. No client-supplied parent/media paths.
async function deleteOwnedChild({db,auth,data,timestamp,error,afterLock=async()=>{}}){
 if(!auth?.uid)throw error('unauthenticated','Sign in required.');
 if(!data || Object.keys(data).some(k=>!['childId','confirmPermanent'].includes(k)) || data.confirmPermanent!==true || typeof data.childId!=='string' || !/^[A-Za-z0-9_-]{1,128}$/.test(data.childId))throw error('invalid-argument','Explicit confirmation and valid child required.');
 const parent=db.collection('parents').doc(auth.uid);
 const child=parent.collection('children').doc(data.childId);
 const job=parent.collection('child_deletions').doc(data.childId);
 const complete=await db.runTransaction(async tx=>{
  const [record,existing]=await Promise.all([tx.get(child),tx.get(job)]);
  if(existing.exists && existing.data().status==='complete')return true;
  // Uniform denial for unknown/foreign IDs avoids revealing another parent's data.
  if(!existing.exists && !record.exists)throw error('permission-denied','Child access denied.');
  if(record.exists && (record.data().parentId!==auth.uid || record.data().id!==data.childId))throw error('permission-denied','Child ownership mismatch.');
  tx.set(job,{status:'deleting',updatedAt:timestamp()},{merge:true});
  return false;
 });
 if(complete)return {deleted:true,childId:data.childId};
 try{
  await afterLock();
  // Keep the child root until descendants finish; retry handles partial subtrees.
  // A persistent tombstone blocks all client writes/recreation via paired rules.
  for(const collection of await child.listCollections())await db.recursiveDelete(collection);
  await db.runTransaction(async tx=>{
   tx.delete(child);tx.set(job,{status:'complete',updatedAt:timestamp()},{merge:true});
  });
  return {deleted:true,childId:data.childId};
 }catch(_){
  // No child names, tokens, notes or health records in logs/errors.
  throw error('unavailable','Deletion is not confirmed. Retry to finish safely.');
 }
}
module.exports={deleteOwnedChild};
