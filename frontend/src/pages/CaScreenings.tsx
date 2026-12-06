// Ca: screening rooms — function F1 RoomOccupancyRate (2.4) with a per-screening breakdown,
// and the screening schedule that trigger 2.2.1 keeps free of overlaps.
import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { formatDate, request, toQuery } from '../api.ts'
import type { Cinema, OccupancyResult, Room } from '../api.ts'
import { Badge, Card, ErrorBox, PageHeader, Stat, td, th } from '../ui.tsx'

const pct = (sold: number, cap: number) => (cap > 0 ? (sold * 100 / cap).toFixed(2) : '0.00')
const hhmm = (t: string) => t.slice(0, 5)

export default function CaScreenings() {
  const [cinemas, setCinemas] = useState<Cinema[]>([])
  const [rooms, setRooms] = useState<Room[]>([])
  const [dates, setDates] = useState<string[]>([])
  const [form, setForm] = useState({ cinemaId: '', roomNumber: '', date: '' })
  const [data, setData] = useState<OccupancyResult | null>(null)
  const [asked, setAsked] = useState(form)
  const [error, setError] = useState('')

  useEffect(() => {
    request<Cinema[]>('/cinemas').then(setCinemas).catch((e) => setError(e.message))
    request<string[]>('/screening-dates').then(setDates).catch(() => {})
  }, [])

  useEffect(() => {
    if (!form.cinemaId) { setRooms([]); return }
    request<Room[]>(`/rooms?cinemaId=${form.cinemaId}`).then(setRooms).catch((e) => setError(e.message))
  }, [form.cinemaId])

  async function run(e?: FormEvent, f = form) {
    e?.preventDefault()
    setError(''); setData(null)
    if (!f.cinemaId) { setError('Please select a cinema'); return }
    if (!f.roomNumber) { setError('Please select a screening room'); return }
    if (!f.date) { setError('Please select a screening date'); return }
    try {
      setData(await request<OccupancyResult>('/reports/occupancy' + toQuery(f)))
      setAsked(f)
    } catch (err) {
      setError((err as Error).message)
    }
  }

  const room = rooms.find((r) => String(r.RoomNumber) === asked.roomNumber)
  const cinema = cinemas.find((c) => String(c.CinemaID) === asked.cinemaId)
  const sold = data?.screenings.reduce((s, x) => s + Number(x.SoldSeats), 0) ?? 0
  const seats = data?.screenings.reduce((s, x) => s + Number(x.Capacity), 0) ?? 0

  return (
    <div className="space-y-6">
      <Card title="Calculate occupancy" subtitle="Pick a cinema, a room and a date, then click Calculate">
        <form onSubmit={run} className="flex flex-wrap items-center gap-3">
          <select className="input w-auto" value={form.cinemaId} onChange={(e) => setForm({ ...form, cinemaId: e.target.value, roomNumber: '' })}>
            <option value="">-- Select cinema --</option>
            {cinemas.map((c) => <option key={c.CinemaID} value={c.CinemaID}>{c.CinemaName}</option>)}
          </select>
          <select className="input w-auto" value={form.roomNumber} disabled={!form.cinemaId} onChange={(e) => setForm({ ...form, roomNumber: e.target.value })}>
            <option value="">{form.cinemaId ? (rooms.length ? '-- Select room --' : 'This cinema has no rooms') : 'Select a cinema first'}</option>
            {rooms.map((r) => <option key={r.RoomNumber} value={r.RoomNumber}>Room {r.RoomNumber} · {r.RoomType} · {r.Capacity} seats</option>)}
          </select>
          <input type="date" className="input w-auto" value={form.date} onChange={(e) => setForm({ ...form, date: e.target.value })} />
          <button className="btn-primary">Calculate</button>
        </form>
        {dates.length > 0 && (
          <p className="mt-3 flex flex-wrap items-center gap-2 text-xs text-slate-500">
            Dates with screenings:
            {dates.map((d) => (
              <button key={d} type="button" className="btn px-2 py-1 text-xs" onClick={() => setForm({ ...form, date: d })}>{formatDate(d)}</button>
            ))}
          </p>
        )}
        {error && <ErrorBox msg={error} />}
      </Card>

      {data && (
        <Card title={`${cinema?.CinemaName ?? 'Cinema ' + asked.cinemaId} · Room ${asked.roomNumber} · ${formatDate(asked.date)}`}
              subtitle={room ? `${room.RoomType} room, ${room.Capacity} seats (capacity is kept equal to the number of seats by triggers on Seat)` : undefined}>
          <div className="grid gap-4 sm:grid-cols-4">
            <Stat label="Function result" value={data.result === null ? 'NULL' : `${data.result} %`}
                  note={data.result === null ? 'No screenings on this date' : 'Returned by RoomOccupancyRate'} />
            <Stat label="Screenings" value={data.screenings.length} note="Rows read by the cursor" />
            <Stat label="Sold seats" value={sold} note="Valid / checked-in tickets of Holding or Paid bookings" />
            <Stat label="Seats offered" value={seats} note={`${room?.Capacity ?? '?'} seats × ${data.screenings.length} screenings`} />
          </div>

          {data.screenings.length > 0 && (
            <>
              <p className="mt-5 rounded-md bg-slate-50 px-4 py-3 font-mono text-sm">
                {sold} / {seats} × 100 = <span className="font-bold">{pct(sold, seats)} %</span>
                {data.result !== null && Number(data.result).toFixed(2) === pct(sold, seats) && <span className="ml-3"><Badge tone="green">matches the function</Badge></span>}
              </p>

              <h3 className="mb-2 mt-6 font-bold">Screenings of the day (one loop iteration each)</h3>
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead>
                    <tr><th className={th}>#</th><th className={th}>Start</th><th className={th}>End</th><th className={th}>Movie</th>
                      <th className={th}>Duration</th><th className={th}>Format</th><th className={`${th} text-right`}>Sold / capacity</th>
                      <th className={th}>Occupancy</th><th className={th}>Gap before</th></tr>
                  </thead>
                  <tbody>
                    {data.screenings.map((s, i) => {
                      const prev = data.screenings[i - 1]
                      const gap = prev ? (toMin(s.StartTime) - toMin(prev.EndTime)) : null
                      const p = Number(pct(Number(s.SoldSeats), Number(s.Capacity)))
                      return (
                        <tr key={s.StartTime}>
                          <td className={td}>{i + 1}</td>
                          <td className={`${td} font-mono`}>{hhmm(s.StartTime)}</td>
                          <td className={`${td} font-mono`}>{hhmm(s.EndTime)}</td>
                          <td className={`${td} font-semibold`}>{s.Title}</td>
                          <td className={td}>{s.Duration} min</td>
                          <td className={td}>{s.Format}</td>
                          <td className={`${td} text-right tabular-nums`}>{s.SoldSeats} / {s.Capacity}</td>
                          <td className={td}>
                            <div className="flex items-center gap-2">
                              <div className="h-2 w-24 overflow-hidden rounded bg-slate-100">
                                <div className="h-full bg-red-500" style={{ width: `${p}%` }} />
                              </div>
                              <span className="tabular-nums">{p.toFixed(0)} %</span>
                            </div>
                          </td>
                          <td className={td}>{gap === null ? '—' : <Badge tone={gap >= 0 ? 'green' : 'red'}>{gap} min</Badge>}</td>
                        </tr>
                      )
                    })}
                  </tbody>
                </table>
              </div>

              <h3 className="mb-2 mt-6 font-bold">Timeline (08:00 – 24:00)</h3>
              <div className="relative h-14 rounded-md bg-slate-100">
                {data.screenings.map((s) => {
                  const left = (toMin(s.StartTime) - 480) / 960 * 100
                  const width = s.Duration / 960 * 100
                  return (
                    <div key={s.StartTime} title={`${s.Title} ${hhmm(s.StartTime)}–${hhmm(s.EndTime)}`}
                         className="absolute top-2 flex h-10 items-center overflow-hidden rounded bg-red-500 px-2 text-xs font-medium text-white ring-1 ring-white"
                         style={{ left: `${Math.max(left, 0)}%`, width: `${width}%` }}>
                      {hhmm(s.StartTime)} {s.Title}
                    </div>
                  )
                })}
              </div>
              <p className="mt-2 text-xs text-slate-500">
                Blocks never overlap: inserting or moving a screening into an occupied slot is rejected with
                "Screening overlaps another screening in the same room".
              </p>
            </>
          )}
        </Card>
      )}
    </div>
  )
}

function toMin(t: string) {
  const [h, m] = t.split(':').map(Number)
  return h * 60 + m
}
