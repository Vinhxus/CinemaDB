import { useState } from 'react'
import type { ReactNode } from 'react'
import StaffList from './pages/StaffList.tsx'
import StaffForm from './pages/StaffForm.tsx'
import CaScreenings from './pages/CaScreenings.tsx'
import HoangBookings from './pages/HoangBookings.tsx'
import TaiReviewsCombos from './pages/TaiReviewsCombos.tsx'

// No router for simplicity: the current page is kept in state
export type Page =
  | { name: 'list'; flash?: string }
  | { name: 'form'; editId?: number }
  | { name: 'ca' }
  | { name: 'hoang' }
  | { name: 'tai' }

type NavItem = { label: string; hint: string; target: Page; active: (p: Page) => boolean }

// One section per member
const NAV: { section: string; items: NavItem[] }[] = [
  {
    section: 'Vinh · Staff',
    items: [
      { label: 'Staff list', hint: '3.2 · ListStaff (2.3 P1)', target: { name: 'list' }, active: (p) => p.name === 'list' || (p.name === 'form' && p.editId !== undefined) },
      { label: 'Add staff', hint: '3.1 · InsertStaff (2.1)', target: { name: 'form' }, active: (p) => p.name === 'form' && p.editId === undefined },
    ],
  },
  {
    section: 'Ca · Screenings',
    items: [
      { label: 'Room occupancy', hint: '3.3 · RoomOccupancyRate (2.4 F1)', target: { name: 'ca' }, active: (p) => p.name === 'ca' },
    ],
  },
  {
    section: 'Hoang · Bookings',
    items: [
      { label: 'Totals and points', hint: 'Derived attributes (2.2.2)', target: { name: 'hoang' }, active: (p) => p.name === 'hoang' },
    ],
  },
  {
    section: 'Tai · Reviews & combos',
    items: [
      { label: 'Reviews and combos', hint: '3.3 · ReviewStatsByMovie (P2), CheckCombo (F2)', target: { name: 'tai' }, active: (p) => p.name === 'tai' },
    ],
  },
]

export default function App() {
  const [page, setPage] = useState<Page>({ name: 'list' })

  let content: ReactNode = null
  if (page.name === 'list') content = <StaffList flash={page.flash} goTo={setPage} />
  // key resets the form when switching between Add and Edit
  if (page.name === 'form') content = <StaffForm key={page.editId ?? 'new'} editId={page.editId} goTo={setPage} />
  if (page.name === 'ca') content = <CaScreenings />
  if (page.name === 'hoang') content = <HoangBookings />
  if (page.name === 'tai') content = <TaiReviewsCombos />

  return (
    <div className="flex min-h-screen text-slate-800">
      <aside className="sticky top-0 flex h-screen w-64 shrink-0 flex-col bg-slate-900 text-slate-300">
        <div className="border-b border-white/10 px-5 py-5">
          <div className="flex items-center gap-2 text-lg font-bold text-white">
            <span className="grid h-8 w-8 place-items-center rounded-md bg-red-600 text-sm">CD</span>
            Cinema Admin
          </div>
          <p className="mt-1 text-xs text-slate-400">CC06 · Group 4 · MySQL cinema</p>
        </div>
        <nav className="flex-1 space-y-6 overflow-y-auto px-3 py-5">
          {NAV.map((group) => (
            <div key={group.section}>
              <p className="mb-2 px-2 text-[11px] font-semibold uppercase tracking-wider text-slate-500">{group.section}</p>
              <div className="space-y-1">
                {group.items.map((item) => {
                  const active = item.active(page)
                  return (
                    <button key={item.label} onClick={() => setPage(item.target)}
                      className={`block w-full cursor-pointer rounded-md px-3 py-2 text-left transition ${active ? 'bg-white/10 text-white' : 'hover:bg-white/5 hover:text-white'}`}>
                      <span className={`block text-sm font-medium ${active ? 'text-white' : ''}`}>{item.label}</span>
                      <span className="block text-xs text-slate-500">{item.hint}</span>
                    </button>
                  )
                })}
              </div>
            </div>
          ))}
        </nav>
        <p className="border-t border-white/10 px-5 py-3 text-xs text-slate-500">Insert/update/delete call the 2.1 procedures</p>
      </aside>

      <main className="min-w-0 flex-1 p-6">
        <div className="mx-auto max-w-7xl">{content}</div>
      </main>
    </div>
  )
}
