import { QuizRecordDetail } from '../model/QuizRecord';
import { RecordService } from '../services/RecordService';
import { safeGetParams, safePushUrl } from '../utils/SafeUiHelpers';

interface ResultPageParams {
  recordId?: number;
}

interface AnalysisRow {
  name: string;
  totalCount: number;
  correctCount: number;
}

@Entry
@Component
struct Result {
  @State score: number = 0;
  @State correctCount: number = 0;
  @State totalCount: number = 0;
  @State unansweredCount: number = 0;
  @State details: QuizRecordDetail[] = [];
  @State categoryRows: AnalysisRow[] = [];
  @State difficultyRows: AnalysisRow[] = [];
  @State weakKnowledgePoints: AnalysisRow[] = [];

  aboutToAppear(): void {
    const params = safeGetParams<ResultPageParams>(this.getUIContext(), {} as ResultPageParams);
    const recordId = params.recordId ?? 0;
    const record = RecordService.getRecordById(recordId);
    if (record === null) {
      return;
    }

    this.score = record.score;
    this.correctCount = record.correctCount;
    this.totalCount = record.totalCount;
    this.details = record.details;

    let unanswered = 0;
    record.details.forEach((detail: QuizRecordDetail) => {
      if (detail.userAnswer.length === 0) {
        unanswered += 1;
      }
    });
    this.unansweredCount = unanswered;
    this.categoryRows = this.buildAnalysisRows('category');
    this.difficultyRows = this.buildAnalysisRows('difficulty');
    this.weakKnowledgePoints = this.buildWeakKnowledgePointRows();
  }

  onBackPress(): boolean {
    safePushUrl(this.getUIContext(), 'pages/Index');
    return true;
  }

  private detailCategory(detail: QuizRecordDetail): string {
    return detail.category !== undefined && detail.category.length > 0 ? detail.category : '未分类';
  }

  private detailDifficulty(detail: QuizRecordDetail): string {
    return detail.difficulty !== undefined && detail.difficulty.length > 0 ? detail.difficulty : '基础';
  }

  private detailKnowledgePoint(detail: QuizRecordDetail): string {
    return detail.knowledgePoint !== undefined && detail.knowledgePoint.length > 0 ? detail.knowledgePoint : '未标注';
  }

  private detailYear(detail: QuizRecordDetail): string {
    return detail.year !== undefined && detail.year.length > 0 ? detail.year : '年份未标注';
  }

  private detailSource(detail: QuizRecordDetail): string {
    return detail.source !== undefined && detail.source.length > 0 ? detail.source : '来源未标注';
  }

  private buildAnalysisRows(type: string): AnalysisRow[] {
    const rows: AnalysisRow[] = [];
    this.details.forEach((detail: QuizRecordDetail) => {
      const name = type === 'difficulty' ? this.detailDifficulty(detail) : this.detailCategory(detail);
      let targetIndex = -1;
      for (let i = 0; i < rows.length; i += 1) {
        if (rows[i].name === name) {
          targetIndex = i;
          break;
        }
      }
      if (targetIndex < 0) {
        rows.push({
          name,
          totalCount: 0,
          correctCount: 0
        });
        targetIndex = rows.length - 1;
      }
      rows[targetIndex].totalCount += 1;
      if (detail.isCorrect) {
        rows[targetIndex].correctCount += 1;
      }
    });
    return rows;
  }

  private buildWeakKnowledgePointRows(): AnalysisRow[] {
    const rows: AnalysisRow[] = [];
    this.details.forEach((detail: QuizRecordDetail) => {
      if (detail.isCorrect) {
        return;
      }
      const name = this.detailKnowledgePoint(detail);
      let targetIndex = -1;
      for (let i = 0; i < rows.length; i += 1) {
        if (rows[i].name === name) {
          targetIndex = i;
          break;
        }
      }
      if (targetIndex < 0) {
        rows.push({
          name,
          totalCount: 0,
          correctCount: 0
        });
        targetIndex = rows.length - 1;
      }
      rows[targetIndex].totalCount += 1;
    });
    return rows;
  }

  private rowAccuracy(row: AnalysisRow): number {
    if (row.totalCount === 0) {
      return 0;
    }
    return Math.round((row.correctCount / row.totalCount) * 100);
  }

  @Builder
  private StatCard(label: string, value: string, hint: string, bgColor: string, fontColor: string) {
    Column({ space: 6 }) {
      Text(label)
        .fontSize(12)
        .fontColor('#64748B')
        .width('100%')
      Text(value)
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
  private AnalysisCard(title: string, rows: AnalysisRow[], emptyText: string) {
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
        ForEach(rows, (row: AnalysisRow) => {
          Row({ space: 10 }) {
            Column({ space: 4 }) {
              Text(row.name)
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor('#0F172A')
                .width('100%')
              Text(`答对 ${row.correctCount}/${row.totalCount}`)
                .fontSize(12)
                .fontColor('#64748B')
                .width('100%')
            }
            .layoutWeight(1)

            Text(`${this.rowAccuracy(row)}%`)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.rowAccuracy(row) >= 70 ? '#166534' : '#B42318')
          }
          .width('100%')
          .padding(12)
          .borderRadius(16)
          .backgroundColor('#F8FAFC')
        })
      }
    }
    .padding(18)
    .borderRadius(24)
    .backgroundColor('#FFFFFF')
    .width('100%')
  }

  @Builder
  private WeakPointCard() {
    Column({ space: 12 }) {
      Text('薄弱知识点')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#0F172A')
        .width('100%')

      if (this.weakKnowledgePoints.length === 0) {
        Text('本次没有错题，暂未形成薄弱知识点。')
          .fontSize(13)
          .fontColor('#15803D')
          .width('100%')
      } else {
        ForEach(this.weakKnowledgePoints, (row: AnalysisRow) => {
          Text(`${row.name}：错 ${row.totalCount} 题`)
            .fontSize(14)
            .fontColor('#B42318')
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .borderRadius(999)
            .backgroundColor('#FFF1F2')
        })
      }
    }
    .padding(18)
    .borderRadius(24)
    .backgroundColor('#FFFFFF')
    .width('100%')
  }

  @Builder
  private DetailCard(detail: QuizRecordDetail, index: number) {
    Column({ space: 8 }) {
      Text(`第 ${index + 1} 题`)
        .fontSize(14)
        .fontColor('#2563EB')
        .fontWeight(FontWeight.Medium)
        .width('100%')

      Text(detail.questionText)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor('#0F172A')
        .width('100%')

      Text(`${this.detailCategory(detail)} | ${this.detailDifficulty(detail)} | ${this.detailKnowledgePoint(detail)} | ${this.detailYear(detail)}`)
        .fontSize(12)
        .fontColor('#64748B')
        .width('100%')

      Text(`你的答案：${detail.userAnswer.length > 0 ? detail.userAnswer : '未作答'}`)
        .fontColor(detail.isCorrect ? '#15803D' : '#B91C1C')
        .width('100%')

      Text(`正确答案：${detail.correctAnswer}`)
        .fontColor('#1F2937')
        .width('100%')

      Text(`解析：${detail.analysis.length > 0 ? detail.analysis : '暂无解析'}`)
        .fontSize(13)
        .fontColor('#6B7280')
        .width('100%')

      Text(`来源：${this.detailSource(detail)}`)
        .fontSize(12)
        .fontColor('#94A3B8')
        .width('100%')
    }
    .padding(16)
    .width('100%')
    .backgroundColor('#FFFFFF')
    .borderRadius(20)
  }

  @Builder
  private ActionButtons() {
    Column({ space: 10 }) {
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
    .width('100%')
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Column({ space: 10 }) {
          Text('成绩分析报告')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0F172A')
            .width('100%')

          Text('本次成绩已生成，并按 408 科目、难度和知识点进行复盘分析。')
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

        Row({ space: 12 }) {
          this.StatCard('本次得分', `${this.score}`, '按正确率换算为百分制', '#DBEAFE', '#1D4ED8')
          this.StatCard('答对题数', `${this.correctCount}/${this.totalCount}`, '成绩已保存到训练记录', '#DCFCE7', '#166534')
        }
        .width('100%')

        if (this.unansweredCount > 0) {
          Text(`未作答 ${this.unansweredCount} 题`)
            .fontSize(14)
            .fontColor('#B54708')
            .padding({ left: 14, right: 14, top: 10, bottom: 10 })
            .borderRadius(999)
            .backgroundColor('#FFF7ED')
            .width('100%')
        }

        this.AnalysisCard('408 科目分析', this.categoryRows, '暂无科目数据')
        this.AnalysisCard('难度分析', this.difficultyRows, '暂无难度数据')
        this.WeakPointCard()

        this.ActionButtons()

        if (this.details.length > 0) {
          Column({ space: 12 }) {
            Text('答题明细')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')
              .width('100%')

            ForEach(this.details, (item: QuizRecordDetail, index: number) => {
              this.DetailCard(item, index)
            })
          }
          .width('100%')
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

export default Result;
