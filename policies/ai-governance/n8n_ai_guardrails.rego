package lab.ai.governance

# Deny workflows with unauthenticated webhooks
deny[msg] {
    node := input.nodes[_]
    node.type == "n8n-nodes-base.webhook"
    not node.parameters.authentication
    msg := sprintf("AI-01/AI-04 Violation: Webhook node '%s' lacks authentication", [node.name])
}

# Deny hardcoded API tokens or Bearer secrets in HTTP Request nodes
deny[msg] {
    node := input.nodes[_]
    node.type == "n8n-nodes-base.httpRequest"
    header := node.parameters.headerParameters.parameters[_]
    lower(header.name) == "authorization"
    not startswith(header.value, "={{")
    msg := sprintf("AI-02 Violation: Hardcoded credential in node '%s'; must use runtime expression", [node.name])
}
