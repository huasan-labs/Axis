'use strict';
const english = {
  '主轴 · Axis':'Axis', '展示模式':'Display mode', '完整看板':'Full board','极简模式':'Compact',
  '界面语言':'Interface language','置顶':'Pin','切换窗口置顶':'Toggle always on top',
  '长期主轴':'North Star','编辑':'Edit','中长期方向':'Long-term directions','T 型能力图':'T-shaped skills',
  '知识广度':'Breadth','长期手艺':'Core craft','纵向能力':'Depth','六个维度':'Six dimensions',
  '主轴标题':'North Star title','长期打磨的手艺':'Long-term craft','当前重点补齐的能力':'Current skill focus',
  '学习方式':'Learning method','内容生产方式':'Creative process','反馈机制':'Feedback','长期事业':'Long-term pursuit',
  '阶段目标':'Milestone','进度':'Progress','当前突破口':'Current focus','待设定':'Not set','尚未设定阶段目标':'No milestone yet',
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
