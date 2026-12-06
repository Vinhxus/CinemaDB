// Tai: reviews and combos — procedure P2 ReviewStatsByMovie (2.3) and function F2 CheckCombo (2.4)
import { Fragment, useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { formatMoney, request, toQuery } from '../api.ts'
import type { BookingRow, ComboCheck, Genre, MovieReviewRow, ReviewStat } from '../api.ts'
import { Badge, Card, ErrorBox, PageHeader, statusTone, td, th } from '../ui.tsx'

const stars = (n: number) => '★'.repeat(Math.round(n)) + '☆'.repeat(5 - Math.round(n))

export default function TaiReviewsCombos() {
  return (
    <div className="space-y-6">

      <ReviewStats />
      <ComboChecker />
    </div>
  )
}

function ReviewStats() {
  const [genres, setGenres] = useState<Genre[]>([])
  const [form, setForm] = useState({ genreId: '', fromDate: '', minReviews: '1' })
  const [rows, setRows] = useState<ReviewStat[] | null>(null)
  const [openId, setOpenId] = useState<number | null>(null)
  const [reviews, setReviews] = useState<MovieReviewRow[]>([])
  const [error, setError] = useState('')

  useEffect(() => {
    request<Genre[]>('/genres').then(setGenres).catch(() => {})
    run(undefined, form)
  }, [])

  async function run(e?: FormEvent, f = form) {
    e?.preventDefault()
    setError(''); setOpenId(null)
    const n = Number(f.minReviews)
    if (f.minReviews !== '' && (!Number.isInteger(n) || n < 0)) { setError('Minimum number of reviews must be a non-negative integer'); return }
    try {
      setRows(await request<ReviewStat[]>('/reports/review-stats' + toQuery(f)))
    } catch (err) {
      setError((err as Error).message); setRows(null)
    }
  }

  async function toggle(id: number) {
    if (openId === id) { setOpenId(null); return }
    setOpenId(id); setReviews([])
    try {
      setReviews(await request<MovieReviewRow[]>(`/movies/${id}/reviews` + toQuery({ fromDate: form.fromDate })))
    } catch (err) {
      setError((err as Error).message)
    }
  }

  const genreName = genres.find((g) => String(g.GenreID) === form.genreId)?.GenreName

  return (
    <Card title="P2 · Review score statistics by movie" subtitle="Parameters go to WHERE (genre, from date) and HAVING (minimum reviews). Click a movie to see its reviews.">
      <form onSubmit={run} className="flex flex-wrap items-center gap-3">
        <select className="input w-auto" value={form.genreId} onChange={(e) => setForm({ ...form, genreId: e.target.value })}>
          <option value="">All genres</option>
          {genres.map((g) => <option key={g.GenreID} value={g.GenreID}>{g.GenreName}</option>)}
        </select>
        <label className="flex items-center gap-2 text-sm text-slate-600">
          From date
          <input type="date" className="input w-auto" value={form.fromDate} onChange={(e) => setForm({ ...form, fromDate: e.target.value })} />
        </label>
        <label className="flex items-center gap-2 text-sm text-slate-600">
          Minimum reviews
          <input type="number" min={0} className="input w-24" value={form.minReviews} onChange={(e) => setForm({ ...form, minReviews: e.target.value })} />
        </label>
        <button className="btn-primary">Show statistics</button>
      </form>
      <p className="mt-3 rounded-md bg-slate-50 px-4 py-2 font-mono text-xs text-slate-600">
        CALL ReviewStatsByMovie({form.genreId || 'NULL'}, {form.fromDate ? `'${form.fromDate}'` : 'NULL'}, {form.minReviews || 0});
        {genreName && <span className="ml-2 font-sans">— genre: {genreName}</span>}
      </p>
      {error && <ErrorBox msg={error} />}

      {rows && (
        <div className="mt-4 overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr><th className={th}>Rank</th><th className={th}>Movie</th><th className={th}>Language</th><th className={th}>Release</th>
                <th className={`${th} text-right`}>Reviews</th><th className={th}>Average score</th><th className={`${th} text-right`}>Likes</th><th className={th}></th></tr>
            </thead>
            <tbody>
              {rows.length === 0 && <tr><td colSpan={8} className="py-6 text-center text-slate-500">No movie matches these conditions</td></tr>}
              {rows.map((r, i) => (
                <Fragment key={r.MovieID}>
                  <tr className={`cursor-pointer ${openId === r.MovieID ? 'bg-red-50' : 'hover:bg-slate-50'}`} onClick={() => toggle(r.MovieID)}>
                    <td className={td}>{i + 1}</td>
                    <td className={`${td} font-semibold`}>{r.Title}</td>
                    <td className={td}>{r.Language}</td>
                    <td className={td}>{r.ReleaseDate}</td>
                    <td className={`${td} text-right`}>{r.TotalReviews}</td>
                    <td className={td}><span className="text-amber-500">{stars(Number(r.AvgScore))}</span> <span className="ml-1 font-semibold tabular-nums">{r.AvgScore}</span></td>
                    <td className={`${td} text-right`}>{r.TotalLikes}</td>
                    <td className={`${td} text-xs text-slate-500`}>{openId === r.MovieID ? 'Hide ▲' : 'Reviews ▼'}</td>
                  </tr>
                  {openId === r.MovieID && (
                    <tr>
                      <td colSpan={8} className="bg-slate-50 px-6 py-3">
                        {reviews.length === 0 ? <p className="text-sm text-slate-500">Loading...</p> : (
                          <ul className="space-y-2">
                            {reviews.map((v) => (
                              <li key={v.ReviewID} className="rounded-md bg-white px-4 py-2 text-sm shadow-sm">
                                <span className="text-amber-500">{stars(v.Score)}</span>
                                <span className="ml-2 font-semibold">{v.ClientName}</span>
                                <span className="ml-2 text-xs text-slate-500">booking #{v.BookingID} · {v.CreatedAt} · {v.LikeCount} likes</span>
                                <p className="mt-1 text-slate-700">{v.Comment}</p>
                              </li>
                            ))}
                          </ul>
                        )}
                      </td>
                    </tr>
                  )}
                </Fragment>
              ))}
            </tbody>
          </table>
          <p className="mt-2 text-xs text-slate-500">{rows.length} movie(s) · sorted by average score, then number of reviews</p>
        </div>
      )}
    </Card>
  )
}

function ComboChecker() {
  const [bookings, setBookings] = useState<BookingRow[]>([])
  const [bookingId, setBookingId] = useState('')
  const [data, setData] = useState<ComboCheck | null>(null)
  const [error, setError] = useState('')

  useEffect(() => { request<BookingRow[]>('/bookings').then(setBookings).catch(() => {}) }, [])

  async function run(e?: FormEvent, value = bookingId) {
    e?.preventDefault()
    setError(''); setData(null)
    const id = Number(value)
    if (!Number.isInteger(id) || id <= 0) { setError('Booking ID must be a positive integer'); return }
    try {
      setData(await request<ComboCheck>(`/reports/check-combo/${id}`))
    } catch (err) {
      setError((err as Error).message)
    }
  }

  const withCombos = bookings.filter((b) => b.Combos > 0)
  const ok = data?.result === 'OK'

  return (
    <Card title="F2 · Check the ticket combo of a booking" subtitle="Type a booking ID or pick one of the bookings that use combos">
      <form onSubmit={run} className="flex flex-wrap items-center gap-3">
        <input type="number" className="input w-40" placeholder="Booking ID" value={bookingId} onChange={(e) => setBookingId(e.target.value)} />
        <button className="btn-primary">Check</button>
        <span className="text-xs text-slate-500">Bookings with combos:</span>
        {withCombos.map((b) => (
          <button key={b.BookingID} type="button" className="btn px-2 py-1 text-xs"
                  onClick={() => { setBookingId(String(b.BookingID)); run(undefined, String(b.BookingID)) }}>
            #{b.BookingID} · {b.ClientName}
          </button>
        ))}
      </form>
      {error && <ErrorBox msg={error} />}

      {data && (
        <div className="mt-5 space-y-5">
          <div className={`rounded-md border px-4 py-3 ${ok ? 'border-green-200 bg-green-50 text-green-800' : 'border-red-200 bg-red-50 text-red-800'}`}>
            <p className="font-mono text-xs opacity-75">SELECT CheckCombo({bookingId});</p>
            <p className="mt-1 text-lg font-bold">{data.result}</p>
            {data.booking && (
              <p className="mt-1 text-sm">
                {ok ? (data.combos.length ? 'The booking has enough matching tickets, so it can be marked Paid.' : 'This booking uses no combo, nothing to check.')
                  : 'The booking cannot be marked Paid until the missing tickets are added (trg_booking_check_combo_bu).'}
              </p>
            )}
          </div>

          {data.booking && (
            <>
              <p className="text-sm text-slate-600">
                Booking #{data.booking.BookingID} · {data.booking.ClientName} · <Badge tone={statusTone(data.booking.Status)}>{data.booking.Status}</Badge> · TotalAmount {formatMoney(data.booking.TotalAmount)}
              </p>

              <div>
                <h3 className="mb-2 font-bold">Combos in the booking (one cursor row each)</h3>
                <table className="w-full text-sm">
                  <thead><tr><th className={th}>Combo</th><th className={`${th} text-right`}>Qty</th><th className={th}>Requires</th>
                    <th className={`${th} text-right`}>Matching tickets</th><th className={th}>Check</th></tr></thead>
                  <tbody>
                    {data.combos.length === 0 && <tr><td colSpan={5} className="py-4 text-center text-slate-500">No combos</td></tr>}
                    {data.combos.map((c) => {
                      const need = (c.TicketCount ?? 0) * c.Quantity
                      const have = data.tickets.filter((t) => (t.Status === 'Valid' || t.Status === 'CheckedIn') && t.SeatType === c.SeatType && t.Format === c.Format).length
                      return (
                        <tr key={c.ProductID}>
                          <td className={`${td} font-semibold`}>{c.ProductName}</td>
                          <td className={`${td} text-right`}>{c.Quantity}</td>
                          <td className={td}>{need} × {c.Format} · {c.SeatType}</td>
                          <td className={`${td} text-right tabular-nums`}>{have}</td>
                          <td className={td}>{have >= need ? <Badge tone="green">enough</Badge> : <Badge tone="red">missing {need - have}</Badge>}</td>
                        </tr>
                      )
                    })}
                  </tbody>
                </table>
              </div>

              <div>
                <h3 className="mb-2 font-bold">Tickets of the booking</h3>
                <table className="w-full text-sm">
                  <thead><tr><th className={th}>No</th><th className={th}>Movie</th><th className={th}>Screening</th><th className={th}>Seat</th>
                    <th className={th}>Seat type</th><th className={th}>Format</th><th className={th}>Status</th><th className={th}>Fits a combo?</th></tr></thead>
                  <tbody>
                    {data.tickets.length === 0 && <tr><td colSpan={8} className="py-4 text-center text-slate-500">No tickets</td></tr>}
                    {data.tickets.map((t) => {
                      const fits = data.combos.some((c) => c.SeatType === t.SeatType && c.Format === t.Format)
                      return (
                        <tr key={t.TicketNo}>
                          <td className={td}>{t.TicketNo}</td>
                          <td className={td}>{t.Title}</td>
                          <td className={`${td} whitespace-nowrap`}>Room {t.RoomNumber} · {t.ScreenDate} {t.StartTime.slice(0, 5)}</td>
                          <td className={td}>{t.Seat}</td>
                          <td className={td}>{t.SeatType}</td>
                          <td className={td}>{t.Format}</td>
                          <td className={td}><Badge tone={statusTone(t.Status)}>{t.Status}</Badge></td>
                          <td className={td}>{data.combos.length === 0 ? '—' : fits ? <Badge tone="green">yes</Badge> : <Badge tone="red">wrong seat type / format</Badge>}</td>
                        </tr>
                      )
                    })}
                  </tbody>
                </table>
              </div>
            </>
          )}
        </div>
      )}
    </Card>
  )
}
