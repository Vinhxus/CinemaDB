// Section 3.2: staff list loaded with procedure ListStaff (P1, section 2.3)
// Search, filter, sort; change status and delete directly in the list
import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { formatDate, formatMoney, request, toQuery } from '../api.ts'
import type { Cinema, Staff } from '../api.ts'
import type { Page } from '../App.tsx'

const DEFAULT_FILTERS = { keyword: '', cinemaId: '', position: '', status: '', sortBy: 'name' }
type Filters = typeof DEFAULT_FILTERS

const STATUS_COLOR: Record<string, string> = {
  Active: 'text-green-700',
  Suspended: 'text-amber-700',
  Resigned: 'text-slate-500',
}

type Props = { flash?: string; goTo: (p: Page) => void }

export default function StaffList({ flash, goTo }: Props) {
  const [filters, setFilters] = useState<Filters>(DEFAULT_FILTERS)
  const [rows, setRows] = useState<Staff[]>([])
  const [cinemas, setCinemas] = useState<Cinema[]>([])
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [message, setMessage] = useState(flash ?? '')

  // Call ListStaff through the backend. Messages are not cleared here so the previous action's error stays visible
  async function load(f: Filters) {
    setLoading(true)
    try {
      setRows(await request<Staff[]>('/staff' + toQuery(f)))
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    request<Cinema[]>('/cinemas').then(setCinemas).catch(() => {})
    load(DEFAULT_FILTERS)
  }, [])

  // Dropdowns filter immediately. Keyword box: click Search or press Enter
  function changeFilter(key: keyof Filters, value: string) {
    const next = { ...filters, [key]: value }
    setFilters(next)
    if (key !== 'keyword') { setError(''); load(next) }
  }

  function handleSearch(e: FormEvent) {
    e.preventDefault()
    if (filters.keyword.length > 100) { setError('Keyword can be at most 100 characters'); return }
    setError('')
    load(filters)
  }

  function resetFilters() {
    setFilters(DEFAULT_FILTERS)
    setError(''); setMessage('')
    load(DEFAULT_FILTERS)
  }

  // Click a column header to sort
  function sortBy(col: 'name' | 'salary' | 'start_date') {
    let s: string = col
    if (col === 'salary') s = filters.sortBy === 'salary_asc' ? 'salary_desc' : 'salary_asc'
    changeFilter('sortBy', s)
  }
  const arrow = (col: string) => {
    if (filters.sortBy === col) return ' ▲'
    if (col === 'salary' && filters.sortBy === 'salary_asc') return ' ▲'
    if (col === 'salary' && filters.sortBy === 'salary_desc') return ' ▼'
    return ''
  }

  // Change status directly in the list -> UpdateStaff
  async function changeStatus(row: Staff, status: string) {
    setError(''); setMessage('')
    try {
      await request(`/staff/${row.UserID}`, {
        method: 'PUT',
        body: JSON.stringify({
          name: row.Name, birthDate: row.BirthDate, email: row.Email, phone: row.Phone,
          startDate: row.StartDate, salary: Number(row.Salary), position: row.Position,
          status, cinemaId: row.CinemaID, supervisorId: row.SupervisorID,
        }),
      })
      setMessage(`Changed the status of ${row.Name} to ${status}`)
    } catch (err) {
      setError(`${row.Name}: ${(err as Error).message}`)
    }
    load(filters) // reload (on error the select goes back to the old value)
  }

  // Delete directly in the list -> DeleteStaff
  async function remove(row: Staff) {
    if (!confirm(`Permanently delete staff member "${row.Name}"?`)) return
    setError(''); setMessage('')
    try {
      await request(`/staff/${row.UserID}`, { method: 'DELETE' })
      setMessage(`Deleted staff member ${row.Name}`)
      load(filters)
    } catch (err) {
      setError(`${row.Name}: ${(err as Error).message}`)
    }
  }

  const th = 'whitespace-nowrap bg-slate-50 px-3 py-2 text-left text-xs font-semibold uppercase text-slate-500'
  const td = 'px-3 py-2 border-t border-slate-100'

  return (
    <div className="rounded-xl bg-white p-6 shadow-sm">
      <div className="mb-5 flex items-center justify-between">
        <h2 className="text-xl font-bold">Staff list</h2>
        <button className="btn-primary" onClick={() => goTo({ name: 'form' })}>+ Add staff</button>
      </div>

      <form onSubmit={handleSearch} className="mb-4 flex flex-wrap gap-2">
        <input className="input min-w-60 flex-1" placeholder="Search by name, email, phone number..."
               value={filters.keyword} onChange={(e) => changeFilter('keyword', e.target.value)} />
        <select className="input w-auto" value={filters.cinemaId} onChange={(e) => changeFilter('cinemaId', e.target.value)}>
          <option value="">All cinemas</option>
          {cinemas.map((c) => <option key={c.CinemaID} value={c.CinemaID}>{c.CinemaName}</option>)}
        </select>
        <select className="input w-auto" value={filters.position} onChange={(e) => changeFilter('position', e.target.value)}>
          <option value="">All positions</option>
          <option value="Manager">Manager</option>
          <option value="Cashier">Cashier</option>
        </select>
        <select className="input w-auto" value={filters.status} onChange={(e) => changeFilter('status', e.target.value)}>
          <option value="">All statuses</option>
          <option value="Active">Active</option>
          <option value="Suspended">Suspended</option>
          <option value="Resigned">Resigned</option>
        </select>
        <select className="input w-auto" value={filters.sortBy} onChange={(e) => changeFilter('sortBy', e.target.value)}>
          <option value="name">Sort: Name A→Z</option>
          <option value="salary_desc">Salary: high to low</option>
          <option value="salary_asc">Salary: low to high</option>
          <option value="start_date">Start date</option>
        </select>
        <button className="btn-primary">Search</button>
        <button type="button" className="btn border-transparent" onClick={resetFilters}>Clear filters</button>
      </form>

      {error && <div className="mb-4 rounded-md border border-red-200 bg-red-50 px-4 py-3 text-red-800">{error}</div>}
      {message && <div className="mb-4 rounded-md border border-green-200 bg-green-50 px-4 py-3 text-green-800">{message}</div>}

      <div className="overflow-x-auto">
        <table className="w-full text-sm">
          <thead>
            <tr>
              <th className={th}>#</th>
              <th className={`${th} cursor-pointer hover:text-slate-800`} onClick={() => sortBy('name')}>Name{arrow('name')}</th>
              <th className={th}>Contact</th>
              <th className={th}>Cinema</th>
              <th className={th}>Position</th>
              <th className={th}>Supervisor</th>
              <th className={`${th} cursor-pointer text-right hover:text-slate-800`} onClick={() => sortBy('salary')}>Salary{arrow('salary')}</th>
              <th className={`${th} cursor-pointer hover:text-slate-800`} onClick={() => sortBy('start_date')}>Start date{arrow('start_date')}</th>
              <th className={th}>Status</th>
              <th className={`${th} text-right`}>Bookings handled</th>
              <th className={th}></th>
            </tr>
          </thead>
          <tbody>
            {loading && <tr><td colSpan={11} className="py-8 text-center text-slate-500">Loading...</td></tr>}
            {!loading && rows.length === 0 && (
              <tr><td colSpan={11} className="py-8 text-center text-slate-500">No matching staff</td></tr>
            )}
            {!loading && rows.map((r) => (
              <tr key={r.UserID} className="hover:bg-slate-50">
                <td className={td}>{r.UserID}</td>
                <td className={`${td} font-semibold`}>{r.Name}</td>
                <td className={td}>
                  <div>{r.Email}</div>
                  <div className="text-xs text-slate-500">{r.Phone}</div>
                </td>
                <td className={td}>{r.CinemaName}</td>
                <td className={td}>{r.Position}</td>
                <td className={td}>{r.SupervisorName ?? '—'}</td>
                <td className={`${td} whitespace-nowrap text-right`}>{formatMoney(r.Salary)}</td>
                <td className={td}>{formatDate(r.StartDate)}</td>
                <td className={td}>
                  <select value={r.Status} onChange={(e) => changeStatus(r, e.target.value)}
                          className={`rounded border border-slate-300 px-2 py-1 text-xs font-semibold ${STATUS_COLOR[r.Status]}`}>
                    <option value="Active">Active</option>
                    <option value="Suspended">Suspended</option>
                    <option value="Resigned">Resigned</option>
                  </select>
                </td>
                <td className={`${td} text-right`}>{r.ProcessedBookings}</td>
                <td className={`${td} whitespace-nowrap`}>
                  <button className="btn px-2 py-1 text-xs" onClick={() => goTo({ name: 'form', editId: r.UserID })}>Edit</button>{' '}
                  <button className="btn-danger px-2 py-1 text-xs" onClick={() => remove(r)}>Delete</button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <p className="mt-3 text-xs text-slate-500">{rows.length} staff</p>
    </div>
  )
}
