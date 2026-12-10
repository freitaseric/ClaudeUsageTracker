# Claude Usage Tracker

App de barra de menus para macOS que acompanha seus limites de uso do Claude: a janela de cinco horas (sessão atual) e o limite semanal. Inclui projeção de consumo por regressão linear, histórico, contagem regressiva até o reset e alertas nativos.

> **Aviso:** projeto independente e não oficial, sem vínculo com a Anthropic. "Claude" é marca da Anthropic. O app lê os dados da sua própria conta em `claude.ai`; se o formato dessa página ou API mudar, ele pode deixar de funcionar.

🌐 Site do projeto: <https://freitaseric.github.io/ClaudeUsageTracker/> (fonte em [`docs/`](docs))

## Recursos

- Uso da sessão atual e do limite semanal direto na barra de menus
- Projeção de quando o limite será atingido (regressão linear)
- Histórico de uso com gráfico (SwiftData)
- Contagem regressiva até o próximo reset
- Alertas nativos por limiar e ao reiniciar a sessão
- Atalho global configurável e inicialização com o sistema
- Roda sem ícone no Dock (`LSUIElement`)
- Localização em português (pt-BR) e inglês

## Requisitos

- macOS compatível com o deployment target do projeto (`MACOSX_DEPLOYMENT_TARGET`, atualmente 27.2)
- Xcode com suporte a esse SDK
- Uma conta em [claude.ai](https://claude.ai)

## Instalação

### Homebrew

```bash
brew tap freitaseric/claudeusagetracker https://github.com/freitaseric/ClaudeUsageTracker
brew install --cask claude-usage-tracker
```

> O app não é notarizado pela Apple. O cask remove o atributo de quarentena na instalação para o Gatekeeper não bloquear a abertura; se preferir não fazer isso, compile a partir do código-fonte (abaixo).

### A partir do código-fonte

```bash
git clone https://github.com/freitaseric/ClaudeUsageTracker.git
cd ClaudeUsageTracker
./install.sh
```

O script compila em Release, instala em `/Applications` e abre o app. Alternativamente, abra `ClaudeUsageTracker.xcodeproj` no Xcode e rode o esquema `ClaudeUsageTracker`.

## Como funciona

1. No primeiro uso, você entra na sua conta pela tela de login embutida (`WKWebView` apontando para `claude.ai`).
2. Os cookies de sessão necessários são guardados no **Keychain** do macOS.
3. O app consulta periodicamente o endpoint de uso de `claude.ai`, salva o histórico localmente e atualiza a barra de menus.

## Privacidade

- Nenhum servidor próprio: as únicas requisições vão para `claude.ai`.
- Credenciais ficam apenas no Keychain; o histórico fica apenas no seu Mac.
- Sem telemetria ou analytics.

## Estrutura do projeto

```
App/              ponto de entrada
Core/             utilitários compartilhados (localização)
Data/             persistência (SwiftData)
Features/         Authentication, Settings, Usage
Infrastructure/   cliente da API do Claude
ClaudeUsageTrackerTests/, ClaudeUsageTrackerUITests/
docs/             site estático do projeto
```

## Testes

```bash
xcodebuild test -scheme ClaudeUsageTracker -destination 'platform=macOS'
```

## Contribuindo

Contribuições são bem-vindas! Veja [CONTRIBUTING.md](CONTRIBUTING.md) e o [Código de Conduta](CODE_OF_CONDUCT.md). Para vulnerabilidades, veja [SECURITY.md](SECURITY.md).

## Licença

[MIT](LICENSE) © 2026 freitaseric
