import { initServer, dispatch } from 'libatd_napi_demo.so';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG: string = 'ATD_NAPI_DEMO';
const DOMAIN: number = 0x0;

/** One capability to showcase: a label + the ATD wire request that exercises it. */
class Step {
  cap: string;
  req: string;
  constructor(cap: string, req: string) {
    this.cap = cap;
    this.req = req;
  }
}

/** A rendered result row. */
class ResultRow {
  cap: string;
  req: string;
  resp: string;
  ok: boolean;
  constructor(cap: string, req: string, resp: string, ok: boolean) {
    this.cap = cap;
    this.req = req;
    this.resp = resp;
    this.ok = ok;
  }
}

const PLAN: Step[] = [
  new Step('Discovery', '{"type":"tool_list"}'),
  new Step('Schema', '{"type":"tool_schema","tool_id":"demo:echo.say"}'),
  new Step('Execute', '{"type":"run_tool","tool_id":"demo:math.add","args":{"a":2,"b":40},"dry_run":false}'),
  new Step('Dry-run', '{"type":"run_tool","tool_id":"demo:echo.say","args":{"text":"hi"},"dry_run":true}'),
  new Step('Capability gate', '{"type":"run_tool","tool_id":"demo:admin.reset","args":{},"dry_run":false}'),
];

@Entry
@Component
struct Index {
  @State rows: ResultRow[] = [];
  @State running: boolean = false;
  @State ready: boolean = false;

  aboutToAppear(): void {
    // Populate the in-process ATD server with the demo registry, once.
    this.ready = initServer();
    hilog.info(DOMAIN, TAG, 'initServer -> %{public}s', this.ready ? 'true' : 'false');
  }

  // A response is "ok" unless it is an error envelope or a failed tool_result.
  private isOk(resp: string): boolean {
    return !resp.includes('"type":"error"') && !resp.includes('"success":false');
  }

  async runAll(): Promise<void> {
    this.running = true;
    this.rows = [];
    const out: ResultRow[] = [];
    for (const step of PLAN) {
      const resp: string = await dispatch(step.req);
      const ok: boolean = this.isOk(resp);
      hilog.info(DOMAIN, TAG, '%{public}s | %{public}s', step.cap, resp);
      out.push(new ResultRow(step.cap, step.req, resp, ok));
      this.rows = out.slice(0, out.length);
    }
    hilog.info(DOMAIN, TAG, 'ALL_DONE');
    this.running = false;
  }

  @Builder
  card(row: ResultRow) {
    Column({ space: 6 }) {
      Row() {
        Text(row.cap)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1f2933');
        Blank();
        Text(row.ok ? 'OK' : 'DENIED')
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .backgroundColor(row.ok ? '#2e7d32' : '#c62828')
          .borderRadius(4)
          .padding({ left: 8, right: 8, top: 2, bottom: 2 });
      }
      .width('100%');

      Text(row.req)
        .fontSize(11)
        .fontFamily('HarmonyHeiTi')
        .fontColor('#8896a6')
        .width('100%');
      Text(row.resp)
        .fontSize(12)
        .fontFamily('HarmonyHeiTi')
        .fontColor(row.ok ? '#2b3a4a' : '#c62828')
        .width('100%');
    }
    .alignItems(HorizontalAlign.Start)
    .padding(12)
    .width('100%')
    .backgroundColor('#ffffff')
    .borderRadius(10)
    .border({ width: 1, color: '#e3e8ef' });
  }

  build() {
    Column({ space: 14 }) {
      Text('ATD on-device')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1f2933');
      Text('A HarmonyOS HAP hosting an ATD server in-process via atd-server-napi — discovery · schema · run · dry-run · capability gate, all over one NAPI call into the unmodified atd-runtime.')
        .fontSize(12)
        .fontColor('#8896a6')
        .width('100%');

      Button(this.running ? 'running…' : 'Run capability showcase')
        .enabled(this.ready && !this.running)
        .width('90%')
        .height(44)
        .onClick(() => {
          this.runAll();
        });

      Scroll() {
        Column({ space: 10 }) {
          ForEach(this.rows, (row: ResultRow) => {
            this.card(row);
          });
        }
        .width('100%');
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.TopStart);
    }
    .padding(18)
    .width('100%')
    .height('100%')
    .backgroundColor('#f5f7fa');
  }
}
