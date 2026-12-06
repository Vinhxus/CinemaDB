// Express backend. Insert/update/delete always call stored procedures (required by the assignment), no ORM.
const express = require('express')
const cors = require('cors')
const { pool, callProc, sendError } = require('./db')

const app = express()
app.use(cors())
app.use(express.json())

const orNull = (v) => (v === undefined || v === '' ? null : v)

// Connection check: http://localhost:5000/api/health
app.get('/api/health', async (req, res) => {
  try {
    const [rows] = await pool.query('SELECT DATABASE() AS db, VERSION() AS version')
    res.json({ ok: true, ...rows[0] })
  } catch (err) { sendError(res, err) }
})

// ===================== Vinh: STAFF (2.1, 2.3 P1 / screens 3.1, 3.2) =====================

// List -> ListStaff (P1, section 2.3)
app.get('/api/staff', async (req, res) => {
  const { keyword, cinemaId, position, status, sortBy } = req.query
  try {
    const rows = await callProc('ListStaff', [
      orNull(keyword), cinemaId ? Number(cinemaId) : null, orNull(position), orNull(status), sortBy || 'name',
    ])
    res.json(rows)
  } catch (err) { sendError(res, err) }
})

// Get one staff member to fill the edit form
app.get('/api/staff/:id', async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT s.UserID, u.Name, u.BirthDate, u.Email, u.Phone, s.StartDate, s.Salary,
              s.Status, s.Position, s.CinemaID, s.SupervisorID
       FROM Staff s JOIN Users u ON u.UserID = s.UserID WHERE s.UserID = ?`, [req.params.id])
    if (rows.length === 0) return res.status(404).json({ error: 'Staff member not found' })
    res.json(rows[0])
  } catch (err) { sendError(res, err) }
})

// Insert -> InsertStaff
app.post('/api/staff', async (req, res) => {
  const b = req.body
  try {
    const rows = await callProc('InsertStaff', [
      b.name, orNull(b.birthDate), b.email, b.phone, b.password,
      orNull(b.startDate), orNull(b.salary), b.position, orNull(b.cinemaId), orNull(b.supervisorId),
    ])
    res.status(201).json({ message: 'Staff member added successfully', userId: rows[0]?.NewUserID })
  } catch (err) { sendError(res, err) }
})

// Update -> UpdateStaff
app.put('/api/staff/:id', async (req, res) => {
  const b = req.body
  try {
    await callProc('UpdateStaff', [
      Number(req.params.id), b.name, orNull(b.birthDate), b.email, b.phone,
      orNull(b.startDate), orNull(b.salary), b.position, b.status, orNull(b.cinemaId), orNull(b.supervisorId),
    ])
    res.json({ message: 'Staff member updated successfully' })
  } catch (err) { sendError(res, err) }
})

// Delete -> DeleteStaff
app.delete('/api/staff/:id', async (req, res) => {
  try {
    await callProc('DeleteStaff', [Number(req.params.id)])
    res.json({ message: 'Staff member deleted' })
  } catch (err) { sendError(res, err) }
})

// ===================== DROPDOWN DATA =====================

app.get('/api/cinemas', async (req, res) => {
  try {
    const [rows] = await pool.query('SELECT CinemaID, CinemaName FROM Cinema ORDER BY CinemaName')
    res.json(rows)
  } catch (err) { sendError(res, err) }
})

// Active managers of a cinema (to pick a supervisor for a Cashier)
app.get('/api/managers', async (req, res) => {
  const cinemaId = req.query.cinemaId || null
  try {
    const [rows] = await pool.query(
      `SELECT s.UserID, u.Name, s.Salary FROM Staff s JOIN Users u ON u.UserID = s.UserID
       WHERE s.Position = 'Manager' AND s.Status = 'Active' AND (? IS NULL OR s.CinemaID = ?)
       ORDER BY u.Name`, [cinemaId, cinemaId])
    res.json(rows)
  } catch (err) { sendError(res, err) }
})

app.get('/api/genres', async (req, res) => {
  try {
    const [rows] = await pool.query('SELECT GenreID, GenreName FROM Genre ORDER BY GenreName')
    res.json(rows)
  } catch (err) { sendError(res, err) }
})

// ===================== Ca: SCREENINGS (2.2.1 trigger, 2.4 F1) =====================

// Screening rooms of a cinema (dropdown)
app.get('/api/rooms', async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT CinemaID, RoomNumber, RoomType, Capacity FROM ScreeningRoom
       WHERE (? IS NULL OR CinemaID = ?) ORDER BY CinemaID, RoomNumber`,
      [req.query.cinemaId || null, req.query.cinemaId || null])
    res.json(rows)
  } catch (err) { sendError(res, err) }
})

// Dates that have at least one screening (quick-pick buttons)
app.get('/api/screening-dates', async (req, res) => {
  try {
    const [rows] = await pool.query('SELECT DISTINCT ScreenDate FROM Screening ORDER BY ScreenDate')
    res.json(rows.map((r) => r.ScreenDate))
  } catch (err) { sendError(res, err) }
})

// -> RoomOccupancyRate (F1), plus a per-screening breakdown for the same room and date
app.get('/api/reports/occupancy', async (req, res) => {
  const cinemaId = Number(req.query.cinemaId)
  const roomNumber = Number(req.query.roomNumber)
  const { date } = req.query
  if (!Number.isInteger(cinemaId) || cinemaId <= 0) return res.status(400).json({ error: 'Please select a cinema' })
  if (!Number.isInteger(roomNumber) || roomNumber <= 0) return res.status(400).json({ error: 'Please select a screening room' })
  if (!date || !/^\d{4}-\d{2}-\d{2}$/.test(date)) return res.status(400).json({ error: 'Please select a valid screening date' })
  try {
    const [rows] = await pool.query('SELECT RoomOccupancyRate(?, ?, ?) AS result', [cinemaId, roomNumber, date])
    const [screenings] = await pool.query(
      `SELECT s.StartTime, ADDTIME(s.StartTime, SEC_TO_TIME(m.Duration * 60)) AS EndTime,
              m.MovieID, m.Title, m.Duration, s.Format, r.Capacity,
              (SELECT COUNT(DISTINCT t.SeatRow, t.SeatNumber)
                 FROM Ticket t JOIN Booking b ON b.BookingID = t.BookingID
                WHERE t.CinemaID = s.CinemaID AND t.RoomNumber = s.RoomNumber
                  AND t.ScreenDate = s.ScreenDate AND t.StartTime = s.StartTime
                  AND t.Status IN ('Valid','CheckedIn') AND b.Status IN ('Holding','Paid')) AS SoldSeats
       FROM Screening s
       JOIN Movie m ON m.MovieID = s.MovieID
       JOIN ScreeningRoom r ON r.CinemaID = s.CinemaID AND r.RoomNumber = s.RoomNumber
       WHERE s.CinemaID = ? AND s.RoomNumber = ? AND s.ScreenDate = ?
       ORDER BY s.StartTime`, [cinemaId, roomNumber, date])
    res.json({ result: rows[0].result, screenings })
  } catch (err) { sendError(res, err) }
})

// ===================== Hoang: BOOKINGS (2.2.2 derived attributes) =====================
// Read-only: TotalAmount, EarnedPoints and RewardPoints are computed by triggers in the database.

app.get('/api/clients', async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT c.UserID, u.Name, u.Email, c.RewardPoints,
              COALESCE(SUM(b.EarnedPoints), 0) AS SumEarnedPoints,
              COUNT(b.BookingID) AS Bookings,
              SUM(b.EarnedPoints IS NOT NULL) AS PaidBookings
       FROM Client c JOIN Users u ON u.UserID = c.UserID
       LEFT JOIN Booking b ON b.ClientID = c.UserID
       GROUP BY c.UserID, u.Name, u.Email, c.RewardPoints
       ORDER BY c.RewardPoints DESC, u.Name`)
    res.json(rows)
  } catch (err) { sendError(res, err) }
})

app.get('/api/bookings', async (req, res) => {
  const { status, clientId } = req.query
  try {
    const [rows] = await pool.query(
      `SELECT b.BookingID, b.ClientID, u.Name AS ClientName, b.BookingTime, b.Channel, b.Status,
              p.PromoCode, b.TotalAmount, b.EarnedPoints,
              (SELECT COUNT(*) FROM Ticket t WHERE t.BookingID = b.BookingID AND t.Status IN ('Valid','CheckedIn')) AS Tickets,
              (SELECT COUNT(*) FROM OrderItem oi JOIN Combo c ON c.ProductID = oi.ProductID WHERE oi.BookingID = b.BookingID) AS Combos,
              CASE WHEN EXISTS (SELECT 1 FROM Payment pm WHERE pm.BookingID = b.BookingID AND pm.Status = 'Success') THEN 'Success'
                   WHEN EXISTS (SELECT 1 FROM Payment pm WHERE pm.BookingID = b.BookingID) THEN 'Not paid'
                   ELSE 'No payment' END AS PaymentStatus
       FROM Booking b
       JOIN Users u ON u.UserID = b.ClientID
       LEFT JOIN Promotion p ON p.PromotionID = b.PromotionID
       WHERE (? IS NULL OR b.Status = ?) AND (? IS NULL OR b.ClientID = ?)
       ORDER BY b.BookingID`, [orNull(status), orNull(status), orNull(clientId), orNull(clientId)])
    res.json(rows)
  } catch (err) { sendError(res, err) }
})

// Everything about one booking + the TotalAmount breakdown recomputed step by step
async function bookingDetail(id) {
  const [[booking]] = await pool.query(
    `SELECT b.*, u.Name AS ClientName, c.RewardPoints, p.PromoCode, p.DiscountType, p.DiscountValue
     FROM Booking b JOIN Users u ON u.UserID = b.ClientID JOIN Client c ON c.UserID = b.ClientID
     LEFT JOIN Promotion p ON p.PromotionID = b.PromotionID WHERE b.BookingID = ?`, [id])
  if (!booking) return null
  const [tickets] = await pool.query(
    `SELECT t.TicketNo, t.CinemaID, t.RoomNumber, CONCAT(t.SeatRow, t.SeatNumber) AS Seat, st.SeatType,
            t.ScreenDate, t.StartTime, sc.Format, m.Title, t.Price, t.Status
     FROM Ticket t
     JOIN Seat st ON st.CinemaID = t.CinemaID AND st.RoomNumber = t.RoomNumber
                 AND st.SeatRow = t.SeatRow AND st.SeatNumber = t.SeatNumber
     JOIN Screening sc ON sc.CinemaID = t.CinemaID AND sc.RoomNumber = t.RoomNumber
                      AND sc.ScreenDate = t.ScreenDate AND sc.StartTime = t.StartTime
     JOIN Movie m ON m.MovieID = sc.MovieID
     WHERE t.BookingID = ? ORDER BY t.TicketNo`, [id])
  const [items] = await pool.query(
    `SELECT oi.ProductID, p.ProductName, p.ProductType, oi.Quantity, oi.UnitPrice,
            oi.Quantity * oi.UnitPrice AS LineTotal,
            c.TicketCount, c.SeatType, c.Format, c.StartDate, c.EndDate
     FROM OrderItem oi JOIN Product p ON p.ProductID = oi.ProductID
     LEFT JOIN Combo c ON c.ProductID = oi.ProductID
     WHERE oi.BookingID = ? ORDER BY oi.ProductID`, [id])
  const [payments] = await pool.query(
    `SELECT PaymentID, Amount, Method, Partner, Status, PaymentTime, TransactionRef
     FROM Payment WHERE BookingID = ? ORDER BY PaymentID`, [id])

  // Same rules as the CalcBookingTotal function: the first N valid tickets are covered by combos
  const comboSeats = items.reduce((s, i) => s + (i.TicketCount ? i.Quantity * i.TicketCount : 0), 0)
  const validTickets = tickets.filter((t) => t.Status === 'Valid' || t.Status === 'CheckedIn')
  const chargedTickets = validTickets.slice(comboSeats)
  const ticketAmount = chargedTickets.reduce((s, t) => s + Number(t.Price), 0)
  const productAmount = items.reduce((s, i) => s + Number(i.LineTotal), 0)
  const subtotal = ticketAmount + productAmount
  let discount = 0
  if (booking.PromoCode) {
    discount = booking.DiscountType === 'Percentage' ? subtotal * Number(booking.DiscountValue) / 100 : Number(booking.DiscountValue)
  }
  const expectedTotal = Math.round(Math.max(subtotal - discount, 0))
  const paid = payments.some((p) => p.Status === 'Success')
  const breakdown = {
    validTickets: validTickets.length,
    comboSeats: Math.min(comboSeats, validTickets.length),
    chargedTickets: chargedTickets.length,
    ticketAmount, productAmount, subtotal, discount: Math.round(discount),
    expectedTotal, paid,
    expectedPoints: paid ? Math.floor(expectedTotal / 10000) : null,
  }
  return { booking, tickets, items, payments, breakdown }
}

app.get('/api/bookings/:id', async (req, res) => {
  const id = Number(req.params.id)
  if (!Number.isInteger(id) || id <= 0) return res.status(400).json({ error: 'Booking ID must be a positive integer' })
  try {
    const detail = await bookingDetail(id)
    if (!detail) return res.status(404).json({ error: `Booking ${id} not found` })
    res.json(detail)
  } catch (err) { sendError(res, err) }
})

// ===================== Tai: REVIEWS AND COMBOS (2.3 P2, 2.4 F2) =====================

// -> ReviewStatsByMovie (P2)
app.get('/api/reports/review-stats', async (req, res) => {
  const { genreId, fromDate, minReviews } = req.query
  if (minReviews && (!Number.isInteger(+minReviews) || +minReviews < 0)) {
    return res.status(400).json({ error: 'Minimum number of reviews must be a non-negative integer' })
  }
  try {
    const rows = await callProc('ReviewStatsByMovie', [
      genreId ? Number(genreId) : null, orNull(fromDate), minReviews ? Number(minReviews) : 0,
    ])
    res.json(rows)
  } catch (err) { sendError(res, err) }
})

// Reviews of one movie (detail under a P2 row)
app.get('/api/movies/:id/reviews', async (req, res) => {
  const { fromDate } = req.query
  try {
    const [rows] = await pool.query(
      `SELECT r.ReviewID, u.Name AS ClientName, r.BookingID, mr.Score, mr.LikeCount, r.Comment, r.CreatedAt
       FROM MovieReview mr JOIN Review r ON r.ReviewID = mr.ReviewID JOIN Users u ON u.UserID = r.ClientID
       WHERE mr.MovieID = ? AND (? IS NULL OR r.CreatedAt >= ?)
       ORDER BY mr.Score DESC, r.CreatedAt DESC`, [Number(req.params.id), orNull(fromDate), orNull(fromDate)])
    res.json(rows)
  } catch (err) { sendError(res, err) }
})

// -> CheckCombo (F2), plus the combos and tickets of the booking
app.get('/api/reports/check-combo/:bookingId', async (req, res) => {
  const id = Number(req.params.bookingId)
  if (!Number.isInteger(id) || id <= 0) return res.status(400).json({ error: 'Booking ID must be a positive integer' })
  try {
    const [rows] = await pool.query('SELECT CheckCombo(?) AS result', [id])
    const detail = await bookingDetail(id)
    res.json({
      result: rows[0].result,
      booking: detail?.booking ?? null,
      combos: detail ? detail.items.filter((i) => i.TicketCount) : [],
      tickets: detail?.tickets ?? [],
    })
  } catch (err) { sendError(res, err) }
})

const PORT = process.env.PORT || 5000
app.listen(PORT, () => console.log(`Backend running at http://localhost:${PORT}`))
