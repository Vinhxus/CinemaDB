// npm run db:reset  (chạy ở thư mục gốc cinemaDB)
// XÓA database cinema rồi chạy lại database/01 -> 05. Đọc tài khoản MySQL từ backend/.env
const fs = require('fs')
const path = require('path')
const mysql = require('mysql2/promise')
require('dotenv').config({ path: path.join(__dirname, '..', '.env'), quiet: true })

const SQL_DIR = path.join(__dirname, '..', '..', 'database')
const FILES = ['01_schema.sql', '02_triggers.sql', '03_procedures.sql', '04_functions.sql', '05_sample_data.sql']

// Tách file thành từng câu lệnh. Hiểu lệnh DELIMITER (chỉ Workbench / mysql CLI mới hiểu),
// bỏ qua dấu phân cách nằm trong chuỗi hoặc chú thích.
function splitSql(text) {
  const statements = []
  let delimiter = ';', buf = '', hasCode = false, line = 1, startLine = 1, i = 0
  const take = (n) => {
    const part = text.slice(i, i + n)
    line += part.split('\n').length - 1
    i += n
    return part
  }
  const upTo = (mark, from) => {                 // độ dài tính đến hết dấu mark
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
          err.where = `database/${file}, dòng ${line}`
          throw err
        }
      }
      console.log(`OK   ${file}`)
    }
    console.log('\nXong. Database cinema đã được tạo lại. Bấm "Tải lại" trên web.')
  } finally {
    await conn.end()
  }
}

main().catch((err) => {
  console.error(`\nLỖI${err.where ? ' tại ' + err.where : ''}: ${err.sqlMessage || err.message || err.code}`)
  if (err.code === 'ECONNREFUSED') console.error('MySQL chưa chạy?')
  if (err.code === 'ER_ACCESS_DENIED_ERROR') console.error('Kiểm tra DB_USER / DB_PASS trong backend/.env')
  process.exitCode = 1
})
