// MoonEPC reference-comparison harness (Apache-2.0). Upstream code is loaded unchanged.
const fs=require('fs'),vm=require('vm'),path=require('path');
const dir=process.argv[2];
if (!dir) throw new Error('Use python3 scripts/compare_gs1_reference.py');
const entries=JSON.parse(fs.readFileSync(path.join(dir,'tdt-zip-data.json'),'utf8'));
const logs=[];
const context={console:{debug(){},info(){},log(){},warn(...a){logs.push(a.join(' '))},error(...a){logs.push(a.join(' '))}},
 fetch:async url=>({ok:true,blob:async()=>({}),json:async()=>({GCPPrefixFormatList:{entry:[]}})}),
 JSZip:{loadAsync:async()=>({forEach:fn=>Object.entries(entries).forEach(([n,t])=>fn(n,{async:async()=>t}))})}};
vm.createContext(context);
vm.runInContext(fs.readFileSync(path.join(dir,'tdt-TDTtranslator.js'),'utf8')+'\nglobalThis.ReferenceTranslator=TDTtranslator;',context);
(async()=>{
 const t=new context.ReferenceTranslator();await t.initialized;
 const inputs=JSON.parse(fs.readFileSync(path.join(dir,'interop-inputs.json'),'utf8'));
 const results=[];
 for(const v of inputs){
  const options={gs1companyprefixlength:String(12-v.partition),filter:String(v.filter)};
  const result={...v};
  try {result.encoded=t.translate(v.uri,v.scheme.toUpperCase()+'-96','HEX',options);result.encodeMatch=result.encoded.toLowerCase()===v.hex;}catch(e){result.encodeError=String(e);result.encodeMatch=false;}
  try {result.decoded=t.translate(v.hex,v.scheme.toUpperCase()+'-96','TAG_ENCODING',options);result.decodeMatch=result.decoded===v.uri;}catch(e){result.decodeError=String(e);result.decodeMatch=false;}
  results.push(result);
 }
 const unexpected=[];
 for (const r of results) {
  const largeGiai=r.scheme==='giai' && BigInt(r.uri.split('.').at(-1))>BigInt(Number.MAX_SAFE_INTEGER);
  const zeroDigit=['sgln','grai','gdti'].includes(r.scheme) && r.partition===0;
  if(!r.encodeMatch && !largeGiai) unexpected.push(r);
  if(!r.decodeMatch && !(largeGiai || (zeroDigit && r.decoded===r.uri.replace('..','.0.')))) unexpected.push(r);
  if(r.encodeError||r.decodeError) unexpected.push(r);
 }
 if(unexpected.length) throw new Error('Unclassified official differences: '+JSON.stringify(unexpected.slice(0,2)));
 const summary={unexpectedDifferences:unexpected.length,referenceRevision:'a655cc35bff6bad4f60b41c4d40d324e4caaef77',referenceStandards:'TDS 2.2 / TDT 2.2 (upstream README)',adapter:'Unchanged official JS in vm; pinned ZIP JSON via JSZip/fetch loading shim; empty allocation lookup and explicit company prefix length; no algorithm patches.',total:results.length,encodePass:results.filter(r=>r.encodeMatch).length,decodePass:results.filter(r=>r.decodeMatch).length,byScheme:Object.fromEntries([...new Set(inputs.map(v=>v.scheme))].map(s=>[s,{total:results.filter(r=>r.scheme===s).length,encodePass:results.filter(r=>r.scheme===s&&r.encodeMatch).length,decodePass:results.filter(r=>r.scheme===s&&r.decodeMatch).length}])),results,logs};
 fs.writeFileSync(path.join(dir,'official-interop-results.json'),JSON.stringify(summary,null,2));
 console.log(JSON.stringify({...summary,results:undefined,logs:undefined},null,2));
 console.log('First differences',results.filter(r=>!r.encodeMatch||!r.decodeMatch).slice(0,4));
})().catch(e=>{console.error(e);process.exitCode=1});
