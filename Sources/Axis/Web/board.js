'use strict';
const $ = id => document.getElementById(id);
const send = (op, payload = {}) => window.webkit.messageHandlers.axis.postMessage({op, ...payload});

const THEME_GROUPS = [
  {
    label: '高醒目浅色',
    items: [
      {id: 'warm-paper', name: 'Warm Paper', swatch: '#C84B1F'},
      {id: 'sage-mist', name: 'Sage Mist', swatch: '#186A45'},
      {id: 'latte-cream', name: 'Latte Cream', swatch: '#A95610'},
      {id: 'studio-slate', name: 'Studio Slate', swatch: '#303642'}
    ]
  },
  {
    label: '高醒目暗黑',
    items: [
      {id: 'signal-amber', name: 'Signal Amber', swatch: '#FF6B2B'},
      {id: 'forest-pine', name: 'Forest Pine', swatch: '#BEF264'},
      {id: 'espresso-gold', name: 'Espresso Gold', swatch: '#F5B062'},
      {id: 'obsidian-paper', name: 'Obsidian Paper', swatch: '#EDE4D5'}
    ]
  }
];

function options(groups, selected) {
  return groups.map(g => { const o = node('option',categoryName(g)); o.value = g; o.selected = g === selected; return o; });
}
const dimensions = ['长期打磨的手艺','当前重点补齐的能力','学习方式','内容生产方式','反馈机制','长期事业'];
let state, editing, editSource, editRevision, logView = false, confirmDelete = false, busy = false;
let appliedCustomKeys = [];

function applyTheme(themeId, customTheme) {
  const root = document.documentElement;
  for(const k of appliedCustomKeys) root.style.removeProperty(k);
  appliedCustomKeys = [];
  if(themeId === 'custom' && customTheme && customTheme.tokens) {
    root.dataset.theme = customTheme.mode === 'light' ? 'warm-paper' : 'signal-amber';
    for(const [k, v] of Object.entries(customTheme.tokens)) {
      if(k.startsWith('--')) {
        root.style.setProperty(k, String(v));
        appliedCustomKeys.push(k);
      }
    }
  } else {
    root.dataset.theme = themeId || 'warm-paper';
  }
  renderThemeMenu(themeId || 'warm-paper', customTheme);
}

function renderThemeMenu(activeId, customTheme) {
  const menu = $('themeMenu');
  menu.replaceChildren();
  THEME_GROUPS.forEach((group, idx) => {
    if(idx > 0) { const sep = node('div',''); sep.className = 'theme-sep'; menu.append(sep); }
    const heading = node('div', t(group.label));
    heading.className = 'theme-group-label';
    menu.append(heading);
    for(const item of group.items) {
      const btn = node('button','');
      btn.type = 'button';
      btn.className = 'theme-option';
      btn.setAttribute('role', 'menuitemradio');
      btn.setAttribute('aria-checked', String(activeId === item.id));
      const chk = node('span', activeId === item.id ? '✓' : ''); chk.className = 'opt-check';
      const sw = node('span',''); sw.className = 'opt-swatch'; sw.style.background = item.swatch;
      const nm = node('span', item.name); nm.className = 'opt-name';
      btn.append(chk, sw, nm);
      btn.onclick = () => { closeThemeMenu(); send('setTheme', {theme: item.id}); };
      menu.append(btn);
    }
  });
  const sep = node('div',''); sep.className = 'theme-sep'; menu.append(sep);
  if(customTheme) {
    const btn = node('button','');
    btn.type = 'button';
    btn.className = 'theme-option';
    const chk = node('span', activeId === 'custom' ? '✓' : ''); chk.className = 'opt-check';
    const sw = node('span',''); sw.className = 'opt-swatch'; sw.style.background = customTheme.tokens?.['--accent'] || 'var(--accent)';
    const nm = node('span', customTheme.name || t('自定义主题')); nm.className = 'opt-name';
    btn.append(chk, sw, nm);
    btn.onclick = () => { closeThemeMenu(); send('setTheme', {theme: 'custom'}); };
    menu.append(btn);
  }
  const imp = node('button','');
  imp.type = 'button';
  imp.className = 'theme-option';
  const sp = node('span','+'); sp.className = 'opt-check';
  const nm = node('span', t('导入主题…')); nm.className = 'opt-name';
  imp.append(sp, nm);
  imp.onclick = () => { closeThemeMenu(); send('importTheme'); };
  menu.append(imp);
}

function closeThemeMenu() {
  $('themeMenu').hidden = true;
  $('themeBtn').setAttribute('aria-expanded', 'false');
}

$('themeBtn').onclick = e => {
  e.stopPropagation();
  const next = $('themeMenu').hidden;
  $('themeMenu').hidden = !next;
  $('themeBtn').setAttribute('aria-expanded', String(next));
};
document.addEventListener('click', e => {
  if(!$('themeMenu').hidden && !e.target.closest('.theme-picker')) closeThemeMenu();
});

function node(tag, text) { const el = document.createElement(tag); el.textContent = text; return el; }
function pressed(id,on) { $(id).setAttribute('aria-pressed',on); }
let toastTimer = null;
function dismissMessage() {
  clearTimeout(toastTimer);
  toastTimer = null;
  $('message').hidden = true;
}
$('message').onclick = dismissMessage;
function toast(message) {
  clearTimeout(toastTimer);
  $('message').hidden = false;
  $('message').textContent = message;
  toastTimer = setTimeout(dismissMessage, 4500);
}
window.toast = toast;
function notice(message) {
  clearTimeout(toastTimer);
  if($('editor').open) $('editStatus').textContent = message + ' ' + t('关闭后可重新打开编辑。');
  if($('settings').open) $('settingsError').textContent = message;
  busy = false;
  $('message').hidden = false;
  $('message').textContent = message;
}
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
function closeContextMenu() {
  $('contextMenu').hidden = true;
}
function openContextMenu(x, y, targetEl) {
  const menu = $('contextMenu');
  menu.replaceChildren();
  const addItem = (label, onClick, kbd = '', primary = false) => {
    const btn = node('button', '');
    btn.type = 'button';
    btn.className = primary ? 'ctx-item ctx-primary' : 'ctx-item';
    btn.setAttribute('role', 'menuitem');
    btn.append(node('span', label));
    if(kbd) { const k = node('span', kbd); k.className = 'ctx-kbd'; btn.append(k); }
    btn.onclick = () => { closeContextMenu(); onClick(); };
    menu.append(btn);
  };
  const addSep = () => { const s = node('div', ''); s.className = 'ctx-sep'; menu.append(s); };

  const editableEl = targetEl?.closest?.('.editable');
  if(editableEl && editableEl._editOpen) {
    const lbl = editableEl._editLabel ? editableEl._editLabel() : t('编辑此区块');
    addItem(lbl, () => { if(state && !busy) editableEl._editOpen(); }, 'F2', true);
    addSep();
  }
  addItem(t('添加 Markdown 区块…'), () => openAppendEditor());
  addItem(t('在文本编辑器打开 Markdown'), () => send('source'), '⌘E');
  addItem(t('选择 Markdown 文件…'), () => send('choose'), '⌘O');
  addItem(t('新建看板窗口…'), () => send('newWindow'), '⌘N');
  addItem(t('选择归档目录…'), () => send('chooseArchive'));
  addSep();
  const multi = (state?.windowCount || 1) > 1;
  addItem(t(multi ? '隐藏此窗口' : '隐藏看板'), () => send('hide'), multi ? '' : (state?.key || '⌘H'));
  if(multi) {
    addItem(t('关闭此看板窗口'), () => send('closeWindow'), '⌘W');
  }
  addItem(t('偏好设置…'), () => openAppSettingsDialog(), '⌘,');

  menu.hidden = false;
  const pad = 8;
  const w = menu.offsetWidth || 220;
  const h = menu.offsetHeight || 200;
  menu.style.left = Math.min(Math.max(pad, x), window.innerWidth - w - pad) + 'px';
  menu.style.top = Math.min(Math.max(pad, y), window.innerHeight - h - pad) + 'px';
}
document.addEventListener('contextmenu', e => {
  if(e.target.closest('input,textarea,select')) return;
  e.preventDefault();
  closeThemeMenu();
  openContextMenu(e.clientX, e.clientY, e.target);
});
document.addEventListener('click', e => {
  if(!$('contextMenu').hidden && !e.target.closest('#contextMenu')) closeContextMenu();
});
document.addEventListener('keydown', e => {
  if(e.key === 'Escape') { closeContextMenu(); closeThemeMenu(); }
});
document.addEventListener('scroll', closeContextMenu, true);
window.addEventListener('blur', closeContextMenu);

function editable(block, open, labelFn) {
  block.tabIndex = 0;
  block.classList.add('editable');
  block._editOpen = open;
  block._editLabel = labelFn;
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
  const allGroups = [...new Set([...ungrouped,...state.categories,...state.tasks.map(t => t.group)])];
  const emptyGroups = [];
  for(const group of allGroups) {
    const items = state.tasks.filter(t => t.group === group);
    if(!items.length) {
      emptyGroups.push(group);
      continue;
    }
    const category = node('section','');
    category.className = 'category-block';
    editable(category, () => manageCategory(group), () => t('管理分类') + ' · ' + categoryName(group));
    const head = node('div',''); head.className = 'category-head';
    const count = node('span', String(items.length)); count.className = 'cat-count';
    head.append(node('h3', categoryName(group)), count);
    category.append(head);
    $('tasks').append(category);
    for(const task of items) {
      const row = node('div',''); row.className = 'row';
      const box = document.createElement('input'); box.type = 'checkbox'; box.checked = task.checked;
      box.setAttribute('aria-label',t('完成并归档')+' '+task.text);
      box.onchange = () => {
        if(busy) { box.checked = task.checked; return; }
        box.checked = true;
        row.classList.add('completing');
        setTimeout(() => change('done',{line:task.line}), 200);
      };
      const more = node('button','···'); more.title = t('编辑、排序或删除'); more.setAttribute('aria-label',more.title+' '+task.text);
      more.onclick = () => edit(task,items);
      editable(row, () => edit(task,items), () => t('编辑行动'));
      row.append(box,node('span',task.text),more); category.append(row);
    }
  }
  if(emptyGroups.length) {
    const strip = node('div',''); strip.className = 'empty-categories';
    for(const group of emptyGroups) {
      const chip = node('button', categoryName(group) + ' · 0');
      chip.type = 'button';
      chip.className = 'empty-chip';
      chip.title = t('管理分类');
      chip.onclick = () => { if(state && !busy) manageCategory(group); };
      strip.append(chip);
    }
    $('tasks').append(strip);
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
    if(record.line >= 0) {
      const undo = node('button',t('撤销')); undo.onclick = () => change('undo',{line:record.line});
      editable(row, () => edit(record,[]), () => t('编辑完成记录'));
      row.append(node('small',record.stamp.slice(11)+' · '+categoryName(record.group)),node('span',record.text),undo);
    } else {
      const badge = node('span',t('已归档')); badge.className = 'archived-badge';
      row.append(node('small',record.stamp.slice(11)+' · '+categoryName(record.group)),node('span',record.text),badge);
    }
    $('records').append(row);
  }
}
const openDetails = new Set();
const closedDetails = new Set();

function render(next) {
  if($('daily').inert) $('message').hidden = true;
  state = next; setLanguage(next.language); applyTheme(next.theme, next.customTheme); $('daily').inert = false;
  pressed('compact',next.compact); pressed('full',!next.compact); pressed('pin',next.pinned);

  const done = next.logs.filter(t=>t.stamp.startsWith(next.today)).length;
  const total = done+next.tasks.length;
  $('count').textContent = done+'/'+total;
  $('progress').style.width = (total ? done/total*100 : 0)+'%';
  $('category').replaceChildren(...options(next.categories,$('category').value));
  actions();

  // Park the live Todo card safely before re-rendering dynamic Markdown canvas
  $('todoHome').append($('daily'));
  const canvas = $('canvas');
  canvas.replaceChildren();

  const bodyLines = (next.bodyMarkdown || '').split('\n');
  const ctx = {
    todoSectionName: next.todoSectionName || '今日待办',
    hasTodoSection: Boolean(next.hasTodoSection),
    todoRendered: false,
    insideDetails: false
  };
  const blocks = AxisMD.parseBlocks(bodyLines, next.bodyStartLine || 0, ctx);

  if(!blocks.length) {
    const empty = node('div', ''); empty.className = 'empty-canvas';
    empty.append(node('h2', t('空白 Markdown 看板')));
    empty.append(node('p', t('Axis 按你写入的 Markdown 语法实时渲染，零写死板块。写入 # 标题、> 金句、- 待办或 <details> 即可自由定制。')));
    const btns = node('div', ''); btns.className = 'empty-actions';
    const writeBtn = node('button', t('写入内容…')); writeBtn.type = 'button'; writeBtn.className = 'primary';
    writeBtn.onclick = () => openAppendEditor();
    const openBtn = node('button', t('打开源文件')); openBtn.type = 'button';
    openBtn.onclick = () => send('source');
    btns.append(writeBtn, openBtn);
    empty.append(btns);
    canvas.append(empty);
  } else {
    AxisMD.renderBlocks(canvas, blocks, {
      compact: Boolean(next.compact),
      hasTodoSection: Boolean(next.hasTodoSection),
      openDetails,
      closedDetails,
      t,
      bindEdit: (dom, block, title) => {
        editable(dom, () => openBlockEditor(block, title), () => t('编辑') + ' · ' + title);
      },
      mountTodoCard: (title) => {
        $('todoTab').textContent = title || t('今日待办');
        return $('daily');
      }
    });
  }

  if(next.sourcePath) $('obPath').textContent = next.sourcePath;
  if(next.archivePath) $('obArchivePath').textContent = next.archivePath;
  if($('appSettings').open) syncAppSettings(next);
  if(next.showOnboarding && !$('onboarding').open && !$('editor').open && !$('settings').open) {
    $('onboarding').showModal();
  }
}
function syncAppSettings(info) {
  const s = info || state || {};
  if(s.sourcePath) $('prefSourcePath').textContent = s.sourcePath;
  if(s.archivePath) $('prefArchivePath').textContent = s.archivePath;
  if(s.key) $('prefHotKey').textContent = s.key;
  if(typeof s.hideDock === 'boolean') $('prefHideDock').checked = s.hideDock;
  if(typeof s.onceDaily === 'boolean') $('prefOnceDaily').checked = s.onceDaily;
  if(typeof s.launchAtLogin === 'boolean') $('prefLogin').checked = s.launchAtLogin;
}
function openAppSettingsDialog(info) {
  syncAppSettings(info || state);
  if(!$('appSettings').open) $('appSettings').showModal();
}
window.openAppSettings = openAppSettingsDialog;
$('prefChooseSource').onclick = () => send('choose');
$('prefChooseArchive').onclick = () => send('chooseArchive');
$('prefCustomKey').onclick = () => { $('appSettings').close(); openShortcutDialog(state?.key); };
$('prefCopyAgent').onclick = () => { $('appSettings').close(); send('copyAgentPrompt'); };
$('prefHideDock').onchange = () => send('toggleHideDock');
$('prefOnceDaily').onchange = () => send('toggleOnceDaily');
$('prefLogin').onchange = () => send('toggleLaunchAtLogin');
$('prefGuide').onclick = () => { $('appSettings').close(); window.openOnboarding({sourcePath: state?.sourcePath, archivePath: state?.archivePath}); };
$('prefClose').onclick = () => $('appSettings').close();
window.openOnboarding = info => {
  if(typeof info === 'string') { $('obPath').textContent = info; }
  else if(info) {
    if(info.sourcePath) $('obPath').textContent = info.sourcePath;
    if(info.archivePath) $('obArchivePath').textContent = info.archivePath;
  }
  if(!$('onboarding').open) $('onboarding').showModal();
};
$('obChoose').onclick = () => {
  $('onboarding').close();
  send('completeOnboarding');
  send('choose');
};
$('obChooseArchive').onclick = () => {
  send('chooseArchive');
};
$('obStart').onclick = () => {
  $('onboarding').close();
  send('completeOnboarding');
};

const CARBON_KEYS = {
  KeyA:[0,'A'],KeyS:[1,'S'],KeyD:[2,'D'],KeyF:[3,'F'],KeyH:[4,'H'],KeyG:[5,'G'],KeyZ:[6,'Z'],KeyX:[7,'X'],KeyC:[8,'C'],KeyV:[9,'V'],
  KeyB:[11,'B'],KeyQ:[12,'Q'],KeyW:[13,'W'],KeyE:[14,'E'],KeyR:[15,'R'],KeyY:[16,'Y'],KeyT:[17,'T'],
  Digit1:[18,'1'],Digit2:[19,'2'],Digit3:[20,'3'],Digit4:[21,'4'],Digit6:[22,'6'],Digit5:[23,'5'],Equal:[24,'='],Digit9:[25,'9'],Digit7:[26,'7'],Minus:[27,'-'],Digit8:[28,'8'],Digit0:[29,'0'],
  BracketRight:[30,']'],KeyO:[31,'O'],KeyU:[32,'U'],BracketLeft:[33,'['],KeyI:[34,'I'],KeyP:[35,'P'],Enter:[36,'↩'],KeyL:[37,'L'],KeyJ:[38,'J'],Quote:[39,"'"],KeyK:[40,'K'],Semicolon:[41,';'],Backslash:[42,'\\'],Comma:[43,','],Slash:[44,'/'],KeyN:[45,'N'],KeyM:[46,'M'],Period:[47,'.'],Tab:[48,'⇥'],Space:[49,'Space'],Backquote:[50,'`'],
  F5:[96,'F5'],F6:[97,'F6'],F7:[98,'F7'],F3:[99,'F3'],F8:[100,'F8'],F9:[101,'F9'],F11:[103,'F11'],F10:[109,'F10'],F12:[111,'F12'],F4:[118,'F4'],F2:[120,'F2'],F1:[122,'F1']
};
let pendingHotKey = null;
function openShortcutDialog(currentLabel) {
  pendingHotKey = null;
  $('shortcutCapture').textContent = currentLabel || t('请直接按下快捷键组合…');
  $('shortcutError').textContent = '';
  $('shortcutSave').disabled = true;
  if(!$('shortcutDialog').open) $('shortcutDialog').showModal();
  $('shortcutCapture').focus();
}
window.openShortcutRecorder = openShortcutDialog;
$('shortcutCapture').addEventListener('keydown', e => {
  e.preventDefault();
  e.stopPropagation();
  if(['Control','Alt','Shift','Meta'].includes(e.key)) return;
  const mapped = CARBON_KEYS[e.code];
  if(!mapped) {
    $('shortcutError').textContent = t('暂不支持该按键，请使用字母、数字、空格或功能键。');
    return;
  }
  let mods = 0;
  const parts = [];
  if(e.ctrlKey) { mods |= 4096; parts.push('⌃'); }
  if(e.altKey) { mods |= 2048; parts.push('⌥'); }
  if(e.shiftKey) { mods |= 512; parts.push('⇧'); }
  if(e.metaKey) { mods |= 256; parts.push('⌘'); }
  if(!mods) {
    $('shortcutError').textContent = t('请至少按住一个修饰键（⌃ ⌥ ⇧ ⌘）。');
    return;
  }
  parts.push(mapped[1]);
  const labelText = parts.join(' ');
  pendingHotKey = {keyCode: mapped[0], modifiers: mods, label: labelText};
  $('shortcutCapture').textContent = labelText;
  $('shortcutError').textContent = '';
  $('shortcutSave').disabled = false;
});
$('shortcutCancel').onclick = () => $('shortcutDialog').close();
$('shortcutSave').onclick = () => {
  if(!pendingHotKey) return;
  $('shortcutDialog').close();
  send('setCustomHotKey', pendingHotKey);
};
function edit(task,siblings) {
  editing = task; editSource = state.sourceID; $('editStatus').textContent = ''; editRevision = state.revision; confirmDelete = false; $('delete').textContent = t('删除');
  $('itemTitle').textContent = t(task.stamp ? '编辑完成记录' : '编辑行动');
  $('editor').querySelector('.tools').hidden = Boolean(task.stamp);
  $('editText').value = task.text;
  $('editGroup').replaceChildren(...options([...new Set([...state.categories,task.group])],task.group));
  $('editGroup').value = task.group; $('up').disabled = siblings[0] === task; $('down').disabled = siblings.at(-1) === task;
  $('editor').showModal();
}
for(const k of ['pin','compact','full']) $(k).onclick = () => send(k);
document.querySelector('header').addEventListener('mousedown', e => {
  if(e.button !== 0 || e.target.closest('button,input,select,a,.theme-menu')) return;
  send('drag');
});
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
let editingRange = null;
function openBlockEditor(block, title) {
  editingRange = { start: block.startLine, end: block.endLine };
  beginSettings(t('编辑') + ' · ' + title);
  settingsSection = '__block__';
  const area = document.createElement('textarea');
  area.className = 'md-editor-area';
  area.value = block.raw;
  settingField('Markdown 原文（清空保存即可删除该区块）', area);
  $('settings').showModal();
  area.focus();
}
function openAppendEditor() {
  editingRange = null;
  beginSettings(t('添加 Markdown 区块'));
  settingsSection = '__append__';
  const area = document.createElement('textarea');
  area.className = 'md-editor-area';
  area.placeholder = '# 标题\n> 一句金句\n- 列表项\n- 目标 [1/3]';
  settingField('Markdown 内容', area);
  $('settings').showModal();
  area.focus();
}
editable($('taskHeader'), () => manageCategory(), () => t('管理分类'));
editable($('todo'), () => manageCategory(), () => t('管理分类'));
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
  } else if(settingsSection === '__block__' && editingRange) {
    const text = $('settingsFields').querySelector('textarea')?.value ?? '';
    change('replaceLines', {start: editingRange.start, end: editingRange.end, text}, editRevision);
  } else if(settingsSection === '__append__') {
    const text = $('settingsFields').querySelector('textarea')?.value ?? '';
    if(text.trim()) change('appendBody', {text}, editRevision);
  } else {
    const values = {};
    for(const input of $('settingsFields').querySelectorAll('[data-field]')) values[input.dataset.field] = input.value;
    const text = $('settingsFields').querySelector('textarea')?.value ?? '';
    const items = text.split('\n').map(s=>s.trim()).filter(Boolean);
    change('section',{group:settingsSection,values,items},editRevision);
  }
};
$('settingsCancel').onclick = () => $('settings').close();
