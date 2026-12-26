#!/usr/bin/env bash
# Desinstala o Avell Keyboard RGB instalado por install.sh.
# Uso: sudo ./uninstall.sh [USUARIO]
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Execute como root: sudo $0" >&2; exit 1; }
TARGET_USER="${1:-${SUDO_USER:-}}"
[ -n "$TARGET_USER" ] || { echo "Informe o usuario: sudo $0 <usuario>" >&2; exit 1; }
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

# apaga luz
python3 -c 'import os; p="/sys/class/leds/uniwill:multicolor:kbd_backlight/brightness"; open(p,"w").write("0\n")' 2>/dev/null || true

rm -f "$TARGET_HOME/.local/bin/avell-kbd-uniwill.py" "$TARGET_HOME/.local/bin/avell-kbd-gui.py" "$TARGET_HOME/.local/bin/avell-kbd"
rm -f "$TARGET_HOME/.local/share/applications/avell-kbd-gui.desktop"
sudo -u "$TARGET_USER" update-desktop-database "$TARGET_HOME/.local/share/applications" 2>/dev/null || true

rm -f /etc/sudoers.d/avell-kbd-uniwill
rm -f /etc/modprobe.d/avell-uniwill.conf /etc/modules-load.d/avell-uniwill.conf
modprobe -r uniwill_laptop 2>/dev/null || true

echo "Removido. Reinicie para confirmar que o modulo nao carrega automaticamente."
