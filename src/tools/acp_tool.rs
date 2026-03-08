//! ACP (Agent Client Protocol) tool for ZeroClaw.
//!
//! This tool allows the Agent to query OpenCode ACP server for code analysis,
//! code generation, and project navigation tasks.

use super::traits::{Tool, ToolResult};
use crate::channels::acp::AcpChannel;
use crate::channels::traits::SendMessage;
use crate::channels::{get_live_channel, get_tool_execution_context};
use crate::config::schema::AcpConfig;
use async_trait::async_trait;
use serde_json::json;
use std::sync::Arc;

/// Maximum ACP query execution time before timeout.
/// Increased to support complex analysis and code generation tasks.
const ACP_TIMEOUT_SECS: u64 = 600; // 10 minutes

/// ACP query tool for code analysis and generation
pub struct AcpTool {
    channel: Arc<AcpChannel>,
}

impl AcpTool {
    /// Create a new ACP tool with the given channel
    pub fn new(channel: Arc<AcpChannel>) -> Self {
        Self { channel }
    }
}

#[async_trait]
impl Tool for AcpTool {
    fn name(&self) -> &str {
        "acp_query"
    }

    fn description(&self) -> &str {
        "Query OpenCode ACP server for code analysis, code generation, or project navigation. \
         Use this tool when you need help understanding code structure, generating new code, \
         refactoring existing code, or navigating a codebase. The ACP server provides \
         intelligent code assistance through the OpenCode platform."
    }

    fn parameters_schema(&self) -> serde_json::Value {
        json!({
            "type": "object",
            "properties": {
                "query": {
                    "type": "string",
                    "description": "Your code-related question or request. Be specific about what you need help with (e.g., 'analyze the project structure', 'generate a Rust function to...', 'explain how this module works')."
                },
                "workspace_path": {
                    "type": "string",
                    "description": "Optional workspace path override. If not specified, uses the default workspace from config."
                }
            },
            "required": ["query"]
        })
    }

    async fn execute(&self, args: serde_json::Value) -> anyhow::Result<ToolResult> {
        // Extract query parameter
        let query = args
            .get("query")
            .and_then(|v| v.as_str())
            .filter(|s| !s.is_empty())
            .ok_or_else(|| anyhow::anyhow!("Missing or empty 'query' parameter"))?;

        // Try to get the current tool execution context for cross-channel forwarding
        let ctx = get_tool_execution_context().await;

        // Set response channel if we have context (message from a channel like DingTalk)
        if let Some(ref ctx) = ctx {
            if let Some(target_channel) = get_live_channel(&ctx.channel) {
                self.channel.set_response_channel(target_channel).await;
            }
        }

        // Create a message for the ACP channel
        let recipient = ctx
            .as_ref()
            .map(|c| c.recipient.clone())
            .unwrap_or_else(|| "acp_user".to_string());
        let message = SendMessage::new(query.to_string(), recipient);

        // Execute with timeout using send_and_wait to get actual response
        let result = tokio::time::timeout(
            std::time::Duration::from_secs(ACP_TIMEOUT_SECS),
            self.channel.send_and_wait(&message),
        )
        .await;

        // Clear response channel after execution
        self.channel.clear_response_channel().await;

        match result {
            Ok(Ok(response)) => Ok(ToolResult {
                success: true,
                output: response,
                error: None,
            }),
            Ok(Err(e)) => Ok(ToolResult {
                success: false,
                output: String::new(),
                error: Some(format!("ACP query failed: {}", e)),
            }),
            Err(_) => Ok(ToolResult {
                success: false,
                output: String::new(),
                error: Some(format!(
                    "ACP query timed out after {} seconds. Try splitting into smaller queries.",
                    ACP_TIMEOUT_SECS
                )),
            }),
        }
    }
}

/// Create ACP tool from config if ACP channel is enabled
pub fn create_acp_tool_from_config(config: &AcpConfig) -> Option<Arc<AcpTool>> {
    if config.allowed_users.is_empty() {
        return None;
    }
    let channel = Arc::new(AcpChannel::new(config.clone()));
    Some(Arc::new(AcpTool::new(channel)))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn acp_tool_has_correct_metadata() {
        let config = AcpConfig {
            opencode_path: None,
            workdir: None,
            extra_args: vec![],
            allowed_users: vec!["*".to_string()],
        };
        let tool = create_acp_tool_from_config(&config).unwrap();

        assert_eq!(tool.name(), "acp_query");
        assert!(tool.description().contains("OpenCode ACP"));
        assert!(tool.description().contains("code analysis"));
    }

    #[test]
    fn acp_tool_schema_has_required_fields() {
        let config = AcpConfig {
            opencode_path: None,
            workdir: None,
            extra_args: vec![],
            allowed_users: vec!["*".to_string()],
        };
        let tool = create_acp_tool_from_config(&config).unwrap();
        let schema = tool.parameters_schema();

        assert_eq!(schema["type"], "object");
        assert!(schema["properties"]["query"].is_object());
        assert_eq!(schema["required"], json!(["query"]));
    }

    #[tokio::test]
    async fn acp_tool_rejects_empty_query() {
        let config = AcpConfig {
            opencode_path: None,
            workdir: None,
            extra_args: vec![],
            allowed_users: vec!["*".to_string()],
        };
        let tool = create_acp_tool_from_config(&config).unwrap();

        let result = tool.execute(json!({ "query": "" })).await.unwrap();

        assert!(!result.success);
        assert!(result.error.as_ref().unwrap().contains("Missing or empty"));
    }

    #[tokio::test]
    async fn acp_tool_rejects_missing_query() {
        let config = AcpConfig {
            opencode_path: None,
            workdir: None,
            extra_args: vec![],
            allowed_users: vec!["*".to_string()],
        };
        let tool = create_acp_tool_from_config(&config).unwrap();

        let result = tool.execute(json!({})).await.unwrap();

        assert!(!result.success);
        assert!(result.error.as_ref().unwrap().contains("Missing or empty"));
    }

    #[test]
    fn acp_tool_disabled_when_no_allowed_users() {
        let config = AcpConfig {
            opencode_path: None,
            workdir: None,
            extra_args: vec![],
            allowed_users: vec![], // Empty = disabled
        };

        let tool = create_acp_tool_from_config(&config);
        assert!(tool.is_none());
    }
}
