# Setup notes

The setup steps are in the [README](../README.md#setup). This page holds the notes that help when a step goes wrong.

## Machine

- **Prerequisites:** Git, Python 3, PostgreSQL (on a Mac: [Postgres.app](https://postgresapp.com)), and optionally VS Code with the Python and PostgreSQL extensions. The VS Code extensions do not install Python or PostgreSQL; those are separate installs.
- **Clone to a folder that is not cloud-synced** (iCloud Drive, OneDrive, Dropbox). Sync tools can duplicate or offload files inside `.git` and `.venv`.
- **On a new computer,** set `git config --global user.name` and `user.email` before the first commit.
- **`.env` does not come along with a clone:** it is git-ignored, so recreate it from `.env.example` on every computer.
- **Postgres.app:** the default user is your macOS user name, and local connections are trusted, so any password works (VS Code's connection form does not accept an empty one). The server must be running in Postgres.app; *Connection refused* on port 5432 means it is not.

## Database

- **Create the database while connected to the default `postgres` database,** then connect to `bankruptcies` for everything else.
- **Run the SQL against the `bankruptcies` database, not the default `postgres` database.** In the VS Code PostgreSQL extension the active database is shown above the editor and in the status bar; an editor connected to `postgres` creates schemas in the wrong place or fails with "relation does not exist".
- **`CREATE TABLE IF NOT EXISTS` does not update an existing table.** If a control table already exists with an older definition (for example `load_periods` without `table_loaded`), running the file again does nothing, and the ingest fails with *column "table_loaded" does not exist*. Drop the old table (and the view that depends on it) and run the files again. While the tables are empty, nothing is lost.
- **Changing a view's columns:** `CREATE OR REPLACE VIEW` can add columns at the end, but cannot remove or rename them (*"cannot drop columns from view"*). Drop the view first, then create it again. Dropping with `CASCADE` also drops the views built on it, so rerun those files in dependency order (see [silver](silver.md#silverdim_periods)).

## VS Code

- **Run button does nothing?** `CREATE VIEW` returns no rows, so *No result found* in the results panel is normal; errors appear in the **Output** tab (channel *PostgreSQL*). If even a `SELECT` shows nothing, the extension has hung: reload the window (*Developer: Reload Window*) and check in DBeaver that earlier statements actually ran.
