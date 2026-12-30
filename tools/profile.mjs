import {readFileSync, writeFileSync} from 'node:fs';
import {pathToFileURL} from 'node:url';

function tar(path, content) {
  const data = Buffer.from(content);
  if (!data.length || data.length > 8192) throw Error('Expected 1–8192 bytes');
  const h = Buffer.alloc(512);
  h.write(path);
  for (const [offset, width, value] of [[100,8,0o644],[108,8,0],[116,8,0],[124,12,data.length],[136,12,0]])
    h.write(value.toString(8).padStart(width-1,'0'), offset);
  h.fill(32,148,156);
  h.write('0',156);
  h.write('ustar\x0000',257);
  h.write(h.reduce((a,b)=>a+b,0).toString(8).padStart(6,'0')+'\0 ',148);
  return Buffer.concat([h,data,Buffer.alloc(1024+(512-data.length%512)%512)]);
}

function member(name, data) {
  const header = [name,0,0,0,100644,data.length].map((v,i)=>String(v).padEnd([16,12,6,6,8,10][i])).join('');
  return Buffer.concat([Buffer.from(header+'`\n'), data]);
}

export function build(profile) {
  if (!/^[A-Za-z0-9-]{1,40}$/.test(profile.tweak) || typeof profile.name !== 'string' || !profile.name.trim() ||
      profile.name.length>64 || !profile.values || Array.isArray(profile.values) || typeof profile.values !== 'object' ||
      !Object.keys(profile.values).length || Object.keys(profile).length !== 3) throw Error('Expected name, tweak, values');
  const control = `Package: local.jinsb.profile.${profile.tweak.toLowerCase()}
Version: 1.0
Architecture: all
Maintainer: Lober26 <lober26@example.invalid>
Description: jinsb settings profile for ${profile.tweak}
`;
  return Buffer.concat([Buffer.from('!<arch>\n'),member('debian-binary',Buffer.from('2.0\n')),
    member('control.tar',tar('./control',control)),member('data.tar',tar('./usr/share/jinsb/profile.json',JSON.stringify(profile)))]);
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [, , input, output] = process.argv;
  if (!output) throw Error('node tools/profile.mjs profile.json profile.deb');
  writeFileSync(output, build(JSON.parse(readFileSync(input,'utf8'))));
}
