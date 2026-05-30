// Type declarations for libatd_napi_demo.so — the demo adopter cdylib.
//
// Built from native/ (Rust): depends on atd-server-napi as a library, registers
// three demo tools (demo:echo.say, demo:math.add, demo:admin.reset) in an ATD
// Registry, and exposes two NAPI functions. String-in / string-out: ATD wire
// Request JSON in, Response JSON out.

/** Initialise the in-process ATD server with the demo registry. Call once at
 *  app startup, before `dispatch`. Returns false if already initialised. */
export const initServer: () => boolean;

/** Dispatch one ATD wire Request (JSON string); resolves to the Response JSON
 *  string. async → Promise; the ArkTS UI thread is never blocked. */
export const dispatch: (requestJson: string) => Promise<string>;
