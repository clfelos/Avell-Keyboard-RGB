#!/usr/bin/env python3
"""
Avell STORM BS - Keyboard RGB GUI
Graphical interface to control keyboard backlight color, mode and intensity.
Uses GTK3 (PyGObject). Calls the helper via passwordless `sudo -n`
(NOPASSWD rule installed by install.sh), falling back to pkexec.
"""

import gi
gi.require_version('Gtk', '3.0')
from gi.repository import Gtk, Gdk, GLib
import subprocess
import sys
import os

_ROOT_HELPER = "/usr/local/lib/avell-keyboard-rgb/avell-kbd-uniwill.py"
_HERE_HELPER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "avell-kbd-uniwill.py")
_HOME_HELPER = os.path.expanduser("~/.local/bin/avell-kbd-uniwill.py")
IS_ROOT_HELPER = os.path.exists(_ROOT_HELPER)
SCRIPT = _ROOT_HELPER if IS_ROOT_HELPER else (_HERE_HELPER if os.path.exists(_HERE_HELPER) else _HOME_HELPER)
PYTHON = sys.executable  # interpretador que lancou a GUI; casa com a regra sudoers


class AvellKbdGUI(Gtk.Window):
    def __init__(self):
        super().__init__(title="Avell Keyboard RGB")
        self.set_default_size(420, 520)
        self.set_border_width(12)
        self.set_resizable(False)

        # Main vbox
        vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        self.add(vbox)

        # Title
        title = Gtk.Label()
        title.set_markup("<b><span size='large'>Avell Keyboard RGB</span></b>")
        vbox.pack_start(title, False, False, 0)

        # Subtitle
        subtitle = Gtk.Label(label="Controle da iluminação do teclado")
        subtitle.set_sensitive(False)
        vbox.pack_start(subtitle, False, False, 0)

        # Separator
        vbox.pack_start(Gtk.Separator(), False, False, 5)

        # Color preview
        self.color_preview = Gtk.DrawingArea()
        self.color_preview.set_size_request(400, 60)
        self.color_preview.connect("draw", self.on_draw_preview)
        vbox.pack_start(self.color_preview, False, False, 0)

        # Color picker
        color_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        color_label = Gtk.Label(label="Cor:")
        color_box.pack_start(color_label, False, False, 0)
        self.color_button = Gtk.ColorButton()
        self.color_button.connect("color-set", self.on_color_set)
        color_box.pack_start(self.color_button, True, True, 0)
        vbox.pack_start(color_box, False, False, 0)

        # Preset colors
        preset_label = Gtk.Label(label="Cores rápidas:")
        preset_label.set_xalign(0)
        vbox.pack_start(preset_label, False, False, 0)

        presets = [
            ("Vermelho", "#FF0000"),
            ("Verde", "#00FF00"),
            ("Azul", "#0000FF"),
            ("Branco", "#FFFFFF"),
            ("Ciano", "#00FFFF"),
            ("Magenta", "#FF00FF"),
            ("Amarelo", "#FFFF00"),
            ("Laranja", "#FF8000"),
            ("Roxo", "#8000FF"),
            ("Rosa", "#FF69B4"),
        ]

        # Create grid of preset buttons
        grid = Gtk.Grid()
        grid.set_column_spacing(4)
        grid.set_row_spacing(4)
        for i, (name, hexcolor) in enumerate(presets):
            btn = Gtk.Button(label=name)
            btn.connect("clicked", self.on_preset_clicked, hexcolor)
            row, col = divmod(i, 5)
            grid.attach(btn, col, row, 1, 1)
        vbox.pack_start(grid, False, False, 0)

        # Separator
        vbox.pack_start(Gtk.Separator(), False, False, 5)

        # Mode selection
        mode_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        mode_label = Gtk.Label(label="Modo:")
        mode_box.pack_start(mode_label, False, False, 0)
        self.mode_combo = Gtk.ComboBoxText()
        # Driver Uniwill expoe apenas cor fixa + brilho (sem efeitos animados)
        modes = ["0 - Desligado", "1 - Cor fixa"]
        for m in modes:
            self.mode_combo.append_text(m)
        self.mode_combo.set_active(1)
        mode_box.pack_start(self.mode_combo, True, True, 0)
        vbox.pack_start(mode_box, False, False, 0)

        # Brightness slider (nivel do driver: 0..4)
        int_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        int_label = Gtk.Label(label="Brilho (0-4):")
        int_box.pack_start(int_label, False, False, 0)
        self.intensity_scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 4, 1)
        self.intensity_scale.set_value(4)
        self.intensity_scale.set_digits(0)
        int_box.pack_start(self.intensity_scale, True, True, 0)
        vbox.pack_start(int_box, False, False, 0)

        # Separator
        vbox.pack_start(Gtk.Separator(), False, False, 5)

        # Status label
        self.status_label = Gtk.Label(label="Pronto")
        self.status_label.set_sensitive(False)
        vbox.pack_start(self.status_label, False, False, 0)

        # Apply button
        apply_btn = Gtk.Button(label="Aplicar")
        apply_btn.get_style_context().add_class("suggested-action")
        apply_btn.connect("clicked", self.on_apply)
        vbox.pack_start(apply_btn, False, False, 0)

        # Quick buttons row
        quick_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        off_btn = Gtk.Button(label="Desligar")
        off_btn.connect("clicked", self.on_off)
        quick_box.pack_start(off_btn, True, True, 0)
        on_btn = Gtk.Button(label="Ligar")
        on_btn.connect("clicked", self.on_on)
        quick_box.pack_start(on_btn, True, True, 0)
        status_btn = Gtk.Button(label="Status")
        status_btn.connect("clicked", self.on_status)
        quick_box.pack_start(status_btn, True, True, 0)
        vbox.pack_start(quick_box, False, False, 0)

        # Current color state (le do sysfs Uniwill, escala 0..50)
        self.current_color = Gdk.RGBA(0, 0, 1, 1)
        try:
            base = "/sys/class/leds/uniwill:multicolor:kbd_backlight"
            parts = open(base + "/multi_intensity").read().split()
            vals = [int(x) * 255 // 50 for x in parts[:3]]
            self.current_color = Gdk.RGBA(vals[0] / 255, vals[1] / 255, vals[2] / 255, 1)
            self.intensity_scale.set_value(int(open(base + "/brightness").read().strip()))
        except Exception:
            pass
        self.color_button.set_rgba(self.current_color)

        # Connect destroy
        self.connect("destroy", Gtk.main_quit)

    def on_draw_preview(self, widget, cr):
        """Draw color preview rectangle."""
        alloc = widget.get_allocation()
        color = self.color_button.get_rgba()
        cr.set_source_rgb(color.red, color.green, color.blue)
        cr.rectangle(0, 0, alloc.width, alloc.height)
        cr.fill()
        # Draw border
        cr.set_source_rgb(0.3, 0.3, 0.3)
        cr.set_line_width(1)
        cr.rectangle(0.5, 0.5, alloc.width - 1, alloc.height - 1)
        cr.stroke()

    def on_color_set(self, button):
        self.current_color = button.get_rgba()
        self.color_preview.queue_draw()

    def on_preset_clicked(self, button, hexcolor):
        color = Gdk.RGBA()
        color.parse(hexcolor)
        self.color_button.set_rgba(color)
        self.current_color = color
        self.color_preview.queue_draw()

    def run_command(self, args):
        """Executa o helper com a menor elevacao possivel:
        - --status: direto, sem elevacao (sysfs e legivel pelo usuario);
        - helper root-owned (/usr/local/lib/...): sudo -n sem senha, fallback pkexec;
        - helper gravavel (checkout/home, sem instalacao): apenas pkexec, nunca
          sudo -n silencioso sobre um script que o usuario pode editar."""
        if args == ["--status"]:
            attempts = [([PYTHON], 15)]
        elif IS_ROOT_HELPER:
            attempts = [(["/usr/bin/sudo", "-n"], 15), (["/usr/bin/pkexec"], 120)]
        else:
            attempts = [(["/usr/bin/pkexec"], 120)]
        last_err = ""
        for prefix, tmo in attempts:
            if args == ["--status"]:
                cmd = [PYTHON, SCRIPT] + args
            else:
                cmd = prefix + [PYTHON, SCRIPT] + args
            try:
                result = subprocess.run(cmd, capture_output=True, text=True, timeout=tmo)
                if result.returncode == 0:
                    return result.stdout.strip()
                last_err = result.stderr.strip()
                # --status direto falhou (sysfs nao legivel?): tenta pkexec uma vez
                if args == ["--status"] and prefix == [PYTHON]:
                    attempts.append((["/usr/bin/pkexec"], 120))
            except Exception as e:
                last_err = str(e)
        return f"Erro: {last_err}"

    def on_apply(self, button):
        color = self.color_button.get_rgba()
        r = int(color.red * 255)
        g = int(color.green * 255)
        b = int(color.blue * 255)
        hexcolor = f"{r:02X}{g:02X}{b:02X}"

        mode = self.mode_combo.get_active()
        level = int(self.intensity_scale.get_value())

        # Uma unica chamada (sudo -n sem senha; fallback pkexec = 1 popup)
        out = self.run_command([
            "--color", hexcolor,
            "--mode", str(mode),
            "--brightness", str(level),
        ])

        self.status_label.set_text(f"Aplicado: #{hexcolor} | Modo: {mode} | Brilho: {level}")

    def on_off(self, button):
        result = self.run_command(["--mode", "0"])
        self.status_label.set_text(f"Desligado: {result}")

    def on_on(self, button):
        result = self.run_command(["--mode", "1"])
        self.status_label.set_text(f"Ligado: {result}")

    def on_status(self, button):
        result = self.run_command(["--status"])
        # Show in dialog
        dialog = Gtk.MessageDialog(
            transient_for=self,
            flags=0,
            message_type=Gtk.MessageType.INFO,
            buttons=Gtk.ButtonsType.OK,
            text="Status do Teclado",
        )
        dialog.format_secondary_text(result)
        dialog.run()
        dialog.destroy()


def main():
    win = AvellKbdGUI()
    win.show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
