// Sections 3.1 + 3.2: every insert/update/delete calls the procedures of section 2.1,
// the list comes from procedure P1 of section 2.3.
const router = require('express').Router();
const { pool, callProc } = require('../db');
const { sendDbError } = require('../errors');

const emptyToNull = (v) => (v === undefined || v === '' ? null : v);

// GET /api/staff?keyword=&cinemaId=&position=&status=&sortBy=   -> ListStaff (P1)
router.get('/', async (req, res) => {
  const { keyword, cinemaId, position, status, sortBy } = req.query;
  try {
    const rows = await callProc('ListStaff', [
      emptyToNull(keyword),
      emptyToNull(cinemaId) === null ? null : Number(cinemaId),
      emptyToNull(position),
      emptyToNull(status),
      sortBy || 'name',
    ]);
    res.json(rows);
  } catch (err) { sendDbError(res, err); }
});

// GET /api/staff/:id  -> get one staff member to fill the edit form
router.get('/:id', async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT s.UserID, u.Name, u.BirthDate, u.Email, u.Phone, s.StartDate, s.Salary,
              s.Status, s.Position, s.CinemaID, s.SupervisorID
       FROM Staff s JOIN Users u ON u.UserID = s.UserID WHERE s.UserID = ?`, [req.params.id]);
    if (!rows.length) return res.status(404).json({ error: 'Staff member not found' });
    res.json(rows[0]);
  } catch (err) { sendDbError(res, err); }
});

// POST /api/staff  -> InsertStaff
router.post('/', async (req, res) => {
  const b = req.body;
  try {
    const rows = await callProc('InsertStaff', [
      b.name, emptyToNull(b.birthDate), b.email, b.phone, b.password,
      emptyToNull(b.startDate), emptyToNull(b.salary), b.position,
      emptyToNull(b.cinemaId), emptyToNull(b.supervisorId),
    ]);
    res.status(201).json({ message: 'Staff member added successfully', userId: rows[0]?.NewUserID });
  } catch (err) { sendDbError(res, err); }
});

// PUT /api/staff/:id  -> UpdateStaff
router.put('/:id', async (req, res) => {
  const b = req.body;
  try {
    await callProc('UpdateStaff', [
      Number(req.params.id), b.name, emptyToNull(b.birthDate), b.email, b.phone,
      emptyToNull(b.startDate), emptyToNull(b.salary), b.position, b.status,
      emptyToNull(b.cinemaId), emptyToNull(b.supervisorId),
    ]);
    res.json({ message: 'Staff member updated successfully' });
  } catch (err) { sendDbError(res, err); }
});

// DELETE /api/staff/:id  -> DeleteStaff
router.delete('/:id', async (req, res) => {
  try {
    await callProc('DeleteStaff', [Number(req.params.id)]);
    res.json({ message: 'Staff member deleted' });
  } catch (err) { sendDbError(res, err); }
});

module.exports = router;
