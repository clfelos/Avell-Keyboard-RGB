#!/usr/bin/env python3
"""
Avell STORM BS - Keyboard RGB via driver Uniwill (kernel mainline).

O STORM BS e barebone Uniwill/Tongfang. O caminho correto NAO e escrita
crua em /dev/port nos registradores 0x50-0x5A (isso nunca teve efeito
visual), e sim o driver uniwill_laptop (force=1), que expoe:

  /sys/class/leds/uniwill:multicolor:kbd_backlight/
    multi_intensity : "R G B" com cada canal 0..50
    brightness      : nivel geral 0..4 (max_brightness=4)

Requer o modulo carregado (persistido via /etc/modprobe.d + modules-load.d).

Uso:
  sudo -n python3 avell-kbd-uniwill.py --color 0000FF   # azul
  sudo -n python3 avell-kbd-uniwill.py --color FF0000 --brightness 4
  sudo -n python3 avell-kbd-uniwill.py --brightness 0   # desligar
  sudo -n python3 avell-kbd-uniwill.py --status
# Formas legadas aceitas (GUI antiga): --mode 0|1, --intensity 0..255, --speed (ignorado)
"""

import argparse
import os
import sys

LED_DIR = "/sys/class/leds/uniwill:multicolor:kbd_backlight"
MAX_CH = 50      # multi_max_intensity
MAX_BRIGHT = 4   # max_brightness


_ALLOWED = {"brightness", "multi_intensity"}


def _path(name):
    if name not in _ALLOWED:
        raise ValueError("nome de sysfs nao permitido: %r" % name)
    return os.path.join(LED_DIR, name)


def _read(name):
    with open(_path(name)) as f:
        return f.read().strip()


def _write(name, value):
    with open(_path(name), "w") as f:
        f.write(str(value) + "\n")


def scale255(v):
    """0..255 -> 0..50 (canal EC Uniwill)."""
    return int(round(v * MAX_CH / 255))


def status():
    try:
        multi = _read("multi_intensity")
        bright = _read("brightness")
    except OSError:
        print("Erro: LED nao encontrado/ilegivel em %s" % LED_DIR)
        print("Carregue o modulo: pkexec modprobe uniwill_laptop force=1")
        sys.exit(1)
    print("=== Keyboard RGB (Uniwill sysfs) ===")
    print("  multi_intensity (R G B, 0..50): %s" % multi)
    print("  brightness (0..%d)            : %s" % (MAX_BRIGHT, bright))


def main():
    p = argparse.ArgumentParser(description="Avell STORM BS keyboard RGB (Uniwill)")
    p.add_argument("--color", help="Cor RRGGBB (ex.: 0000FF)")
    p.add_argument("--brightness", type=int, choices=range(0, 5), metavar="0-4",
                   help="Brilho direto 0..4 (0=desligar)")
    p.add_argument("--intensity", type=int, help="(legado GUI) 0..255 -> nivel 0..4")
    p.add_argument("--mode", type=int, choices=[0, 1], help="(legado) 0=desligar, 1=ligar cor fixa")
    p.add_argument("--speed", type=int, help="(legado) nao suportado neste driver; ignorado")
    p.add_argument("--status", action="store_true")
    args = p.parse_args()

    if not os.path.isdir(LED_DIR):
        print("Erro: %s nao existe. Modulo uniwill_laptop nao carregado?" % LED_DIR)
        print("Carregue com: pkexec modprobe uniwill_laptop force=1")
        sys.exit(1)

    if args.status:
        status()
        return

    if not any([args.color, args.brightness is not None,
                args.intensity is not None, args.mode is not None]):
        p.print_help()
        sys.exit(1)

    if args.intensity is not None and not 0 <= args.intensity <= 255:
        print("Erro: --intensity deve estar entre 0 e 255")
        sys.exit(1)

    if args.speed is not None:
        print("Aviso: --speed nao e suportado pelo driver Uniwill; ignorado.")

    # Desligar tem prioridade.
    if args.mode == 0 or args.brightness == 0:
        try:
            _write("brightness", 0)
        except OSError as e:
            print("Erro ao escrever no sysfs: %s (rode via sudo -n)" % e)
            sys.exit(1)
        print("Teclado desligado (brightness=0)")
        return

    # Nivel de brilho final.
    if args.brightness is not None:
        level = args.brightness
    elif args.intensity is not None:
        level = int(round(args.intensity * MAX_BRIGHT / 255))
    elif args.mode == 1 or args.color:
        level = MAX_BRIGHT
    else:
        level = None

    if args.color:
        c = args.color.lstrip("#")
        if len(c) != 6:
            print("Erro: cor deve ter 6 digitos hex (ex.: FF0000)")
            sys.exit(1)
        try:
            r, g, b = (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16))
        except ValueError:
            print("Erro: cor deve conter apenas digitos hexadecimais (0-9, A-F)")
            sys.exit(1)
        try:
            _write("multi_intensity", "%d %d %d" % (scale255(r), scale255(g), scale255(b)))
        except OSError as e:
            print("Erro ao escrever no sysfs: %s (rode via sudo -n)" % e)
            sys.exit(1)
        print("Cor #%s -> multi_intensity %d %d %d"
              % (c.upper(), scale255(r), scale255(g), scale255(b)))

    if level is not None:
        try:
            _write("brightness", level)
        except OSError as e:
            print("Erro ao escrever no sysfs: %s (rode via sudo -n)" % e)
            sys.exit(1)
        print("Brilho nivel %d" % level)


if __name__ == "__main__":
    main()
