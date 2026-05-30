//! atd-napi-demo — a self-contained adopter cdylib.
//!
//! Demonstrates the real shape an on-device ATD adopter takes: depend on
//! `atd-server-napi` as a *library* (its pure `NapiServer` / `Builder`),
//! register your own tools in a Rust `Registry`, and expose two thin `#[napi]`
//! functions to ArkTS — `initServer()` and `dispatch()`. All ATD capabilities
//! (discovery / schema / run / dry-run / capability gate / tier / typed errors)
//! then ride the single string-in/string-out `dispatch` surface, because they
//! are all just ATD wire `Request` variants.

use std::sync::Arc;

use atd_protocol::{
    SafetyLevel, ToolCapability, ToolDefinition, ToolResources, ToolSafety, ToolTier, ToolTrust,
    ToolVisibility, TrustLevel,
};
use atd_runtime::context::CallContext;
use atd_runtime::registry::CallFuture;
use atd_runtime::{Registry, Tool};
use atd_server_napi::NapiServer;

/// The demo tools. One enum + one `impl Tool` keeps the file small.
enum Kind {
    Echo,
    Add,
    AdminReset,
}

struct DemoTool {
    def: ToolDefinition,
    kind: Kind,
}

/// Build a `ToolDefinition` with demo-friendly defaults; only the fields a demo
/// cares about are parameters.
fn make_def(
    id: &str,
    name: &str,
    description: &str,
    action: &str,
    input_schema: serde_json::Value,
    safety: SafetyLevel,
    dry_run: bool,
    visibility: ToolVisibility,
    required_capabilities: Vec<String>,
    tier: ToolTier,
) -> ToolDefinition {
    ToolDefinition {
        id: id.into(),
        name: name.into(),
        description: description.into(),
        version: "1.0.0".into(),
        capability: ToolCapability {
            domain: id.split(':').next().unwrap_or("demo").into(),
            actions: vec![action.into()],
            tags: vec!["demo".into()],
            intent_examples: vec![],
        },
        input_schema,
        output_schema: serde_json::json!({ "type": "object" }),
        bindings: vec![],
        safety: ToolSafety {
            level: safety,
            dry_run,
            side_effects: vec![],
            data_sensitivity: None,
        },
        resources: ToolResources {
            timeout_ms: 2_000,
            max_concurrent: 4,
            rate_limit_per_min: None,
            estimated_tokens: None,
        },
        trust: ToolTrust {
            publisher: "atd-napi-demo".into(),
            trust_level: TrustLevel::L0Unverified,
            signature: None,
        },
        visibility,
        required_capabilities,
        tier: Some(tier),
        errors: vec![],
    }
}

impl Tool for DemoTool {
    fn definition(&self) -> &ToolDefinition {
        &self.def
    }

    fn call<'a>(&'a self, args: serde_json::Value, _ctx: &'a CallContext) -> CallFuture<'a> {
        Box::pin(async move {
            match self.kind {
                Kind::Echo => {
                    let text = args.get("text").and_then(|v| v.as_str()).unwrap_or("");
                    Ok(serde_json::json!({ "echoed": text }))
                }
                Kind::Add => {
                    let a = args.get("a").and_then(|v| v.as_f64()).unwrap_or(0.0);
                    let b = args.get("b").and_then(|v| v.as_f64()).unwrap_or(0.0);
                    Ok(serde_json::json!({ "sum": a + b }))
                }
                // Never actually reached: the capability gate denies this with
                // ERR_CAPABILITY_DENIED (1001) before the handler runs, because
                // it requires "admin" and the demo grants nothing.
                Kind::AdminReset => Ok(serde_json::json!({ "reset": true })),
            }
        })
    }
}

/// Build a populated [`NapiServer`]: three demo tools, no granted capabilities
/// (so `demo:admin.reset` is denied at the gate).
pub fn build_server() -> NapiServer {
    let mut registry = Registry::new();

    registry.register(Arc::new(DemoTool {
        kind: Kind::Echo,
        def: make_def(
            "demo:echo.say",
            "Echo",
            "Echo back the given text.",
            "say",
            serde_json::json!({
                "type": "object",
                "properties": { "text": { "type": "string" } },
                "required": ["text"]
            }),
            SafetyLevel::Read,
            true, // supports dry-run
            ToolVisibility::Read,
            vec![],
            ToolTier::Hot,
        ),
    }));

    registry.register(Arc::new(DemoTool {
        kind: Kind::Add,
        def: make_def(
            "demo:math.add",
            "Add",
            "Add two numbers and return the sum.",
            "add",
            serde_json::json!({
                "type": "object",
                "properties": { "a": { "type": "number" }, "b": { "type": "number" } },
                "required": ["a", "b"]
            }),
            SafetyLevel::Read,
            false,
            ToolVisibility::Read,
            vec![],
            ToolTier::Hot,
        ),
    }));

    registry.register(Arc::new(DemoTool {
        kind: Kind::AdminReset,
        def: make_def(
            "demo:admin.reset",
            "Admin Reset",
            "Destructive reset — requires the 'admin' capability.",
            "reset",
            serde_json::json!({ "type": "object" }),
            SafetyLevel::Destructive,
            false,
            ToolVisibility::Dangerous,
            vec!["admin".into()],
            ToolTier::Warm,
        ),
    }));

    NapiServer::builder(registry)
        .server_version("atd-napi-demo/0.1.0")
        .build()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn echo_and_gate() {
        let s = build_server();
        let ok = s
            .dispatch_json(r#"{"type":"run_tool","tool_id":"demo:echo.say","args":{"text":"hi"},"dry_run":false}"#)
            .await
            .unwrap();
        assert!(ok.contains("\"echoed\":\"hi\""), "got: {ok}");

        let denied = s
            .dispatch_json(r#"{"type":"run_tool","tool_id":"demo:admin.reset","args":{},"dry_run":false}"#)
            .await
            .unwrap();
        assert!(denied.contains("\"type\":\"error\""), "expected denial, got: {denied}");
    }
}

// ---------------------------------------------------------------------------
// NAPI surface (OHOS only). Two exports: initServer() then dispatch().
// ---------------------------------------------------------------------------
#[cfg(target_env = "ohos")]
mod napi_exports {
    use super::build_server;
    use atd_server_napi::NapiServer;
    use napi_derive_ohos::napi;
    use std::sync::OnceLock;

    static SERVER: OnceLock<NapiServer> = OnceLock::new();

    /// Initialise the process server with the demo registry. Call once at HAP
    /// startup, before `dispatch`. Idempotent (first init wins).
    #[napi(js_name = "initServer")]
    pub fn init_server() -> bool {
        SERVER.set(build_server()).is_ok()
    }

    /// Dispatch one ATD wire Request (JSON string) → Response JSON string.
    /// Async → returns an ArkTS Promise; the UI thread is never blocked.
    #[napi]
    pub async fn dispatch(request_json: String) -> String {
        let server = SERVER.get_or_init(build_server);
        match server.dispatch_json(&request_json).await {
            Ok(json) => json,
            Err(e) => format!(
                r#"{{"type":"error","message":"listener error: {}","code":500,"retryable":false}}"#,
                e.to_string().replace('"', "'")
            ),
        }
    }
}
