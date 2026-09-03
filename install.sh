#!/bin/bash
set -e

# ============================================
# Zynex Panel — One-Command Installer
# Supports: Ubuntu 20.04/22.04/24.04, Debian 11/12
# ============================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
NC='\033[0m'

error()   { echo -e "${RED}[ERROR]${NC} ${1}"; exit 1; }
info()    { echo -e "${YELLOW}[INFO]${NC} ${1}"; }
success() { echo -e "${GREEN}[OK]${NC} ${1}"; }
banner()  { echo -e "${CYAN}${1}${NC}"; }

# ---- Root check ----
if [[ ${EUID} -ne 0 ]]; then
  error "Run this script as root: sudo bash install.sh"
fi

# ---- OS detection ----
if [ -f /etc/os-release ]; then
  . /etc/os-release
  OS="$ID"
  VER="$VERSION_ID"
else
  error "Cannot detect OS."
fi

if [[ "$OS" != "ubuntu" && "$OS" != "debian" ]]; then
  error "Unsupported OS. Use Ubuntu 20.04/22.04/24.04 or Debian 11/12."
fi

banner "=============================================="
banner "    Zynex VPS Panel — Installer v2.0"
banner "    OS: ${OS^} ${VER}"
banner "=============================================="
echo ""

# ---- Prompt config ----
read -rp "Domain or IP for the panel (e.g. panel.example.com): " DOMAIN
read -rp "Admin email: " ADMIN_EMAIL
read -rp "Admin username: " ADMIN_USER
read -sp "Admin password: " ADMIN_PASS
echo ""

if [[ -z "$DOMAIN" || -z "$ADMIN_EMAIL" || -z "$ADMIN_USER" || -z "$ADMIN_PASS" ]]; then
  error "All fields are required."
fi

# Generate random DB password
DB_PASS="zynex_$(openssl rand -hex 12)"
JWT_SECRET=$(openssl rand -hex 32)

# ---- System update ----
info "Updating system packages..."
apt-get update -y >/dev/null 2>&1
apt-get upgrade -y >/dev/null 2>&1

# ---- Install dependencies ----
info "Installing Docker, Git, and required packages..."
apt-get install -y curl wget git gnupg ca-certificates lsb-release ufw >/dev/null 2>&1

# ---- Install Docker (if not present) ----
if ! command -v docker &>/dev/null; then
  info "Installing Docker..."
  curl -fsSL https://get.docker.com | bash >/dev/null 2>&1
fi
systemctl enable --now docker >/dev/null 2>&1

# ---- Install Docker Compose (if not present) ----
if ! command -v docker-compose &>/dev/null && ! docker compose version &>/dev/null; then
  info "Installing Docker Compose..."
  COMPOSE_VERSION=$(curl -s https://api.github.com/repos/docker/compose/releases/latest | grep -oP '"tag_name": "\K(.*)(?=")')
  curl -L "https://github.com/docker/compose/releases/download/${COMPOSE_VERSION}/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose >/dev/null 2>&1
  chmod +x /usr/local/bin/docker-compose
fi

# ---- Firewall ----
info "Configuring firewall..."
ufw allow 80/tcp >/dev/null 2>&1 || true
ufw allow 443/tcp >/dev/null 2>&1 || true
ufw allow 2022/tcp >/dev/null 2>&1 || true
ufw --force enable >/dev/null 2>&1 || true

# ---- Clone repo ----
REPO_URL="https://github.com/mrantix57-lab/Zynex.git"
INSTALL_DIR="/var/www/zynex-panel"

info "Cloning Zynex Panel from GitHub..."
rm -rf "$INSTALL_DIR"
git clone --depth 1 "$REPO_URL" "$INSTALL_DIR" >/dev/null 2>&1
cd "$INSTALL_DIR"

# ---- Create .env ----
info "Generating environment configuration..."
JWT_EXPIRES_IN="7d"

cat > .env <<EOF
PORT=8080
FRONTEND_URL=http://${DOMAIN}:8080

POSTGRES_USER=zynex
POSTGRES_PASSWORD=${DB_PASS}
POSTGRES_DB=zynex_panel
DATABASE_URL=postgresql://zynex:${DB_PASS}@postgres:5432/zynex_panel

JWT_SECRET=${JWT_SECRET}
JWT_EXPIRES_IN=${JWT_EXPIRES_IN}
JWT_ALGORITHM=HS512

DEFAULT_PROVIDER=docker
PROXMOX_API_URL=
PROXMOX_API_TOKEN=
HETZNER_API_TOKEN=
DIGITALOCEAN_API_TOKEN=
VULTR_API_KEY=

SSH_KEY_DIR=./data/ssh_keys
EOF

# ---- Build and start ----
info "Building and starting Zynex Panel (this may take a few minutes)..."
docker compose up -d --build >/dev/null 2>&1

# ---- Create admin user ----
info "Creating admin user..."
sleep 5
docker compose exec -T backend node -e "
const bcrypt = require('bcrypt');
const { Pool } = require('pg');
const pool = new Pool({ connectionString: process.env.DATABASE_URL || 'postgresql://zynex:${DB_PASS}@postgres:5432/zynex_panel' });
(async () => {
  const hash = await bcrypt.hash('${ADMIN_PASS}', 10);
  await pool.query(
    \`INSERT INTO users (username, email, password_hash, role) VALUES (\${[\"${ADMIN_USER}\", \"${ADMIN_EMAIL}\", hash, \"super_admin\"]})
     ON CONFLICT (email) DO UPDATE SET password_hash = hash, role = 'super_admin'\`
  );
  console.log('Admin user created.');
  process.exit(0);
})().catch(e => { console.error(e); process.exit(1); });
" 2>/dev/null || info "Admin user may need manual creation via the UI."

success "=============================================="
success "  Zynex VPS Panel installed successfully!"
success "=============================================="
echo ""
echo -e "  ${GREEN}Panel URL:${NC}    http://${DOMAIN}:8080"
echo -e "  ${GREEN}Admin User:${NC}   ${ADMIN_USER}"
echo -e "  ${GREEN}Admin Email:${NC}  ${ADMIN_EMAIL}"
echo -e "  ${GREEN}DB Password:${NC}  ${DB_PASS}"
echo -e "  ${GREEN}JWT Secret:${NC}   ${JWT_SECRET}"
echo ""
echo -e "  ${YELLOW}Save these credentials! They will not be shown again.${NC}"
success "=============================================="
