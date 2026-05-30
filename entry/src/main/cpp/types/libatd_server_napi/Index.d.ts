// Type declarations for libatd_server_napi.so — the ATD on-device NAPI listener.
//
// Cross-compiled from the `atd-server-napi` crate (atd-mvp) to
// aarch64-unknown-linux-ohos and bundled in entry/libs/<abi>/. String-in /
// string-out: one ATD wire Request JSON in, one Response JSON out. Dispatch
// runs through the unmodified atd-runtime pipeline (capability gate / tier /
// audit / middleware) in-process — the HAP is an ATD server.

/** Dispatch one ATD wire Request (JSON string) and resolve to the Response
 *  JSON string. `async fn` on the Rust side → returns a Promise; the ArkTS UI
 *  thread is never blocked. */
export const dispatch: (requestJson: string) => Promise<string>;
