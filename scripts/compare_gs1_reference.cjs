// MoonEPC reference-comparison harness (Apache-2.0). Upstream code is loaded unchanged.
const fs=require('fs'),vm=require('vm'),path=require('path');
// Check the actual translated text in BOTH directions. A large asset identifier
// alone is not evidence that a particular mismatch came from JS Number rounding.
function isExpected(r) {
  const {scheme, partition, hex, uri, encoded, decoded} = r;
  if (r.encodeError || r.decodeError || typeof encoded !== 'string' || typeof decoded !== 'string') return false;
  const sameHex = encoded.toLowerCase() === hex;
  if (sameHex && decoded === uri) return true;
  if (scheme !== 'giai') {
    return sameHex && ['sgln', 'grai', 'gdti'].includes(scheme) && partition === 0 &&
      uri.includes('..') && decoded === uri.replace('..', '.0.');
  }
  const width = [42, 45, 48, 52, 55, 58, 62][partition];
  const pos = uri.lastIndexOf('.') + 1;
  const asset = BigInt(uri.slice(pos));
  const bits = BigInt('0x' + hex).toString(2).padStart(96, '0');
  if (!width || asset <= BigInt(Number.MAX_SAFE_INTEGER) || BigInt('0b' + bits.slice(-width)) !== asset) return false;
  const rounded = Number(asset);
  if (decoded !== uri.slice(0, pos) + String(rounded)) return false;
  // Rounding a maximal field can grow it by one bit. The pinned translator
  // pads the last, incomplete nibble on the right rather than truncating it.
  const projected = bits.slice(0, -width) + rounded.toString(2).padStart(width, '0');
  const padded = projected.padEnd(Math.ceil(projected.length / 4) * 4, '0');
  return encoded.toLowerCase() === BigInt('0b' + padded).toString(16);
}

module.exports = {isExpected};
if (require.main === module) run(process.argv[2]);

function run(dir) {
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
   const unexpected=results.filter(r => !isExpected(r));
   if(unexpected.length) throw new Error('Unclassified official differences: '+JSON.stringify(unexpected.slice(0,2)));
   const summary={unexpectedDifferences:unexpected.length,referenceRevision:'a655cc35bff6bad4f60b41c4d40d324e4caaef77',referenceStandards:'TDS 2.2 / TDT 2.2 (upstream README)',adapter:'Unchanged official JS in vm; pinned ZIP JSON via JSZip/fetch loading shim; empty allocation lookup and explicit company prefix length; no algorithm patches.',total:results.length,encodePass:results.filter(r=>r.encodeMatch).length,decodePass:results.filter(r=>r.decodeMatch).length,byScheme:Object.fromEntries([...new Set(inputs.map(v=>v.scheme))].map(s=>[s,{total:results.filter(r=>r.scheme===s).length,encodePass:results.filter(r=>r.scheme===s&&r.encodeMatch).length,decodePass:results.filter(r=>r.scheme===s&&r.decodeMatch).length}])),results,logs};
   fs.writeFileSync(path.join(dir,'official-interop-results.json'),JSON.stringify(summary,null,2));
   console.log(JSON.stringify({...summary,results:undefined,logs:undefined},null,2));
   console.log('First differences',results.filter(r=>!r.encodeMatch||!r.decodeMatch).slice(0,4));
  })().catch(e=>{console.error(e);process.exitCode=1});
}
