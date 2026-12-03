import test from'node:test';import assert from'node:assert/strict';import fs from'node:fs';import path from'node:path';
const read=p=>fs.readFileSync(p,'utf8').replace(/^\uFEFF/,'');
test('Godot asset synchronization references approved repository files, without escaping root',()=>{const root=process.cwd(),files=JSON.parse(read('godot/config/assets.json'));assert.equal(new Set(files).size,files.length);for(const f of files){assert.ok(f.startsWith('art/'));const resolved=path.resolve(f);assert.ok(!path.relative(root,resolved).startsWith('..'));assert.ok(fs.statSync(resolved).isFile());}assert.ok(files.includes('art/characters/mukuro-march64-v1/sprites.png'));});
test('Godot keeps the same 33 Lumina cues and bundles their license',()=>{const cues=JSON.parse(read('godot/config/sounds.json')),master=JSON.parse(read('art/sfx/lumina-v1/manifest.json')),files=JSON.parse(read('godot/config/assets.json'));assert.deepEqual(cues.map(c=>c.id),master.cues.map(c=>c.id));for(const c of cues)assert.ok(files.includes(c.path.replace('res://assets/','')));assert.ok(files.includes('art/sfx/lumina-v1/LICENSE-LUMINA.txt'));});
test('Web toolchain is pinned and explicitly uses non-threaded official templates',()=>{const cfg=JSON.parse(read('godot/config/toolchain.json')),preset=read('godot/export_presets.cfg'),project=read('godot/project.godot');assert.equal(cfg.version,'4.7.2');assert.match(cfg.templatesSha256,/^[a-f0-9]{64}$/);assert.match(cfg.editorLinuxSha256,/^[a-f0-9]{64}$/);assert.match(preset,/variant\/thread_support=false/);assert.match(preset,/web_nothreads_release\.zip/);assert.match(project,/gl_compatibility/);assert.match(project,/res:\/\/scenes\/game.tscn/);});

test('Native gameplay has no JavaScript bridge or executable JS payload',()=>{for(const name of ['engine','skills','layout','random','storage'])assert.doesNotMatch(read('godot/native/'+name+'.gd'),/JavaScriptBridge|\.js["']/);const data=JSON.parse(read('godot/data/definitions.json'));assert.equal(data.cards.length,52);assert.equal(data.skills.length,30);assert.equal(data.augments.length,30);assert.equal(JSON.parse(read('godot/data/REFERENCE.json')).executableCode,false);});

test('Native gameplay has no JavaScript bridge or executable JS payload',()=>{for(const name of ['engine','skills','layout','random','storage'])assert.doesNotMatch(read('godot/native/'+name+'.gd'),/JavaScriptBridge|\.js["']/);const data=JSON.parse(read('godot/data/definitions.json'));assert.equal(data.cards.length,52);assert.equal(data.skills.length,30);assert.equal(data.augments.length,30);assert.equal(JSON.parse(read('godot/data/REFERENCE.json')).executableCode,false);});
import crypto from 'node:crypto';
test('Native reference input hashes are independent of Git CRLF conversion',()=>{
 const reference=JSON.parse(read('godot/data/REFERENCE.json'));
 for(const [file,hash] of Object.entries(reference.definitionInputs)){
  const text=read(file).replace(/\r\n/g,'\n');
  const sha=value=>crypto.createHash('sha256').update(value).digest('hex');
  assert.equal(sha(text),hash,file);
  assert.equal(sha(text.replace(/\n/g,'\r\n').replace(/\r\n/g,'\n')),hash,file+' CRLF checkout');
 }
});
