'use strict';
const $ = id => document.getElementById(id);
const send = (op, payload = {}) => window.webkit.messageHandlers.axis.postMessage({op, ...payload});
const cats = ['学习','实践'];
const dimensions = ['长期打磨的手艺','当前重点补齐的能力','学习方式','内容生产方式','反馈机制','长期事业'];
let state, editing, editSource, editRevision, logView = false, confirmDelete = false, busy = false;
const media = matchMedia('(prefers-color-scheme: dark)');
function theme() { document.documentElement.dataset.theme = state?.theme === 'system' ? (media.matches ? 'dark' : 'light') : state?.theme; }
media.addEventListener('change',theme);
function node(tag, text) { const el = document.createElement(tag); el.textContent = text; return el; }
function pressed(id,on) { $(id).setAttribute('aria-pressed',on); }
function notice(message) { if($('editor').open) $('editStatus').textContent = message + ' 取消后可重新打开编辑。'; busy = false; $('message').hidden = false; $('message').textContent = message; }
function unavailable(message) { notice(message); $('daily').inert = true; }
function saved(op) {
  busy = false;
  $('message').hidden = true;
  if(op === 'add') { $('entry').value = ''; $('entry').focus(); }
  if($('editor').open) $('editor').close();
}
function change(op,payload,revision = state.revision) {
  if(busy) return;
  busy = true;
  send(op,{revision,sourceID:$('editor').open ? editSource : state.sourceID,...payload});
}
function actions() {
  pressed('todoTab',!logView); pressed('logTab',logView);
  $('todo').hidden = logView; $('log').hidden = !logView;
  $('tasks').replaceChildren();
  for(const group of new Set([...cats,...state.tasks.map(t => t.group)])) {
    const items = state.tasks.filter(t => t.group === group);
    $('tasks').append(node('h3',group + (group === '学习' ? ' · INPUT' : group === '实践' ? ' · OUTPUT' : '')));
    if(!items.length) { const p = node('p','暂无待办事项'); p.className = 'empty'; $('tasks').append(p); }
    for(const task of items) {
      const row = node('div',''); row.className = 'row';
      const box = document.createElement('input'); box.type = 'checkbox'; box.checked = task.checked;
      box.setAttribute('aria-label','完成并归档 '+task.text);
      box.onchange = () => { box.checked = task.checked; change('done',{line:task.line}); };
      const more = node('button','···'); more.title = '编辑、排序或删除'; more.setAttribute('aria-label',more.title+' '+task.text);
      more.onclick = () => edit(task,items);
      row.append(box,node('span',task.text),more); $('tasks').append(row);
    }
  }
  const previous = $('dates').value;
  const dates = [...new Set(state.logs.map(t=>t.stamp.slice(0,10)).concat(state.today))].sort().reverse();
  $('dates').replaceChildren(...dates.map(d => node('option',d)));
  $('dates').value = dates.includes(previous) ? previous : state.today;
  records();
}
function records() {
  $('records').replaceChildren();
  const items = state.logs.filter(t=>t.stamp.startsWith($('dates').value)).reverse();
  if(!items.length) $('records').append(node('small','当天还没有完成记录'));
  for(const t of items) {
    const row = node('div',''); row.className = 'row';
    const undo = node('button','撤销'); undo.onclick = () => change('undo',{line:t.line});
    row.append(node('small',t.stamp.slice(11)+' · '+t.group),node('span',t.text),undo);
    $('records').append(row);
  }
}
function render(next) {
  if($('daily').inert) $('message').hidden = true;
  state = next; theme(); $('daily').inert = false;
  const f = next.fields;
  const field = key => f[key] || '待设定';
  $('north').textContent = f['主轴标题'] || f['长期事业'] || '长期主轴';
  $('wide').textContent = field('知识广度'); $('deep').textContent = f['纵向能力'] || field('长期打磨的手艺');
  $('focus').textContent = '当前突破口 · '+field('当前重点补齐的能力');
  $('directions').replaceChildren(...next.directions.map(t=>node('li',t)));
  $('dimensions').replaceChildren(...dimensions.map(k=>{ const div = node('div',''); div.append(node('dt',k),node('dd',field(k))); return div; }));
  $('goal').textContent = f['阶段目标'] || '尚未设定阶段目标';
  const ratio = /^(\d+)\s*\/\s*(\d+)$/.exec(f['进度'] || '');
  $('ratio').textContent = f['进度'] || ''; $('missionTrack').hidden = !ratio;
  if(ratio) $('missionTrack').firstChild.style.width = Math.min(100,100*Number(ratio[1])/Math.max(1,Number(ratio[2])))+'%';
  $('miniFocus').textContent = field('当前重点补齐的能力'); $('miniGoal').textContent = f['阶段目标'] || f['反馈机制'] || '';
  $('minimal').hidden = !next.compact; $('strategy').hidden = next.compact;
  $('dailyLoop').hidden = next.compact;
  pressed('compact',next.compact); pressed('full',!next.compact); pressed('pin',next.pinned);
  const done = next.logs.filter(t=>t.stamp.startsWith(next.today)).length;
  const total = done+next.tasks.length;
  $('count').textContent = done+'/'+total+' 已完成'; $('progress').style.width = (total ? done/total*100 : 0)+'%';
  $('file').textContent = next.file; $('key').textContent = next.key;
  actions();
}
function edit(t,siblings) {
  editing = t; editSource = state.sourceID; $('editStatus').textContent = ''; editRevision = state.revision; confirmDelete = false; $('delete').textContent = '删除';
  $('editText').value = t.text;
  $('editGroup').replaceChildren(...[...new Set([...cats,t.group])].map(c=>node('option',c)));
  $('editGroup').value = t.group; $('up').disabled = siblings[0] === t; $('down').disabled = siblings.at(-1) === t;
  $('editor').showModal();
}
for(const k of ['pin','compact','full','source']) $(k).onclick = () => send(k);
$('todoTab').onclick = () => { logView = false; actions(); };
$('logTab').onclick = () => { logView = true; actions(); };
$('dates').onchange = records;
$('add').onsubmit = e => { e.preventDefault(); if($('entry').value.trim()) change('add',{text:$('entry').value,group:$('category').value}); };
$('editForm').onsubmit = e => { e.preventDefault(); change('edit',{text:$('editText').value,group:$('editGroup').value,line:editing.line},editRevision); };
for(const k of ['up','down']) $(k).onclick = () => change(k,{line:editing.line},editRevision);
$('delete').onclick = () => { if(confirmDelete) change('delete',{line:editing.line},editRevision); else { confirmDelete = true; $('delete').textContent = '确认删除'; } };
$('cancel').onclick = () => $('editor').close();
