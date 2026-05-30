# ATD Demo — on-device ATD server in a HarmonyOS HAP

A HarmonyOS app that **hosts an ATD server in-process** via
[`atd-server-napi`](https://github.com/downsea/atd) (the on-device NAPI
listener — sibling of the Unix-socket and HTTP+MCP listeners). It shows the
full ATD surface — discovery, schema, run, dry-run, and the capability gate —
driven from ArkTS over a single NAPI call into the **unmodified** `atd-runtime`
dispatch pipeline ("a listener, not a new runtime").

![ATD capability showcase on a HUAWEI Mate X5 (HarmonyOS 6.1)](docs/showcase.png)

## What it demonstrates

Tapping **Run capability showcase** issues five ATD wire requests against the
in-process server and renders each result (green = ok, red = denied):

| Capability | Request | Result |
|---|---|---|
| **Discovery** | `tool_list` | the 3 registered demo tools |
| **Schema** | `tool_schema demo:echo.say` | full `ToolDefinition` (tier, safety, caps) |
| **Execute** | `run_tool demo:math.add {a:2,b:40}` | `{"sum":42,"success":true}` |
| **Dry-run** | `run_tool demo:echo.say {…} dry_run:true` | short-circuit preview, tool not run |
| **Capability gate** | `run_tool demo:admin.reset` | **DENIED** — `ERR_CAPABILITY_DENIED (1001)` (requires `admin`, not granted) |

Every request is one `dispatch(jsonString) → Promise<jsonString>` call — the
capability gate / tier / dry-run all live in the Rust runtime, not in ArkTS.

## How it's built

```
native/                     Rust cdylib (the adopter)
  └─ depends on atd-server-napi AS A LIBRARY (NapiServer / Builder)
     registers 3 tools in an ATD Registry; exposes initServer() + dispatch()
        ↓ cargo build --target aarch64-unknown-linux-ohos
entry/libs/arm64-v8a/libatd_napi_demo.so      ← bundled prebuilt
entry/src/main/cpp/types/libatd_napi_demo/    ← NAPI type declaration
entry/src/main/ets/pages/Index.ets            ← the showcase UI
```

The adopter pattern: depend on `atd-server-napi` as a library and define your
own thin `#[napi]` export (the crate's built-in shim is opt-in behind its
`napi-shim` feature, for the zero-tools standalone case only).

## Build & run

```bash
# 1. Cross-compile the native module (needs the OHOS NDK clang wrapper on PATH)
cd native
cargo build --release --target aarch64-unknown-linux-ohos
cp target/aarch64-unknown-linux-ohos/release/libatd_napi_demo.so ../entry/libs/arm64-v8a/
cd ..

# 2. Provision this app's own debug cert + profile (one-time; needs a login)
oh huawei login
oh huawei provision --package dev.qiaonan.atddemo

# 3. Build → sign → install → launch
oh pkg deps-install
oh +deploy --package dev.qiaonan.atddemo --launch
```

Results also log to hilog (tag `ATD_NAPI_DEMO`) for headless checks:
`oh log dump | grep ATD_NAPI_DEMO`.

## License

Apache-2.0, matching the ATD project.
