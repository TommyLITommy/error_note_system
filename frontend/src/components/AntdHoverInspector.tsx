import React, { useEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'

/**
 * Ant Design className → 组件名映射（按前缀长度降序匹配，优先更具体的类）
 */
const ANTD_CLASS_MAP: Record<string, string> = {
  'ant-layout-sider': 'Layout.Sider',
  'ant-layout-header': 'Layout.Header',
  'ant-layout-content': 'Layout.Content',
  'ant-layout-footer': 'Layout.Footer',
  'ant-layout': 'Layout',
  'ant-btn': 'Button',
  'ant-card': 'Card',
  'ant-tag': 'Tag',
  'ant-tabs': 'Tabs',
  'ant-menu': 'Menu',
  'ant-select': 'Select',
  'ant-select-dropdown': 'Select (下拉)',
  'ant-input-number': 'InputNumber',
  'ant-input-affix-wrapper': 'Input',
  'ant-input': 'Input',
  'ant-textarea': 'Input.TextArea',
  'ant-modal': 'Modal',
  'ant-modal-root': 'Modal',
  'ant-modal-wrap': 'Modal',
  'ant-modal-mask': 'Modal (遮罩)',
  'ant-form': 'Form',
  'ant-form-item': 'Form.Item',
  'ant-radio-group': 'Radio.Group',
  'ant-radio-wrapper': 'Radio',
  'ant-radio-button-wrapper': 'Radio.Button',
  'ant-radio': 'Radio',
  'ant-checkbox-wrapper': 'Checkbox',
  'ant-checkbox': 'Checkbox',
  'ant-switch': 'Switch',
  'ant-alert': 'Alert',
  'ant-badge': 'Badge',
  'ant-spin': 'Spin',
  'ant-empty': 'Empty',
  'ant-pagination': 'Pagination',
  'ant-progress': 'Progress',
  'ant-divider': 'Divider',
  'ant-space': 'Space',
  'ant-tooltip': 'Tooltip',
  'ant-popover': 'Popover',
  'ant-popconfirm': 'Popconfirm',
  'ant-upload': 'Upload',
  'ant-message': 'message',
  'ant-drawer': 'Drawer',
  'ant-table': 'Table',
  'ant-list': 'List',
  'ant-avatar': 'Avatar',
  'ant-dropdown': 'Dropdown',
  'ant-picker': 'DatePicker',
  'ant-slider': 'Slider',
  'ant-rate': 'Rate',
  'ant-steps': 'Steps',
  'ant-collapse': 'Collapse',
  'ant-tree': 'Tree',
  'ant-cascader': 'Cascader',
  'ant-mentions': 'Mentions',
  'ant-typography': 'Typography',
  'ant-row': 'Row',
  'ant-col': 'Col',
  'ant-statistic': 'Statistic',
  'ant-result': 'Result',
  'ant-skeleton': 'Skeleton',
  'ant-image': 'Image',
  'ant-segmented': 'Segmented',
  'ant-float-btn': 'FloatButton',
  'ant-anchor': 'Anchor',
  'ant-breadcrumb': 'Breadcrumb',
  'ant-affix': 'Affix',
  'ant-back-top': 'BackTop',
  'ant-config-provider': 'ConfigProvider',
}

const SORTED_PREFIXES = Object.keys(ANTD_CLASS_MAP).sort((a, b) => b.length - a.length)

/** 无参数的 Tailwind 工具类 */
const TW_EXACT = new Set([
  'flex', 'inline-flex', 'grid', 'inline-grid', 'block', 'inline-block', 'inline',
  'hidden', 'contents', 'flow-root', 'table', 'table-cell', 'table-row',
  'static', 'fixed', 'absolute', 'relative', 'sticky',
  'visible', 'invisible', 'collapse', 'truncate',
  'grow', 'grow-0', 'shrink', 'shrink-0',
  'italic', 'not-italic', 'uppercase', 'lowercase', 'capitalize', 'normal-case',
  'underline', 'overline', 'line-through', 'no-underline',
  'antialiased', 'subpixel-antialiased',
  'border', 'rounded', 'shadow', 'outline', 'ring',
  'transition', 'transform', 'filter', 'backdrop-filter',
  'container', 'sr-only', 'not-sr-only',
  'select-none', 'select-text', 'select-all', 'select-auto',
  'pointer-events-none', 'pointer-events-auto',
  'resize', 'resize-none', 'resize-y', 'resize-x',
  'appearance-none', 'list-item',
  'flex-row', 'flex-col', 'flex-wrap', 'flex-nowrap', 'flex-1', 'flex-auto', 'flex-none',
  'items-start', 'items-end', 'items-center', 'items-baseline', 'items-stretch',
  'justify-start', 'justify-end', 'justify-center', 'justify-between', 'justify-around',
  'justify-evenly', 'content-center', 'content-start', 'content-end', 'content-between',
  'self-auto', 'self-start', 'self-end', 'self-center', 'self-stretch',
  'text-left', 'text-center', 'text-right', 'text-justify',
  'whitespace-nowrap', 'whitespace-normal', 'break-words', 'break-all',
  'overflow-auto', 'overflow-hidden', 'overflow-scroll', 'overflow-visible',
  'overflow-x-auto', 'overflow-y-auto', 'overflow-x-hidden', 'overflow-y-hidden',
])

/** 带值的 Tailwind 前缀（匹配 `prefix-xxx`） */
const TW_PREFIXES = [
  'm-', 'mx-', 'my-', 'mt-', 'mb-', 'ml-', 'mr-', 'ms-', 'me-',
  'p-', 'px-', 'py-', 'pt-', 'pb-', 'pl-', 'pr-', 'ps-', 'pe-',
  'gap-', 'gap-x-', 'gap-y-', 'space-x-', 'space-y-',
  'w-', 'h-', 'min-w-', 'min-h-', 'max-w-', 'max-h-', 'size-',
  'top-', 'right-', 'bottom-', 'left-', 'inset-', 'inset-x-', 'inset-y-', 'start-', 'end-',
  'z-', 'order-', 'basis-', 'grow-', 'shrink-',
  'col-', 'col-span-', 'col-start-', 'col-end-',
  'row-', 'row-span-', 'row-start-', 'row-end-',
  'grid-cols-', 'grid-rows-', 'grid-flow-', 'auto-cols-', 'auto-rows-',
  'flex-', 'items-', 'justify-', 'content-', 'self-', 'place-',
  'text-', 'font-', 'leading-', 'tracking-', 'indent-', 'align-',
  'bg-', 'from-', 'via-', 'to-',
  'border-', 'border-x-', 'border-y-', 'border-t-', 'border-r-', 'border-b-', 'border-l-',
  'rounded-', 'outline-', 'ring-', 'ring-offset-', 'shadow-', 'opacity-',
  'blur-', 'brightness-', 'contrast-', 'grayscale-', 'invert-', 'saturate-', 'sepia-',
  'backdrop-', 'transition-', 'duration-', 'ease-', 'delay-', 'animate-',
  'scale-', 'rotate-', 'translate-x-', 'translate-y-', 'skew-x-', 'skew-y-', 'origin-',
  'cursor-', 'accent-', 'caret-', 'fill-', 'stroke-', 'object-',
  'overflow-', 'overscroll-', 'scroll-', 'snap-', 'touch-', 'select-',
  'divide-', 'decoration-', 'underline-offset-', 'list-',
  'aspect-', 'columns-', 'break-after-', 'break-before-', 'break-inside-',
]

const TW_VARIANTS = new Set([
  'sm', 'md', 'lg', 'xl', '2xl', 'dark',
  'hover', 'focus', 'focus-within', 'focus-visible', 'active', 'disabled', 'visited',
  'group-hover', 'group-focus', 'peer-hover', 'peer-focus',
  'first', 'last', 'odd', 'even', 'placeholder', 'before', 'after',
])

type LayoutInfo = {
  display: string
  position: string
  size: string
  padding: string
  margin: string
  gap: string | null
  flex: string | null
  boxSizing: string
}

type HoverInfo = {
  antdName: string | null
  tagName: string
  layout: LayoutInfo
  tailwind: string[]
  otherClasses: string[]
  rect: DOMRect
}

function resolveAntdName(el: Element): string | null {
  const classes = getClassList(el)
  for (const cls of classes) {
    for (const prefix of SORTED_PREFIXES) {
      if (cls === prefix || cls.startsWith(`${prefix}-`)) {
        return ANTD_CLASS_MAP[prefix]
      }
    }
  }
  return null
}

function getClassList(el: Element): string[] {
  if (typeof el.className === 'string') {
    return el.className.split(/\s+/).filter(Boolean)
  }
  if (el instanceof SVGElement && el.className?.baseVal) {
    return el.className.baseVal.split(/\s+/).filter(Boolean)
  }
  return []
}

function stripVariants(cls: string): string {
  let rest = cls
  if (rest.startsWith('!')) rest = rest.slice(1)
  while (rest.includes(':')) {
    const idx = rest.indexOf(':')
    const variant = rest.slice(0, idx)
    if (!TW_VARIANTS.has(variant)) break
    rest = rest.slice(idx + 1)
    if (rest.startsWith('!')) rest = rest.slice(1)
  }
  return rest
}

function isTailwindClass(cls: string): boolean {
  if (cls.startsWith('ant-') || cls.startsWith('antd-hover')) return false
  const utility = stripVariants(cls)
  if (!utility) return false
  if (TW_EXACT.has(utility)) return true
  // 任意值：w-[32px]、bg-[#fff]
  if (/\[[^\]]+\]/.test(utility)) {
    const base = utility.replace(/\[[^\]]+\]/g, '')
    if (!base || base.endsWith('-')) return true
    return TW_PREFIXES.some((p) => utility.startsWith(p) || base.startsWith(p))
  }
  return TW_PREFIXES.some((p) => utility.startsWith(p))
}

function extractClasses(el: Element): { tailwind: string[]; other: string[] } {
  const tailwind: string[] = []
  const other: string[] = []
  for (const cls of getClassList(el)) {
    if (cls.startsWith('ant-') || cls.startsWith('antd-hover')) continue
    if (isTailwindClass(cls)) tailwind.push(cls)
    else other.push(cls)
  }
  return { tailwind, other }
}

function fmtBox(top: string, right: string, bottom: string, left: string): string {
  const vals = [top, right, bottom, left].map((v) => (v === '0px' ? '0' : v))
  if (vals.every((v) => v === vals[0])) return vals[0]
  if (vals[0] === vals[2] && vals[1] === vals[3]) return `${vals[0]} ${vals[1]}`
  return vals.join(' ')
}

function readLayout(el: HTMLElement): LayoutInfo {
  const cs = window.getComputedStyle(el)
  const rect = el.getBoundingClientRect()
  const display = cs.display
  const isFlex = display === 'flex' || display === 'inline-flex'
  const isGrid = display === 'grid' || display === 'inline-grid'

  let flex: string | null = null
  if (isFlex) {
    flex =
      [
        cs.flexDirection !== 'row' ? cs.flexDirection : null,
        cs.flexWrap !== 'nowrap' ? cs.flexWrap : null,
        cs.alignItems !== 'normal' && cs.alignItems !== 'stretch' ? `align:${cs.alignItems}` : null,
        cs.justifyContent !== 'normal' && cs.justifyContent !== 'flex-start'
          ? `justify:${cs.justifyContent}`
          : null,
      ]
        .filter(Boolean)
        .join(' · ') || 'row'
  } else if (isGrid) {
    flex =
      [
        cs.gridTemplateColumns !== 'none' ? `cols:${cs.gridTemplateColumns}` : null,
        cs.alignItems !== 'normal' ? `align:${cs.alignItems}` : null,
        cs.justifyContent !== 'normal' ? `justify:${cs.justifyContent}` : null,
      ]
        .filter(Boolean)
        .join(' · ') || 'grid'
  }

  const gapX = cs.columnGap
  const gapY = cs.rowGap
  let gap: string | null = null
  if ((isFlex || isGrid) && gapX !== 'normal' && gapY !== 'normal') {
    gap = gapX === gapY ? gapX : `${gapY} ${gapX}`
    if (gap === '0px') gap = null
  }

  return {
    display,
    position: cs.position,
    size: `${Math.round(rect.width)} × ${Math.round(rect.height)}`,
    padding: fmtBox(cs.paddingTop, cs.paddingRight, cs.paddingBottom, cs.paddingLeft),
    margin: fmtBox(cs.marginTop, cs.marginRight, cs.marginBottom, cs.marginLeft),
    gap,
    flex,
    boxSizing: cs.boxSizing,
  }
}

function isInteresting(el: Element): boolean {
  if (!(el instanceof HTMLElement)) return false
  if (el === document.body || el === document.documentElement) return false
  if (resolveAntdName(el)) return true
  const { tailwind, other } = extractClasses(el)
  if (tailwind.length > 0) return true
  if (other.some((c) => !c.startsWith('css-'))) return true
  return false
}

function findInspectTarget(
  start: EventTarget | null,
): { el: HTMLElement; antdName: string | null } | null {
  if (!(start instanceof Element)) return null

  let node: Element | null = start
  while (node && node !== document.body) {
    if (node instanceof HTMLElement && node.closest('.antd-hover-inspector')) {
      return null
    }
    if (isInteresting(node) && node instanceof HTMLElement) {
      return { el: node, antdName: resolveAntdName(node) }
    }
    node = node.parentElement
  }
  return null
}

function buildHoverInfo(el: HTMLElement, antdName: string | null): HoverInfo {
  const { tailwind, other } = extractClasses(el)
  return {
    antdName,
    tagName: el.tagName.toLowerCase(),
    layout: readLayout(el),
    tailwind,
    otherClasses: other,
    rect: el.getBoundingClientRect(),
  }
}

function tipPosition(rect: DOMRect): React.CSSProperties {
  const tipW = 340
  const tipH = 280
  let left = Math.min(rect.left, window.innerWidth - tipW - 12)
  left = Math.max(12, left)

  let top = rect.top - tipH - 8
  if (top < 12) top = rect.bottom + 8
  if (top + tipH > window.innerHeight - 12) {
    top = Math.max(12, window.innerHeight - tipH - 12)
  }

  return {
    position: 'fixed',
    left,
    top,
    zIndex: 100000,
    pointerEvents: 'none',
  }
}

/**
 * 全局悬浮检查器：展示 Ant Design 组件名、布局计算值、Tailwind 工具类
 */
const AntdHoverInspector: React.FC = () => {
  const [info, setInfo] = useState<HoverInfo | null>(null)
  const [enabled, setEnabled] = useState(true)
  const lastElRef = useRef<HTMLElement | null>(null)

  useEffect(() => {
    if (!enabled) {
      lastElRef.current?.classList.remove('antd-hover-highlight')
      lastElRef.current = null
      setInfo(null)
      return
    }

    const clearHighlight = () => {
      lastElRef.current?.classList.remove('antd-hover-highlight')
      lastElRef.current = null
    }

    const onMove = (e: MouseEvent) => {
      const hit = findInspectTarget(e.target)
      if (!hit) {
        clearHighlight()
        setInfo(null)
        return
      }

      if (lastElRef.current !== hit.el) {
        clearHighlight()
        hit.el.classList.add('antd-hover-highlight')
        lastElRef.current = hit.el
      }

      setInfo(buildHoverInfo(hit.el, hit.antdName))
    }

    const onLeave = () => {
      clearHighlight()
      setInfo(null)
    }

    document.addEventListener('mousemove', onMove, true)
    document.addEventListener('mouseleave', onLeave, true)
    return () => {
      document.removeEventListener('mousemove', onMove, true)
      document.removeEventListener('mouseleave', onLeave, true)
      clearHighlight()
    }
  }, [enabled])

  return createPortal(
    <div className="antd-hover-inspector">
      <button
        type="button"
        className={
          enabled
            ? 'fixed right-4 bottom-4 z-[100001] rounded-full px-3.5 py-2 text-xs font-semibold tracking-wide ' +
              'text-white border-transparent cursor-pointer ' +
              'bg-gradient-to-br from-indigo-500 to-violet-500 ' +
              'shadow-[0_8px_24px_-10px_rgba(15,23,42,0.35)] transition-colors'
            : 'fixed right-4 bottom-4 z-[100001] rounded-full px-3.5 py-2 text-xs font-semibold tracking-wide ' +
              'text-indigo-700 border border-indigo-500/35 bg-white/95 cursor-pointer ' +
              'shadow-[0_8px_24px_-10px_rgba(15,23,42,0.35)] transition-colors ' +
              'hover:border-indigo-500 hover:bg-indigo-50'
        }
        onClick={() => setEnabled((v) => !v)}
        title={enabled ? '关闭组件悬停检查' : '开启组件悬停检查'}
      >
        {enabled ? '检查器 · 开' : '检查器 · 关'}
      </button>

      {enabled && info && (
        <div
          className={
            'flex flex-col gap-2.5 w-[340px] max-h-[min(420px,calc(100vh-24px))] overflow-auto ' +
            'rounded-xl border border-slate-400/25 bg-slate-900/95 text-white text-xs ' +
            'p-3 backdrop-blur-[10px] shadow-[0_10px_28px_-12px_rgba(15,23,42,0.55)]'
          }
          style={tipPosition(info.rect)}
        >
          <div className="flex items-center gap-2 flex-wrap">
            {info.antdName ? (
              <>
                <span className="px-1.5 py-0.5 rounded bg-gradient-to-br from-indigo-500 to-violet-500 text-[10px] font-bold tracking-wide">
                  Ant Design
                </span>
                <span className="font-semibold font-mono">{info.antdName}</span>
              </>
            ) : (
              <>
                <span className="px-1.5 py-0.5 rounded bg-gradient-to-br from-sky-500 to-cyan-500 text-[10px] font-bold tracking-wide">
                  DOM
                </span>
                <span className="font-semibold font-mono">&lt;{info.tagName}&gt;</span>
              </>
            )}
          </div>

          <div className="flex flex-col gap-1 pt-2 border-t border-slate-400/20">
            <div className="mb-0.5 text-[10px] font-bold tracking-widest uppercase text-slate-400">
              Layout
            </div>
            {(
              [
                ['display', info.layout.display],
                ['position', info.layout.position],
                ['size', info.layout.size],
                ['padding', info.layout.padding],
                ['margin', info.layout.margin],
                info.layout.gap ? ['gap', info.layout.gap] : null,
                info.layout.flex
                  ? [info.layout.display.includes('grid') ? 'grid' : 'flex', info.layout.flex]
                  : null,
                ['box', info.layout.boxSizing],
              ] as Array<[string, string] | null>
            )
              .filter(Boolean)
              .map((row) => {
                const [label, value] = row as [string, string]
                return (
                  <div key={label} className="grid grid-cols-[64px_1fr] gap-2 items-start text-[11px] text-slate-300">
                    <span>{label}</span>
                    <code className="font-mono text-[11px] text-slate-200 break-all">{value}</code>
                  </div>
                )
              })}
          </div>

          <div className="flex flex-col gap-1 pt-2 border-t border-slate-400/20">
            <div className="mb-0.5 text-[10px] font-bold tracking-widest uppercase text-slate-400">
              Tailwind
            </div>
            {info.tailwind.length > 0 ? (
              <div className="flex flex-wrap gap-1">
                {info.tailwind.map((cls) => (
                  <code
                    key={cls}
                    className="inline-block px-1.5 py-0.5 rounded bg-emerald-500/20 text-emerald-200 font-mono text-[10px] leading-snug"
                  >
                    {cls}
                  </code>
                ))}
              </div>
            ) : (
              <div className="text-[11px] text-slate-500">无 Tailwind 工具类</div>
            )}
          </div>

          {info.otherClasses.length > 0 && (
            <div className="flex flex-col gap-1 pt-2 border-t border-slate-400/20">
              <div className="mb-0.5 text-[10px] font-bold tracking-widest uppercase text-slate-400">
                Custom CSS
              </div>
              <div className="flex flex-wrap gap-1">
                {info.otherClasses.map((cls) => (
                  <code
                    key={cls}
                    className="inline-block px-1.5 py-0.5 rounded bg-slate-400/20 text-slate-200 font-mono text-[10px] leading-snug"
                  >
                    .{cls}
                  </code>
                ))}
              </div>
            </div>
          )}
        </div>
      )}
    </div>,
    document.body,
  )
}

export default AntdHoverInspector
