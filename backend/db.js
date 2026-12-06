// MySQL connection + helper to call stored procedures
const mysql = require('mysql2/promise')
require('dotenv').config()

const pool = mysql.createPool({
  host: process.env.DB_HOST || 'localhost',
  port: Number(process.env.DB_PORT || 3306),
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASS || '',
  database: process.env.DB_NAME || 'cinema',
  dateStrings: true, // return DATE as 'YYYY-MM-DD' to avoid timezone shifts
  charset: 'utf8mb4',
})

// callProc('ListStaff', [a, b, c]) -> rows of the first result set
async function callProc(name, params = []) {
  const placeholders = params.map(() => '?').join(',')
  const [results] = await pool.query(`CALL ${name}(${placeholders})`, params)
  return Array.isArray(results[0]) ? results[0] : []
}

// Send errors to the frontend. Errors from SIGNAL SQLSTATE '45000' -> forward the message as is
function sendError(res, err) {
  console.error(err.code, err.sqlMessage || err.message)
  if (err.sqlState === '45000') return res.status(400).json({ error: err.sqlMessage })
  const messages = {
    ER_DUP_ENTRY: 'The data duplicates an existing record',
    ER_CHECK_CONSTRAINT_VIOLATED: 'The data violates a constraint: ' + err.sqlMessage,
    ER_ROW_IS_REFERENCED_2: 'Cannot delete because the data is referenced by another record',
    ER_NO_REFERENCED_ROW_2: 'The data references a record that does not exist',
    ER_SP_DOES_NOT_EXIST: 'Procedure/function has not been created in the database: ' + err.sqlMessage,
    ECONNREFUSED: 'Cannot connect to MySQL. Check that MySQL is running',
    ER_ACCESS_DENIED_ERROR: 'Wrong MySQL username/password. Check backend/.env',
    ER_BAD_DB_ERROR: 'Database cinema does not exist. Run the SQL files first',
  }
  if (messages[err.code]) return res.status(400).json({ error: messages[err.code] })
  res.status(500).json({ error: 'Server error: ' + (err.sqlMessage || err.message) })
}

module.exports = { pool, callProc, sendError }
