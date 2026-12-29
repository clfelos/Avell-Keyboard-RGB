#!/usr/bin/env bash
# fix-turbo-button.sh - Corrige o botao Turbo Booster no Avell STORM BS (Linux)
#
# Problema: com o driver uniwill_laptop carregado (force=1, p/ o RGB do teclado),
# o probe liga ENABLE_MANUAL_CTRL (EC 0x0741 bit0). A partir dai o EC para de
# ciclar o turbo sozinho e apenas reporta o clique (KEY_F14 via WMI), mas o
# driver mainline nao aplica nivel nenhum -> LEDs de estagio travados apos o boot.
#
# Correcao: reconstruir o modulo uniwill-laptop do kernel em execucao com essa
# unica linha removida (o EC mantem o ciclo autonomo do botao, como no boot).
# O RGB continua funcionando (usa registradores proprios, independentes do bit).
#
# Uso:
#   sudo ./fix-turbo-button.sh [--yes]          # compila, instala e recarrega
#   sudo ./fix-turbo-button.sh --restore-stock  # volta o modulo original (backup)
#
# Limitacao: o patch vale para o kernel compilado. Apos update de kernel,
# rode este script de novo (ele baixa o fonte da serie correspondente).
# Requer: rede (p/ baixar o fonte), gcc/make e headers do kernel em execucao.
set -euo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

ASSUME_YES=0
RESTORE=0
for a in "$@"; do
  case "$a" in
    --yes) ASSUME_YES=1 ;;
    --restore-stock) RESTORE=1 ;;
    *) echo "Opcao desconhecida: $a" >&2; exit 1 ;;
  esac
done

[ "$(id -u)" -eq 0 ] || { echo "Execute como root: sudo $0" >&2; exit 1; }

KVER="$(uname -r)"
KDIR="/lib/modules/$KVER"
MODPATH="$(modinfo -n uniwill_laptop 2>/dev/null || true)"
[ -n "$MODPATH" ] && [ -f "$MODPATH" ] || { echo "Modulo uniwill_laptop nao encontrado para $KVER" >&2; exit 1; }
MODDIR="$(dirname "$MODPATH")"
BACKUP=""
for cand in "$MODDIR/uniwill-laptop.ko.xz.stock-bak" "$MODDIR/uniwill-laptop.ko.stock-bak"; do
  [ -f "$cand" ] && BACKUP="$cand"
done

if [ "$RESTORE" -eq 1 ]; then
  [ -n "$BACKUP" ] || { echo "Nenhum backup do modulo original em $MODDIR" >&2; exit 1; }
  echo "Restaurando modulo original: $BACKUP"
  rm -f "$MODDIR"/uniwill-laptop.ko "$MODDIR"/uniwill-laptop.ko.xz
  cp -a "$BACKUP" "$MODDIR/$(basename "${BACKUP%.stock-bak}")"
  depmod -a "$KVER"
  modprobe -r uniwill_laptop 2>/dev/null || true
  modprobe uniwill_laptop force=1 2>/dev/null || true
  echo "Modulo original restaurado (comportamento de fabrica do driver)."
  exit 0
fi

# Secure Boot ligado recusa modulo nao assinado.
if command -v mokutil >/dev/null 2>&1 && mokutil --sb-state 2>/dev/null | grep -qi 'enabled'; then
  echo "Secure Boot esta ATIVO: o modulo reconstruido (nao assinado) nao carregara." >&2
  echo "Desative o Secure Boot na BIOS ou assine o modulo (MOK) antes de continuar." >&2
  exit 1
fi

# Headers/compiladores
if [ ! -d "$KDIR/build" ] || ! command -v gcc >/dev/null || ! command -v make >/dev/null; then
  echo "Instalando compiladores/headers do kernel $KVER (dnf)..."
  dnf install -y "kernel-devel-$KVER" gcc make || {
    echo "Nao foi possivel instalar os headers automaticamente; instale manualmente:" >&2
    echo "  sudo dnf install kernel-devel-$KVER gcc make" >&2
    exit 1
  }
fi

TAG="v$(echo "$KVER" | cut -d. -f1-2)"
SRC="https://raw.githubusercontent.com/torvalds/linux/$TAG/drivers/platform/x86/uniwill"
WORK="$(mktemp -d /tmp/uniwill-turbo-fix.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

echo "Baixando fonte do driver (tag $TAG)..."
for f in uniwill-acpi.c uniwill-wmi.c uniwill-wmi.h; do
  curl -fsSL -o "$WORK/$f" "$SRC/$f"
done

# Patch de 1 linha: nao ligar ENABLE_MANUAL_CTRL no ec_init.
python3 - "$WORK/uniwill-acpi.c" << 'PYEOF'
import sys
path = sys.argv[1]
s = open(path).read()
old = "\tret = regmap_set_bits(data->regmap, EC_ADDR_AP_OEM, ENABLE_MANUAL_CTRL);"
new = ("\t/* Avell STORM BS: nao ligar ENABLE_MANUAL_CTRL - com o bit ligado o EC\n"
       "\t * para de ciclar o Turbo Booster sozinho e apenas reporta F14 ao OS,\n"
       "\t * travando o botao pos-boot (driver mainline nao aplica nivel). */\n"
       "\tret = 0;")
assert old in s, "linha alvo nao encontrada (fonte mudou?)"
open(path, "w").write(s.replace(old, new))
print("Patch aplicado (ENABLE_MANUAL_CTRL nao sera ligado).")
PYEOF

printf 'obj-m := uniwill-laptop.o\nuniwill-laptop-y := uniwill-acpi.o uniwill-wmi.o\n' > "$WORK/Kbuild"

if [ "$ASSUME_YES" -ne 1 ]; then
  echo "ATENCAO: isto vai substituir o modulo do kernel $KVER por uma versao"
  echo "reconstruida (backup do original em $MODDIR), recarregar o driver e"
  echo "perder o RGB/hwmon por alguns segundos durante o reload."
  printf "Continuar? [s/N] "
  read -r CONFIRM || true
  case "$CONFIRM" in
    s|S|sim|SIM|y|Y|yes|YES) ;;
    *) echo "Abortado (nada foi alterado)."; exit 1 ;;
  esac
fi

echo "Compilando para o kernel $KVER..."
make -C "$KDIR/build" M="$WORK" modules >/dev/null
[ -f "$WORK/uniwill-laptop.ko" ] || { echo "Build nao gerou o modulo." >&2; exit 1; }

# Backup do original (uma vez) + instalacao do patcheado.
if [ -z "$BACKUP" ]; then
  cp -a "$MODPATH" "$MODPATH.stock-bak"
  echo "Backup do original: $MODPATH.stock-bak"
fi
rm -f "$MODDIR"/uniwill-laptop.ko "$MODDIR"/uniwill-laptop.ko.xz
cp "$WORK/uniwill-laptop.ko" "$MODDIR/uniwill-laptop.ko"
chmod 0644 "$MODDIR/uniwill-laptop.ko"
depmod -a "$KVER"

# Preserva o perfil de carga selecionado (o reload pode resetar o cache do EC).
PREV_CHARGE=""
if [ -f /sys/class/power_supply/BAT0/charge_types ]; then
  PREV_CHARGE="$(sed -n 's/.*\[\([^]]*\)\].*/\1/p' /sys/class/power_supply/BAT0/charge_types)"
fi
modprobe -r uniwill_laptop 2>/dev/null || true
modprobe uniwill_laptop force=1
if [ -n "$PREV_CHARGE" ] && [ -f /sys/class/power_supply/BAT0/charge_types ]; then
  echo "$PREV_CHARGE" > /sys/class/power_supply/BAT0/charge_types || true
fi
lsmod | grep -q '^uniwill_laptop' || { echo "Falha ao carregar o modulo patcheado." >&2; exit 1; }
[ -d /sys/class/leds/uniwill:multicolor:kbd_backlight ] || { echo "Sysfs do LED nao apareceu apos o reload." >&2; exit 1; }

echo "OK: modulo patcheado carregado para o kernel $KVER."
echo "Teste: pressione o botao Turbo Booster - os 3 LEDs de estagio devem ciclar"
echo "e o RGB continua funcionando (avell-kbd blue / GUI)."
echo "Apos update de kernel, rode de novo: sudo ./fix-turbo-button.sh"
echo "Para desfazer: sudo ./fix-turbo-button.sh --restore-stock"
