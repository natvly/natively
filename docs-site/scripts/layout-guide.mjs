import {escapeHtml} from './template.mjs';

const platform = 'iOS 26.4 Simulator';
const captures = {
  contact: ['Finished contact row', 'Maya Chen and Design lead sit between a pale blue MC avatar and the trailing ellipsis action.', 390, 121],
  name: ['Name only', 'Maya Chen starts at the upper-left edge of the outlined area.', 320, 68],
  padding: ['Name inset from the edge', 'Maya Chen sits down and to the right of the upper-left edge, with space on both sides.', 320, 68],
  row: ['Avatar and name side by side', 'The MC avatar and Maya Chen sit next to each other with their vertical centers aligned.', 320, 84],
  column: ['Name above the subtitle', 'Maya Chen and Design lead share the same leading edge beside the centered avatar.', 320, 84],
  overflow: ['Before · no flexible child', 'The long name extends beyond the outlined row. The trailing action is outside the visible area.', 390, 84],
  ellipsis: ['After · Expanded and ellipsis', 'The long name ends with an ellipsis, and the trailing action fits inside the outlined row.', 390, 84],
  flexible: ['Flexible · loose fit', 'The action sits near the short name, leaving unused space at the trailing edge.', 390, 84],
  expanded: ['Expanded · tight fit', 'The text column fills the remaining width, moving the action to the trailing edge.', 390, 84],
  'axis-row': ['Row', 'Tiles A, B, and C run from left to right, along the horizontal main axis.', 320, 130],
  'axis-column': ['Column', 'Tiles A, B, and C stack from top to bottom, along the vertical main axis.', 320, 130],
  start: ['start', 'The three tiles sit together at the left edge.', 320, 68],
  center: ['center', 'The three tiles sit together in the middle, with an equal margin on both sides.', 320, 68],
  'space-between': ['spaceBetween', 'The first and last tiles sit at opposite edges, with equal gaps between tiles.', 320, 68],
  grid: ['GridView.builder', 'Six numbered tiles form two rows of three.', 320, 122],
  stack: ['Stack and Positioned', 'A small green status dot overlaps the lower-right corner of the MC avatar.', 320, 88],
  list: ['ListView.builder', 'The Tasks screen shows Plan the trip, Book a train, and Pack a bag in three numbered rows.', 390, 212],
};

const tree = [
  ['Padding', '16 horizontal and 12 vertical', [
    ['Row', '12 between children', [
      ['ContactAvatar', 'initials badge', [
        ['Container', '40 × 40 rounded box', [
          ['Center', '', [['Text', 'MC']]],
        ]],
      ]],
      ['Expanded', 'remaining width', [
        ['Column', 'start aligned, 2 between labels', [
          ['Text', 'name'],
          ['Text', 'subtitle'],
        ]],
      ]],
      ['IconButton', 'contact details', [['Icon.adaptive', 'ellipsis']]],
    ]],
  ]],
];

function widgetTree(nodes) {
  return `<ul role="list">${nodes.map(([widget, label, children]) =>
    `<li><code>${widget}</code>${label ? ` <span>${label}</span>` : ''}${children ? widgetTree(children) : ''}</li>`).join('')}</ul>`;
}

function capture(id, {eager = false} = {}) {
  const [caption, alt, width, height] = captures[id];
  return `<figure class="layout-figure layout-capture">
    <figcaption><strong>${escapeHtml(caption)}</strong><span>${platform}</span></figcaption>
    <img src="/assets/layout-guide/${id}.webp" width="${width}" height="${height}" alt="${escapeHtml(alt)}"${eager ? '' : ' loading="lazy"'}>
  </figure>`;
}

function captureGroup(ids, layout = 'layout-pair') {
  return `<div class="${layout}">${ids.map((id) => capture(id)).join('')}</div>`;
}

const figures = {
  overview: () => `<div class="layout-pair layout-overview">
    ${capture('contact', {eager: true})}
    <figure class="layout-figure layout-tree">
      <figcaption>ContactRow widget tree diagram</figcaption>
      ${widgetTree(tree)}
    </figure>
  </div>`,
  overflow: () => captureGroup(['overflow', 'ellipsis']),
  fit: () => captureGroup(['flexible', 'expanded']),
  alignment: () => captureGroup(['start', 'center', 'space-between'], 'layout-alignment'),
  list: () => capture('list'),
};

const steps = {
  name: 'name',
  padding: 'padding',
  row: 'row',
  column: 'column',
  finished: 'contact',
  'axis-row': 'axis-row',
  'axis-column': 'axis-column',
  grid: 'grid',
  stack: 'stack',
};

function snippet(source, id) {
  const start = `// docs:begin ${id}`;
  const end = `// docs:end ${id}`;
  const startLine = source.indexOf(start);
  const endLine = source.indexOf(end, startLine);
  if (startLine < 0 || endLine < 0) throw new Error(`Missing layout snippet ${id}`);

  const lines = source.slice(startLine + start.length, endLine).trimEnd().slice(1).split('\n');
  const indent = Math.min(...lines.filter((line) => line.trim()).map((line) => line.match(/^\s*/)[0].length));
  return lines.map((line) => line.slice(indent)).join('\n');
}

export function layoutGuideExtension({read, codeBlock}) {
  function excerpt(id) {
    const file = id === 'finished' ? 'contact_row.dart' : 'layout_steps.dart';
    const code = snippet(read(`docs-site/examples/${file}`), id);
    return codeBlock(code, 'dart', 'Dart excerpt');
  }

  return {
    name: 'layoutGuide',
    level: 'block',
    tokenizer(source) {
      const match = /^\{\{layout-(figure|step|excerpt):([a-z-]+)\}\}(?:\n|$)/.exec(source);
      if (match) {
        const [raw, kind, id] = match;
        return {type: 'layoutGuide', raw, kind, id};
      }
    },
    renderer({kind, id}) {
      if (kind === 'figure' && Object.hasOwn(figures, id)) return figures[id]();
      if (kind === 'excerpt') return excerpt(id);
      if (kind === 'step' && Object.hasOwn(steps, id)) {
        return `<div class="layout-pair layout-lesson">
          ${capture(steps[id])}
          ${excerpt(id)}
        </div>`;
      }
      throw new Error(`Unknown layout guide visual: ${kind} ${id}`);
    },
  };
}
