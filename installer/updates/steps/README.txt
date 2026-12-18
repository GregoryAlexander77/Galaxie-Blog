Database steps (2026-12-18). See "Database steps" in models/DatabaseUpdater.cfc.

One file per change a build makes to the database, named  YYYYMMDD-N-a-few-words.cfm  (eg. 20261216-1-visitor-locations.cfm).
The blog runs each one once, on its next start or ?reinit=1, and writes it in the DatabaseStep table. Blog Updates lists them.

Rules:
- Only add: tables, columns, longer columns, rows, values for new columns. Never rename, drop or shorten, so rollback stays safe.
- Safe to run again, and never change what the owner set. Use the helpers in DatabaseUpdater.cfc: ensureColumns, widenColumn,
  unlimitColumn, createTableIfMissing, ensureOrmTables, ensureIndexes, seedTables, addMissingIniKeys, removeFiles, runSql.
- runSql({ sqlServer: "...", mySql: "...", postgre: "..." }) for anything else; a database with no SQL fails the step.
- Start the file with  <!--- description: what it does, for the owner --->
- Never change or rename a step once it has shipped: add a new one.
