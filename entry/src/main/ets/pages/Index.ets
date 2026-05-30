import { dispatch } from 'libatd_server_napi.so';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG: string = 'ATD_NAPI_DEMO';
const DOMAIN: number = 0x0;

/**
 * Minimal demo: drive the in-process ATD listener (atd-server-napi) over NAPI.
 * One ATD wire Request JSON string in, one Response JSON string out — the
 * dispatch goes through the unmodified atd-runtime pipeline inside the HAP.
 * The default process server hosts an empty registry, so ping / hello /
 * tool_list are enough to prove load + async Promise round-trip (no ANR).
 */
@Entry
@Component
struct Index {
  @State output: string = '(tap the button to call the in-process ATD listener)';
  @State running: boolean = false;

  async runOne(label: string, request: string): Promise<string> {
    const resp: string = await dispatch(request);
    hilog.info(DOMAIN, TAG, '%{public}s | req=%{public}s | resp=%{public}s', label, request, resp);
    return `# ${label}\n  -> ${request}\n  <- ${resp}`;
  }

  async runAll(): Promise<void> {
    this.running = true;
    this.output = 'running...';
    try {
      const lines: string[] = [];
      lines.push(await this.runOne('ping', '{"type":"ping"}'));
      lines.push(await this.runOne('hello', '{"type":"hello","client_id":"napi-demo","requested_capabilities":[]}'));
      lines.push(await this.runOne('tool_list', '{"type":"tool_list"}'));
      this.output = lines.join('\n\n');
      hilog.info(DOMAIN, TAG, 'ALL_OK');
    } catch (e) {
      const msg: string = e instanceof Error ? e.message : JSON.stringify(e);
      hilog.error(DOMAIN, TAG, 'dispatch failed: %{public}s', msg);
      this.output = 'ERROR: ' + msg;
    } finally {
      this.running = false;
    }
  }

  build() {
    Column({ space: 16 }) {
      Text('ATD on-device NAPI listener')
        .fontSize(20)
        .fontWeight(FontWeight.Bold);
      Text('atd-server-napi → dispatch_request (in-process, unmodified runtime)')
        .fontSize(12)
        .fontColor('#888888');
      Button(this.running ? 'running…' : 'Run ATD round-trip')
        .enabled(!this.running)
        .width('80%')
        .onClick(() => {
          this.runAll();
        });
      Scroll() {
        Text(this.output)
          .fontSize(13)
          .fontFamily('HarmonyHeiTi')
          .textAlign(TextAlign.Start)
          .width('100%');
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.TopStart);
    }
    .padding(20)
    .width('100%')
    .height('100%');
  }
}
