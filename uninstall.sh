#!/usr/bin/env bash
# Desinstala o Avell Keyboard RGB instalado por install.sh.
# Uso: sudo ./uninstall.sh [USUARIO]
set -euo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
[ "$(id -u)" -eq 0 ] || { echo "Execute como root: sudo $0" >&2; exit 1; }
TARGET_USER="${1:-${SUDO_USER:-}}"
[ -n "$TARGET_USER" ] || { echo "Informe o usuario: sudo $0 <usuario>" >&2; exit 1; }
case "$TARGET_USER" in
  *[!A-Za-z0-9._-]*|"") echo "Nome de usuario invalido: $TARGET_USER" >&2; exit 1 ;;
esac
id "$TARGET_USER" >/dev/null 2>&1 || { echo "Usuario nao existe: $TARGET_USER" >&2; exit 1; }
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
[ -n "$TARGET_HOME" ] && [ -d "$TARGET_HOME" ] || { echo "Home nao encontrada para: $TARGET_USER" >&2; exit 1; }

# apaga luz
python3 -c 'import os; p="/sys/class/leds/uniwill:multicolor:kbd_backlight/brightness"; open(p,"w").write("0\n")' 2>/dev/null || true

rm -f "$TARGET_HOME/.local/bin/avell-kbd-uniwill.py" "$TARGET_HOME/.local/bin/avell-kbd-gui.py" "$TARGET_HOME/.local/bin/avell-kbd"
rm -f /usr/local/lib/avell-keyboard-rgb/avell-kbd-uniwill.py
rmdir /usr/local/lib/avell-keyboard-rgb 2>/dev/null || true
rm -f "$TARGET_HOME/.local/share/applications/avell-kbd-gui.desktop"
sudo -u "$TARGET_USER" update-desktop-database "$TARGET_HOME/.local/share/applications" 2>/dev/null || true

# desfaz o pin opcional nos favoritos do GNOME (best-effort)
sudo -u "$TARGET_USER" python3 -c '
import ast, subprocess
try:
    raw = subprocess.check_output(["gsettings","get","org.gnome.shell","favorite-apps"], text=True)
    apps = [a for a in ast.literal_eval(raw) if a != "avell-kbd-gui.desktop"]
    subprocess.check_call(["gsettings","set","org.gnome.shell","favorite-apps","[" + ", ".join(repr(a) for a in apps) + "]"])
except Exception:
    pass
' 2>/dev/null || true

rm -f /etc/sudoers.d/avell-kbd-uniwill
# Instalacoes antigas gravaram a regra direto em /etc/sudoers: apenas avisar (nao mexer automaticamente).
if grep -q 'avell-kbd' /etc/sudoers 2>/dev/null; then
  echo "AVISO: sua maquina tem regra 'avell-kbd' em /etc/sudoers (instalacao antiga)."
  echo "Remova manualmente as linhas com 'avell-kbd-rgb.py'/'avell-kbd-uniwill.py' e valide com: sudo visudo -c"
fi
rm -f /etc/modprobe.d/avell-uniwill.conf /etc/modules-load.d/avell-uniwill.conf
modprobe -r uniwill_laptop 2>/dev/null || true

if lsmod | grep -q '^uniwill_laptop'; then
  echo "AVISO: o modulo uniwill_laptop continua carregado com uso (sysfs ainda existe)."
  echo "A persistencia foi removida; reinicie para descarrega-lo."
else
  echo "Modulo descarregado."
fi
echo "Removido. Reinicie para confirmar que o modulo nao carrega automaticamente."
