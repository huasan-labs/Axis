'use strict';
/* ==========================================================================
   Axis v2.0 — Pure Markdown Syntax-Driven Renderer + Built-in Mermaid SVG
   Zero hardcoded section names: empty file = empty canvas.
   ========================================================================== */

const AxisMD = (() => {
  function el(tag, className, text) {
    const n = document.createElement(tag);
    if (className) n.className = className;
    if (text !== undefined) n.textContent = text;
    return n;
  }

  // Safe inline Markdown formatting (**bold**, *italic*, `code`, #tag)
  function appendInline(parent, raw) {
    const tokenRe = /(\*\*[^*]+\*\*|`[^`]+`|\*[^*\n]+\*|(?<=^|\s)#[^\s#]+)/g;
    let last = 0, m;
    while ((m = tokenRe.exec(raw)) !== null) {
      if (m.index > last) parent.append(document.createTextNode(raw.slice(last, m.index)));
      const tok = m[0];
      if (tok.startsWith('**')) {
        parent.append(el('strong', '', tok.slice(2, -2)));
      } else if (tok.startsWith('`')) {
        parent.append(el('code', 'md-code', tok.slice(1, -1)));
      } else if (tok.startsWith('*')) {
        parent.append(el('em', '', tok.slice(1, -1)));
      } else if (tok.startsWith('#')) {
        parent.append(el('span', 'md-tag', tok));
      }
      last = tokenRe.lastIndex;
    }
    if (last < raw.length) parent.append(document.createTextNode(raw.slice(last)));
  }

  function parseProgress(text) {
    const ratio = /^(.*?)\s*\[(\d+)\s*\/\s*(\d+)\]\s*$/.exec(text);
    if (ratio) {
      const done = Number(ratio[2]), total = Math.max(1, Number(ratio[3]));
      return { label: ratio[1].trim(), badge: `${ratio[2]}/${ratio[3]}`, pct: Math.min(100, Math.round(100 * done / total)) };
    }
    const pct = /^(.*?)\s*\[(\d{1,3})%\]\s*$/.exec(text);
    if (pct) {
      const val = Math.min(100, Number(pct[2]));
      return { label: pct[1].trim(), badge: `${val}%`, pct: val };
    }
    return null;
  }

  function parseKeyValue(text) {
    if (text.includes('://')) return null;
    const m = /^([^：:\n]{1,18})[：:]\s*(.+)$/.exec(text);
    if (!m) return null;
    return { key: m[1].trim(), value: m[2].trim() };
  }

  // Built-in lightweight Mermaid flowchart LR / TD SVG renderer (zero external deps)
  function renderMermaidSVG(code) {
    const rawLines = code.split('\n').map(s => s.trim()).filter(s => s && !s.startsWith('%%'));
    let dir = 'LR';
    const edgeLines = [];
    for (const line of rawLines) {
      const dirMatch = /^(?:flowchart|graph)\s+(LR|RL|TD|TB)\b/i.exec(line);
      if (dirMatch) {
        dir = dirMatch[1].toUpperCase();
        continue;
      }
      edgeLines.push(line);
    }

    const labels = new Map();
    const order = [];
    const edges = [];

    function registerNode(token) {
      const cleaned = token.trim();
      if (!cleaned) return null;
      const bracket = /^([A-Za-z0-9_\u4e00-\u9fff]+)\s*[\[\(\{]\s*["']?(.+?)["']?\s*[\]\)\}]$/.exec(cleaned);
      const id = bracket ? bracket[1] : cleaned;
      const label = bracket ? bracket[2].trim() : cleaned;
      if (!labels.has(id)) {
        labels.set(id, label);
        order.push(id);
      } else if (bracket) {
        labels.set(id, label);
      }
      return id;
    }

    for (const line of edgeLines) {
      const parts = line.split(/\s*(?:-->|->|==>)\s*/);
      if (parts.length < 2) {
        registerNode(line);
        continue;
      }
      let prev = null;
      for (const p of parts) {
        const id = registerNode(p);
        if (prev && id) edges.push([prev, id]);
        prev = id;
      }
    }

    if (!order.length) {
      const pre = el('pre', 'md-pre');
      pre.append(el('code', '', code));
      return pre;
    }

    const ns = 'http://www.w3.org/2000/svg';
    const svgEl = (tag, attrs = {}) => {
      const n = document.createElementNS(ns, tag);
      for (const [k, v] of Object.entries(attrs)) n.setAttribute(k, String(v));
      return n;
    };

    const isLoop = order.length >= 2 && edges.some(([a, b]) => a === order[order.length - 1] && b === order[0]);
    const isVertical = dir === 'TD' || dir === 'TB';

    const wrap = el('div', 'mermaid-wrap');

    if (!isVertical) {
      const count = order.length;
      const gap = 22;
      const padX = 10;
      const nodeH = 34;
      const topY = 10;
      const widths = order.map(id => {
        const txt = labels.get(id) || id;
        let units = 0;
        for (const ch of txt) units += ch.charCodeAt(0) > 255 ? 12.5 : 7.5;
        return Math.max(66, Math.ceil(units + 24));
      });
      const totalW = widths.reduce((a, b) => a + b, 0) + gap * (count - 1) + padX * 2;
      const totalH = isLoop ? topY + nodeH + 34 : topY + nodeH + 12;

      const svg = svgEl('svg', { viewBox: `0 0 ${totalW} ${totalH}`, class: 'mermaid-svg', role: 'img' });
      const xs = [];
      let curX = padX;
      for (let i = 0; i < count; i++) {
        xs.push(curX);
        const w = widths[i];
        const isHighlight = i === 1 && count >= 3;
        svg.append(svgEl('rect', {
          x: curX, y: topY, width: w, height: nodeH, rx: 8,
          class: isHighlight ? 'mm-node mm-node-accent' : 'mm-node'
        }));
        const t = svgEl('text', {
          x: curX + w / 2, y: topY + nodeH / 2 + 4.5,
          'text-anchor': 'middle', class: isHighlight ? 'mm-text mm-text-accent' : 'mm-text'
        });
        t.textContent = labels.get(order[i]);
        svg.append(t);

        if (i < count - 1) {
          const x1 = curX + w + 3;
          const x2 = curX + w + gap - 4;
          const midY = topY + nodeH / 2;
          svg.append(svgEl('path', {
            d: `M ${x1} ${midY} L ${x2} ${midY} M ${x2 - 4} ${midY - 3.5} L ${x2} ${midY} L ${x2 - 4} ${midY + 3.5}`,
            class: 'mm-edge'
          }));
        }
        curX += w + gap;
      }

      if (isLoop) {
        const startX = xs[count - 1] + widths[count - 1] / 2;
        const endX = xs[0] + widths[0] / 2;
        const y0 = topY + nodeH + 2;
        const yLoop = topY + nodeH + 22;
        svg.append(svgEl('path', {
          d: `M ${startX} ${y0} L ${startX} ${yLoop} Q ${startX} ${yLoop + 4} ${startX - 6} ${yLoop + 4} L ${endX + 6} ${yLoop + 4} Q ${endX} ${yLoop + 4} ${endX} ${yLoop} L ${endX} ${y0 + 3}`,
          class: 'mm-loop'
        }));
        svg.append(svgEl('path', {
          d: `M ${endX - 3.5} ${y0 + 7} L ${endX} ${y0 + 2} L ${endX + 3.5} ${y0 + 7}`,
          class: 'mm-loop-arrow'
        }));
      }

      wrap.append(svg);
      return wrap;
    } else {
      const nodeW = 220, nodeH = 34, gapY = 20, padY = 10, totalW = 260;
      const totalH = order.length * nodeH + (order.length - 1) * gapY + padY * 2;
      const svg = svgEl('svg', { viewBox: `0 0 ${totalW} ${totalH}`, class: 'mermaid-svg', role: 'img' });
      let curY = padY;
      for (let i = 0; i < order.length; i++) {
        const x = (totalW - nodeW) / 2;
        svg.append(svgEl('rect', { x, y: curY, width: nodeW, height: nodeH, rx: 8, class: 'mm-node' }));
        const t = svgEl('text', { x: totalW / 2, y: curY + nodeH / 2 + 4.5, 'text-anchor': 'middle', class: 'mm-text' });
        t.textContent = labels.get(order[i]);
        svg.append(t);
        if (i < order.length - 1) {
          const y1 = curY + nodeH + 2, y2 = curY + nodeH + gapY - 3;
          svg.append(svgEl('path', {
            d: `M ${totalW / 2} ${y1} L ${totalW / 2} ${y2} M ${totalW / 2 - 3.5} ${y2 - 4} L ${totalW / 2} ${y2} L ${totalW / 2 + 3.5} ${y2 - 4}`,
            class: 'mm-edge'
          }));
        }
        curY += nodeH + gapY;
      }
      wrap.append(svg);
      return wrap;
    }
  }

  function renderTChart(code) {
    const items = [];
    for (const raw of code.split('\n')) {
      const s = raw.trim().replace(/^[-*+]\s+/, '');
      if (!s) continue;
      const kv = parseKeyValue(s);
      if (kv) items.push(kv);
      else items.push({ key: '', value: s });
    }
    const diag = el('div', 'diagram');
    if (items[0]) {
      const b = el('div', 'breadth');
      if (items[0].key) b.append(el('small', '', items[0].key));
      b.append(el('strong', '', items[0].value));
      diag.append(b);
    }
    if (items[1]) {
      const d = el('div', 'depth');
      if (items[1].key) d.append(el('small', '', items[1].key));
      d.append(el('strong', '', items[1].value));
      diag.append(d);
    }
    if (items[2]) {
      diag.append(el('div', 't-stem'));
      const f = el('div', 'focus', items[2].key ? `${items[2].key} · ${items[2].value}` : items[2].value);
      diag.append(f);
    }
    return diag;
  }

  function parseBlocks(lines, baseOffset, ctx) {
    const blocks = [];
    let i = 0;

    while (i < lines.length) {
      const raw = lines[i];
      const s = raw.trim();
      if (!s) { i++; continue; }

      // 1. Collapsible <details> block
      if (/^<details\b[^>]*>/i.test(s)) {
        const start = i;
        const isOpen = /\bopen\b/i.test(s);
        let depth = 0, end = i;
        while (end < lines.length) {
          const lineTrim = lines[end].trim();
          if (/^<details\b/i.test(lineTrim)) depth++;
          if (/<\/details>/i.test(lineTrim)) {
            depth--;
            if (depth <= 0) { end++; break; }
          }
          end++;
        }
        const chunk = lines.slice(start, end);
        let title = '详情';
        let innerStart = 1;
        let innerEnd = chunk.length - 1;
        // Extract <summary>...</summary> from first or second line
        const joinedHead = chunk.slice(0, Math.min(3, chunk.length)).join('\n');
        const sumMatch = /<summary>([\s\S]*?)<\/summary>/i.exec(joinedHead);
        if (sumMatch) {
          title = sumMatch[1].trim();
          for (let k = 0; k < chunk.length; k++) {
            if (/<\/summary>/i.test(chunk[k])) { innerStart = k + 1; break; }
          }
        }
        if (innerEnd < innerStart) innerEnd = innerStart;
        const innerLines = chunk.slice(innerStart, innerEnd);
        const children = parseBlocks(innerLines, baseOffset + start + innerStart, { ...ctx, insideDetails: true });
        blocks.push({
          type: 'details', title, open: isOpen, children,
          startLine: baseOffset + start, endLine: baseOffset + end,
          raw: chunk.join('\n')
        });
        i = end;
        continue;
      }

      // 2. Fenced code block (t-chart / mermaid / generic code)
      const fenceMatch = /^(`{3,}|~{3,})\s*([A-Za-z0-9_-]*)\s*$/.exec(s);
      if (fenceMatch) {
        const fence = fenceMatch[1], lang = fenceMatch[2].toLowerCase();
        const start = i;
        i++;
        const body = [];
        while (i < lines.length && lines[i].trim() !== fence) {
          body.push(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        blocks.push({
          type: 'fence', lang, code: body.join('\n'),
          startLine: baseOffset + start, endLine: baseOffset + i,
          raw: lines.slice(start, i).join('\n')
        });
        continue;
      }

      // 3. H1 Hero Title
      if (s.startsWith('# ')) {
        blocks.push({
          type: 'h1', text: s.slice(2).trim(),
          startLine: baseOffset + i, endLine: baseOffset + i + 1,
          raw: raw
        });
        i++;
        continue;
      }

      // 4. H2 Section Heading (Syntax-driven Highlight Card: ## **Title**)
      if (s.startsWith('## ')) {
        const rawHeading = s.slice(3).trim();
        const boldMatch = /^\*\*(.+?)\*\*$/.exec(rawHeading);
        const isHighlight = Boolean(boldMatch);
        const heading = boldMatch ? boldMatch[1].trim() : rawHeading;

        if (!ctx.insideDetails && heading === '完成记录' && ctx.hasTodoSection) {
          i++;
          while (i < lines.length) {
            const t = lines[i].trim();
            if (t.startsWith('# ') || t.startsWith('## ') || /^<details\b/i.test(t)) break;
            i++;
          }
          continue;
        }

        if (!ctx.insideDetails && isHighlight) {
          const start = i;
          i++;
          const bodyStart = i;
          while (i < lines.length) {
            const t = lines[i].trim();
            if (t.startsWith('# ') || t.startsWith('## ') || /^<details\b/i.test(t)) break;
            i++;
          }
          const sectionLines = lines.slice(bodyStart, i);
          const hasTasksOrGroups = sectionLines.some(l => /^\s*[-*+]\s+\[([ xX])\]\s+/.test(l) || /^###\s+/.test(l.trim()));
          if ((hasTasksOrGroups || heading === ctx.todoSectionName) && ctx.hasTodoSection && !ctx.todoRendered) {
            ctx.todoRendered = true;
            blocks.push({
              type: 'todo-card', title: heading,
              startLine: baseOffset + start, endLine: baseOffset + i,
              raw: lines.slice(start, i).join('\n')
            });
          } else {
            const children = parseBlocks(sectionLines, baseOffset + bodyStart, { ...ctx, insideDetails: true });
            blocks.push({
              type: 'hero-card', title: heading, children,
              startLine: baseOffset + start, endLine: baseOffset + i,
              raw: lines.slice(start, i).join('\n')
            });
          }
          continue;
        }

        // Backward compatibility: non-bold H2 that contains checkboxes still mounts interactive Todo if no bold card claimed it
        if (!ctx.insideDetails && heading === ctx.todoSectionName && ctx.hasTodoSection && !ctx.todoRendered) {
          const start = i;
          i++;
          while (i < lines.length) {
            const t = lines[i].trim();
            if (t.startsWith('# ') || t.startsWith('## ') || /^<details\b/i.test(t)) break;
            i++;
          }
          ctx.todoRendered = true;
          blocks.push({
            type: 'todo-card', title: heading,
            startLine: baseOffset + start, endLine: baseOffset + i,
            raw: lines.slice(start, i).join('\n')
          });
          continue;
        }

        blocks.push({
          type: 'h2', text: heading,
          startLine: baseOffset + i, endLine: baseOffset + i + 1,
          raw: raw
        });
        i++;
        continue;
      }

      // 5. H3 Subheading
      if (s.startsWith('### ')) {
        blocks.push({
          type: 'h3', text: s.slice(4).trim(),
          startLine: baseOffset + i, endLine: baseOffset + i + 1,
          raw: raw
        });
        i++;
        continue;
      }

      // 6. Horizontal rule
      if (/^(-{3,}|\*{3,}|_{3,})$/.test(s)) {
        blocks.push({ type: 'hr', startLine: baseOffset + i, endLine: baseOffset + i + 1, raw });
        i++;
        continue;
      }

      // 7. Blockquote (Motto / Quote)
      if (s.startsWith('>')) {
        const start = i;
        const quoteLines = [];
        while (i < lines.length && lines[i].trim().startsWith('>')) {
          quoteLines.push(lines[i].trim().replace(/^>\s?/, ''));
          i++;
        }
        blocks.push({
          type: 'quote', lines: quoteLines,
          startLine: baseOffset + start, endLine: baseOffset + i,
          raw: lines.slice(start, i).join('\n')
        });
        continue;
      }

      // 8. Standalone checkboxes outside Todo section -> render Todo Card once
      if (!ctx.insideDetails && /^\s*[-*+]\s+\[([ xX])\]\s+/.test(raw) && ctx.hasTodoSection) {
        const start = i;
        while (i < lines.length && (/^\s*[-*+]\s+\[([ xX])\]\s+/.test(lines[i]) || lines[i].trim() === '')) i++;
        if (!ctx.todoRendered) {
          ctx.todoRendered = true;
          blocks.push({
            type: 'todo-card', title: ctx.todoSectionName,
            startLine: baseOffset + start, endLine: baseOffset + i,
            raw: lines.slice(start, i).join('\n')
          });
        }
        continue;
      }

      // 9. Unordered List (Progress items / Key-Value ledger / Regular bullets)
      if (/^[-*+]\s+/.test(s)) {
        const start = i;
        const items = [];
        while (i < lines.length && /^[-*+]\s+/.test(lines[i].trim())) {
          items.push(lines[i].trim().replace(/^[-*+]\s+/, ''));
          i++;
        }
        const progItems = items.map(parseProgress);
        const kvItems = items.map(parseKeyValue);
        if (progItems.every(Boolean)) {
          blocks.push({
            type: 'progress-list', items: progItems,
            startLine: baseOffset + start, endLine: baseOffset + i,
            raw: lines.slice(start, i).join('\n')
          });
        } else if (items.length >= 2 && kvItems.every(Boolean)) {
          blocks.push({
            type: 'kv-list', items: kvItems,
            startLine: baseOffset + start, endLine: baseOffset + i,
            raw: lines.slice(start, i).join('\n')
          });
        } else {
          blocks.push({
            type: 'bullet-list', items,
            startLine: baseOffset + start, endLine: baseOffset + i,
            raw: lines.slice(start, i).join('\n')
          });
        }
        continue;
      }

      // 10. Plain paragraph
      const start = i;
      const pLines = [];
      while (i < lines.length) {
        const t = lines[i].trim();
        if (!t || t.startsWith('#') || t.startsWith('>') || /^[-*+]\s+/.test(t) || /^(`{3,}|~{3,})/.test(t) || /^<details\b/i.test(t) || /^(-{3,}|\*{3,}|_{3,})$/.test(t)) break;
        pLines.push(t);
        i++;
      }
      blocks.push({
        type: 'paragraph', text: pLines.join('\n'),
        startLine: baseOffset + start, endLine: baseOffset + i,
        raw: lines.slice(start, i).join('\n')
      });
    }

    return blocks;
  }

  function renderBlocks(container, blocks, hooks) {
    let seenCard = false;
    const hasAnyCard = blocks.some(b => b.type === 'todo-card' || b.type === 'hero-card');

    for (const block of blocks) {
      if (block.type === 'todo-card' || block.type === 'hero-card') seenCard = true;

      // Compact mode: keep top # eyebrow + > hero display + all ## **Highlight Cards**
      if (hooks.compact) {
        if (block.type === 'details') continue;
        if (hasAnyCard) {
          const isTopHero = !seenCard && (block.type === 'h1' || block.type === 'quote');
          if (block.type !== 'todo-card' && block.type !== 'hero-card' && !isTopHero) continue;
        }
      }

      let dom = null;

      switch (block.type) {
        case 'h1': {
          dom = el('section', 'zone md-h1-zone');
          const h1 = el('h1', '');
          appendInline(h1, block.text);
          dom.append(h1);
          hooks.bindEdit(dom, block, block.text);
          break;
        }
        case 'h2': {
          dom = el('div', 'zone md-h2-zone');
          const h2 = el('h2', 'md-h2');
          appendInline(h2, block.text);
          dom.append(h2);
          hooks.bindEdit(dom, block, block.text);
          break;
        }
        case 'h3': {
          dom = el('div', 'zone md-h3-zone');
          const h3 = el('h3', 'md-h3');
          appendInline(h3, block.text);
          dom.append(h3);
          hooks.bindEdit(dom, block, block.text);
          break;
        }
        case 'quote': {
          dom = el('blockquote', 'zone md-quote');
          for (const ql of block.lines) {
            const p = el('p', '');
            appendInline(p, ql);
            dom.append(p);
          }
          hooks.bindEdit(dom, block, hooks.t('引用'));
          break;
        }
        case 'bullet-list': {
          dom = el('section', 'zone md-list-zone');
          const ul = el('ul', 'md-bullets');
          for (const item of block.items) {
            const li = el('li', '');
            const span = el('span', '');
            appendInline(span, item);
            li.append(span);
            ul.append(li);
          }
          dom.append(ul);
          hooks.bindEdit(dom, block, hooks.t('列表'));
          break;
        }
        case 'kv-list': {
          dom = el('section', 'zone md-kv-zone');
          const dl = el('dl', 'md-dl');
          for (const kv of block.items) {
            const row = el('div', '');
            row.append(el('dt', '', kv.key));
            const dd = el('dd', '');
            appendInline(dd, kv.value);
            row.append(dd);
            dl.append(row);
          }
          dom.append(dl);
          hooks.bindEdit(dom, block, hooks.t('属性列表'));
          break;
        }
        case 'progress-list': {
          dom = el('section', 'zone md-progress-zone');
          for (const item of block.items) {
            const row = el('div', 'md-prog-item');
            const top = el('div', 'md-prog-top');
            const lbl = el('span', 'md-prog-label');
            appendInline(lbl, item.label);
            const ratio = el('span', 'md-prog-ratio', item.badge);
            top.append(lbl, ratio);
            const track = el('div', 'ref-track');
            const bar = el('b', '');
            bar.style.width = item.pct + '%';
            track.append(bar);
            row.append(top, track);
            dom.append(row);
          }
          hooks.bindEdit(dom, block, hooks.t('进度'));
          break;
        }
        case 'fence': {
          dom = el('section', 'zone md-fence-zone');
          if (block.lang === 't-chart' || block.lang === 'axis-t') {
            dom.append(renderTChart(block.code));
            hooks.bindEdit(dom, block, 'T-Chart');
          } else if (block.lang === 'mermaid') {
            dom.append(renderMermaidSVG(block.code));
            hooks.bindEdit(dom, block, 'Mermaid');
          } else {
            const pre = el('pre', 'md-pre');
            pre.append(el('code', '', block.code));
            dom.append(pre);
            hooks.bindEdit(dom, block, hooks.t('代码块'));
          }
          break;
        }
        case 'details': {
          const det = el('details', 'ref-disclosure');
          const key = `details:${block.title}`;
          if (hooks.openDetails.has(key) || (block.open && !hooks.closedDetails.has(key))) det.open = true;
          det.ontoggle = () => {
            if (det.open) { hooks.openDetails.add(key); hooks.closedDetails.delete(key); }
            else { hooks.openDetails.delete(key); hooks.closedDetails.add(key); }
          };
          const sum = el('summary', '');
          sum.append(el('span', 'ref-title', block.title));
          const right = el('span', 'ref-right');
          right.append(el('span', 'ref-chev', '›'));
          sum.append(right);
          det.append(sum);
          const inner = el('div', 'ref-inner');
          renderBlocks(inner, block.children, { ...hooks, compact: false });
          det.append(inner);
          hooks.bindEdit(det, block, block.title);
          dom = det;
          break;
        }
        case 'todo-card': {
          dom = hooks.mountTodoCard(block.title);
          break;
        }
        case 'hero-card': {
          const card = el('section', 'hero-todo-card hero-generic-card');
          card.append(el('div', 'hero-todo-spine'));
          const head = el('div', 'card-header');
          head.append(el('span', 'hero-card-title', block.title));
          card.append(head);
          const body = el('div', 'card-body hero-generic-body');
          renderBlocks(body, block.children, { ...hooks, compact: false });
          card.append(body);
          hooks.bindEdit(card, block, block.title);
          dom = card;
          break;
        }
        case 'hr': {
          dom = el('hr', 'md-hr');
          break;
        }
        case 'paragraph': {
          dom = el('div', 'zone md-para-zone');
          const p = el('p', 'md-para');
          appendInline(p, block.text);
          dom.append(p);
          hooks.bindEdit(dom, block, hooks.t('段落'));
          break;
        }
      }

      if (dom) container.append(dom);
    }
  }

  return { parseBlocks, renderBlocks };
})();
