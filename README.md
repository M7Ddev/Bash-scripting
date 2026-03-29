# Bash Scripting Collection

A collection of Bash scripts for automating HPC cluster node setup, user account management, and system log analysis on CentOS/RHEL systems.

---

## Scripts

### 1. `autovm.sh` — Compute Node Auto-Setup

Automates the full provisioning of a CentOS compute node to join an HPC cluster managed by **PBS Pro**.

**Usage:**
```bash
./autovm.sh <headnode_password> <node_password>
# Example:
./autovm.sh root root
```

**What it does (12 steps):**
| Step | Action |
|------|--------|
| 1 | Sets the hostname of the compute node |
| 2 | Updates `/etc/hosts` with headnode and node IPs |
| 3 | Configures **bidirectional passwordless SSH** between the node and headnode using `expect` |
| 4 | Disables **SELinux** and **firewalld** |
| 5 | Mounts the CD-ROM ISO and sets up a persistent `/etc/fstab` entry |
| 6 | Configures **YUM repos** — disables Base/Updates, enables local CD-ROM media repo |
| 7 | Installs **NFS utilities** and mounts the shared home directory from the headnode |
| 8 | Installs **PBS Pro execution daemon** (`pbspro-execution`) and `environment-modules` |
| 9 | Writes the PBS configuration file (`/etc/pbs.conf`) pointing to the headnode |
| 10 | Runs PBS post-install and starts/restarts the PBS service |
| 11 | Configures PBS server permissions via `qmgr` commands (managers, operators, ACLs) |
| 12 | Verifies PBS service status |

**Requirements:** CentOS 7, `expect` package, `pbspro-execution-19.1.3-0.x86_64.rpm` on the system.

---

### 2. `labstester.sh` — User Account Extractor

Extracts all **regular user accounts** (UID ≥ 1000) from the system's identity files and exports them into separate flat files — useful for user migration, backup, or auditing.

**Usage:**
```bash
./labstester.sh
```

**Output files:**
| File | Contents |
|------|----------|
| `passwd.txt` | Lines from `/etc/passwd` for users with UID ≥ 1000 |
| `group.txt` | Corresponding primary group entries from `/etc/group` |
| `shadow.txt` | Corresponding shadow password entries from `/etc/shadow` |

**How it works:**
- Iterates through `/etc/passwd`, filters out system accounts (UID < 1000)
- Resolves each user's primary group via `getent group`
- Mirrors the same filter against `/etc/shadow` to export hashed passwords
- Safe to re-run — output files are cleared before each run

> **Note:** Requires root privileges to read `/etc/shadow`.

---

### 3. `log_analyzerr.sh` — System Log Analyzer

Analyzes `/var/log/messages` to surface service activity patterns and critical events. Supports optional filtering by log level, date range, and service name.

**Usage:**
```bash
./log_analyzerr.sh [-l log_level] [-s start_date] [-e end_date] [-S service]
```

**Options:**
| Flag | Description | Example |
|------|-------------|---------|
| `-l` | Filter by log level keyword | `error`, `warn`, `info` |
| `-s` | Filter entries from this date | `2025-07-01` |
| `-e` | Filter entries up to this date | `2025-07-10` |
| `-S` | Filter by a specific service | `kernel`, `cron` |

**Default output (no flags):**
- Top 5 services by log frequency
- Top service with the most `error`/`fail`/`critical` entries
- 3 sample log entries

**Example:**
```bash
# Show only kernel errors from July 2025
./log_analyzerr.sh -l error -s 2025-07-01 -e 2025-07-31 -S kernel
```

> **Note:** Requires root or read access to `/var/log/messages`.

---

## Requirements

- CentOS 7 / RHEL 7
- Bash 4+
- Root privileges for most scripts
- `expect`, `nfs-utils`, `pbspro-execution` RPM (for `autovm.sh`)

## Author

[M7Ddev](https://github.com/M7Ddev)
