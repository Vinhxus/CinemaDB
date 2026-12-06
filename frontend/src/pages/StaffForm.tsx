// Section 3.1: add / edit / delete staff
// Every action calls the backend -> InsertStaff / UpdateStaff / DeleteStaff (section 2.1)
import { useEffect, useState } from 'react'
import type { FormEvent, ReactNode } from 'react'
import { request } from '../api.ts'
import type { Cinema, Manager, Staff } from '../api.ts'
import type { Page } from '../App.tsx'

type Form = {
  name: string
  birthDate: string
  email: string
  phone: string
  password: string
  startDate: string
  salary: string
  position: string
  status: string
  cinemaId: string
  supervisorId: string
}

const EMPTY: Form = {
  name: '', birthDate: '', email: '', phone: '', password: '',
  startDate: '', salary: '', position: 'Cashier', status: 'Active',
  cinemaId: '', supervisorId: '',
}

function ageAt(birth: string, at: string) {
  const b = new Date(birth)
  const a = new Date(at)
  let age = a.getFullYear() - b.getFullYear()
  const m = a.getMonth() - b.getMonth()
  if (m < 0 || (m === 0 && a.getDate() < b.getDate())) age--
  return age
}

// Client-side validation (the procedure re-validates everything)
function validate(f: Form, isEdit: boolean) {
  const e: Partial<Record<keyof Form, string>> = {}
  if (!f.name.trim()) e.name = 'Please enter the full name'
  if (!f.birthDate) e.birthDate = 'Please select the date of birth'
  if (!/^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/.test(f.email)) e.email = 'Invalid email format (e.g. name@gmail.com)'
  if (!/^0\d{9}$/.test(f.phone)) e.phone = 'Phone number must have 10 digits and start with 0'
  if (!isEdit && f.password.length < 6) e.password = 'Password must be at least 6 characters'
  if (!f.startDate) e.startDate = 'Please select the start date'
  else if (f.birthDate && ageAt(f.birthDate, f.startDate) < 18) e.startDate = 'Staff member must be at least 18 years old on the start date'
  if (!(Number(f.salary) > 0)) e.salary = 'Salary must be a number greater than 0'
  if (!f.cinemaId) e.cinemaId = 'Please select a cinema'
  if (f.position === 'Cashier' && !f.supervisorId) e.supervisorId = 'A Cashier must have a supervisor'
  return e
}

type Props = { editId?: number; goTo: (p: Page) => void }

export default function StaffForm({ editId, goTo }: Props) {
  const isEdit = editId !== undefined
  const [form, setForm] = useState<Form>(EMPTY)
  const [errors, setErrors] = useState<Partial<Record<keyof Form, string>>>({})
  const [serverError, setServerError] = useState('')
  const [success, setSuccess] = useState('')
  const [cinemas, setCinemas] = useState<Cinema[]>([])
  const [managers, setManagers] = useState<Manager[]>([])
  const [saving, setSaving] = useState(false)

  // Load the cinema list, and the staff data when editing
  useEffect(() => {
    request<Cinema[]>('/cinemas').then(setCinemas).catch((e) => setServerError(e.message))
    if (isEdit) {
      request<Staff>(`/staff/${editId}`)
        .then((s) => setForm({
          name: s.Name, birthDate: s.BirthDate, email: s.Email, phone: s.Phone, password: '',
          startDate: s.StartDate, salary: String(s.Salary), position: s.Position, status: s.Status,
          cinemaId: String(s.CinemaID), supervisorId: s.SupervisorID ? String(s.SupervisorID) : '',
        }))
        .catch((e) => setServerError(e.message))
    }
  }, [editId, isEdit])

  // Active managers of the selected cinema
  useEffect(() => {
    if (!form.cinemaId || form.position !== 'Cashier') { setManagers([]); return }
    request<Manager[]>(`/managers?cinemaId=${form.cinemaId}`)
      .then((list) => setManagers(list.filter((m) => m.UserID !== editId)))
      .catch((e) => setServerError(e.message))
  }, [form.cinemaId, form.position, editId])

  function change(field: keyof Form, value: string) {
    setForm((f) => {
      const next = { ...f, [field]: value }
      if (field === 'cinemaId' || (field === 'position' && value === 'Manager')) next.supervisorId = ''
      return next
    })
    setErrors((e) => ({ ...e, [field]: undefined }))
  }

  async function handleSubmit(ev: FormEvent) {
    ev.preventDefault()
    setServerError(''); setSuccess('')
    const e = validate(form, isEdit)
    setErrors(e)
    if (Object.keys(e).length > 0) return

    const body = JSON.stringify({
      ...form,
      name: form.name.trim(),
      salary: Number(form.salary),
      cinemaId: Number(form.cinemaId),
      supervisorId: form.position === 'Cashier' ? Number(form.supervisorId) : null,
    })
    setSaving(true)
    try {
      if (isEdit) {
        const r = await request<{ message: string }>(`/staff/${editId}`, { method: 'PUT', body })
        setSuccess(r.message)
      } else {
        const r = await request<{ message: string; userId: number }>('/staff', { method: 'POST', body })
        setSuccess(`${r.message} (ID ${r.userId})`)
        setForm(EMPTY)
      }
    } catch (err) {
      setServerError((err as Error).message)
    } finally {
      setSaving(false)
    }
  }

  async function handleDelete() {
    if (!confirm(`Permanently delete staff member "${form.name}"?\nOnly resigned staff with no transactions can be deleted.`)) return
    setServerError(''); setSuccess('')
    try {
      await request(`/staff/${editId}`, { method: 'DELETE' })
      goTo({ name: 'list', flash: `Deleted staff member ${form.name}` })
    } catch (err) {
      setServerError((err as Error).message)
    }
  }

  // One input with a label + error message
  const field = (label: string, name: keyof Form, input: ReactNode) => (
    <label className="flex flex-col gap-1">
      <span className="text-sm font-semibold">{label}</span>
      {input}
      {errors[name] && <small className="text-xs text-red-600">{errors[name]}</small>}
    </label>
  )
  const inputClass = (name: keyof Form) => `input ${errors[name] ? 'border-red-500' : ''}`

  return (
    <div className="rounded-xl bg-white p-6 shadow-sm">
      <div className="mb-5 flex items-center justify-between">
        <h2 className="text-xl font-bold">{isEdit ? `Edit staff #${editId}` : 'Add staff'}</h2>
        <button className="btn border-transparent" onClick={() => goTo({ name: 'list' })}>← Back to list</button>
      </div>

      {serverError && <div className="mb-4 rounded-md border border-red-200 bg-red-50 px-4 py-3 text-red-800">{serverError}</div>}
      {success && <div className="mb-4 rounded-md border border-green-200 bg-green-50 px-4 py-3 text-green-800">{success}</div>}

      <form onSubmit={handleSubmit} noValidate className="grid grid-cols-1 gap-4 md:grid-cols-2">
        {field('Full name *', 'name',
          <input className={inputClass('name')} value={form.name} onChange={(e) => change('name', e.target.value)} placeholder="Nguyen Van A" />)}
        {field('Date of birth *', 'birthDate',
          <input type="date" className={inputClass('birthDate')} value={form.birthDate} onChange={(e) => change('birthDate', e.target.value)} />)}
        {field('Email *', 'email',
          <input className={inputClass('email')} value={form.email} onChange={(e) => change('email', e.target.value)} placeholder="ten@cinema.vn" />)}
        {field('Phone number *', 'phone',
          <input className={inputClass('phone')} value={form.phone} maxLength={10} onChange={(e) => change('phone', e.target.value)} placeholder="0901234567" />)}
        {!isEdit && field('Password *', 'password',
          <input type="password" className={inputClass('password')} value={form.password} onChange={(e) => change('password', e.target.value)} />)}
        {field('Start date *', 'startDate',
          <input type="date" className={inputClass('startDate')} value={form.startDate} onChange={(e) => change('startDate', e.target.value)} />)}
        {field('Salary (VND) *', 'salary',
          <input type="number" min={1} step={100000} className={inputClass('salary')} value={form.salary} onChange={(e) => change('salary', e.target.value)} />)}
        {field('Position *', 'position',
          <select className="input" value={form.position} onChange={(e) => change('position', e.target.value)}>
            <option value="Cashier">Cashier</option>
            <option value="Manager">Manager</option>
          </select>)}
        {isEdit && field('Status *', 'status',
          <select className="input" value={form.status} onChange={(e) => change('status', e.target.value)}>
            <option value="Active">Active</option>
            <option value="Suspended">Suspended</option>
            <option value="Resigned">Resigned</option>
          </select>)}
        {field('Cinema *', 'cinemaId',
          <select className={inputClass('cinemaId')} value={form.cinemaId} onChange={(e) => change('cinemaId', e.target.value)}>
            <option value="">-- Select cinema --</option>
            {cinemas.map((c) => <option key={c.CinemaID} value={c.CinemaID}>{c.CinemaName}</option>)}
          </select>)}
        {form.position === 'Cashier' && field('Supervisor *', 'supervisorId',
          <select className={inputClass('supervisorId')} value={form.supervisorId} disabled={!form.cinemaId}
                  onChange={(e) => change('supervisorId', e.target.value)}>
            <option value="">{form.cinemaId ? '-- Select manager --' : 'Select a cinema first'}</option>
            {managers.map((m) => (
              <option key={m.UserID} value={m.UserID}>
                {m.Name} (salary {Number(m.Salary).toLocaleString('en-US')} VND)
              </option>
            ))}
          </select>)}

        <div className="flex gap-3 md:col-span-2">
          <button className="btn-primary" disabled={saving}>
            {saving ? 'Saving...' : isEdit ? 'Save changes' : 'Add staff'}
          </button>
          {isEdit && <button type="button" className="btn-danger" onClick={handleDelete}>Delete staff</button>}
        </div>
      </form>
    </div>
  )
}
