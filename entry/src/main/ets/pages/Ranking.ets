import { QuizRecord } from '../model/QuizRecord';
import { BackendSyncService } from '../services/BackendSyncService';
import { RankingService } from '../services/RankingService';
import { formatLocalDateTime } from '../utils/DateTimeFormatter';
import { safeShowToast } from '../utils/SafeUiHelpers';
import { safePushUrl } from '../utils/SafeUiHelpers';

function unansweredCount(record: QuizRecord): number {
  let count = 0;
  record.details.forEach((detail) => {
    if (detail.userAnswer.length === 0) {
      count += 1;
    }
  });
  return count;
}

function rankColor(index: number): string {
  if (index === 0) {
    return '#F59E0B';
  }
  if (index === 1) {
    return '#64748B';
  }
  if (index === 2) {
    return '#B45309';
  }
  return '#2563EB';
}

function paperKey(record: QuizRecord): string {
  if (record.paperId !== undefined && record.paperId.length > 0) {
    return record.paperId;
  }
  if (record.paperTitle !== undefined && record.paperTitle.length > 0) {
    return record.paperTitle;
  }
  return 'unknown-paper';
}

function paperTitle(record: QuizRecord): string {
  if (record.paperTitle !== undefined && record.paperTitle.length > 0) {
    return record.paperTitle;
  }
  return '未标注试卷';
}

@Entry
@Component
struct Ranking {
  @State localRankingList: QuizRecord[] = [];
  @State backendRankingList: QuizRecord[] = [];
  @State selectedPaperKey: string = '';
  @State backendStatusText: string = '正在读取成绩榜';
  @State backendAvailable: boolean = false;

  aboutToAppear(): void {
    this.localRankingList = RankingService.getLocalRanking();
    this.refreshBackendRanking();
  }

  private refreshBackendRanking(): void {
    this.backendStatusText = '正在读取成绩榜';
    this.backendAvailable = false;
    BackendSyncService.fetchRecords()
      .then((records: QuizRecord[]) => {
        this.backendRankingList = records;
        if (this.selectedPaperKey.length === 0 && records.length > 0) {
          this.selectedPaperKey = paperKey(records[0]);
        }
        this.backendAvailable = true;
        this.backendStatusText = `已读取 ${records.length} 条训练成绩`;
      })
      .catch((err: Object) => {
        this.backendRankingList = [];
        this.backendAvailable = false;
        this.backendStatusText = `成绩榜暂不可用：${this.buildErrorText(err)}`;
      });
  }

  private buildErrorText(err: Object): string {
    try {
      return JSON.stringify(err);
    } catch (_) {
      return `${err}`;
    }
  }

  private sortRecords(records: QuizRecord[]): QuizRecord[] {
    return records.sort((a: QuizRecord, b: QuizRecord) => {
      if (b.score !== a.score) {
        return b.score - a.score;
      }
      if (b.correctCount !== a.correctCount) {
        return b.correctCount - a.correctCount;
      }
      return b.id - a.id;
    });
  }

  private paperOptions(): QuizRecord[] {
    const result: QuizRecord[] = [];
    const seen = new Set<string>();
    this.backendRankingList.forEach((record: QuizRecord) => {
      const key = paperKey(record);
      if (!seen.has(key)) {
        seen.add(key);
        result.push(record);
      }
    });
    return result;
  }

  private selectedPaperTitle(): string {
    const records = this.backendRankingList.filter((record: QuizRecord) => paperKey(record) === this.selectedPaperKey);
    if (records.length > 0) {
      return paperTitle(records[0]);
    }
    return '当前试卷';
  }

  private selectedRankingList(): QuizRecord[] {
    const records = this.backendRankingList.filter((record: QuizRecord) => paperKey(record) === this.selectedPaperKey);
    return this.sortRecords(records);
  }

  @Builder
  private SectionHeader(title: string, hint: string, bgColor: string, fontColor: string) {
    Column({ space: 6 }) {
      Text(title)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(fontColor)
        .width('100%')

      Text(hint)
        .fontSize(13)
        .fontColor('#475569')
        .width('100%')
    }
    .width('100%')
    .padding(16)
    .borderRadius(22)
    .backgroundColor(bgColor)
  }

  @Builder
  private RankingCard(item: QuizRecord, index: number, sourceLabel: string, badgeBgColor: string, badgeFontColor: string) {
    Column({ space: 10 }) {
      Row({ space: 12 }) {
        Text(`#${index + 1}`)
          .width(54)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(rankColor(index))

        Column({ space: 4 }) {
          Row({ space: 8 }) {
            Text(item.nickname)
              .fontSize(17)
              .fontWeight(FontWeight.Medium)
              .fontColor('#0F172A')

            Text(sourceLabel)
              .fontSize(11)
              .fontColor(badgeFontColor)
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(999)
              .backgroundColor(badgeBgColor)
          }
          .width('100%')

          Text(formatLocalDateTime(item.submittedAt))
            .fontSize(12)
            .fontColor('#64748B')
            .width('100%')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Text(`${item.score} 分`)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#0F172A')
      }
      .width('100%')

      Text(`${paperTitle(item)} · 答对 ${item.correctCount}/${item.totalCount}`)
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
          Text('成绩排行榜')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0F172A')
            .width('100%')

          Text('展示不同用户的训练成绩，用于对比学习效果和阶段练习表现。')
            .fontSize(14)
            .fontColor('#475569')
            .width('100%')
        }
        .padding(20)
        .borderRadius(28)
        .linearGradient({
          angle: 135,
          colors: [['#FEF3C7', 0], ['#E0F2FE', 0.58], ['#F8FAFC', 1]]
        })
        .width('100%')

        this.SectionHeader('试卷成绩榜', '只比较同一张试卷下的提交成绩，避免不同题量和难度混排。', '#ECFDF5', '#047857')

        Column({ space: 10 }) {
          Text(this.backendStatusText)
            .fontSize(13)
            .fontColor(this.backendAvailable ? '#047857' : '#B54708')
            .width('100%')

          Button('重新加载成绩')
            .width('100%')
            .height(46)
            .type(ButtonType.Normal)
            .backgroundColor('#D1FAE5')
            .fontColor('#047857')
            .borderRadius(16)
            .onClick(() => {
              this.refreshBackendRanking();
              safeShowToast(this.getUIContext(), '正在重新加载成绩');
            })
        }
        .padding(16)
        .borderRadius(22)
        .backgroundColor('#FFFFFF')
        .width('100%')

        if (this.backendRankingList.length > 0) {
          Column({ space: 10 }) {
            Text(`当前试卷：${this.selectedPaperTitle()}`)
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')
              .width('100%')

            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.paperOptions(), (item: QuizRecord) => {
                Button(paperTitle(item))
                  .type(ButtonType.Normal)
                  .width(148)
                  .height(36)
                  .margin({ right: 8, bottom: 8 })
                  .backgroundColor(this.selectedPaperKey === paperKey(item) ? '#047857' : '#E2E8F0')
                  .fontColor(this.selectedPaperKey === paperKey(item) ? '#FFFFFF' : '#0F172A')
                  .borderRadius(999)
                  .onClick(() => {
                    this.selectedPaperKey = paperKey(item);
                  })
              }, (item: QuizRecord) => paperKey(item))
            }
            .width('100%')
          }
          .padding(16)
          .borderRadius(22)
          .backgroundColor('#FFFFFF')
          .width('100%')
        }

        if (this.selectedRankingList().length === 0) {
          Column({ space: 12 }) {
            Text(this.backendAvailable ? '暂无训练成绩' : '成绩榜暂不可用')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')

            Text(this.backendAvailable ? '完成一次答题提交后，这里会展示成绩排名。' : '请稍后重试，或确认训练服务已开启。')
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
            ForEach(this.selectedRankingList(), (item: QuizRecord, index: number) => {
              this.RankingCard(item, index, '成绩', '#D1FAE5', '#047857')
            })
          }
          .width('100%')
        }

        if (!this.backendAvailable && this.localRankingList.length > 0) {
          this.SectionHeader('当前设备记录', '暂时无法读取成绩榜时，先展示当前设备中的训练记录。', '#DBEAFE', '#1D4ED8')

          Column({ space: 12 }) {
            ForEach(this.localRankingList, (item: QuizRecord, index: number) => {
              this.RankingCard(item, index, '设备', '#DBEAFE', '#1D4ED8')
            })
          }
          .width('100%')
        }

        Button('查看作答记录')
          .width('100%')
          .height(50)
          .backgroundColor('#0F172A')
          .fontColor('#FFFFFF')
          .borderRadius(16)
          .onClick(() => {
            safePushUrl(this.getUIContext(), 'pages/History');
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
      .padding(20)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#EEF4FF')
  }
}

export default Ranking;
