# Política de Segurança

## Reportando uma vulnerabilidade

**Não abra uma issue pública.** Use o recurso [Private vulnerability reporting](../../security/advisories/new) do GitHub (aba *Security* do repositório) para enviar os detalhes de forma privada.

Inclua, se possível: descrição, passos para reproduzir, versão/commit afetado e impacto estimado. Respondemos assim que possível.

## Escopo

Este app armazena cookies de sessão do `claude.ai` no Keychain. São de especial interesse falhas que exponham essas credenciais, enviem dados a destinos diferentes de `claude.ai` ou permitam execução de código arbitrário.

Se você publicou acidentalmente seus cookies ou `sessionKey` em uma issue ou log, saia da sua conta em claude.ai para invalidá-los.
