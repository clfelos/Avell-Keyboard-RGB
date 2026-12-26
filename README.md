# Avell Keyboard RGB — Avell STORM BS

![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)
![Python 3](https://img.shields.io/badge/Python-3-blue.svg)

Controle do teclado RGB de **1 zona** do notebook **Avell STORM BS** no Linux, usando o driver `uniwill_laptop` do kernel e sua interface sysfs — **sem escrita direta nos registradores do EC**.

Este projeto foi feito para um hardware específico. **Não há promessa de suporte a outros modelos Avell, barebones, BIOS ou distribuições.**

## Funcionalidades

- **Helper CLI (`avell-kbd-uniwill.py`)** — lê/escreve em `/sys/class/leds/uniwill:multicolor:kbd_backlight/`:
  - `--color RRGGBB` — cor fixa (converte cada canal de `0..255` para `0..50` em `multi_intensity`)
  - `--brightness 0..4` — nível geral de brilho (`0` desliga)
  - `--status` — lê `multi_intensity` e `brightness` atuais
- **GUI GTK3/PyGObject (`avell-kbd-gui.py`)** — seletor de cor, cores rápidas, modo desligado/cor fixa e slider de brilho `0..4`. Chama o helper via `sudo -n`, com fallback `pkexec`.
- **Wrapper bash (`avell-kbd`)** — atalhos como `red`, `blue`, `white`, `off`, `on`, `status` (e repasse de argumentos ao helper).

> Apenas cor fixa + brilho. O driver exposto não oferece efeitos animados neste caminho; `--speed`/modos animados do código legado são ignorados.

## Hardware testado vs. não testado

### Testado (fato)

| Item | Detalhe |
|---|---|
| Notebook | Avell STORM BS |
| BIOS | AMI N.1.08AVE04 |
| Barebone | Uniwill/Tongfang |
| Distribuição | Fedora (versão não registrada como garantia) |
| Driver | Kernel `uniwill_laptop` com `force=1` |
| Interface | `/sys/class/leds/uniwill:multicolor:kbd_backlight` — `multi_intensity` R G B `0..50`, `brightness` `0..4` |
| Confirmado visualmente pelo dono | Azul, vermelho, ligar/desligar |

Observação: o branco (`FFFFFF`) pode parecer amarelado, o que pode ser calibração do painel/LED — não é tratado aqui como defeito comprovado do driver.

### Não testado / sem promessa

- Outros modelos Avell ou outros barebones Uniwill/Tongfang
- Outras versões de BIOS/firmware
- Outras distribuições além do Fedora testado
- Efeitos animados, controle por zona (o teclado é de 1 zona) ou sincronização com outros periféricos

## Requisitos

### Fato (necessário para funcionar)

- Kernel com o módulo `uniwill_laptop` compilado, incluindo suporte ao parâmetro `force=1`
- Python 3
- Para a GUI: GTK 3 via PyGObject (`gi.repository.Gtk` 3.0)
- Escrita em sysfs exige privilégio de root — o helper é invocado via `sudo -n` (com fallback `pkexec` na GUI)

### Recomendação (configuração usada neste projeto, não garantia de suporte)

- Persistir o carregamento com `force=1`:
  - `/etc/modprobe.d/avell-uniwill.conf` → `options uniwill_laptop force=1`
  - `/etc/modules-load.d/avell-uniwill.conf` → `uniwill_laptop`
- Sudoers: a regra `NOPASSWD` para o helper precisa de wildcard de argumentos; sem ele, o `sudo` não casa com chamadas como `--color ...`. Revise a regra antes de aplicar — wildcard amplo concede mais do que o mínimo.
- **Não use** a abordagem antiga via `/dev/port` nos registradores EC `0x50–0x5A`: ela foi abandonada por não produzir efeito visual neste hardware e não deve ser distribuída como funcional.

## Instalação rápida

```bash
git clone https://github.com/clfelos/Avell-Keyboard-RGB.git
cd Avell-Keyboard-RGB
sudo ./install.sh
```

O script `install.sh` é idempotente e instala os arquivos em `~/.local/bin`, cria a entrada `.desktop`, persiste o módulo e configura o sudoers. Veja os comentários no próprio script antes de executar.

## Uso

```bash
sudo -n python3 avell-kbd-uniwill.py --color 0000FF            # azul
sudo -n python3 avell-kbd-uniwill.py --color FF0000 --brightness 4
sudo -n python3 avell-kbd-uniwill.py --brightness 0            # desligar
sudo -n python3 avell-kbd-uniwill.py --status
avell-kbd red   # atalhos do wrapper; avell-kbd sem argumento válido repassa "$@" ao helper
```

GUI: `python3 avell-kbd-gui.py` — seletor de cor, presets, modo 0/1 (desligado/cor fixa), slider de brilho `0..4`, Aplicar/Desligar/Ligar/Status.

## Solução de problemas

- **`/sys/class/leds/uniwill:multicolor:kbd_backlight` não existe:** o módulo `uniwill_laptop` não está carregado. Verifique a persistência acima e carregue com `force=1` neste modelo.
- **Cor não muda, mas o comando retorna sem erro:** confira com `--status` os valores de `multi_intensity` e `brightness`; lembre que canais são `0..50`, não `0..255`.
- **Brilho 0 não desliga em outros caminhos:** neste driver, `brightness=0` é o desligar provado pelo helper.
- **GUI pede senha:** a regra `sudo -n` não casou (provável falta do wildcard de argumentos ou caminho diferente), então ela cai para `pkexec`.

## Segurança

`force=1` ignora a whitelist de DMI do driver. Foi o caminho que funcionou **neste** STORM BS. Em outro modelo, pode não existir LED compatível ou o comportamento pode diferir. Teste só com leitura (`--status`, inspeção do sysfs) antes de escrever.

A regra `NOPASSWD` com wildcard só é tão segura quanto a posse do helper: se o helper estiver num diretório gravável pelo usuário, quem pode editar o script tem, na prática, root sem senha. Para distribuição pública, prefira instalar o helper em caminho pertencente ao root (somente leitura para o usuário) ou trocar sudo por uma ação PolicyKit/polkit dedicada.

## Limitações conhecidas

- 1 zona apenas.
- Sem efeitos animados; `--speed` legado é ignorado.
- Brilho geral discreto `0..4`; cor por canal discreta `0..50` (RRGGBB `0..255` é convertido).
- Escopo provado: somente o equipamento e a configuração descritos acima.

## Desinstalação

```bash
sudo ./uninstall.sh
```

## Licença

[MIT](LICENSE)

## Contribuição

Issues e PRs são bem-vindos, especialmente:

- Confirmação de funcionamento em outros modelos Avell/Barebones (com fotos e logs `dmesg`, `lsmod`, `ls /sys/class/leds/`)
- Correção de caminhos hardcoded para portabilidade
- Empacotamento para outras distribuições (Debian, Arch, openSUSE)
- Melhorias de segurança na regra sudoers / polkit
