# Zynex VPS Panel

A full-stack, production-style VPS hosting management panel with a premium dark, glassmorphism UI. Built with React, TypeScript, Node.js, Express, and PostgreSQL — fully containerized with Docker.

![Stack](https://img.shields.io/badge/React-19-blue) ![Stack](https://img.shields.io/badge/TypeScript-5-blue) ![Stack](https://img.shields.io/badge/Node.js-20-green) ![Stack](https://img.shields.io/badge/PostgreSQL-16-blue) ![Stack](https://img.shields.io/badge/Docker-Compose-blue)

---

## ✨ Features

- **Authentication** — Secure JWT auth with bcrypt password hashing, signup/login/logout, forgot & reset password, role-based access control (User / Admin / Super Admin).
- **User Dashboard** — Total / running / stopped VPS, live CPU, RAM, storage, and network usage, featured plans.
- **VPS Creation** — Choose from pre-configured plans (Starter, Pro, Power, Enterprise) or build a custom config. Select OS (Ubuntu 22.04/24.04, Debian 12/13), region, and SSH key — with full validation.
- **VPS Management** — Start, stop, restart, rebuild, and delete with confirmation dialogs. Live resource stats.
- **Admin Panel** — User management (search, edit, suspend, delete, change roles), VPS management (search, filter, full control), plan management, provider configuration, server nodes, activity logs, and platform settings.
- **Provider Adapter Architecture** — Pluggable provisioning backends (`mock`, `docker`, `proxmox`), designed to also support Hetzner, DigitalOcean, and Vultr.
- **Activity Logging** — Logins, signups, VPS lifecycle events, and admin actions.
- **Security** — bcrypt hashing, JWT, RBAC, input validation, rate limiting, secure headers, CORS, environment variables. No secrets are ever exposed.

---

## 📁 Project Structure

```
zynex-vps-panel/
├── backend/                  # Node.js + Express API
│   └── src/
│       ├── config/           # env config, database pool, migrations
│       ├── db/               # schema.sql (tables + seed data)
│       ├── middleware/       # auth, validation, rate limit, headers, CORS
│       ├── models/           # user & activity data access
│       ├── providers/        # provider adapter system
│       │   ├── types.ts      # ProviderAdapter interface
│       │   ├── mockProvider.ts
│       │   ├── dockerProvider.ts
│       │   ├── proxmoxProvider.ts
│       │   └── index.ts      # provider registry/factory
│       ├── routes/           # auth, user, vps, billing, activity, admin-*
│       └── index.ts          # server entrypoint
├── frontend/                 # React + TypeScript + Vite SPA
│   └── src/
│       ├── api/              # REST client + helpers
│       ├── components/       # sidebar, page header, UI kit, icons
│       ├── context/          # Auth & Toast contexts
│       ├── pages/
│       │   ├── auth/         # login, signup, forgot/reset password
│       │   ├── user/         # dashboard, my-vps, create, detail, billing, ...
│       │   └── admin/        # admin dashboard, users, vps, plans, ...
│       └── styles/           # global dark glassmorphism theme
├── Dockerfile
├── docker-compose.yml
├── .env.example
└── README.md
```

---

## 🧰 Requirements

- [Docker](https://docs.docker.com/get-docker/)
- [Docker Compose](https://docs.docker.com/compose/install/)
- [Git](https://git-scm.com/)

> Node.js is only required for **local (non-Docker) development**. Docker handles everything else.

---

## 🚀 Installation (Docker)

```bash
# 1. Clone your repository
git clone <MY_GITHUB_REPOSITORY_URL>

# 2. Enter the project folder
cd project-folder

# 3. Configure your environment (optional, see below)
cp .env.example .env
# edit .env to set a strong JWT_SECRET etc.

# 4. Build & start
docker compose up -d --build
```

That's it. The panel builds the frontend, compiles the backend, creates the PostgreSQL database, applies the schema and seed data automatically, and starts on port **8080**.

### Access

```
http://YOUR_SERVER_IP:8080
```

Sign up a new account. The first user is assigned the **User** role, but you can promote accounts in `Admin → User Management` (or promote yourself by editing the DB for the very first run).

---

## ⚙️ Configuration (`.env`)

Create a `.env` file in the project root (see `.env.example` for the full reference).

### Required

| Variable | Description | Example |
|---|---|---|
| `JWT_SECRET` | **Change this!** Long random string used to sign JWTs. | `9f8a7b...` |

### Recommended

| Variable | Description | Default |
|---|---|---|
| `PORT` | Exposed HTTP port | `8080` |
| `POSTGRES_USER` / `POSTGRES_PASSWORD` / `POSTGRES_DB` | PostgreSQL credentials used by compose | `zynex` / `zynex_secret` / `zynex_panel` |
| `DATABASE_URL` | Backend DB connection (compose handles this) | points at the `postgres` service |
| `JWT_EXPIRES_IN` | JWT lifetime | `7d` |
| `DEFAULT_PROVIDER` | Default provisioning provider: `mock`, `docker`, `proxmox` | `mock` |
| `FRONTEND_URL` | Allowed CORS origin | `http://localhost:8080` |

### Provider credentials (optional)

Set these to enable **real** providers, then enable them in `Admin → Providers`:

| Variable | Provider |
|---|---|
| `PROXMOX_API_URL`, `PROXMOX_API_TOKEN` | Proxmox VE (real KVM/QEMU VMs) |
| `HETZNER_API_TOKEN` | Hetzner Cloud |
| `DIGITALOCEAN_API_TOKEN` | DigitalOcean |
| `VULTR_API_KEY` | Vultr |

> Secrets are never exposed to the frontend and provider keys are masked in the API responses.

---

## 🖥️ Local Development (without Docker)

Run the two apps separately:

```bash
# Terminal 1 — Backend (requires a running PostgreSQL)
cd backend
cp ../.env.example ../.env   # set DATABASE_URL to your local PostgreSQL
npm install
npm run dev                  # API on http://localhost:8080

# Terminal 2 — Frontend (Vite dev server proxies /api to :8080)
cd frontend
npm install
npm run dev                  # UI on http://localhost:5173
```

---

## 🧩 The Provider Adapter System

The panel **does not** claim that Docker containers are full virtual machines. Instead, it uses a clean `ProviderAdapter` interface so provisioning can talk to any real virtualization or cloud backend:

```ts
interface ProviderAdapter {
  type: string;
  capabilities: { supportsRebuild, supportsFirewall, supportsSSHKeys, ... };
  provision(options): Promise<ProviderServer>;
  start(id): Promise<ProviderServer>;
  stop(id): Promise<ProviderServer>;
  restart(id): Promise<ProviderServer>;
  rebuild(id): Promise<ProviderServer>;
  delete(id): Promise<void>;
  getStatus(id): Promise<string>;
  getStats(id): Promise<ProviderStats>;
}
```

- **`mockProvider.ts`** (default) — simulates full VPS lifecycle for development/demos.
- **`dockerProvider.ts`** — provisions real Docker **containers** (clearly labeled as containers, not VMs).
- **`proxmoxProvider.ts`** — adapter for Proxmox VE (true virtual machines); wired for real API integration once credentials are provided.
- **Future providers** — Hetzner, DigitalOcean, and Vultr can be added by implementing the same interface (see `providers/index.ts` registry).

---

## 🔒 Security Highlights

- Passwords hashed with **bcrypt** (10 rounds + salt).
- Stateless **JWT** with configurable algorithm and short lifetime.
- Server-side **sessions** with revocation on logout / suspension / password reset.
- **Role-based access control** for admin endpoints.
- **Input validation** on all mutating routes.
- **Rate limiting** on auth and API routes.
- **helmet** secure headers + strict **CORS** configuration.
- Passwords and secrets are **never** returned by the API.

---

## 🛠️ Troubleshooting

- **Port already in use** — change `PORT` in `.env`, then `docker compose down` and `docker compose up -d --build`.
- **DB not starting** — check logs with `docker compose logs postgres`.
- **Reset everything** — `docker compose down -v` (deletes volumes) then `docker compose up -d --build`.

---

## 📄 License

This project is provided for demonstration and self-hosting purposes. Configure real providers and harden secrets before production use.
