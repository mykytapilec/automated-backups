# Automated DB Backups

Automated MongoDB backup solution with scheduled backups and remote storage using Cloudflare R2.

## Project Goal

Build a reliable backup workflow that:

- Creates MongoDB backups every 12 hours.
- Packages database dumps into compressed archives.
- Uploads backup archives to Cloudflare R2.
- Supports database restoration from stored backups.

## Technology Stack

- MongoDB
- Bash
- mongodump
- mongorestore
- AWS CLI
- Cloudflare R2

## Project Structure

```text
automated-backups/
├── config/
├── docs/
├── scripts/
├── .gitignore
└── README.md
```

## Project Requirements

- A server with a running MongoDB instance.
- Test data in the database.
- Cloudflare R2 bucket.
- MongoDB Database Tools.
- AWS CLI configured for Cloudflare R2 access.

## Backup Workflow

1. Create a MongoDB dump using mongodump.
2. Package the dump into an archive.
3. Upload the archive to Cloudflare R2.
4. Execute the workflow automatically every 12 hours.

## Restore Workflow

1. Download the latest backup from Cloudflare R2.
2. Extract the backup archive.
3. Restore the database using mongorestore.

## Project Status

Work in progress.

## Start Date

2026-12-16
