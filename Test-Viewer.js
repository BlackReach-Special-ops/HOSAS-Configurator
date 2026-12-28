// Offline DOM smoke test: no network, hardware or browser required.
const fs=require('node:fs'), crypto=require('node:crypto'), vm=require('node:vm'), assert=require('node:assert/strict');
const html=fs.readFileSync(__dirname+'/Binding-Viewer.html','utf8').replace(/\r\n/g,'\n');
const script=html.match(/<script>([\s\S]*?)<\/script>/)[1];
const payload=script.match(/const data=(.*?);\n/)[1];
assert.equal(crypto.createHash('sha256').update(payload).digest('hex'),'b59e3149b390b5c9fdf07f369f055b7dcb6d6ac4a57348f03c8b9bded4d122b4');
const data=JSON.parse(payload);assert.equal(data.length,155);
class Node {constructor(tag){this.tag=tag;this.children=[];this.value='';this.textContent='';this.attrs={}}append(...n){this.children.push(...n)}replaceChildren(){this.children=[]}setAttribute(k,v){this.attrs[k]=v}addEventListener(k,v){this[k]=v}scrollIntoView(){}}
const ids=Object.fromEntries(['q','side','mode','sticks','details','detail-title','detail-body','count','rows','reset','print'].map(id=>[id,new Node(id)]));
const context=vm.createContext({document:{getElementById:id=>ids[id],createElement:t=>new Node(t)},window:{print(){}}});
vm.runInContext(script,context);
assert.equal(ids.rows.children.length,155);
const controls=vm.runInContext('groupDefinitions.flatMap(g=>g[1])',context);
assert(data.every(r=>controls.includes(r.input)));
function buttons(n){return [...(n.tag==='button'?[n]:[]),...n.children.flatMap(buttons)]}
assert.equal(buttons(ids.sticks).length,new Set(data.map(r=>r.side+' '+r.input)).size);
buttons(ids.sticks)[0].onclick();assert.match(ids['detail-title'].textContent,/Left Omni/);assert(ids['detail-body'].children.length>0);
ids.mode.value='Modifier';ids.mode.input();assert.equal(ids.rows.children.length,60);
ids.side.value='Right';ids.side.input();assert.equal(ids.rows.children.length,data.filter(r=>r.mode==='Modifier'&&r.side==='Right').length);
ids.q.value='no-such-action';ids.q.input();assert.equal(ids.rows.children.length,0);
ids.reset.onclick();assert.equal(ids.rows.children.length,155);
console.log('PASS: all 155 unchanged routes covered; mode, side, search, control selection and reset tested.');
