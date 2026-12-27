# Política de segurança

## Versões suportadas

| Versão | Suporte |
|---|---|
| `main` (branch principal, no hardware testado) | ✅ Correções de segurança |
| Releases antigas / forks | ❌ Sem garantia |

Este projeto é mantido por uma pessoa, como ferramenta para um hardware
específico (Avell STORM BS). Não há SLA de resposta.

## Como reportar uma vulnerabilidade

**Não abra uma issue pública** com detalhes de exploração, senhas, tokens
ou conteúdo de arquivos sensíveis (`/etc/sudoers`, chaves privadas, etc.).

**Não abra uma issue pública com detalhes de exploração**, senhas, tokens
ou arquivos sensíveis. Enquanto o mantenedor não confirmar que o
Security Advisories/canal privado está ativado e testado neste
repositório, abra uma issue pública apenas com: *"suspeita de problema
de segurança no instalador/sudoers — como reporto privadamente?"*,
sem detalhes, e aguarde instruções. Nunca envie credenciais.

Inclua, se possível: modelo exato do notebook, BIOS, distribuição, versão
do kernel, passos para reproduzir e impacto percebido. Remova senhas,
tokens, endereços IPs privados e PII dos logs antes de enviar.

## Escopo

Em escopo: `install.sh`, `uninstall.sh`, `avell-kbd-uniwill.py`,
`avell-kbd-gui.py`, `avell-kbd`, regra sudoers gerada e persistência do
módulo (`force=1`).

Fora de escopo: funcionamento em hardware não testado, comportamento do
driver `uniwill_laptop` no kernel Linux e da BIOS/EC do notebook
(reportar aos respectivos projetos/mantenedores).

## Riscos conhecidos (assuma conscientemente antes de instalar)

1. **`force=1` no driver** — ignora a whitelist de DMI e marca o kernel
   como *tainted*. Só foi validado no Avell STORM BS.
2. **Regra `NOPASSWD` do sudo** — permite executar o helper sem senha.
   O `install.sh` instala o helper como **root:root 0644** em
   `/usr/local/lib/avell-keyboard-rgb/` (somente leitura para o usuário)
   e aponta a regra para esse caminho, então editar o script como
   usuário comum não concede root. **Não** copie o helper para
   `~/.local/bin` nem aponte o sudoers para um caminho gravável pelo
   usuário: nesse caso, quem escreve no arquivo obtém root sem senha —
   isso é risco conhecido/mau uso, não vulnerabilidade do instalador.
   Para não ter `NOPASSWD` em hipótese alguma: `sudo ./install.sh --no-sudoers`
   (GUI/wrapper passam a exigir `pkexec` a cada ação).

Quem instalou uma **versão antiga** deve verificar explicitamente se há
regra `NOPASSWD` apontando para `~/.local/bin/avell-kbd-uniwill.py`,
inclusive em `/etc/sudoers`; nesse caso, a regra antiga deve ser
removida/atualizada, pois concede root sem senha a quem escrever no
arquivo.
