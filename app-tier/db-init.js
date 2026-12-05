'use strict';

// One-time initializer for the private Azure MySQL server. This is run as a
// manual Azure Container Apps Job inside the VNet, never from a public shell.
// It is safe to re-run because the schema and seed script are idempotent.

const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');

const required = ['DB_HOST', 'DB_ADMIN_USER', 'DB_ADMIN_PASSWORD', 'APP_DB_PASSWORD'];
for (const name of required) {
  if (!process.env[name]) {
    console.error(`[fatal] ${name} is required`);
    process.exit(1);
  }
}

async function main() {
  const appUser = process.env.APP_DB_USER || 'digiquiz_app';
  if (!/^[A-Za-z0-9_]+$/.test(appUser)) {
    throw new Error('APP_DB_USER must contain only letters, digits, and underscores');
  }

  const connection = await mysql.createConnection({
    host: process.env.DB_HOST,
    port: Number(process.env.DB_PORT || 3306),
    user: process.env.DB_ADMIN_USER,
    password: process.env.DB_ADMIN_PASSWORD,
    database: 'mysql',
    multipleStatements: true,
    ssl: process.env.DB_SSL === 'true' ? { rejectUnauthorized: false } : undefined,
  });

  try {
    const seedSql = fs.readFileSync(path.join(__dirname, 'digiquiz.sql'), 'utf8');
    await connection.query(seedSql);

    // The username is restricted above because MySQL account names cannot be
    // supplied as bind parameters.
    // MySQL does not support a server-side prepared-statement placeholder for
    // IDENTIFIED BY. `format` performs mysql2 client-side escaping, so the
    // resulting SQL literal is safe while the password remains out of logs.
    const passwordLiteral = connection.format('?', [process.env.APP_DB_PASSWORD]);
    await connection.query(`CREATE USER IF NOT EXISTS '${appUser}'@'%' IDENTIFIED BY ${passwordLiteral}`);
    await connection.query(`ALTER USER '${appUser}'@'%' IDENTIFIED BY ${passwordLiteral}`);
    await connection.query(`GRANT SELECT, INSERT, UPDATE, DELETE ON digiquiz.* TO '${appUser}'@'%'`);
    await connection.query('FLUSH PRIVILEGES');

    const [rows] = await connection.query('SELECT COUNT(*) AS quizzes FROM digiquiz.quizzes');
    if (rows[0].quizzes !== 3) {
      throw new Error(`seed verification failed: expected 3 quizzes, got ${rows[0].quizzes}`);
    }
    console.log(JSON.stringify({ status: 'ok', quizzes: rows[0].quizzes, appUser }));
  } finally {
    await connection.end();
  }
}

main().catch((error) => {
  console.error('[db-init] failed:', error.message);
  process.exit(1);
});
