# Contribuindo

Obrigado por querer ajudar! 

## Antes de começar

- Procure nas [issues](../../issues) se o assunto já existe. Para mudanças grandes, abra uma issue antes para alinharmos a ideia.
- Ao participar, você concorda com o [Código de Conduta](CODE_OF_CONDUCT.md).

## Ambiente

1. Faça um fork e clone o repositório.
2. Abra `ClaudeUsageTracker.xcodeproj` no Xcode (versão do Swift em `.swift-version`).
3. Rode o esquema `ClaudeUsageTracker`.

## Fluxo

1. Crie uma branch a partir de `main` (`feature/...` ou `fix/...`).
2. Faça mudanças pequenas e focadas, seguindo a organização por features existente.
3. Adicione ou atualize testes em `ClaudeUsageTrackerTests/`.
4. Rode os testes:
   ```bash
   xcodebuild test -scheme ClaudeUsageTracker -destination 'platform=macOS'
   ```
5. Abra um Pull Request descrevendo o quê e o porquê.

## Convenções

- Textos de interface passam por `L10n` e `Localizable.xcstrings`; forneça pt-BR e en.
- Nunca commite credenciais, cookies ou dados pessoais — nem em testes ou logs.
- Mensagens de commit curtas e no imperativo/descritivas (o histórico atual está em português).

## Licença

Ao contribuir, você concorda que sua contribuição será licenciada sob a [MIT](LICENSE).
