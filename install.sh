#!/usr/bin/env bash
# Instala o Avell Keyboard RGB para um usuario.
# Uso: sudo ./install.sh [USUARIO]   (USUARIO default = SUDO_USER)
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Execute como root: sudo $0" >&2
  exit 1
fi

TARGET_USER="${1:-${SUDO_USER:-}}"
if [ -z "$TARGET_USER" ]; then
  echo "Informe o usuario: sudo $0 <usuario>" >&2
  exit 1
fi
if ! id "$TARGET_USER" >/dev/null 2>&1; then
  echo "Usuario nao existe: $TARGET_USER" >&2
  exit 1
fi

TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
if [ -z "$TARGET_HOME" ] || [ ! -d "$TARGET_HOME" ]; then
  echo "Home do usuario nao encontrada: $TARGET_USER" >&2
  exit 1
fi

PYTHON="$(command -v python3 || true)"
if [ -z "$PYTHON" ]; then
  echo "python3 nao encontrado" >&2
  exit 1
fi
if ! "$PYTHON" -c 'import gi; gi.require_version("Gtk","3.0"); from gi.repository import Gtk' 2>/dev/null; then
  echo "Aviso: GTK3/PyGObject nao disponivel para o python3 detectado; a GUI nao funcionara." >&2
fi
if ! lsmod | grep -q '^uniwill_laptop'; then
  echo "Aviso: modulo uniwill_laptop nao esta carregado. A persistencia sera configurada mesmo assim." >&2
fi

INSTALL_DIR="$TARGET_HOME/.local/bin"
DESKTOP_DIR="$TARGET_HOME/.local/share/applications"
mkdir -p "$INSTALL_DIR" "$DESKTOP_DIR"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cp "$SCRIPT_DIR/avell-kbd-uniwill.py" "$INSTALL_DIR/"
cp "$SCRIPT_DIR/avell-kbd-gui.py" "$INSTALL_DIR/"
cp "$SCRIPT_DIR/avell-kbd" "$INSTALL_DIR/"
chmod 0755 "$INSTALL_DIR/avell-kbd-uniwill.py" "$INSTALL_DIR/avell-kbd-gui.py" "$INSTALL_DIR/avell-kbd"
chown "$TARGET_USER:$TARGET_USER" "$INSTALL_DIR/avell-kbd-uniwill.py" "$INSTALL_DIR/avell-kbd-gui.py" "$INSTALL_DIR/avell-kbd"

# modprobe persistente
echo 'options uniwill_laptop force=1' > /etc/modprobe.d/avell-uniwill.conf
echo 'uniwill_laptop' > /etc/modules-load.d/avell-uniwill.conf
modprobe uniwill_laptop force=1 2>/dev/null || true

# sudoers (apenas helper, com wildcard de argumentos)
SUDOERS_FILE="/etc/sudoers.d/avell-kbd-uniwill"
printf '%s ALL=(root) NOPASSWD: %s %s *\n' "$TARGET_USER" "$PYTHON" "$INSTALL_DIR/avell-kbd-uniwill.py" > "$SUDOERS_FILE"
chmod 0440 "$SUDOERS_FILE"
if ! visudo -cf "$SUDOERS_FILE" >/dev/null; then
  rm -f "$SUDOERS_FILE"
  echo "sudoers invalido; removido. Abortando." >&2
  exit 1
fi

# desktop entry
cat > "$DESKTOP_DIR/avell-kbd-gui.desktop" <<EOF
[Desktop Entry]
Name=Avell Keyboard RGB
Comment=Controle da iluminacao do teclado Avell
Exec=$PYTHON $INSTALL_DIR/avell-kbd-gui.py
Icon=input-keyboard
Type=Application
Categories=Settings;HardwareSettings;
Terminal=false
EOF
chown "$TARGET_USER:$TARGET_USER" "$DESKTOP_DIR/avell-kbd-gui.desktop"
chmod 0644 "$DESKTOP_DIR/avell-kbd-gui.desktop"

sudo -u "$TARGET_USER" update-desktop-database "$DESKTOP_DIR" 2>/dev/null || true

echo "Instalado para $TARGET_USER em $INSTALL_DIR"
echo "sysfs LED: $(ls /sys/class/leds/uniwill:multicolor:kbd_backlight 2>/dev/null | tr '\n' ' ')"
