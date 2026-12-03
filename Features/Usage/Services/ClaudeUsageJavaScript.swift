//
//  ClaudeUsageJavaScript.swift
//  ClaudeUsageTracker
//
//  Created by Eric Freitas Sampaio on 02/12/26.
//

import Foundation

enum ClaudeUsageJavaScript {
    static let refresh = """
    if (!window.claudeUsageRefreshRunning) {
        window.claudeUsageRefreshRunning = true;

        (async () => {
            try {
                const enviarResultado = (resultado) => {
                    window.webkit.messageHandlers.organizations.postMessage(
                        JSON.stringify(resultado)
                    );
                };

                const orgResponse = await fetch('/api/organizations', {
                    method: 'GET',
                    credentials: 'include',
                    headers: { 'Accept': 'application/json' }
                });

                if (!orgResponse.ok) {
                    enviarResultado({
                        etapa: 'organizations',
                        status: orgResponse.status
                    });
                    return;
                }

                const organizations = await orgResponse.json();

                if (!Array.isArray(organizations)) {
                    enviarResultado({
                        erro: 'Resposta de organizações inválida.'
                    });
                    return;
                }

                const organization = organizations.find(org =>
                    Array.isArray(org.capabilities) &&
                    org.capabilities.includes('chat')
                );

                if (!organization?.uuid) {
                    enviarResultado({
                        erro: 'Organização Claude.ai não encontrada.'
                    });
                    return;
                }

                const usageResponse = await fetch(
                    `/api/organizations/${encodeURIComponent(organization.uuid)}/usage`,
                    {
                        method: 'GET',
                        credentials: 'include',
                        headers: { 'Accept': 'application/json' }
                    }
                );

                const usageText = await usageResponse.text();

                enviarResultado({
                    etapa: 'usage',
                    status: usageResponse.status,
                    data: usageText
                });

            } catch (error) {
                enviarResultado({
                    erro: error.message
                });
            } finally {
                window.claudeUsageRefreshRunning = false;
            }
        })();
    }

    true;
    """
}
