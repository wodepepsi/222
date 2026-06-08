import { QuizRecord } from '../model/QuizRecord';
import { BackendSyncService } from '../services/BackendSyncService';
import { RecordService } from '../services/RecordService';
import { AppState } from '../store/AppState';
import { formatLocalDateTime } from '../utils/DateTimeFormatter';
import { safePushUrl, safeShowToast } from '../utils/SafeUiHelpers';
import { isLoggedIn } from '../utils/AuthGuard';

function unansweredCount(record: QuizRecord): number {
  let count = 0;
  record.details.forEach((detail) => {
    if (detail.userAnswer.length === 0) {
      count += 1;
    }
  });
  return count;
}

@Entry
@Component
struct History {
  @State records: QuizRecord[] = [];
  @State localRecords: QuizRecord[] = [];
  @State backendStatusText: string = '正在读取作答记录';
  @State backendAvailable: boolean = false;
  @State nickname: string = AppState.currentUser.nickname;
  @State loggedIn: boolean = false;
  @State confirmingClear: boolean = false;

  aboutToAppear(): void {
    AppState.hydrateFromPersistence();
    this.loggedIn = isLoggedIn();
    this.nickname = AppState.currentUser.nickname;
    if (!this.loggedIn) {
      this.backendStatusText = '请先在首页输入昵称进入系统';
      this.records = [];
      this.localRecords = [];
      this.confirmingClear = false;
      return;
    }
    this.localRecords = RecordService.getRecords();
    this.records = [];
    this.confirmingClear = false;
    this.refreshBackendRecords();
  }

  private clearHistory(): void {
    if (!this.loggedIn) {
      safeShowToast(this.getUIContext(), '请先输入昵称进入系统');
      return;
    }
    RecordService.clearRecords();
    this.localRecords = [];
    this.records = [];
    this.confirmingClear = false;
    safeShowToast(this.getUIContext(), '作答记录已清空');
  }

  private refreshBackendRecords(): void {
    if (!this.loggedIn) {
      safeShowToast(this.getUIContext(), '请先输入昵称进入系统');
      return;
    }
    this.backendStatusText = `正在读取 ${this.nickname} 的作答记录`;
    this.backendAvailable = false;
    BackendSyncService.fetchRecords(AppState.currentUser.id, this.nickname)
      .then((records: QuizRecord[]) => {
        this.records = this.sortRecordsByTime(records);
        this.backendAvailable = true;
        this.backendStatusText = `${this.nickname} 共有 ${records.length} 条训练记录`;
      })
      .catch((err: Object) => {
        this.records = this.localRecords;
        this.backendAvailable = false;
        this.backendStatusText = `训练记录暂不可用，当前显示设备记录：${this.buildErrorText(err)}`;
      });
  }

  private buildErrorText(err: Object): string {
    try {
      return JSON.stringify(err);
    } catch (_) {
      return `${err}`;
    }
  }

  private sortRecordsByTime(records: QuizRecord[]): QuizRecord[] {
    return records.sort((a: QuizRecord, b: QuizRecord) => b.id - a.id);
  }

  @Builder
  private StatusPanel() {
    Column({ space: 10 }) {
      Text(this.backendStatusText)
        .fontSize(13)
        .fontColor(this.backendAvailable ? '#047857' : '#B54708')
        .width('100%')

      Button('重新加载记录')
        .width('100%')
        .height(46)
        .type(ButtonType.Normal)
        .backgroundColor('#D1FAE5')
        .fontColor('#047857')
        .borderRadius(16)
        .onClick(() => {
          this.refreshBackendRecords();
          safeShowToast(this.getUIContext(), '正在重新加载记录');
        })
    }
    .padding(16)
    .borderRadius(22)
    .backgroundColor('#FFFFFF')
    .width('100%')
  }

  @Builder
  private HistoryCard(item: QuizRecord, sourceLabel: string) {
    Column({ space: 10 }) {
      Row({ space: 12 }) {
        Column({ space: 4 }) {
          Row({ space: 8 }) {
            Text(item.nickname)
              .fontSize(17)
              .fontWeight(FontWeight.Medium)
              .fontColor('#0F172A')

            Text(sourceLabel)
              .fontSize(11)
              .fontColor(this.backendAvailable ? '#047857' : '#1D4ED8')
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(999)
              .backgroundColor(this.backendAvailable ? '#D1FAE5' : '#DBEAFE')
          }
            .width('100%')

          Text(formatLocalDateTime(item.submittedAt))
            .fontSize(12)
            .fontColor('#64748B')
            .width('100%')
        }
        .layoutWeight(1)

        Text(`${item.score} 分`)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#0F172A')
      }
      .width('100%')

      Text(`答对 ${item.correctCount}/${item.totalCount}`)
        .fontSize(13)
        .fontColor('#475569')
        .width('100%')

      if (unansweredCount(item) > 0) {
        Text(`未作答 ${unansweredCount(item)} 题`)
          .fontSize(13)
          .fontColor('#B54708')
          .width('100%')
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(20)
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Column({ space: 10 }) {
          Text('作答记录')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0F172A')
            .width('100%')

          Text(`这里展示当前用户“${this.nickname}”的作答记录，便于回顾个人训练成绩。`)
            .fontSize(14)
            .fontColor('#475569')
            .width('100%')
        }
        .padding(20)
        .borderRadius(28)
        .linearGradient({
          angle: 135,
          colors: [['#EDE9FE', 0], ['#E0F2FE', 0.58], ['#F8FAFC', 1]]
        })
        .width('100%')

        if (!this.loggedIn) {
          Column({ space: 12 }) {
            Text('请先登录')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')

            Text('返回首页输入昵称后，即可查看个人作答记录。')
              .fontSize(14)
              .fontColor('#64748B')
              .width('100%')

            Button('返回首页')
              .width('100%')
              .height(48)
              .backgroundColor('#0F172A')
              .fontColor('#FFFFFF')
              .borderRadius(16)
              .onClick(() => {
                safePushUrl(this.getUIContext(), 'pages/Index');
              })
          }
          .padding(20)
          .borderRadius(24)
          .backgroundColor('#FFFFFF')
          .width('100%')
        } else {
        this.StatusPanel()

        if (this.records.length === 0) {
          Column({ space: 12 }) {
            Text(this.backendAvailable ? '当前暂无作答记录' : '训练记录暂不可用')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')

            Text(this.backendAvailable ? '完成一次答题提交后，即可在这里查看历史成绩。' : '请稍后重试；若当前设备已有记录，会在这里临时展示。')
              .fontSize(14)
              .fontColor('#64748B')
              .width('100%')
          }
          .padding(20)
          .borderRadius(24)
          .backgroundColor('#FFFFFF')
          .width('100%')
        } else {
          Column({ space: 12 }) {
            ForEach(this.records, (item: QuizRecord) => {
              this.HistoryCard(item, this.backendAvailable ? '记录' : '设备')
            })
          }
          .width('100%')
        }

        if (!this.backendAvailable && this.localRecords.length > 0) {
          Button('清空设备记录')
            .type(ButtonType.Normal)
            .width('100%')
            .height(48)
            .backgroundColor('#FFF1F2')
            .fontColor('#B42318')
            .borderRadius(16)
            .onClick(() => {
              this.confirmingClear = !this.confirmingClear;
            })
        }

        if (this.confirmingClear) {
          Column({ space: 8 }) {
            Text('确认清空当前设备中的记录？在线训练记录不会被删除。')
              .fontSize(13)
              .fontColor('#B42318')
              .width('100%')

            Row({ space: 12 }) {
              Button('确认清空')
                .layoutWeight(1)
                .height(44)
                .backgroundColor('#B42318')
                .fontColor('#FFFFFF')
                .borderRadius(14)
                .onClick(() => {
                  this.clearHistory();
                })

              Button('取消')
                .type(ButtonType.Normal)
                .layoutWeight(1)
                .height(44)
                .backgroundColor('#FFFFFF')
                .fontColor('#0F172A')
                .borderRadius(14)
                .onClick(() => {
                  this.confirmingClear = false;
                })
            }
            .width('100%')
          }
          .padding(12)
          .borderRadius(18)
          .backgroundColor('#FFF7ED')
          .width('100%')
        }

        Button('查看成绩排行榜')
          .width('100%')
          .height(50)
          .backgroundColor('#0F172A')
          .fontColor('#FFFFFF')
          .borderRadius(16)
          .onClick(() => {
            safePushUrl(this.getUIContext(), 'pages/Ranking');
          })

        Button('返回首页')
          .width('100%')
          .height(50)
          .backgroundColor('#2563EB')
          .fontColor('#FFFFFF')
          .borderRadius(16)
          .onClick(() => {
            safePushUrl(this.getUIContext(), 'pages/Index');
          })
        }
      }
      .padding(20)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#EEF4FF')
  }
}

export default History;
