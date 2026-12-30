// Run the actual iOS archive reader with clang's freestanding WebAssembly target.
import {execFileSync} from 'node:child_process';
import {mkdtempSync, readFileSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import assert from 'node:assert/strict';
import {build} from './profile.mjs';

const dir = mkdtempSync(join(tmpdir(),'jinsb-profile-'));
try {
  const out = join(dir,'reader.wasm');
  execFileSync('clang',['--target=wasm32','-ffreestanding','-nostdlib','-Wall','-Werror','-Wl,--no-entry',
    '-Wl,--export=check','-Wl,--export=bytes','-x','c','-','-o',out],{
    cwd:fileURLToPath(new URL('../jinsb/',import.meta.url)),input:`
    #include "ProfileDeb.h"
    unsigned char bytes[65537];
    unsigned check(unsigned n) {
      ProfileBytes json;
      size_t len = profile_json(bytes,n,&json);
      if (len) for (size_t i=0;i<len;i++) bytes[i]=json[i];
      return len;
    }`});
  const {instance} = await WebAssembly.instantiate(readFileSync(out));
  const {memory,bytes,check} = instance.exports;
  const buf = Buffer.from(memory.buffer,bytes.value,65537);
  const profile = JSON.parse(readFileSync(new URL('../docs/nethud.json',import.meta.url)));
  const deb = build(profile);
  deb.copy(buf);
  for (let i=0;i<deb.length;i++) assert.equal(check(i),0,`truncation at ${i}`);
  assert.equal(check(deb.length+1),0);
  assert.equal(check(buf.length),0);
  for (const offset of [0,8,56,66,68,72,132,132+156,deb.indexOf('data.tar'),
      deb.indexOf('./usr/share'),deb.length-1]) {
    deb.copy(buf); buf[offset]^=1;
    assert.equal(check(deb.length),0,`invalid byte at ${offset}`);
  }
  for (const p of [profile,{...profile,values:{timeFormat:'x'.repeat(1500)}}]) {
    const packageBytes = build(p);
    packageBytes.copy(buf);
    const size = check(packageBytes.length);
    assert.deepEqual(JSON.parse(buf.toString('utf8',0,size)),p);
  }
  console.log(`Passed: ${deb.length} truncated lengths, trailing data, oversized input, 10 mutations, two round trips`);
} finally { rmSync(dir,{recursive:true,force:true}); }
