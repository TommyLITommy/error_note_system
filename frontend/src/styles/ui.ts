/**
 * 跨页面复用的 Tailwind class 组合（替代原 index.css 中的业务样式类）
 */

export const pageContainer =
  'bg-white/[0.94] backdrop-blur-sm border border-slate-200/90 rounded-[20px] ' +
  'shadow-[0_1px_2px_rgba(15,23,42,0.04),0_16px_40px_-20px_rgba(15,23,42,0.14)] ' +
  'p-7 min-h-[calc(100vh-48px)]'

export const pageHeaderIcon =
  'w-12 h-12 shrink-0 rounded-[14px] flex items-center justify-center ' +
  'bg-gradient-to-br from-indigo-500 to-violet-500 text-white text-[22px] ' +
  'shadow-[0_10px_22px_-8px_rgba(99,102,241,0.6)]'

export const pageTitle = 'm-0 text-[22px] font-bold text-slate-900 tracking-wide'

export const pageSubtitle = 'mt-0.5 mb-0 text-[13px] text-slate-500'

export const questionListSurface =
  'bg-gradient-to-b from-[#f7f9fd] to-[#f1f4fb] border border-[#e5eaf3] rounded-2xl p-5'

export const brandLogo =
  'w-[42px] h-[42px] shrink-0 rounded-[13px] flex items-center justify-center ' +
  'bg-gradient-to-br from-indigo-500 to-violet-500 text-white text-xl ' +
  'shadow-[0_8px_18px_-6px_rgba(99,102,241,0.55)]'

export const brandTitle = 'text-[15px] font-bold text-slate-900 tracking-wide whitespace-nowrap'

export const brandSub =
  'mt-px text-[10px] text-slate-400 tracking-[0.14em] uppercase whitespace-nowrap'

export const userAvatar =
  'w-9 h-9 shrink-0 rounded-full flex items-center justify-center text-white text-sm font-bold'

export const userAvatarDefault =
  `${userAvatar} bg-gradient-to-br from-indigo-500 to-violet-500 ` +
  'shadow-[0_4px_10px_-3px_rgba(99,102,241,0.5)]'

export const userAvatarAdmin =
  `${userAvatar} bg-gradient-to-br from-amber-500 to-orange-500 ` +
  'shadow-[0_4px_10px_-3px_rgba(245,158,11,0.5)]'

export const reviewTimer =
  'inline-flex items-center gap-2 px-4 py-1.5 rounded-full ' +
  'border border-indigo-500/30 bg-gradient-to-br from-indigo-500/10 to-violet-500/10 ' +
  'text-indigo-700 font-mono text-base font-bold tracking-wider'

export const appSider =
  'app-sider !sticky top-0 h-screen overflow-y-auto overflow-x-hidden ' +
  '!bg-white/90 backdrop-blur-[14px] border-r border-slate-200/90 ' +
  'shadow-[6px_0_28px_-18px_rgba(15,23,42,0.18)]'

/** 错题卡片：antd 内部样式仍靠 .question-card CSS，这里补布局与左边色条 */
export const questionCardBase =
  'question-card mb-4 transition-all duration-200 overflow-hidden'

export const questionCardPrivate = `${questionCardBase} !border-l-4 !border-l-indigo-500`

export const questionCardPublic = `${questionCardBase} !border-l-4 !border-l-purple-500`

export const reviewPanel = 'rounded-2xl transition-all duration-300'
