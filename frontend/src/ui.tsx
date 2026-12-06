// Small shared UI pieces used by the Ca, Hoang and Tai pages
import type { ReactNode } from 'react'

export function Card({ title, subtitle, children }: { title: string; subtitle?: ReactNode; children: ReactNode }) {
  return (
    <section className="rounded-xl bg-white p-6 shadow-sm">
      <h2 className="text-xl font-bold">{title}</h2>
      {subtitle && <p className="mt-1 text-sm text-slate-500">{subtitle}</p>}
      <div className="mt-5">{children}</div>
    </section>
  )
}

export function PageHeader({ owner, title, children }: { owner: string; title: string; children: ReactNode }) {
  return (
    <div className="rounded-xl bg-slate-900 px-6 py-5 text-slate-200 shadow-sm">
      <p className="text-xs font-semibold uppercase tracking-wider text-red-400">{owner}</p>
      <h1 className="mt-1 text-2xl font-bold text-white">{title}</h1>
      <div className="mt-2 space-y-1 text-sm text-slate-300">{children}</div>
    </div>
  )
}

export const ErrorBox = ({ msg }: { msg: string }) => (
  <div className="mt-4 rounded-md border border-red-200 bg-red-50 px-4 py-3 text-red-800">{msg}</div>
)

export const Badge = ({ tone, children }: { tone: 'green' | 'amber' | 'red' | 'slate' | 'sky'; children: ReactNode }) => {
  const tones = {
    green: 'bg-green-100 text-green-800',
    amber: 'bg-amber-100 text-amber-800',
    red: 'bg-red-100 text-red-800',
    slate: 'bg-slate-100 text-slate-600',
    sky: 'bg-sky-100 text-sky-800',
  }
  return <span className={`inline-block rounded px-2 py-0.5 text-xs font-semibold ${tones[tone]}`}>{children}</span>
}

export const Stat = ({ label, value, note }: { label: string; value: ReactNode; note?: ReactNode }) => (
  <div className="rounded-lg border border-slate-200 p-4">
    <p className="text-xs font-semibold uppercase tracking-wide text-slate-500">{label}</p>
    <p className="mt-1 text-2xl font-bold tabular-nums">{value}</p>
    {note && <p className="mt-1 text-xs text-slate-500">{note}</p>}
  </div>
)

export const th = 'whitespace-nowrap bg-slate-50 px-3 py-2 text-left text-xs font-semibold uppercase text-slate-500'
export const td = 'border-t border-slate-100 px-3 py-2'

export const statusTone = (s: string): 'green' | 'amber' | 'red' | 'slate' =>
  s === 'Paid' || s === 'Success' || s === 'Valid' || s === 'CheckedIn' ? 'green'
    : s === 'Holding' || s === 'Pending' || s === 'Not paid' ? 'amber'
      : s === 'Cancelled' || s === 'Failed' || s === 'Expired' ? 'red' : 'slate'
