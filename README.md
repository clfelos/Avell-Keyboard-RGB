# Avell Keyboard RGB — Avell STORM BS

![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)
![Python 3](https://img.shields.io/badge/Python-3-blue.svg)

> ⚠️ **Leia antes de instalar — [Segurança](SECURITY.md)**
> 1. O instalador usa `force=1` no driver `uniwill_laptop` (ignora a whitelist de DMI e *tainta* o kernel) — validado **apenas** no Avell STORM BS.
> 2. O instalador grava o helper como **root:root somente leitura** (`/usr/local/lib/avell-keyboard-rgb/`) e só então aplica uma regra `sudo NOPASSWD` a ele — assim o `NOPASSWD` não vira “root editando o próprio script”. Se você copiar o helper manualmente para `~/.local/bin`, esse risco **volta**. Para dispensar a regra, use `sudo ./install.sh --no-sudoers` (a GUI/wrapper passam a usar `pkexec`, com senha).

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

O script `install.sh` é idempotente: instala GUI/wrapper em `~/.local/bin`, o helper como **root:root 0644** em `/usr/local/lib/avell-keyboard-rgb/`, cria a entrada `.desktop`, persiste o módulo e configura o sudoers (validado com `visudo` **antes** de ir para `/etc/sudoers.d/`).

Ele pede uma **confirmação explícita antes de qualquer alteração** (sem resposta afirmativa, aborta sem tocar em nada). Opções:

- `sudo ./install.sh --yes` — pula a confirmação (automação; pessoas reais deveriam ler o aviso antes);
- `sudo ./install.sh --no-sudoers` — **não** instala a regra `NOPASSWD`; GUI/wrapper usam `pkexec` (senha a cada ação).

## Uso

Após instalar, invoque o **caminho absoluto** gravado na regra sudoers (o `install.sh` prefere `/usr/bin/python3`) ou use a GUI/wrapper:

```bash
sudo -n /usr/bin/python3 /usr/local/lib/avell-keyboard-rgb/avell-kbd-uniwill.py --color 0000FF   # azul
sudo -n /usr/bin/python3 /usr/local/lib/avell-keyboard-rgb/avell-kbd-uniwill.py --color FF0000 --brightness 4
sudo -n /usr/bin/python3 /usr/local/lib/avell-keyboard-rgb/avell-kbd-uniwill.py --brightness 0   # desligar
sudo -n /usr/bin/python3 /usr/local/lib/avell-keyboard-rgb/avell-kbd-uniwill.py --status
avell-kbd red   # atalhos do wrapper; avell-kbd sem argumento válido repassa "$@" ao helper
```

Não use `sudo -n python3 avell-kbd-uniwill.py` a partir do repositório ou da home: caminho relativo/gravável não corresponde à regra root-owned instalada (e, com uma regra antiga, concederia root silencioso a um arquivo editável por você).

> **Instalou uma versão antiga?** Confira se existe regra `NOPASSWD` apontando para `~/.local/bin/avell-kbd-uniwill.py` (inclusive linha manual em `/etc/sudoers`). Se existir, remova-a, valide com `sudo visudo -c` e reinstale a partir desta versão ou desinstale. Uma regra antiga para caminho gravável concede root sem senha a quem editar o arquivo, mesmo que o helper atual já esteja em `/usr/local/lib/avell-keyboard-rgb/`.

GUI: `python3 avell-kbd-gui.py` — seletor de cor, presets, modo 0/1 (desligado/cor fixa), slider de brilho `0..4`, Aplicar/Desligar/Ligar/Status.

## Solução de problemas

- **`/sys/class/leds/uniwill:multicolor:kbd_backlight` não existe:** o módulo `uniwill_laptop` não está carregado. Verifique a persistência acima e carregue com `force=1` neste modelo.
- **Cor não muda, mas o comando retorna sem erro:** confira com `--status` os valores de `multi_intensity` e `brightness`; lembre que canais são `0..50`, não `0..255`.
- **Brilho 0 não desliga em outros caminhos:** neste driver, `brightness=0` é o desligar provado pelo helper.
- **GUI pede senha:** a regra `sudo -n` não casou (provável falta do wildcard de argumentos ou caminho diferente), então ela cai para `pkexec`.
- **Botão Turbo Booster não responde (LEDs de estágio travados) com o RGB funcionando:** o probe do `uniwill_laptop` liga o `ENABLE_MANUAL_CTRL` do EC — a partir daí o EC só reporta o clique (`KEY_F14`) e o driver mainline não aplica nível nenhum. Correção: `sudo ./fix-turbo-button.sh` reconstrói o módulo do kernel em execução sem ligar esse bit (o botão volta a ciclar os 3 estágios e o RGB continua). Requer Secure Boot desligado e rebuild a cada update de kernel; `sudo ./fix-turbo-button.sh --restore-stock` volta o módulo original (backup `.stock-bak`).

## Segurança

Veja também [SECURITY.md](SECURITY.md) (como reportar vulnerabilidades).

`force=1` ignora a whitelist de DMI do driver. Foi o caminho que funcionou **neste** STORM BS. Em outro modelo, pode não existir LED compatível ou o comportamento pode diferir. Teste só com leitura (`--status`, inspeção do sysfs) antes de escrever.

O `install.sh` instala o helper como **root:root 0644** em `/usr/local/lib/avell-keyboard-rgb/` — somente leitura para o usuário — e aponta a regra `NOPASSWD` (com wildcard apenas nos argumentos) para esse caminho. O wildcard, sozinho, só libera as flags do helper; o risco real seria um helper **gravável pelo usuário**, pois quem edita o arquivo executado pelo sudo obtém root sem senha. Por isso **não copie o helper para `~/.local/bin`** nem torne `~/.local/bin` parte da regra. Se preferir não ter `NOPASSWD`, instale com `--no-sudoers` (a GUI/wrapper pedem a senha via `pkexec`).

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
