import {
  BackendAnalysisMetric,
  BackendSyncService,
  BackendUser,
  BackendUserAnalysis,
  BackendUserAnalysisOverview,
  BackendWeakKnowledgePoint
} from '../services/BackendSyncService';
import { QuizRecord } from '../model/QuizRecord';
import { RecordService } from '../services/RecordService';
import { AppState } from '../store/AppState';
import { isLoggedIn } from '../utils/AuthGuard';
import { formatLocalDateTime } from '../utils/DateTimeFormatter';
import { safePushUrl, safeShowToast } from '../utils/SafeUiHelpers';

@Entry
@Component
struct Analysis {
  @State loggedIn: boolean = false;
  @State nickname: string = '';
  @State statusText: string = '正在读取个人学习分析';
  @State backendAvailable: boolean = false;
  @State overview: BackendUserAnalysisOverview = {
    recordCount: 0,
    bestScore: 0,
    averageScore: 0,
    totalCount: 0,
    correctCount: 0,
    accuracy: 0,
    latestScore: 0,
    latestSubmittedAt: ''
  };
  @State categoryRows: BackendAnalysisMetric[] = [];
  @State difficultyRows: BackendAnalysisMetric[] = [];
  @State weakKnowledgePoints: BackendWeakKnowledgePoint[] = [];
  @State localRecordCount: number = 0;
  @State hasLocalRecordsToSync: boolean = false;
  @State syncingLocalRecords: boolean = false;
  @State displayLatestScore: number = 0;
  @State displayBestScore: number = 0;
  @State displayAverageScore: number = 0;
  @State displayRecordCount: number = 0;
  @State displayTotalCount: number = 0;
  @State displayCorrectCount: number = 0;
  @State displayAccuracy: number = 0;
  @State displayLatestSubmittedAt: string = '';

  aboutToAppear(): void {
    AppState.hydrateFromPersistence();
    this.loggedIn = isLoggedIn();
    this.nickname = AppState.currentUser.nickname;
    if (!this.loggedIn) {
      this.statusText = '请先在首页输入昵称进入系统';
      return;
    }
    this.refreshLocalRecordState();
    this.refreshAnalysis();
  }

  private buildErrorText(err: Object): string {
    try {
      return JSON.stringify(err);
    } catch (_) {
      return `${err}`;
    }
  }

  private refreshAnalysis(): void {
    if (!this.loggedIn) {
      safeShowToast(this.getUIContext(), '请先输入昵称进入系统');
      return;
    }
    this.statusText = `正在读取 ${this.nickname} 的学习分析`;
    this.backendAvailable = false;
    BackendSyncService.saveUser(this.nickname, 'App 昵称用户')
      .then((user: BackendUser) => {
        AppState.setCurrentUser(user.id, user.nickname, user.loginProvider);
        this.nickname = user.nickname;
        return BackendSyncService.fetchUserAnalysis(user.id);
      })
      .then((analysis: BackendUserAnalysis) => {
        const overview = this.normalizedOverview(analysis);
        this.overview = overview;
        this.applyOverview(overview);
        this.categoryRows = analysis.categoryRows;
        this.difficultyRows = analysis.difficultyRows;
        this.weakKnowledgePoints = analysis.weakKnowledgePoints;
        this.backendAvailable = true;
        this.refreshLocalRecordState();
        this.refreshScoreCardsFromRecords();
        if (overview.recordCount === 0 && this.localRecordCount > 0) {
          this.statusText = `当前账号暂无在线训练记录，当前设备有 ${this.localRecordCount} 条历史记录，可合并后再分析`;
        } else {
          this.statusText = `累计 ${overview.recordCount} 次训练`;
        }
      })
      .catch((err: Object) => {
        this.backendAvailable = false;
        this.statusText = `学习分析暂不可用：${this.buildErrorText(err)}`;
      });
  }

  private normalizedNumber(value: number | undefined, fallback: number): number {
    if (value === undefined) {
      return fallback;
    }
    return value;
  }

  private normalizedString(value: string | undefined, fallback: string): string {
    if (value === undefined) {
      return fallback;
    }
    return value;
  }

  private normalizedOverview(analysis: BackendUserAnalysis): BackendUserAnalysisOverview {
    return {
      recordCount: this.normalizedNumber(analysis.recordCount, analysis.overview.recordCount),
      bestScore: this.normalizedNumber(analysis.bestScore, analysis.overview.bestScore),
      averageScore: this.normalizedNumber(analysis.averageScore, analysis.overview.averageScore),
      totalCount: this.normalizedNumber(analysis.totalCount, analysis.overview.totalCount),
      correctCount: this.normalizedNumber(analysis.correctCount, analysis.overview.correctCount),
      accuracy: this.normalizedNumber(analysis.accuracy, analysis.overview.accuracy),
      latestScore: this.normalizedNumber(analysis.latestScore, analysis.overview.latestScore),
      latestSubmittedAt: this.normalizedString(analysis.latestSubmittedAt, analysis.overview.latestSubmittedAt)
    };
  }

  private applyOverview(overview: BackendUserAnalysisOverview): void {
    this.displayLatestScore = this.scoreFromCounts(overview.correctCount, overview.totalCount, overview.latestScore);
    this.displayBestScore = overview.bestScore;
    this.displayAverageScore = overview.averageScore;
    this.displayRecordCount = overview.recordCount;
    this.displayTotalCount = overview.totalCount;
    this.displayCorrectCount = overview.correctCount;
    this.displayAccuracy = overview.accuracy;
    this.displayLatestSubmittedAt = overview.latestSubmittedAt;
  }

  private scoreFromCounts(correctCount: number, totalCount: number, fallback: number): number {
    if (totalCount <= 0) {
      return fallback;
    }
    return Math.round((correctCount / totalCount) * 100);
  }

  private refreshScoreCardsFromRecords(): void {
    BackendSyncService.fetchRecords(AppState.currentUser.id, AppState.currentUser.nickname)
      .then((records: QuizRecord[]) => {
        if (records.length === 0) {
          return;
        }
        let bestScore = this.scoreFromCounts(records[0].correctCount, records[0].totalCount, records[0].score);
        let totalScore = 0;
        records.forEach((record: QuizRecord) => {
          const score = this.scoreFromCounts(record.correctCount, record.totalCount, record.score);
          totalScore += score;
          if (score > bestScore) {
            bestScore = score;
          }
        });
        this.displayLatestScore = this.scoreFromCounts(records[0].correctCount, records[0].totalCount, records[0].score);
        this.displayBestScore = bestScore;
        this.displayAverageScore = Math.round(totalScore / records.length);
        this.displayRecordCount = records.length;
        this.displayTotalCount = 0;
        this.displayCorrectCount = 0;
        records.forEach((record: QuizRecord) => {
          this.displayTotalCount += record.totalCount;
          this.displayCorrectCount += record.correctCount;
        });
        this.displayAccuracy = this.scoreFromCounts(this.displayCorrectCount, this.displayTotalCount, this.displayAccuracy);
        this.displayLatestSubmittedAt = records[0].submittedAt;
        this.statusText = `累计 ${records.length} 次训练，最近 ${this.displayLatestScore} 分，最高 ${this.displayBestScore} 分`;
      })
      .catch((_err: Object) => {
        // 分析接口已可用时，记录接口兜底失败不影响页面主分析。
      });
  }

  private isCurrentUserRecord(record: QuizRecord): boolean {
    if (record.userId !== undefined && record.userId > 0 && record.userId === AppState.currentUser.id) {
      return true;
    }
    return record.nickname === AppState.currentUser.nickname;
  }

  private currentUserLocalRecords(): QuizRecord[] {
    const records = RecordService.getRecords();
    const result: QuizRecord[] = [];
    records.forEach((record: QuizRecord) => {
      if (this.isCurrentUserRecord(record)) {
        result.push(record);
      }
    });
    return result;
  }

  private refreshLocalRecordState(): void {
    const records = this.currentUserLocalRecords();
    this.localRecordCount = records.length;
    this.hasLocalRecordsToSync = this.displayRecordCount === 0 && records.length > 0;
  }

  private async syncLocalRecordsToBackend(): Promise<void> {
    if (this.syncingLocalRecords) {
      return;
    }
    const records = this.currentUserLocalRecords();
    if (records.length === 0) {
      safeShowToast(this.getUIContext(), '当前账号没有可合并的历史记录');
      return;
    }

    this.syncingLocalRecords = true;
    this.statusText = `正在合并 ${records.length} 条历史记录`;
    try {
      for (let i = 0; i < records.length; i += 1) {
        const source = records[i];
        const record: QuizRecord = {
          id: source.id,
          userId: AppState.currentUser.id,
          nickname: AppState.currentUser.nickname,
          totalCount: source.totalCount,
          correctCount: source.correctCount,
          score: source.score,
          submittedAt: source.submittedAt,
          details: source.details
        };
        await BackendSyncService.submitRecord(record);
      }
      safeShowToast(this.getUIContext(), '历史记录已合并');
      this.syncingLocalRecords = false;
      this.refreshAnalysis();
    } catch (err) {
      this.syncingLocalRecords = false;
      this.statusText = `历史记录合并失败：${this.buildErrorText(err as Object)}`;
    }
  }

  private latestTimeText(): string {
    if (this.displayLatestSubmittedAt.length === 0) {
      return '暂无提交记录';
    }
    return formatLocalDateTime(this.displayLatestSubmittedAt);
  }

  @Builder
  private StatCard(label: string, value: number, suffix: string, hint: string, bgColor: string, fontColor: string) {
    Column({ space: 6 }) {
      Text(label)
        .fontSize(12)
        .fontColor('#64748B')
        .width('100%')

      Text(`${value}${suffix}`)
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(fontColor)
        .width('100%')

      Text(hint)
        .fontSize(12)
        .fontColor('#94A3B8')
        .width('100%')
    }
    .layoutWeight(1)
    .padding(16)
    .borderRadius(22)
    .backgroundColor(bgColor)
  }

  @Builder
  private MetricRows(title: string, rows: BackendAnalysisMetric[], emptyText: string) {
    Column({ space: 12 }) {
      Text(title)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#0F172A')
        .width('100%')

      if (rows.length === 0) {
        Text(emptyText)
          .fontSize(13)
          .fontColor('#64748B')
          .width('100%')
      } else {
        ForEach(rows, (row: BackendAnalysisMetric) => {
          Column({ space: 8 }) {
            Row() {
              Text(row.name)
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor('#0F172A')
                .layoutWeight(1)

              Text(`${row.accuracy}%`)
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor(row.accuracy >= 70 ? '#166534' : '#B42318')
            }
            .width('100%')

            Text(`答对 ${row.correctCount}/${row.totalCount}`)
              .fontSize(12)
              .fontColor('#64748B')
              .width('100%')
          }
          .padding(12)
          .borderRadius(16)
          .backgroundColor('#F8FAFC')
          .width('100%')
        }, (row: BackendAnalysisMetric) => row.name)
      }
    }
    .padding(18)
    .borderRadius(24)
    .backgroundColor('#FFFFFF')
    .width('100%')
  }

  @Builder
  private WeakPointRows() {
    Column({ space: 12 }) {
      Text('薄弱知识点')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#0F172A')
        .width('100%')

      if (this.weakKnowledgePoints.length === 0) {
        Text(this.displayRecordCount === 0 ? '暂无训练记录，完成试卷后会生成薄弱知识点。' : '当前暂无高频错题知识点。')
          .fontSize(13)
          .fontColor('#15803D')
          .width('100%')
      } else {
        ForEach(this.weakKnowledgePoints, (item: BackendWeakKnowledgePoint) => {
          Row() {
            Text(item.name)
              .fontSize(14)
              .fontColor('#0F172A')
              .layoutWeight(1)

            Text(`错 ${item.wrongCount} 次`)
              .fontSize(13)
              .fontColor('#B42318')
          }
          .width('100%')
          .padding(12)
          .borderRadius(16)
          .backgroundColor('#FFF1F2')
        }, (item: BackendWeakKnowledgePoint) => item.name)
      }
    }
    .padding(18)
    .borderRadius(24)
    .backgroundColor('#FFFFFF')
    .width('100%')
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Column({ space: 10 }) {
          Text('学习分析')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0F172A')
            .width('100%')

          Text('汇总个人成绩、408 科目正确率、难度表现和薄弱知识点，用于训练后的复盘。')
            .fontSize(14)
            .fontColor('#475569')
            .width('100%')
        }
        .padding(20)
        .borderRadius(28)
        .linearGradient({
          angle: 135,
          colors: [['#DCFCE7', 0], ['#DBEAFE', 0.58], ['#F8FAFC', 1]]
        })
        .width('100%')

        if (!this.loggedIn) {
          Column({ space: 12 }) {
            Text('请先登录')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')

            Text('返回首页输入昵称后，即可查看个人成绩分析。')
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
          Column({ space: 10 }) {
            Text(this.statusText)
              .fontSize(13)
              .fontColor(this.backendAvailable ? '#047857' : '#B54708')
              .width('100%')

            Button('重新加载分析')
              .width('100%')
              .height(46)
              .type(ButtonType.Normal)
              .backgroundColor('#D1FAE5')
              .fontColor('#047857')
              .borderRadius(16)
              .onClick(() => {
                this.refreshAnalysis();
              })

            if (this.hasLocalRecordsToSync) {
              Button(this.syncingLocalRecords ? '正在合并历史记录' : '合并当前设备记录')
                .width('100%')
                .height(46)
                .type(ButtonType.Normal)
                .backgroundColor('#DBEAFE')
                .fontColor('#1D4ED8')
                .borderRadius(16)
                .enabled(!this.syncingLocalRecords)
                .onClick(() => {
                  void this.syncLocalRecordsToBackend();
                })
            }
          }
          .padding(16)
          .borderRadius(22)
          .backgroundColor('#FFFFFF')
          .width('100%')

          Row({ space: 12 }) {
            Column({ space: 6 }) {
              Text('最近成绩')
                .fontSize(12)
                .fontColor('#64748B')
                .width('100%')
              Text(`${this.displayLatestScore} 分`)
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor('#1D4ED8')
                .width('100%')
              Text(this.latestTimeText())
                .fontSize(12)
                .fontColor('#94A3B8')
                .width('100%')
            }
            .layoutWeight(1)
            .padding(16)
            .borderRadius(22)
            .backgroundColor('#EFF6FF')

            Column({ space: 6 }) {
              Text('历史最高')
                .fontSize(12)
                .fontColor('#64748B')
                .width('100%')
              Text(`${this.displayBestScore} 分`)
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor('#047857')
                .width('100%')
              Text(`累计 ${this.displayRecordCount} 次训练`)
                .fontSize(12)
                .fontColor('#94A3B8')
                .width('100%')
            }
            .layoutWeight(1)
            .padding(16)
            .borderRadius(22)
            .backgroundColor('#ECFDF5')
          }
          .width('100%')

          Row({ space: 12 }) {
            Column({ space: 6 }) {
              Text('平均分')
                .fontSize(12)
                .fontColor('#64748B')
                .width('100%')
              Text(`${this.displayAverageScore} 分`)
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor('#B45309')
                .width('100%')
              Text('历史作答平均成绩')
                .fontSize(12)
                .fontColor('#94A3B8')
                .width('100%')
            }
            .layoutWeight(1)
            .padding(16)
            .borderRadius(22)
            .backgroundColor('#FEF3C7')

            Column({ space: 6 }) {
              Text('总正确率')
                .fontSize(12)
                .fontColor('#64748B')
                .width('100%')
              Text(`${this.displayAccuracy}%`)
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor('#B42318')
                .width('100%')
              Text(`答对 ${this.displayCorrectCount}/${this.displayTotalCount}`)
                .fontSize(12)
                .fontColor('#94A3B8')
                .width('100%')
            }
            .layoutWeight(1)
            .padding(16)
            .borderRadius(22)
            .backgroundColor('#FFF1F2')
          }
          .width('100%')

          this.MetricRows('408 科目分析', this.categoryRows, '暂无科目分析数据，完成试卷后自动生成。')
          this.MetricRows('难度表现', this.difficultyRows, '暂无难度分析数据，完成试卷后自动生成。')
          this.WeakPointRows()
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
