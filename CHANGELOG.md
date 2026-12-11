# Changelog

Todas as mudanças relevantes deste projeto são documentadas aqui.

O formato segue o [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/) e o projeto adota [Versionamento Semântico](https://semver.org/lang/pt-BR/).

## [Não lançado]

## [1.0.1] - 2026-12-11

### Adicionado
- Instalação via Homebrew: `Casks/claude-usage-tracker.rb`, usando este repositório como tap.
- Workflow de release (`release.yml`): ao enviar uma tag `v*`, compila, gera o `.zip`, publica a GitHub Release e atualiza versão e `sha256` do cask.
- Site do projeto em `docs/`, publicado no GitHub Pages.

### Alterado
- CI e release passam a rodar no runner `xcode-27`, pois o projeto usa o formato `project.xcproj` do Xcode 27.
- README com instruções de instalação via Homebrew.

### Corrigido
- CI que falhava ao abrir o projeto e ao rodar os testes no runner (deployment target maior que o macOS do runner).

## [1.0.0] - 2026-12-10

Primeira versão pública. A tag `v1.0.0` não gerou release (o workflow falhou); use a 1.0.1.

### Adicionado
- Uso da sessão atual (janela de cinco horas) e do limite semanal na barra de menus.
- Projeção de quando o limite será atingido, por regressão linear.
- Histórico de uso com gráfico (SwiftData).
- Contagem regressiva até o próximo reset.
- Alertas nativos por limiar e ao reiniciar a sessão.
- Atalho global configurável e inicialização com o sistema.
- Login pela tela embutida do `claude.ai`, com cookies de sessão guardados no Keychain.
- Localização em português (pt-BR) e inglês.
- App sem ícone no Dock (`LSUIElement`) e novo ícone.
- Arquivos de projeto open source: licença MIT, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md` e CI.

[Não lançado]: https://github.com/freitaseric/ClaudeUsageTracker/compare/v1.0.1...HEAD
[1.0.1]: https://github.com/freitaseric/ClaudeUsageTracker/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/freitaseric/ClaudeUsageTracker/releases/tag/v1.0.0
