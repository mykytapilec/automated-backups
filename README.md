
# Automated MongoDB Backups

A Bash-based solution for automating MongoDB database backups and storing backup archives in Cloudflare R2. GitHub Actions runs the backup workflow on a self-hosted macOS ARM64 runner.

**Roadmap:** [roadmap.sh — Automated Backups](https://roadmap.sh/projects/automated-backups)

## Features

- Create MongoDB database backups using `mongodump`.
- Compress backups into `.tar.gz` archives.
- Upload backup archives to a private Cloudflare R2 bucket.
- Automate backups with GitHub Actions.
- Run backups on a scheduled basis or manually.
- Download and restore backups from Cloudflare R2.
- Verify archive integrity before restoration.
- Require explicit confirmation before replacing existing database collections.
- Keep credentials outside the repository.

## Technology Stack

- **Database:** MongoDB Atlas
- **Backup tools:** MongoDB Database Tools
- **Storage:** Cloudflare R2
- **Automation:** GitHub Actions
- **Runner:** Self-hosted macOS ARM64
- **Scripting:** Bash
- **Supporting tools:** AWS CLI, Python 3, tar, gzip

## Project Structure

```text
automated-backups/
├── .github/
│   └── workflows/
│       └── backup.yml
├── config/
├── docs/
├── scripts/
│   ├── backup.sh
│   └── restore.sh
├── .env.example
├── .gitignore
└── README.md
```

## Prerequisites

Before using the project, make sure you have:

- A MongoDB Atlas cluster and a database user with permissions required for backup and restoration.
- A Cloudflare R2 bucket.
- An R2 API token with Object Read & Write permissions for the target bucket.
- MongoDB Database Tools (`mongodump` and `mongorestore`).
- AWS CLI.
- Python 3.
- Bash and standard command-line utilities (`tar`, `gzip`).
- A GitHub repository.
- A self-hosted macOS ARM64 GitHub Actions runner with the labels `self-hosted`, `macOS`, and `ARM64`.

## Configuration

### 1. Clone the Repository

```bash
git clone <repository-url>
cd automated-backups
```

### 2. Configure Environment Variables

Create a local environment file:

```bash
cp .env.example .env
```

Edit `.env` and provide your MongoDB and Cloudflare R2 configuration:

```env
MONGODB_URI=mongodb+srv://<cluster-host>/<database>
MONGODB_USERNAME=<mongodb-username>
MONGODB_PASSWORD=<mongodb-password>
MONGODB_DATABASE=<database-name>

R2_ACCESS_KEY_ID=<r2-access-key-id>
R2_SECRET_ACCESS_KEY=<r2-secret-access-key>
R2_ENDPOINT_URL=<r2-endpoint-url>
R2_BUCKET_NAME=<r2-bucket-name>
```

The scripts automatically load `.env` from the project root when it exists. They can also use environment variables supplied by the calling environment.

**Important:** Never commit `.env` or expose its contents. The file is excluded by `.gitignore`.

### 3. Configure MongoDB Atlas

1. Create or select a MongoDB Atlas cluster.
2. Create a dedicated database user for the backup process.
3. Grant the user only the database permissions required by the backup and restore operations.
4. Configure Atlas Network Access to allow connections from the machine running the scripts.
5. Set the MongoDB connection URI, username, password, and database name in `.env`.

For the self-hosted GitHub Actions runner, ensure the runner machine can connect to the Atlas cluster.

### 4. Configure Cloudflare R2

1. Create a Cloudflare R2 bucket.
2. Keep public access disabled unless public access is explicitly required.
3. Create an R2 API token with Object Read & Write permissions.
4. Scope the token to the bucket used by this project.
5. Configure the R2 access key, secret key, endpoint URL, and bucket name in `.env`.

The AWS CLI is used with the R2 S3-compatible API endpoint.

## GitHub Actions Configuration

The workflow is located at:

```text
.github/workflows/backup.yml
```

It uses a self-hosted runner with the following labels:

```yaml
runs-on: [self-hosted, macOS, ARM64]
```

Install and configure the GitHub Actions runner on the machine that will execute backups. Install MongoDB Database Tools and AWS CLI on that machine as well.

### GitHub Repository Secrets

Open your repository settings and add the following secrets under **Settings → Secrets and variables → Actions**:

| Secret | Description |
|---|---|
| `MONGODB_URI` | MongoDB connection URI |
| `MONGODB_USERNAME` | MongoDB database username |
| `MONGODB_PASSWORD` | MongoDB database password |
| `MONGODB_DATABASE` | Database to back up |
| `R2_ACCESS_KEY_ID` | Cloudflare R2 access key ID |
| `R2_SECRET_ACCESS_KEY` | Cloudflare R2 secret access key |
| `R2_ENDPOINT_URL` | Cloudflare R2 S3-compatible endpoint |
| `R2_BUCKET_NAME` | Destination R2 bucket name |

The workflow passes these secrets to the backup script as environment variables.

**Runner availability:** The self-hosted runner machine must be powered on, connected to the internet, and running the GitHub Actions runner process when a job is scheduled or manually triggered.

## Running Backups

### Run a Backup Locally

From the repository root:

```bash
bash scripts/backup.sh
```

The script:

1. Loads configuration from `.env`, if present.
2. Validates required environment variables and installed tools.
3. Runs `mongodump` against the configured database.
4. Creates a compressed `.tar.gz` archive.
5. Uploads the archive to the configured Cloudflare R2 bucket.
6. Removes temporary files.

The local archive is stored under:

```text
backups/archives/
```

The backup directory is excluded from Git.

### Run a Backup with GitHub Actions

The workflow supports:

- Scheduled execution every 12 hours.
- Manual execution through the GitHub Actions interface using `workflow_dispatch`.

The schedule is configured with:

```yaml
schedule:
  - cron: "0 */12 * * *"
```

This corresponds to 00:00 and 12:00 UTC.

GitHub Actions scheduled workflows run from the repository's default branch. The scheduled workflow becomes active after the workflow is merged into that branch. GitHub may also delay scheduled runs during periods of high load.

## Restoring Backups

To restore a backup, run:

```bash
bash scripts/restore.sh <backup-archive.tar.gz>
```

Replace the placeholder with the exact archive filename stored in the R2 bucket.

The restore script:

1. Loads the configuration.
2. Downloads the selected archive from Cloudflare R2.
3. Checks the archive integrity.
4. Extracts the archive into a temporary directory.
5. Verifies that the expected database directory exists.
6. Requests explicit confirmation.
7. Restores the database using `mongorestore`.
8. Removes temporary files.

Before restoration, the script requires you to type:

```text
RESTORE
```

**Warning:** The restore operation uses `mongorestore --drop`. Existing collections matching the target database namespace will be dropped before the backup data is restored. Make sure you understand this destructive operation before confirming.

## Security Considerations

- Never commit `.env` or other files containing credentials.
- Store GitHub Actions credentials in repository secrets.
- Use a dedicated MongoDB database user with limited permissions.
- Scope Cloudflare R2 API tokens to the required bucket.
- Keep the R2 bucket private.
- Do not expose credentials in logs or command output.
- Keep the self-hosted runner available only for trusted workflows and repository code.
- Do not execute untrusted pull request code on a self-hosted runner.

## Backup Schedule

The configured cron expression is:

```text
0 */12 * * *
```

Backups are scheduled twice a day, at 00:00 and 12:00 UTC.

Scheduled execution depends on the workflow being present on the repository's default branch and the self-hosted runner being online and available.

## Project Status

The backup and restore scripts have been implemented and tested. Uploads to Cloudflare R2 and automated backup execution through GitHub Actions have also been verified.

The project is designed to provide a simple automated backup and restoration workflow for MongoDB databases using Cloudflare R2 storage.
