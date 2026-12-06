// Section 3.3: screen calling another procedure (2.3 - P2) and function (2.4 - F2)
const router = require('express').Router();
const { pool, callProc } = require('../db');
const { sendDbError } = require('../errors');

// GET /api/reports/review-stats?genreId=&fromDate=&minReviews=   -> ReviewStatsByMovie (P2)
router.get('/review-stats', async (req, res) => {
  const { genreId, fromDate, minReviews } = req.query;
  if (minReviews !== undefined && minReviews !== '' && (!Number.isInteger(+minReviews) || +minReviews < 0)) {
    return res.status(400).json({ error: 'Minimum number of reviews must be a non-negative integer' });
  }
  try {
    const rows = await callProc('ReviewStatsByMovie', [
      genreId ? Number(genreId) : null, fromDate || null, minReviews ? Number(minReviews) : 0,
    ]);
    res.json(rows);
  } catch (err) { sendDbError(res, err); }
});

// GET /api/reports/check-combo/:bookingId   -> CheckCombo (F2)
router.get('/check-combo/:bookingId', async (req, res) => {
  const id = Number(req.params.bookingId);
  if (!Number.isInteger(id) || id <= 0) return res.status(400).json({ error: 'Booking ID must be a positive integer' });
  try {
    const [rows] = await pool.query('SELECT CheckCombo(?) AS result', [id]);
    res.json({ result: rows[0].result });
  } catch (err) { sendDbError(res, err); }
});

module.exports = router;
