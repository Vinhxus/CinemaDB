// Hoang: bookings — derived attributes computed by the 2.2.2 triggers:
//   Ticket / OrderItem / Promotion -> Booking.TotalAmount -> Booking.EarnedPoints -> Client.RewardPoints
// Read-only page: the values shown come straight from the database; the breakdown recomputes
// them step by step so you can see that the triggers got them right.
import { useEffect, useState } from 'react'
import { formatMoney, request, toQuery } from '../api.ts'
import type { BookingDetail, BookingRow, ClientPoints } from '../api.ts'
import { Badge, Card, ErrorBox, PageHeader, Stat, statusTone, td, th } from '../ui.tsx'

export default function HoangBookings() {
  const [clients, setClients] = useState<ClientPoints[]>([])
  const [bookings, setBookings] = useState<BookingRow[]>([])
  const [filters, setFilters] = useState({ status: '', clientId: '' })
  const [selected, setSelected] = useState<number | null>(null)
  const [detail, setDetail] = useState<BookingDetail | null>(null)
  const [error, setError] = useState('')

  useEffect(() => { request<ClientPoints[]>('/clients').then(setClients).catch((e) => setError(e.message)) }, [])

  useEffect(() => {
    request<BookingRow[]>('/bookings' + toQuery(filters)).then(setBookings).catch((e) => setError(e.message))
  }, [filters])

  async function open(id: number) {
    setSelected(id); setDetail(null); setError('')
    try {
      setDetail(await request<BookingDetail>(`/bookings/${id}`))
    } catch (err) {
      setError((err as Error).message)
    }
  }

  return (
    <div className="space-y-6">
      <Card title="③ Client reward points" subtitle="RewardPoints is stored in Client and kept up to date by trg_booking_au; the next column sums EarnedPoints to check it">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr><th className={th}>Client</th><th className={th}>Email</th><th className={`${th} text-right`}>Bookings</th>
                <th className={`${th} text-right`}>Paid</th><th className={`${th} text-right`}>Σ EarnedPoints</th>
                <th className={`${th} text-right`}>RewardPoints</th><th className={th}>Check</th><th className={th}></th></tr>
            </thead>
            <tbody>
              {clients.map((c) => (
                <tr key={c.UserID} className="hover:bg-slate-50">
                  <td className={`${td} font-semibold`}>{c.Name}</td>
                  <td className={td}>{c.Email}</td>
                  <td className={`${td} text-right`}>{c.Bookings}</td>
                  <td className={`${td} text-right`}>{c.PaidBookings}</td>
                  <td className={`${td} text-right tabular-nums`}>{c.SumEarnedPoints}</td>
                  <td className={`${td} text-right text-lg font-bold tabular-nums`}>{c.RewardPoints}</td>
                  <td className={td}>{Number(c.SumEarnedPoints) === c.RewardPoints ? <Badge tone="green">✓ consistent</Badge> : <Badge tone="red">mismatch</Badge>}</td>
                  <td className={td}><button className="btn px-2 py-1 text-xs" onClick={() => setFilters({ status: '', clientId: String(c.UserID) })}>Bookings</button></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Card>

      <Card title="① ② Bookings" subtitle="Click a row to see how its TotalAmount and EarnedPoints were computed">
        <div className="mb-4 flex flex-wrap gap-2">
          <select className="input w-auto" value={filters.status} onChange={(e) => setFilters({ ...filters, status: e.target.value })}>
            <option value="">All statuses</option>
            {['Holding', 'Paid', 'Cancelled', 'Expired'].map((s) => <option key={s} value={s}>{s}</option>)}
          </select>
          <select className="input w-auto" value={filters.clientId} onChange={(e) => setFilters({ ...filters, clientId: e.target.value })}>
            <option value="">All clients</option>
            {clients.map((c) => <option key={c.UserID} value={c.UserID}>{c.Name}</option>)}
          </select>
          {(filters.status || filters.clientId) && <button className="btn border-transparent" onClick={() => setFilters({ status: '', clientId: '' })}>Clear filters</button>}
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr><th className={th}>#</th><th className={th}>Client</th><th className={th}>Time</th><th className={th}>Channel</th>
                <th className={th}>Status</th><th className={th}>Promo</th><th className={`${th} text-right`}>Tickets</th>
                <th className={`${th} text-right`}>Combos</th><th className={th}>Payment</th>
                <th className={`${th} text-right`}>TotalAmount</th><th className={`${th} text-right`}>EarnedPoints</th></tr>
            </thead>
            <tbody>
              {bookings.length === 0 && <tr><td colSpan={11} className="py-6 text-center text-slate-500">No bookings</td></tr>}
              {bookings.map((b) => (
                <tr key={b.BookingID} onClick={() => open(b.BookingID)}
                    className={`cursor-pointer ${selected === b.BookingID ? 'bg-red-50' : 'hover:bg-slate-50'}`}>
                  <td className={td}>{b.BookingID}</td>
                  <td className={`${td} whitespace-nowrap font-semibold`}>{b.ClientName}</td>
                  <td className={`${td} whitespace-nowrap`}>{b.BookingTime}</td>
                  <td className={td}>{b.Channel}</td>
                  <td className={td}><Badge tone={statusTone(b.Status)}>{b.Status}</Badge></td>
                  <td className={td}>{b.PromoCode ?? '—'}</td>
                  <td className={`${td} text-right`}>{b.Tickets}</td>
                  <td className={`${td} text-right`}>{b.Combos}</td>
                  <td className={td}><Badge tone={b.PaymentStatus === 'Success' ? 'green' : b.PaymentStatus === 'Not paid' ? 'amber' : 'slate'}>{b.PaymentStatus}</Badge></td>
                  <td className={`${td} whitespace-nowrap text-right font-semibold tabular-nums`}>{formatMoney(b.TotalAmount)}</td>
                  <td className={`${td} text-right tabular-nums`}>{b.EarnedPoints ?? 'NULL'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        {error && <ErrorBox msg={error} />}
      </Card>

      {detail && <BookingBreakdown d={detail} />}
    </div>
  )
}

function BookingBreakdown({ d }: { d: BookingDetail }) {
  const { booking: b, tickets, items, payments, breakdown: k } = d
  const totalOk = Number(b.TotalAmount) === k.expectedTotal
  const pointsOk = (b.EarnedPoints ?? null) === k.expectedPoints
  let covered = k.comboSeats

  return (
    <Card title={`Booking #${b.BookingID} — ${b.ClientName}`}
          subtitle={`${b.Channel} · ${b.Status} · booked at ${b.BookingTime} · client now has ${b.RewardPoints} reward points`}>
      <div className="grid gap-4 sm:grid-cols-3">
        <Stat label="TotalAmount (in DB)" value={formatMoney(b.TotalAmount)}
              note={totalOk ? <Badge tone="green">✓ equals the recomputed value</Badge> : <Badge tone="red">recomputed: {formatMoney(k.expectedTotal)}</Badge>} />
        <Stat label="EarnedPoints (in DB)" value={b.EarnedPoints ?? 'NULL'}
              note={pointsOk ? <Badge tone="green">✓ equals the recomputed value</Badge> : <Badge tone="red">recomputed: {String(k.expectedPoints)}</Badge>} />
        <Stat label="Successful payment" value={k.paid ? 'Yes' : 'No'} note={k.paid ? 'Points are granted' : 'EarnedPoints stays NULL until a payment succeeds'} />
      </div>

      <h3 className="mb-2 mt-6 font-bold">Step ① — TotalAmount</h3>
      <div className="rounded-md bg-slate-50 px-4 py-3 font-mono text-sm leading-7">
        <div>Charged tickets &nbsp;&nbsp;{k.chargedTickets} of {k.validTickets} valid tickets{k.comboSeats > 0 && ` (${k.comboSeats} covered by combos)`} = {formatMoney(k.ticketAmount)}</div>
        <div>+ Products &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;{items.length} line(s) = {formatMoney(k.productAmount)}</div>
        <div>= Subtotal &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;{formatMoney(k.subtotal)}</div>
        <div>− Discount &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;{b.PromoCode ? `${b.PromoCode} (${b.DiscountType === 'Percentage' ? Number(b.DiscountValue) + '%' : formatMoney(b.DiscountValue ?? 0)})` : 'no promotion'} = {formatMoney(k.discount)}</div>
        <div className="font-bold">= TotalAmount &nbsp;&nbsp;&nbsp;&nbsp;{formatMoney(k.expectedTotal)}</div>
      </div>

      <h3 className="mb-2 mt-6 font-bold">Step ② — EarnedPoints</h3>
      <div className="rounded-md bg-slate-50 px-4 py-3 font-mono text-sm">
        {k.paid ? <>⌊ {k.expectedTotal.toLocaleString('en-US')} / 10,000 ⌋ = <span className="font-bold">{k.expectedPoints}</span> points → added to RewardPoints of {b.ClientName}</>
          : <>No successful payment → EarnedPoints = NULL (nothing added to RewardPoints)</>}
      </div>

      <h3 className="mb-2 mt-6 font-bold">Tickets ({tickets.length})</h3>
      <table className="w-full text-sm">
        <thead><tr><th className={th}>No</th><th className={th}>Movie</th><th className={th}>Screening</th><th className={th}>Seat</th>
          <th className={th}>Status</th><th className={`${th} text-right`}>Price</th><th className={th}>Counted as</th></tr></thead>
        <tbody>
          {tickets.length === 0 && <tr><td colSpan={7} className="py-4 text-center text-slate-500">No tickets</td></tr>}
          {tickets.map((t) => {
            const valid = t.Status === 'Valid' || t.Status === 'CheckedIn'
            let as = 'not counted'
            if (valid && covered > 0) { as = 'covered by combo'; covered-- } else if (valid) as = 'charged'
            return (
              <tr key={t.TicketNo}>
                <td className={td}>{t.TicketNo}</td>
                <td className={td}>{t.Title}</td>
                <td className={`${td} whitespace-nowrap`}>Cinema {t.CinemaID} · Room {t.RoomNumber} · {t.ScreenDate} {t.StartTime.slice(0, 5)} · {t.Format}</td>
                <td className={td}>{t.Seat} ({t.SeatType})</td>
                <td className={td}><Badge tone={statusTone(t.Status)}>{t.Status}</Badge></td>
                <td className={`${td} text-right tabular-nums`}>{formatMoney(t.Price)}</td>
                <td className={td}><Badge tone={as === 'charged' ? 'sky' : as === 'covered by combo' ? 'amber' : 'slate'}>{as}</Badge></td>
              </tr>
            )
          })}
        </tbody>
      </table>

      <h3 className="mb-2 mt-6 font-bold">Products ({items.length})</h3>
      <table className="w-full text-sm">
        <thead><tr><th className={th}>Product</th><th className={th}>Type</th><th className={`${th} text-right`}>Qty</th>
          <th className={`${th} text-right`}>Unit price</th><th className={`${th} text-right`}>Line total</th><th className={th}>Combo includes</th></tr></thead>
        <tbody>
          {items.length === 0 && <tr><td colSpan={6} className="py-4 text-center text-slate-500">No products</td></tr>}
          {items.map((i) => (
            <tr key={i.ProductID}>
              <td className={td}>{i.ProductName}</td>
              <td className={td}>{i.ProductType}</td>
              <td className={`${td} text-right`}>{i.Quantity}</td>
              <td className={`${td} text-right tabular-nums`}>{formatMoney(i.UnitPrice)}</td>
              <td className={`${td} text-right tabular-nums`}>{formatMoney(i.LineTotal)}</td>
              <td className={td}>{i.TicketCount ? `${i.TicketCount * i.Quantity} × ${i.Format} ${i.SeatType} ticket(s)` : '—'}</td>
            </tr>
          ))}
        </tbody>
      </table>

      <h3 className="mb-2 mt-6 font-bold">Payments ({payments.length})</h3>
      <table className="w-full text-sm">
        <thead><tr><th className={th}>ID</th><th className={th}>Method</th><th className={th}>Partner</th><th className={th}>Reference</th>
          <th className={th}>Time</th><th className={`${th} text-right`}>Amount</th><th className={th}>Status</th></tr></thead>
        <tbody>
          {payments.length === 0 && <tr><td colSpan={7} className="py-4 text-center text-slate-500">No payments</td></tr>}
          {payments.map((p) => (
            <tr key={p.PaymentID}>
              <td className={td}>{p.PaymentID}</td>
              <td className={td}>{p.Method}</td>
              <td className={td}>{p.Partner ?? '—'}</td>
              <td className={td}>{p.TransactionRef ?? '—'}</td>
              <td className={`${td} whitespace-nowrap`}>{p.PaymentTime}</td>
              <td className={`${td} text-right tabular-nums`}>{formatMoney(p.Amount)}</td>
              <td className={td}><Badge tone={statusTone(p.Status)}>{p.Status}</Badge></td>
            </tr>
          ))}
        </tbody>
      </table>
    </Card>
  )
}
