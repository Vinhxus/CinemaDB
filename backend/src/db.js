const mysql = require('mysql2/promise');
require('dotenv').config();

const pool = mysql.createPool({
  host: process.env.DB_HOST || 'localhost',
  port: Number(process.env.DB_PORT || 3306),
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASS || '',
  database: process.env.DB_NAME || 'cinema',
  dateStrings: true,          // return DATE as 'YYYY-MM-DD' to avoid timezone shifts
  charset: 'utf8mb4',
});

// Call a stored procedure: callProc('ListStaff', [a, b, c]) -> rows of the first result set
async function callProc(name, params = []) {
  const placeholders = params.map(() => '?').join(',');
  const [results] = await pool.query(`CALL ${name}(${placeholders})`, params);
  return Array.isArray(results[0]) ? results[0] : [];
}

module.exports = { pool, callProc };
