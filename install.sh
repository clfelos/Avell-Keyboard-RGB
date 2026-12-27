#!/usr/bin/env bash
# Instala o Avell Keyboard RGB para um usuario.
# Uso: sudo ./install.sh [--yes] [--no-sudoers] [USUARIO]   (USUARIO default = SUDO_USER)
#
# Seguranca:
#  - Sem --yes, pede confirmacao explicita ANTES de qualquer escrita (force=1 + NOPASSWD).
#  - --no-sudoers nao instala a regra NOPASSWD (GUI/wrapper caem para pkexec, com senha).
#  - O helper e instalado como root:root (0644) em /usr/local/lib/avell-keyboard-rgb/;
#    o usuario nao pode edita-lo, entao o NOPASSWD nao equivale a root editavel.
#  - O arquivo sudoers e validado com visudo ANTES de ir para /etc/sudoers.d/
#    e de qualquer outra escrita persistente; binarios sao instalados via
#    temporario + rename (atomico), sem truncar o destino no lugar.
set -euo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

ASSUME_YES=0
NO_SUDOERS=0
ARGS=()
for a in "$@"; do
  case "$a" in
    --yes) ASSUME_YES=1 ;;
    --no-sudoers) NO_SUDOERS=1 ;;
    *) ARGS+=("$a") ;;
  esac
done
set -- "${ARGS[@]+"${ARGS[@]}"}"

[ "$(id -u)" -eq 0 ] || { echo "Execute como root: sudo $0" >&2; exit 1; }

TARGET_USER="${1:-${SUDO_USER:-}}"
[ -n "$TARGET_USER" ] || { echo "Informe o usuario: sudo $0 <usuario>" >&2; exit 1; }
case "$TARGET_USER" in
  *[!A-Za-z0-9._-]*|"") echo "Nome de usuario invalido: $TARGET_USER" >&2; exit 1 ;;
esac
id "$TARGET_USER" >/dev/null 2>&1 || { echo "Usuario nao existe: $TARGET_USER" >&2; exit 1; }
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
{ [ -n "$TARGET_HOME" ] && [ -d "$TARGET_HOME" ]; } || { echo "Home nao encontrada para: $TARGET_USER" >&2; exit 1; }
TARGET_GROUP="$(id -gn "$TARGET_USER")"

if [ -x /usr/bin/python3 ]; then
  PYTHON="/usr/bin/python3"
else
  PYTHON="$(command -v python3 || true)"
fi
[ -n "$PYTHON" ] || { echo "python3 nao encontrado" >&2; exit 1; }
case "$PYTHON" in
  *[[:space:],:]*) echo "Caminho do python3 nao suportado na regra sudoers: $PYTHON" >&2; exit 1 ;;
esac
if ! "$PYTHON" -c 'import gi; gi.require_version("Gtk","3.0"); from gi.repository import Gtk' 2>/dev/null; then
  echo "Aviso: GTK3/PyGObject nao disponivel para $PYTHON; a GUI nao funcionara (CLI continua)." >&2
fi
if ! lsmod | grep -q '^uniwill_laptop'; then
  echo "Aviso: modulo uniwill_laptop nao esta carregado; ele sera carregado com force=1." >&2
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ "$ASSUME_YES" -ne 1 ]; then
  echo "ATENCAO: este instalador vai:"
  echo "  1) carregar o driver uniwill_laptop com force=1 (ignora whitelist DMI; tainta o kernel;"
  echo "     validado apenas no Avell STORM BS) e persistir isso no boot;"
  echo "  2) instalar o helper como root:root (somente leitura) em /usr/local/lib/avell-keyboard-rgb/"
  if [ "$NO_SUDOERS" -eq 1 ]; then
    echo "     --no-sudoers: nenhuma regra NOPASSWD sera instalada."
  else
    echo "     e uma regra sudo NOPASSWD para esse helper (use --no-sudoers para dispensar;"
    echo "     nesse caso a GUI/wrapper pedirao a senha via pkexec a cada acao)."
  fi
  printf "Continuar? [s/N] "
  read -r CONFIRM || true
  case "$CONFIRM" in
    s|S|sim|SIM|y|Y|yes|YES) ;;
    *) echo "Abortado (nada foi alterado)."; exit 1 ;;
  esac
fi

INSTALL_DIR="$TARGET_HOME/.local/bin"
DESKTOP_DIR="$TARGET_HOME/.local/share/applications"
HELPER_DIR="/usr/local/lib/avell-keyboard-rgb"

SUDOERS_TMP=""
cleanup() { if [ -n "${SUDOERS_TMP:-}" ]; then rm -f "$SUDOERS_TMP"; fi; return 0; }
trap cleanup EXIT

# 1) Prepara/valida o sudoers ANTES de qualquer escrita persistente.
SUDOERS_FILE="/etc/sudoers.d/avell-kbd-uniwill"
if [ "$NO_SUDOERS" -ne 1 ]; then
  SUDOERS_TMP="$(mktemp /etc/sudoers.d/.avell-uniwill.tmp.XXXXXX)"
  chown root:root "$SUDOERS_TMP"
  chmod 0440 "$SUDOERS_TMP"
  printf '%s ALL=(root) NOPASSWD: %s %s *\n' \
    "$TARGET_USER" "$PYTHON" "$HELPER_DIR/avell-kbd-uniwill.py" > "$SUDOERS_TMP"
  if ! visudo -cf "$SUDOERS_TMP" >/dev/null; then
    echo "sudoers invalido; nada foi instalado. Abortando." >&2
    exit 1
  fi
fi

# 2) Diretorios com ownership/modo explicitos.
mkdir -p "$INSTALL_DIR" "$DESKTOP_DIR" "$HELPER_DIR"
chown "$TARGET_USER:$TARGET_GROUP" "$INSTALL_DIR" "$DESKTOP_DIR"
chmod 0755 "$INSTALL_DIR" "$DESKTOP_DIR"
chown root:root "$HELPER_DIR"
chmod 0755 "$HELPER_DIR"

# 3) Instalacao atomica (temporario no mesmo diretorio + rename).
install_atomic() {
  local src="$1" dest="$2" mode="$3" owner="$4" tmp
  tmp="$(mktemp "$(dirname "$dest")/.avell-tmp.XXXXXX")"
  cp "$src" "$tmp"
  chmod "$mode" "$tmp"
  chown "$owner" "$tmp"
  mv "$tmp" "$dest"
}
install_atomic "$SCRIPT_DIR/avell-kbd-uniwill.py" "$HELPER_DIR/avell-kbd-uniwill.py" 0644 root:root
install_atomic "$SCRIPT_DIR/avell-kbd-gui.py" "$INSTALL_DIR/avell-kbd-gui.py" 0755 "$TARGET_USER:$TARGET_GROUP"
install_atomic "$SCRIPT_DIR/avell-kbd" "$INSTALL_DIR/avell-kbd" 0755 "$TARGET_USER:$TARGET_GROUP"

# 4) Desktop entry (atomica, com aspas nos caminhos).
DESK_TMP="$(mktemp "$DESKTOP_DIR/.avell-desk.XXXXXX")"
cat > "$DESK_TMP" <<EOF
[Desktop Entry]
Name=Avell Keyboard RGB
Comment=Controle da iluminacao do teclado Avell
Exec="$PYTHON" "$INSTALL_DIR/avell-kbd-gui.py"
Icon=input-keyboard
Type=Application
Categories=Settings;HardwareSettings;
Terminal=false
EOF
chown "$TARGET_USER:$TARGET_GROUP" "$DESK_TMP"
chmod 0644 "$DESK_TMP"
mv "$DESK_TMP" "$DESKTOP_DIR/avell-kbd-gui.desktop"
sudo -u "$TARGET_USER" update-desktop-database "$DESKTOP_DIR" 2>/dev/null \
  || echo "Aviso: update-desktop-database falhou (o icone aparece apos relogin)." >&2

# 5) Commit do sudoers (somente apos o resto estar no lugar).
if [ "$NO_SUDOERS" -ne 1 ]; then
  mv "$SUDOERS_TMP" "$SUDOERS_FILE"
  SUDOERS_TMP=""
fi

# 6) Persistencia + carga do modulo com force=1 (atomica).
write_atomic() {
  local dest="$1" content="$2" tmp
  tmp="$(mktemp "$(dirname "$dest")/.avell-tmp.XXXXXX")"
  printf '%s\n' "$content" > "$tmp"
  chmod 0644 "$tmp"
  mv "$tmp" "$dest"
}
write_atomic /etc/modprobe.d/avell-uniwill.conf 'options uniwill_laptop force=1'
write_atomic /etc/modules-load.d/avell-uniwill.conf 'uniwill_laptop'
modprobe uniwill_laptop force=1 2>/dev/null \
  || echo "Aviso: falha ao carregar o modulo agora (tentar apos reiniciar)." >&2

echo "Instalado para $TARGET_USER"
echo "  GUI/wrapper : $INSTALL_DIR"
echo "  helper      : $HELPER_DIR/avell-kbd-uniwill.py (root:root 0644)"
[ "$NO_SUDOERS" -eq 1 ] && echo "  sudoers     : nao instalado (--no-sudoers; pkexec sera usado)" \
                         || echo "  sudoers     : $SUDOERS_FILE"
if [ -d /sys/class/leds/uniwill:multicolor:kbd_backlight ]; then
  echo "  sysfs LED   : presente"
else
  echo "  AVISO: sysfs do LED nao apareceu — hardware/driver nao compativel ou modulo nao carregou." >&2
  exit 1
fi
