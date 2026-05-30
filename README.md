# atd-napi-verify — ATD on-device NAPI listener demo (HarmonyOS)

A minimal HarmonyOS HAP that hosts an **ATD server inside the app** via
[`atd-server-napi`](https://github.com/downsea/atd) — the third ATD listener
(sibling of `atd-server` / Unix-socket and `atd-server-http` / HTTP+MCP).

It proves the on-device story end-to-end: the cross-compiled Rust cdylib loads
inside a HAP, and an ArkTS button drives one ATD wire round-trip through the
**unmodified** `atd-runtime` dispatch pipeline (capability gate / tier / audit /
middleware all stay in Rust — "a listener, not a new runtime").

```
ArkTS (pages/Index.ets)
   └─ import { dispatch } from 'libatd_server_napi.so'
        └─ await dispatch('{"type":"ping"}')           // NAPI, async → Promise
             └─ atd_runtime::dispatch_request(...)      // in-process, unmodified
                  └─ '{"type":"pong"}'                  // back to ArkTS
```

## What it shows

![ATD round-trip on a HUAWEI Mate X5 (HarmonyOS 6.1)](docs/screenshot-roundtrip.png)

Tapping **Run ATD round-trip** issues three wire requests against the
in-process listener (which hosts an empty registry by default) and shows the
responses:

| Request | Response |
|---|---|
| `{"type":"ping"}` | `{"type":"pong"}` |
| `{"type":"hello","client_id":"napi-demo","requested_capabilities":[]}` | `{"type":"hello_ack",...}` |
| `{"type":"tool_list"}` | `{"type":"tool_list","tools":[]}` |

Results are also logged to hilog under tag `ATD_NAPI_DEMO` (and `ALL_OK` on
success), so the round-trip can be verified headless via `oh log dump`.

## Layout

| Path | Role |
|---|---|
| `entry/libs/arm64-v8a/libatd_server_napi.so` | the prebuilt ATD listener cdylib |
| `entry/src/main/cpp/types/libatd_server_napi/Index.d.ts` | NAPI type declaration (`dispatch`) |
| `entry/src/main/ets/pages/Index.ets` | the one-button demo page |

## Rebuilding the .so

Cross-compile `atd-server-napi` (from the `atd` repo) to OpenHarmony and copy
the artifact in:

```bash
# in the atd checkout (needs the OHOS NDK clang wrapper on PATH)
cargo build -p atd-server-napi --release --target aarch64-unknown-linux-ohos
cp target/aarch64-unknown-linux-ohos/release/libatd_server_napi.so \
   <this-repo>/entry/libs/arm64-v8a/
```

The `napi` shim is gated on `target_env = "ohos"`, so this is the only build
that compiles it; a host `cargo build` never does.

## Build / run

```bash
oh pkg deps-install
oh +deploy            # build → sign → install → launch
oh log dump | grep ATD_NAPI_DEMO
```

> The bundle currently reuses the `dev.qiaonan.ohpilot` provisioning profile for
> on-device testing. Give it its own bundleName + profile before any public
> AppGallery release.

## License

Apache-2.0, matching the ATD project.
