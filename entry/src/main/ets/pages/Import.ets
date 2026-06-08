import { BackendSyncService } from '../services/BackendSyncService';
import { safeBack, safePushUrl, safeShowToast } from '../utils/SafeUiHelpers';

interface ErrorLike {
  code?: number | string;
  message?: string;
}

@Entry
@Component
struct Import {
  @State backendBaseUrl: string = BackendSyncService.getDefaultBackendBaseUrl();
  @State backendStatusText: string = '尚未检测';
  @State checkingBackend: boolean = false;

  aboutToAppear(): void {
    this.refreshLocalState();
  }

  onBackPress(): boolean {
    safeBack(this.getUIContext());
    return true;
  }

  private refreshLocalState(): void {
    this.backendBaseUrl = BackendSyncService.loadBackendBaseUrl();
  }

  private buildErrorText(err: Object): string {
    const error = err as ErrorLike;
    const details: string[] = [];
    if (error.code !== undefined) {
      details.push(`code=${error.code}`);
    }
    if (error.message !== undefined && error.message.length > 0) {
      details.push(error.message);
    }
    if (details.length === 0) {
      details.push(String(err));
    }
    return details.join(' | ');
  }

  private checkBackendHealth(): void {
    this.backendBaseUrl = BackendSyncService.saveBackendBaseUrl(this.backendBaseUrl);
    this.checkingBackend = true;
    this.backendStatusText = '正在检测';
    BackendSyncService.checkHealth(this.backendBaseUrl)
      .then(() => {
        this.checkingBackend = false;
        this.backendBaseUrl = BackendSyncService.loadBackendBaseUrl();
        this.backendStatusText = '连接正常，地址已保存';
        safeShowToast(this.getUIContext(), '连接正常，地址已保存');
      })
      .catch((err: Object) => {
        this.checkingBackend = false;
        this.backendStatusText = `检测失败：${this.buildErrorText(err)}`;
      });
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Column({ space: 10 }) {
          Text('演示配置')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0F172A')
            .width('100%')

          Text('用于演示时方便配置电脑端 IP 和端口。')
            .fontSize(14)
            .fontColor('#475569')
            .width('100%')
        }
        .padding(20)
        .borderRadius(28)
        .linearGradient({
          angle: 135,
          colors: [['#E0F2FE', 0], ['#DBEAFE', 0.55], ['#F8FAFC', 1]]
        })
        .width('100%')

        Column({ space: 12 }) {
          Text('IP 和端口')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0F172A')
            .width('100%')

          TextInput({ placeholder: '例如：http://192.168.10.93:4080', text: this.backendBaseUrl })
            .height(52)
            .backgroundColor('#F8FAFC')
            .borderRadius(16)
            .onChange((value: string) => {
              this.backendBaseUrl = value;
            })

          Text('填写电脑端训练服务地址。手机热点或局域网演示时，请填写电脑当前 IPv4 地址和端口。')
            .fontSize(12)
            .fontColor('#64748B')
            .width('100%')

          Column({ space: 8 }) {
            Text(this.backendStatusText)
              .fontSize(13)
              .fontColor(this.backendStatusText.includes('失败') ? '#B42318' : '#134E4A')
              .width('100%')
          }
          .padding(12)
          .borderRadius(16)
          .backgroundColor('#ECFDF5')
          .width('100%')

          Button(this.checkingBackend ? '正在检测' : '保存并检测服务')
            .width('100%')
            .height(48)
            .type(ButtonType.Normal)
            .backgroundColor('#E0F2FE')
            .fontColor('#0369A1')
            .borderRadius(16)
            .enabled(!this.checkingBackend)
            .onClick(() => {
              this.checkBackendHealth();
            })
        }
        .padding(18)
        .borderRadius(24)
        .backgroundColor('#FFFFFF')
        .width('100%')

        Button('返回首页')
          .width('100%')
          .height(50)
          .backgroundColor('#0F172A')
          .fontColor('#FFFFFF')
          .borderRadius(16)
          .onClick(() => {
            safePushUrl(this.getUIContext(), 'pages/Index');
          })
      }
      .padding(20)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#EEF4FF')
  }
}

export default Import;
