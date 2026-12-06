// Backend calls + shared types

const API_URL = import.meta.env.VITE_API_URL || 'http://localhost:5000/api'

export type Staff = {
  UserID: number
  Name: string
  BirthDate: string
  Email: string
  Phone: string
  StartDate: string
  Salary: string | number
  Status: 'Active' | 'Suspended' | 'Resigned'
  Position: 'Cashier' | 'Manager'
  CinemaID: number
  CinemaName?: string
  SupervisorID: number | null
  SupervisorName?: string | null
  ProcessedBookings?: number
}

export type Cinema = { CinemaID: number; CinemaName: string }
export type Manager = { UserID: number; Name: string; Salary: string }
export type Genre = { GenreID: number; GenreName: string }
export type Room = { CinemaID: number; RoomNumber: number; RoomType: string; Capacity: number }

// ---- Ca: screenings ----
export type ScreeningLoad = {
  StartTime: string; EndTime: string; MovieID: number; Title: string; Duration: number
  Format: string; Capacity: number; SoldSeats: number
}
export type OccupancyResult = { result: string | null; screenings: ScreeningLoad[] }

// ---- Hoang: bookings ----
export type ClientPoints = {
  UserID: number; Name: string; Email: string; RewardPoints: number
  SumEarnedPoints: string | number; Bookings: number; PaidBookings: string | number
}
export type BookingRow = {
  BookingID: number; ClientID: number; ClientName: string; BookingTime: string; Channel: string; Status: string
  PromoCode: string | null; TotalAmount: string; EarnedPoints: number | null
  Tickets: number; Combos: number; PaymentStatus: string
}
export type TicketRow = {
  TicketNo: number; CinemaID: number; RoomNumber: number; Seat: string; SeatType: string
  ScreenDate: string; StartTime: string; Format: string; Title: string; Price: string; Status: string
}
export type ItemRow = {
  ProductID: number; ProductName: string; ProductType: string; Quantity: number; UnitPrice: string; LineTotal: string
  TicketCount: number | null; SeatType: string | null; Format: string | null; StartDate: string | null; EndDate: string | null
}
export type PaymentRow = {
  PaymentID: number; Amount: string; Method: string; Partner: string | null; Status: string
  PaymentTime: string; TransactionRef: string | null
}
export type BookingInfo = {
  BookingID: number; ClientID: number; ClientName: string; RewardPoints: number; BookingTime: string
  Channel: string; Status: string; TotalAmount: string; EarnedPoints: number | null
  PromoCode: string | null; DiscountType: string | null; DiscountValue: string | null
}
export type BookingDetail = {
  booking: BookingInfo; tickets: TicketRow[]; items: ItemRow[]; payments: PaymentRow[]
  breakdown: {
    validTickets: number; comboSeats: number; chargedTickets: number
    ticketAmount: number; productAmount: number; subtotal: number; discount: number
    expectedTotal: number; paid: boolean; expectedPoints: number | null
  }
}

// ---- Tai: reviews and combos ----
export type ReviewStat = {
  MovieID: number; Title: string; Language: string; ReleaseDate: string
  TotalReviews: number; AvgScore: string; TotalLikes: string | number
}
export type MovieReviewRow = {
  ReviewID: number; ClientName: string; BookingID: number; Score: number; LikeCount: number; Comment: string; CreatedAt: string
}
export type ComboCheck = { result: string; booking: BookingInfo | null; combos: ItemRow[]; tickets: TicketRow[] }

// Call the API; on error throw exactly the message returned by the backend
// (which is the MESSAGE_TEXT of SIGNAL in a procedure/trigger)
export async function request<T>(path: string, options: RequestInit = {}): Promise<T> {
  let res: Response
  try {
    res = await fetch(API_URL + path, {
      headers: { 'Content-Type': 'application/json' },
      ...options,
    })
  } catch {
    throw new Error('Cannot connect to the backend. Run "npm run dev" in the backend folder.')
  }
  const data = await res.json().catch(() => ({}))
  if (!res.ok) throw new Error(data.error || `Error ${res.status}`)
  return data as T
}

// Build a query string, skipping empty values
export function toQuery(params: Record<string, string>) {
  const q = new URLSearchParams()
  Object.entries(params).forEach(([k, v]) => v !== '' && q.append(k, v))
  return q.toString() ? '?' + q.toString() : ''
}

export const formatMoney = (v: string | number) => Number(v).toLocaleString('en-US') + ' VND'
export const formatDate = (d: string) => (d ? d.split('-').reverse().join('/') : '')
