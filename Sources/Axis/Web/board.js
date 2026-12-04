'use strict';
const $ = id => document.getElementById(id);
const send = (op, payload = {}) => window.webkit.messageHandlers.axis.postMessage({op, ...payload});
function options(groups, selected) {
  return groups.map(g => { const o = node('option',categoryName(g)); o.value = g; o.selected = g === selected; return o; });
}
const dimensions = ['长期打磨的手艺','当前重点补齐的能力','学习方式','内容生产方式','反馈机制','长期事业'];
let state, editing, editSource, editRevision, logView = false, confirmDelete = false, busy = false;
const media = matchMedia('(prefers-color-scheme: dark)');
function theme() { document.documentElement.dataset.theme = state?.theme === 'system' ? (media.matches ? 'dark' : 'light') : state?.theme; }
media.addEventListener('change',theme);
function node(tag, text) { const el = document.createElement(tag); el.textContent = text; return el; }
function pressed(id,on) { $(id).setAttribute('aria-pressed',on); }
function notice(message) { if($('editor').open) $('editStatus').textContent = message + ' ' + t('关闭后可重新打开编辑。'); if($('settings').open) $('settingsError').textContent = message; busy = false; $('message').hidden = false; $('message').textContent = message; }
function unavailable(message) { notice(message); $('daily').inert = true; }
function saved(op) {
  busy = false;
  $('message').hidden = true;
  if(op === 'add') { $('entry').value = ''; $('entry').focus(); }
  if($('editor').open) $('editor').close();
  if($('settings').open) $('settings').close();
}
function change(op,payload,revision = state.revision) {
  if(busy) return;
  busy = true;
  send(op,{revision,sourceID:($('editor').open || $('settings').open) ? editSource : state.sourceID,...payload});
}
function editable(block, open) {
  block.title = t('双击编辑，或聚焦后按 F2');
  block.tabIndex = 0;
  block.classList.add('editable');
  block.ondblclick = event => {
    if(event.target.closest('button,input,select,textarea,a,label,form')) return;
    event.stopPropagation();
    if(state && !busy) open();
  };
  block.onkeydown = event => {
    if(event.target !== block && !(event.target.tagName === 'SUMMARY' && event.key === 'F2')) return;
    if(event.key !== 'Enter' && event.key !== 'F2') return;
    event.preventDefault();
    event.stopPropagation();
    if(state && !busy) open();
  };
}
function actions() {
  pressed('todoTab',!logView); pressed('logTab',logView);
  $('todo').hidden = logView; $('log').hidden = !logView;
  $('tasks').replaceChildren();
  const ungrouped = state.tasks.some(t=>t.group === '待分类') ? ['待分类'] : [];
  for(const group of new Set([...ungrouped,...state.categories,...state.tasks.map(t => t.group)])) {
    const items = state.tasks.filter(t => t.group === group);
    const category = node('section','');
    category.className = 'category-block';
    editable(category, () => manageCategory(group));
    category.append(node('h3',categoryName(group)));
    $('tasks').append(category);
    if(!items.length) { const p = node('p',t('暂无待办事项')); p.className = 'empty'; category.append(p); }
    for(const task of items) {
      const row = node('div',''); row.className = 'row';
      const box = document.createElement('input'); box.type = 'checkbox'; box.checked = task.checked;
      box.setAttribute('aria-label',t('完成并归档')+' '+task.text);
      box.onchange = () => { box.checked = task.checked; change('done',{line:task.line}); };
      const more = node('button','···'); more.title = t('编辑、排序或删除'); more.setAttribute('aria-label',more.title+' '+task.text);
      more.onclick = () => edit(task,items);
      editable(row, () => edit(task,items));
      row.append(box,node('span',task.text),more); category.append(row);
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
  if(!items.length) $('records').append(node('small',t('当天还没有完成记录')));
  for(const record of items) {
    const row = node('div',''); row.className = 'row';
    const undo = node('button',t('撤销')); undo.onclick = () => change('undo',{line:record.line});
    editable(row, () => edit(record,[]));
    row.append(node('small',record.stamp.slice(11)+' · '+categoryName(record.group)),node('span',record.text),undo);
    $('records').append(row);
  }
}
function render(next) {
  if($('daily').inert) $('message').hidden = true;
  state = next; setLanguage(next.language); theme(); $('daily').inert = false;
  const f = next.fields;
  const field = key => f[key] || t('待设定');
  $('north').textContent = f['主轴标题'] || f['长期事业'] || t('长期主轴');
  $('wide').textContent = field('知识广度'); $('deep').textContent = f['纵向能力'] || field('长期打磨的手艺');
  $('focus').textContent = t('当前突破口')+' · '+field('当前重点补齐的能力');
  $('directions').replaceChildren(...next.directions.map(t=>node('li',t)));
  $('dimensions').replaceChildren(...dimensions.map(k=>{ const div = node('div',''); div.append(node('dt',t(k)),node('dd',field(k))); return div; }));
  $('goal').textContent = f['阶段目标'] || t('尚未设定阶段目标');
  const ratio = /^(\d+)\s*\/\s*(\d+)$/.exec(f['进度'] || '');
  $('ratio').textContent = f['进度'] || ''; $('missionTrack').hidden = !ratio;
  if(ratio) $('missionTrack').firstChild.style.width = Math.min(100,100*Number(ratio[1])/Math.max(1,Number(ratio[2])))+'%';
  $('miniFocus').textContent = field('当前重点补齐的能力'); $('miniGoal').textContent = f['阶段目标'] || f['反馈机制'] || '';
  $('minimal').hidden = !next.compact; $('strategy').hidden = next.compact;
  $('dailyLoop').hidden = next.compact;
  pressed('compact',next.compact); pressed('full',!next.compact); pressed('pin',next.pinned);
  const done = next.logs.filter(t=>t.stamp.startsWith(next.today)).length;
  const total = done+next.tasks.length;
  $('count').textContent = done+'/'+total+' '+t('已完成'); $('progress').style.width = (total ? done/total*100 : 0)+'%';
  $('file').textContent = next.file; $('key').textContent = next.key;
  $('category').replaceChildren(...options(next.categories,$('category').value));
  const loop = next.hasLoop ? next.loop : ['学习','实践','反馈','认知升级'].map(t);
  $('loopSteps').replaceChildren(...loop.map(v=>node('li',v)));
  $('miniDetail').hidden = !$('miniGoal').textContent;
  actions();
  for(const block of document.querySelectorAll('.editable')) block.title = t('双击编辑，或聚焦后按 F2');
}
function edit(task,siblings) {
  editing = task; editSource = state.sourceID; $('editStatus').textContent = ''; editRevision = state.revision; confirmDelete = false; $('delete').textContent = t('删除');
  $('itemTitle').textContent = t(task.stamp ? '编辑完成记录' : '编辑行动');
  $('editor').querySelector('.tools').hidden = Boolean(task.stamp);
  $('editText').value = task.text;
  $('editGroup').replaceChildren(...options([...new Set([...state.categories,task.group])],task.group));
  $('editGroup').value = task.group; $('up').disabled = siblings[0] === task; $('down').disabled = siblings.at(-1) === task;
  $('editor').showModal();
}
for(const k of ['pin','compact','full','source']) $(k).onclick = () => send(k);
$('todoTab').onclick = () => { logView = false; actions(); };
$('logTab').onclick = () => { logView = true; actions(); };
$('dates').onchange = records;
$('add').onsubmit = e => { e.preventDefault(); if($('entry').value.trim()) change('add',{text:$('entry').value,group:$('category').value}); };
$('editForm').onsubmit = e => { e.preventDefault(); change(editing.stamp ? 'editLog' : 'edit',{text:$('editText').value,group:$('editGroup').value,line:editing.line},editRevision); };
for(const k of ['up','down']) $(k).onclick = () => change(k,{line:editing.line},editRevision);
$('delete').onclick = () => { if(confirmDelete) change('delete',{line:editing.line},editRevision); else { confirmDelete = true; $('delete').textContent = t('确认删除'); } };
$('cancel').onclick = () => $('editor').close();

$('language').onclick = () => send('language',{language:lang === 'zh' ? 'en' : 'zh'});
let settingsSection = '';
function settingField(label, control) {
  const wrapper = node('label', t(label));
  wrapper.append(control);
  $('settingsFields').append(wrapper);
}
function beginSettings(section) {
  settingsSection = section;
  editRevision = state.revision;
  editSource = state.sourceID;
  $('settingsTitle').textContent = t(section);
  $('settingsFields').replaceChildren();
  $('settingsError').textContent = '';
}
function editSection(section, focusKey) {
  beginSettings(section);
  if(state.sectionFields[section]) {
    for(const key of state.sectionFields[section]) {
      const input = document.createElement('input');
      input.dataset.field = key;
      input.value = state.fields[key] ?? '';
      const label = section === 'T 型能力图' && key === '当前重点补齐的能力' ? '当前突破口' : key;
      settingField(label,input);
    }
  } else {
    const area = document.createElement('textarea');
    const values = section === '中长期方向' ? state.directions :
      (state.hasLoop ? state.loop : ['学习','实践','反馈','认知升级'].map(t));
    area.value = values.join('\n');
    settingField('每行一项',area);
  }
  $('settings').showModal();
  if(focusKey) $('settingsFields').querySelector('[data-field="'+focusKey+'"]').focus();
}
for(const block of document.querySelectorAll('[data-section]')) {
  editable(block, () => editSection(block.dataset.section));
}
editable($('focus'), () => editSection('T 型能力图', '当前重点补齐的能力'));
editable($('miniFocus'), () => editSection('六个维度', '当前重点补齐的能力'));
editable($('miniDetail'), () => editSection(state.fields['阶段目标'] ? '阶段目标' : '六个维度'));
editable($('taskHeader'), () => manageCategory());
editable($('todo'), () => manageCategory());
function manageCategory(group) {
  beginSettings('管理分类');
  const action = document.createElement('select');
  for(const [op,key] of [['addCategory','新增分类'],['renameCategory','重命名'],['removeCategory','删除']]) {
    const option = node('option',t(key)); option.value = op; action.append(option);
  }
  action.id = 'categoryOperation';
  settingField('选择操作',action);
  const target = document.createElement('select');
  target.id = 'categoryTarget'; target.replaceChildren(...options(state.categories));
  settingField('当前分类',target);
  const name = document.createElement('input');
  name.id = 'categoryName';
  settingField('分类名称',name);
  function update() {
    target.parentElement.hidden = action.value === 'addCategory';
    name.parentElement.hidden = action.value === 'removeCategory';
    name.required = action.value !== 'removeCategory';
    name.value = action.value === 'renameCategory' ? target.value : '';
    $('settingsError').textContent = '';
  }
  if(state.categories.includes(group)) {
    action.value = 'renameCategory';
    target.value = group;
  }
  action.onchange = target.onchange = update; update();
  $('settings').showModal();
}
$('settingsForm').onsubmit = e => {
  e.preventDefault();
  if(settingsSection === '管理分类') {
    change($('categoryOperation').value,{group:$('categoryTarget').value,text:$('categoryName').value},editRevision);
  } else {
    const values = {};
    for(const input of $('settingsFields').querySelectorAll('[data-field]')) values[input.dataset.field] = input.value;
    const text = $('settingsFields').querySelector('textarea')?.value ?? '';
    const items = text.split('\n').map(s=>s.trim()).filter(Boolean);
    change('section',{group:settingsSection,values,items},editRevision);
  }
};
$('settingsCancel').onclick = () => $('settings').close();
