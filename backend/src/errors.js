// Errors from SIGNAL SQLSTATE '45000' in a procedure/trigger -> 400 with the message as is
// CHECK/FK/UNIQUE constraint errors -> 400 with a readable message
// Other errors -> 500
function sendDbError(res, err) {
  console.error(err.code, err.sqlMessage || err.message);
  if (err.sqlState === '45000') {
    return res.status(400).json({ error: err.sqlMessage });
  }
  const map = {
    ER_DUP_ENTRY: 'The data duplicates an existing record',
    ER_CHECK_CONSTRAINT_VIOLATED: 'The data violates a constraint: ' + (err.sqlMessage || ''),
    ER_ROW_IS_REFERENCED_2: 'Cannot delete because the data is referenced by another record',
    ER_NO_REFERENCED_ROW_2: 'The data references a record that does not exist',
    ER_SP_DOES_NOT_EXIST: 'Procedure/function has not been created in the database: ' + (err.sqlMessage || ''),
  };
  if (map[err.code]) return res.status(400).json({ error: map[err.code] });
  if (err.code === 'ECONNREFUSED' || err.code === 'ER_ACCESS_DENIED_ERROR' || err.code === 'ER_BAD_DB_ERROR') {
    return res.status(500).json({ error: 'Cannot connect to the database. Check MySQL and backend/.env' });
  }
  return res.status(500).json({ error: 'Server error: ' + (err.sqlMessage || err.message) });
}

module.exports = { sendDbError };
