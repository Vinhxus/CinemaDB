// npm run db:reset  (run from the cinemaDB root folder)
// DROPS database cinema, then re-runs database/01 -> 05. Reads MySQL credentials from backend/.env
const fs = require('fs')
const path = require('path')
const mysql = require('mysql2/promise')
require('dotenv').config({ path: path.join(__dirname, '..', '.env'), quiet: true })

const SQL_DIR = path.join(__dirname, '..', '..', 'database')
const FILES = ['01_schema.sql', '02_triggers.sql', '03_procedures.sql', '04_functions.sql', '05_sample_data.sql']

// Split a file into statements. Handles DELIMITER (only Workbench / mysql CLI understand it),
// ignoring delimiters inside strings or comments.
function splitSql(text) {
  const statements = []
  let delimiter = ';', buf = '', hasCode = false, line = 1, startLine = 1, i = 0
  const take = (n) => {
    const part = text.slice(i, i + n)
    line += part.split('\n').length - 1
    i += n
    return part
  }
  const upTo = (mark, from) => {                 // length up to the end of mark
    const end = text.indexOf(mark, i + from)
    return end === -1 ? text.length - i : end + mark.length - i
  }
  const push = () => {
    if (hasCode) statements.push({ sql: buf.trim(), line: startLine })
    buf = ''; hasCode = false
  }
  const code = (part) => {
    if (!hasCode) { hasCode = true; startLine = line; buf = '' }
    buf += part
  }
  while (i < text.length) {
    const c = text[i]
    if (!hasCode && /^DELIMITER[ \t]/i.test(text.slice(i, i + 10))) {
      delimiter = take(upTo('\n', 0)).trim().split(/\s+/)[1]
      buf = ''
    } else if (text.startsWith(delimiter, i)) {
      take(delimiter.length); push()
    } else if (c === '#' || (c === '-' && text[i + 1] === '-' && /\s/.test(text[i + 2] || ' '))) {
      const end = text.indexOf('\n', i)
      buf += take(end === -1 ? text.length - i : end - i)
    } else if (c === '/' && text[i + 1] === '*') {
      buf += take(upTo('*/', 2))
    } else if (c === "'" || c === '"' || c === '`') {
      let j = i + 1
      while (j < text.length && text[j] !== c) j += text[j] === '\\' && c !== '`' ? 2 : 1
      code('')
      buf += take(j + 1 - i)
    } else if (/\s/.test(c)) {
      buf += take(1)
    } else {
      code('')
      buf += take(1)
    }
  }
  push()
  return statements
}

async function main() {
  const conn = await mysql.createConnection({
    host: process.env.DB_HOST || 'localhost',
    port: Number(process.env.DB_PORT || 3306),
    user: process.env.DB_USER || 'root',
    password: process.env.DB_PASS || '',
    charset: 'utf8mb4',
  })
  try {
    for (const file of FILES) {
      const text = fs.readFileSync(path.join(SQL_DIR, file), 'utf8').replace(/^﻿/, '').replace(/\r\n/g, '\n')
      for (const { sql, line } of splitSql(text)) {
        try { await conn.query(sql) }
        catch (err) {
          err.where = `database/${file}, line ${line}`
          throw err
        }
      }
      console.log(`OK   ${file}`)
    }
    console.log('\nDone. Database cinema has been recreated. Click "Reload" on the web page.')
  } finally {
    await conn.end()
  }
}

main().catch((err) => {
  console.error(`\nERROR${err.where ? ' at ' + err.where : ''}: ${err.sqlMessage || err.message || err.code}`)
  if (err.code === 'ECONNREFUSED') console.error('Is MySQL running?')
  if (err.code === 'ER_ACCESS_DENIED_ERROR') console.error('Check DB_USER / DB_PASS in backend/.env')
  process.exitCode = 1
})
