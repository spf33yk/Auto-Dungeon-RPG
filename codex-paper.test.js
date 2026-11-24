import test from'node:test';import assert from'node:assert/strict';import{leafSurface,project,scene}from'./codex-case-model.js';import{CODEX_OPEN_DURATION,CODEX_CLOSE_DURATION}from'./codex-opening.js';
test('opening and closing use the same two-second duration',()=>{assert.equal(CODEX_OPEN_DURATION,2000);assert.equal(CODEX_CLOSE_DURATION,2000);});
test('paper has a curved profile at its edge-on pose instead of collapsing into a spike',()=>{const p=.43,a=project(leafSurface(p,56,0,0,.5)),b=project(leafSurface(p,56,0,.5,.5)),c=project(leafSurface(p,56,0,1,.5));assert.ok(Math.abs(b.x-(a.x+c.x)/2)>10);});
test('curving the paper preserves its length and does not stretch the illustration',()=>{for(const p of [.1,.43,.6,.8,.95])for(let leaf=0;leaf<4;leaf++){let length=0,previous=leafSurface(p,56,leaf,0,.5);for(let n=1;n<=512;n++){const q=leafSurface(p,56,leaf,n/512,.5);length+=Math.hypot(q.x-previous.x,q.z-previous.z);previous=q;}assert.ok(Math.abs(length-542)<.002,JSON.stringify({p,leaf,length}));}});
test('lifted paper has gently rounded outer corners while the root and landing stay registered',()=>{const top=leafSurface(.43,56,0,1,0),bottom=leafSurface(.43,56,0,1,1);assert.ok(top.y>36&&bottom.y<746);assert.equal(leafSurface(.43,56,0,0,0).y,36);assert.equal(leafSurface(1,56,0,1,0).y,36);assert.equal(leafSurface(1,56,0,1,1).y,746);});

test('the paper stack reaches the exposed binding line without a horizontal gap',()=>{for(const p of [.38,.43,.55,.65,.74,.85,1]){const root=project(leafSurface(p,56,0,0,.5)),stack=scene(p,56).find(c=>c.role==='paper-block');assert.ok(Math.abs(root.x-stack.points[0].x)<1e-8);assert.ok(root.depth<=stack.points[0].depth+.5);assert.ok(root.depth>=12);}});


