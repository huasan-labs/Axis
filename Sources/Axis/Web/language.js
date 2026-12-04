'use strict';
const english = {
  '主轴 · Axis':'Axis', '展示模式':'Display mode', '完整看板':'Full board','极简模式':'Compact',
  '界面语言':'Interface language','置顶':'Pin','切换窗口置顶':'Toggle always on top',
  '主题':'Theme','切换主题':'Switch theme','导入主题…':'Import Theme…','高醒目浅色':'High-Contrast Light','高醒目暗黑':'High-Vis Dark','自定义主题':'Custom Theme',
  '欢迎使用主轴 · Axis':'Welcome to Axis',
  '你的所有长期方向、每日待办与完成归档都只保存在本地单个 Markdown 文件中，无云端账号，兼容 Obsidian 与任意编辑器。':'All your long-term directions, daily actions, and completed logs live in one local Markdown file—no cloud account, compatible with Obsidian and any editor.',
  '当前看板文件（Dashboard.md / Board.md）':'Current Board File (Dashboard.md / Board.md)',
  '随时可按 ⌘O 或点击下方按钮切换到你的 Obsidian 看板文件。':'Press ⌘O or click below anytime to switch to your Obsidian board file.',
  '完成归档目录（近 7 天留在主文件，更早按月归档为 YYYY-MM.md）':'Archive Folder (Last 7 days stay hot; older logs archive monthly as YYYY-MM.md)',
  '默认紧跟主文件同级的 Archive 目录，天然兼容 Obsidian 与云同步，也可随时在「看板 → 选择归档目录…」自定义。':'Defaults to an Archive/ folder next to your board file for Obsidian & cloud sync, or choose any custom folder under Board → Choose Archive Folder…',
  '双击任意区块、聚焦后按 F2，或右键菜单即可编辑内容。':'Double-click any section, press F2 when focused, or right-click to edit.',
  '右键空白或任意区域可快速打开源文件、切换文件或修改快捷键。':'Right-click anywhere to open the Markdown file, switch files, or customize shortcuts.',
  '编辑此区块':'Edit section',
  '在文本编辑器打开 Markdown':'Open Markdown in Editor',
  '选择 Markdown 文件…':'Choose Markdown File…',
  '自定义全局快捷键…':'Custom Global Shortcut…',
  '数据位置与使用引导…':'File Locations & Setup Guide…',
  '隐藏看板':'Hide Board',
  '隐藏此窗口':'Hide This Window',
  '关闭此看板窗口':'Close This Window',
  '新建看板窗口…':'New Board Window…',
  '偏好设置…':'Settings…',
  '偏好设置':'Settings',
  '看板文件':'Board File',
  '按月归档目录':'Monthly Archive Folder',
  '显示 / 隐藏快捷键':'Show / Hide Shortcut',
  '自定义显示 / 隐藏快捷键':'Custom Show / Hide Shortcut',
  '更改…':'Change…',
  '自定义…':'Custom…',
  '仅在菜单栏显示（隐藏 Dock 图标）':'Menu Bar Only (Hide Dock Icon)',
  '每天仅首次启动时自动展示':'Show on First Launch Each Day',
  '登录时启动':'Launch at Login',
  '查看引导':'Setup Guide',
  '完成':'Done',
  'AI 生成看板提示词':'AI Board Prompt',
  '发给 ChatGPT / Gemini / 本地 Agent 使用':'Paste into ChatGPT, Gemini, or local agents',
  '复制提示词':'Copy Prompt',
  '添加 Markdown 区块…':'Add Markdown Block…',
  '添加 Markdown 区块':'Add Markdown Block',
  '空白 Markdown 看板':'Empty Markdown Board',
  'Axis 按你写入的 Markdown 语法实时渲染，零写死板块。写入 # 标题、> 金句、- 待办或 <details> 即可自由定制。':'Axis renders purely from your Markdown syntax with zero hardcoded sections. Write # Title, > Quote, - [ ] Tasks, or <details> to build your own board.',
  '写入内容…':'Start Writing…',
  '打开源文件':'Open Source File',
  'Markdown 原文（清空保存即可删除该区块）':'Raw Markdown (clear and save to delete block)',
  'Markdown 内容':'Markdown Content',
  '引用':'Quote',
  '列表':'List',
  '属性列表':'Properties',
  '代码块':'Code Block',
  '段落':'Paragraph',
  '全局快捷键（默认 ⌃ ⌥ Space）随时呼出或隐藏看板。':'Use the global shortcut (default ⌃ ⌥ Space) to toggle Axis anywhere.',
  '选择主文件…':'Choose Board…',
  '选择归档目录…':'Choose Archive…',
  '已归档':'Archived',
  '开始使用':'Get Started',
  '自定义全局快捷键':'Custom Global Shortcut',
  '按下至少包含一个修饰键（⌃ ⌥ ⇧ ⌘）的快捷键组合，松开后点击保存生效。':'Press a shortcut with at least one modifier (⌃ ⌥ ⇧ ⌘), then click Save.',
  '请直接按下快捷键组合…':'Press desired shortcut…',
  '暂不支持该按键，请使用字母、数字、空格或功能键。':'Key not supported. Use letters, digits, Space, or F-keys.',
  '请至少按住一个修饰键（⌃ ⌥ ⇧ ⌘）。':'Hold at least one modifier key (⌃ ⌥ ⇧ ⌘).',
  '长期主轴':'North Star','编辑':'Edit','中长期方向':'Long-term directions','T 型能力图':'T-shaped skills',
  '知识广度':'Breadth','长期手艺':'Core craft','纵向能力':'Depth','六个维度':'Six dimensions','6 项':'6 items',
  '主轴标题':'North Star title','长期打磨的手艺':'Long-term craft','当前重点补齐的能力':'Current skill focus',
  '学习方式':'Learning method','内容生产方式':'Creative process','反馈机制':'Feedback','长期事业':'Long-term pursuit',
  '阶段目标':'Milestone','进度':'Progress','当前突破口':'Current focus','待设定':'Not set','+ 设定阶段目标':'+ Set milestone',
  '今日待办':'Daily actions','任务视图':'Task view','完成记录':'History','管理分类':'Manage categories',
  '暂无待办事项':'No pending actions','完成并归档':'Complete and archive','编辑、排序或删除':'Edit, reorder or delete',
  '新增任务类别':'New task category','新增任务…':'New action…','新增任务内容':'New task text','添加任务':'Add task',
  '记录日期':'Date','当天还没有完成记录':'No completed actions on this date','撤销':'Undo','每日闭环':'Daily loop',
  '本地 Markdown':'Local Markdown','用文本编辑打开 Markdown':'Open Markdown in TextEdit',
  '双击编辑，或聚焦后按 F2':'Double-click to edit, or focus and press F2','编辑完成记录':'Edit completed action',
  '编辑行动':'Edit action','任务内容':'Task','任务类别':'Category','上移':'Move up','下移':'Move down','删除':'Delete',
  '确认删除':'Confirm deletion','取消':'Cancel','保存':'Save','待分类':'Uncategorized','已完成':'done',
  '每行一项':'One item per line','新增分类':'Add category','重命名':'Rename','分类名称':'Category name',
  '选择操作':'Action','当前分类':'Current category','关闭后可重新打开编辑。':'Close and reopen to edit the latest version.',
  '学习':'Learn','实践':'Practice','反馈':'Feedback','认知升级':'Reflect'
};
let lang = 'zh';
function t(key) { return lang === 'en' ? (english[key] ?? key) : key; }
const staticLabels = [];
const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
while (walker.nextNode()) {
  const n = walker.currentNode, key = n.nodeValue.trim();
  if(Object.hasOwn(english,key)) staticLabels.push(() => { n.nodeValue = t(key); });
}
for(const el of document.querySelectorAll('[title],[aria-label],[placeholder]')) {
  for(const attr of ['title','aria-label','placeholder']) {
    const key = el.getAttribute(attr);
    if(key && Object.hasOwn(english,key)) staticLabels.push(() => el.setAttribute(attr,t(key)));
  }
}
function setLanguage(value) {
  lang = value === 'en' ? 'en' : 'zh';
  document.documentElement.lang = lang === 'en' ? 'en' : 'zh-CN';
  document.title = t('主轴 · Axis');
  staticLabels.forEach(apply => apply());
  document.getElementById('language').textContent = lang === 'zh' ? 'EN' : '中文';
}
function categoryName(group) {
  const labels = {learn:['学习','Learn'], build:['构建','Build'], publish:['发布','Publish']};
  if(Object.hasOwn(labels,group)) return labels[group][lang === 'en' ? 1 : 0];
  return group === '待分类' ? t(group) : group;
}
