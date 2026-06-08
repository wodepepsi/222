import { QuizRecord, QuizRecordDetail } from '../model/QuizRecord';
import { Question, QuestionOptionMap } from '../model/Question';
import { BackendSyncService, BackendWrongQuestion } from '../services/BackendSyncService';
import { QuestionBankService } from '../services/QuestionBankService';
import { RecordService } from '../services/RecordService';
import { AppState } from '../store/AppState';
import { formatLocalDateTime } from '../utils/DateTimeFormatter';
import { safePushUrl, safeShowToast } from '../utils/SafeUiHelpers';
import { isLoggedIn } from '../utils/AuthGuard';

interface WrongQuestionItem {
  questionId: number;
  questionText: string;
  correctAnswer: string;
  latestUserAnswer: string;
  analysis: string;
  category: string;
  difficulty: string;
  knowledgePoint: string;
  source: string;
  wrongCount: number;
  latestAt: string;
}

interface WrongQuizParams {
  mode: string;
  questionIds: string;
  paperId?: string;
  paperTitle?: string;
  paperMode?: string;
}

interface WrongStatItem {
  name: string;
  count: number;
}

const WRONG_CHART_COLORS: string[] = ['#2563EB', '#059669', '#F59E0B', '#DC2626'];

@Entry
@Component
struct WrongBook {
  @State wrongItems: WrongQuestionItem[] = [];
  @State localWrongItems: WrongQuestionItem[] = [];
  @State backendWrongItems: BackendWrongQuestion[] = [];
  @State availableRetryCount: number = 0;
  @State backendStatusText: string = '正在读取个人错题';
  @State backendAvailable: boolean = false;
  @State nickname: string = AppState.currentUser.nickname;
  @State loggedIn: boolean = false;

  aboutToAppear(): void {
    AppState.hydrateFromPersistence();
    this.loggedIn = isLoggedIn();
    this.nickname = AppState.currentUser.nickname;
    if (!this.loggedIn) {
      this.backendStatusText = '请先在首页输入昵称进入系统';
      return;
    }
    this.refreshWrongItems();
    this.refreshBackendWrongItems();
  }

  private safeText(value: string | undefined, fallback: string): string {
    if (value !== undefined && value.length > 0) {
      return value;
    }
    return fallback;
  }

  private refreshWrongItems(): void {
    if (!this.loggedIn) {
      return;
    }
    const records = RecordService.getRecords();
    const items: WrongQuestionItem[] = [];

    records.forEach((record: QuizRecord) => {
      record.details.forEach((detail: QuizRecordDetail) => {
        if (detail.isCorrect) {
          return;
        }
        this.mergeWrongItem(items, detail, record.submittedAt);
      });
    });

    this.wrongItems = items;
    this.localWrongItems = items;
    if (!this.backendAvailable) {
      this.availableRetryCount = this.countRetryAvailable(items);
    }
  }

  private refreshBackendWrongItems(): void {
    if (!this.loggedIn) {
      safeShowToast(this.getUIContext(), '请先输入昵称进入系统');
      return;
    }
    this.backendStatusText = `正在读取 ${this.nickname} 的个人错题`;
    this.backendAvailable = false;
    BackendSyncService.fetchWrongQuestions(AppState.currentUser.id, this.nickname)
      .then((items: BackendWrongQuestion[]) => {
        const visibleItems = this.uniqueBackendWrongItems(items);
        this.backendWrongItems = visibleItems;
        this.backendAvailable = true;
        this.availableRetryCount = this.countBackendRetryAvailable(visibleItems);
        this.backendStatusText = `${this.nickname} 共有 ${visibleItems.length} 条错题记录`;
      })
      .catch((err: Object) => {
        this.backendWrongItems = [];
        this.backendAvailable = false;
        this.wrongItems = this.localWrongItems;
        this.availableRetryCount = this.countRetryAvailable(this.localWrongItems);
        this.backendStatusText = `错题记录暂不可用，当前显示设备记录：${this.buildErrorText(err)}`;
      });
  }

  private buildErrorText(err: Object): string {
    try {
      return JSON.stringify(err);
    } catch (_) {
      return `${err}`;
    }
  }

  private mergeWrongItem(items: WrongQuestionItem[], detail: QuizRecordDetail, submittedAt: string): void {
    let targetIndex = -1;
    for (let i = 0; i < items.length; i += 1) {
      if (items[i].questionId === detail.questionId) {
        targetIndex = i;
        break;
      }
    }

    if (targetIndex < 0) {
      items.push({
        questionId: detail.questionId,
        questionText: detail.questionText,
        correctAnswer: detail.correctAnswer,
        latestUserAnswer: detail.userAnswer.length > 0 ? detail.userAnswer : '未作答',
        analysis: detail.analysis,
        category: this.safeText(detail.category, '未分类'),
        difficulty: this.safeText(detail.difficulty, '基础'),
        knowledgePoint: this.safeText(detail.knowledgePoint, '未标注'),
        source: this.safeText(detail.source, '来源未标注'),
        wrongCount: 1,
        latestAt: submittedAt
      });
      return;
    }

    items[targetIndex].wrongCount += 1;
    items[targetIndex].latestUserAnswer = detail.userAnswer.length > 0 ? detail.userAnswer : '未作答';
    items[targetIndex].latestAt = submittedAt;
  }

  private hasQuestionInBank(questionId: number): boolean {
    const questions = QuestionBankService.getQuestions();
    for (let i = 0; i < questions.length; i += 1) {
      if (questions[i].id === questionId) {
        return true;
      }
    }
    return false;
  }

  private countRetryAvailable(items: WrongQuestionItem[]): number {
    let count = 0;
    items.forEach((item: WrongQuestionItem) => {
      if (this.hasQuestionInBank(item.questionId)) {
        count += 1;
      }
    });
    return count;
  }

  private countBackendRetryAvailable(items: BackendWrongQuestion[]): number {
    return this.uniqueBackendWrongItems(items).length;
  }

  private uniqueBackendWrongItems(items: BackendWrongQuestion[]): BackendWrongQuestion[] {
    const result: BackendWrongQuestion[] = [];
    const seen = new Map<number, boolean>();
    items.forEach((item: BackendWrongQuestion) => {
      if (!seen.get(item.questionId)) {
        seen.set(item.questionId, true);
        result.push(item);
      }
    });
    return result;
  }

  private activeBackendWrongItems(): BackendWrongQuestion[] {
    return this.uniqueBackendWrongItems(this.backendWrongItems);
  }

  private activeLocalWrongItems(): WrongQuestionItem[] {
    const result: WrongQuestionItem[] = [];
    const seen = new Map<number, boolean>();
    this.wrongItems.forEach((item: WrongQuestionItem) => {
      if (!seen.get(item.questionId)) {
        seen.set(item.questionId, true);
        result.push(item);
      }
    });
    return result;
  }

  private wrongQuizParams(): WrongQuizParams {
    const ids: string[] = [];
    if (this.backendAvailable) {
      this.activeBackendWrongItems().forEach((item: BackendWrongQuestion) => {
        ids.push(`${item.questionId}`);
      });
    } else {
      this.activeLocalWrongItems().forEach((item: WrongQuestionItem) => {
        if (this.hasQuestionInBank(item.questionId)) {
          ids.push(`${item.questionId}`);
        }
      });
    }
    return {
      mode: 'wrong',
      questionIds: ids.join(',')
    };
  }

  private backendWrongQuestionsForRetry(): Question[] {
    const result: Question[] = [];
    this.activeBackendWrongItems().forEach((item: BackendWrongQuestion) => {
      const sourceOptions = item.options;
      const options: QuestionOptionMap = {
        A: sourceOptions !== undefined && sourceOptions.A !== undefined ? sourceOptions.A : '选项 A',
        B: sourceOptions !== undefined && sourceOptions.B !== undefined ? sourceOptions.B : '选项 B',
        C: sourceOptions !== undefined && sourceOptions.C !== undefined ? sourceOptions.C : '选项 C',
        D: sourceOptions !== undefined && sourceOptions.D !== undefined ? sourceOptions.D : '选项 D'
      };
      result.push({
        id: item.questionId,
        question: item.questionText,
        options,
        answer: item.correctAnswer,
        analysis: item.analysis,
        category: item.category,
        difficulty: item.difficulty,
        knowledgePoint: item.knowledgePoint,
        year: '',
        source: item.source
      });
    });
    return result;
  }

  private retryWrongQuestions(): void {
    if (!this.loggedIn) {
      safeShowToast(this.getUIContext(), '请先输入昵称进入系统');
      return;
    }
    if (this.availableRetryCount === 0) {
      safeShowToast(this.getUIContext(), '当前错题暂不可重练，请先完成一次试卷训练');
      return;
    }
    if (this.backendAvailable) {
      AppState.setActivePaperQuestions(this.backendWrongQuestionsForRetry());
      safePushUrl(this.getUIContext(), 'pages/Quiz', {
        mode: 'backend-paper',
        paperId: 'wrong-book',
        paperTitle: '错题重练',
        paperMode: 'wrong'
      } as WrongQuizParams);
      return;
    }
    safePushUrl(this.getUIContext(), 'pages/Quiz', this.wrongQuizParams());
  }

  private activeWrongCount(): number {
    if (this.backendAvailable) {
      return this.activeBackendWrongItems().length;
    }
    return this.activeLocalWrongItems().length;
  }

  private categoryStats(): WrongStatItem[] {
    const map = new Map<string, number>();
    if (this.backendAvailable) {
      this.activeBackendWrongItems().forEach((item: BackendWrongQuestion) => {
        const name = this.safeText(item.category, '未分类');
        map.set(name, (map.get(name) ?? 0) + 1);
      });
    } else {
      this.activeLocalWrongItems().forEach((item: WrongQuestionItem) => {
        const name = this.safeText(item.category, '未分类');
        map.set(name, (map.get(name) ?? 0) + 1);
      });
    }
    const result: WrongStatItem[] = [];
    map.forEach((count: number, name: string) => {
      result.push({ name, count });
    });
    return result.sort((a: WrongStatItem, b: WrongStatItem) => b.count - a.count);
  }

  private knowledgeStats(): WrongStatItem[] {
    const map = new Map<string, number>();
    if (this.backendAvailable) {
      this.activeBackendWrongItems().forEach((item: BackendWrongQuestion) => {
        const name = this.safeText(item.knowledgePoint, '未标注');
        map.set(name, (map.get(name) ?? 0) + 1);
      });
    } else {
      this.activeLocalWrongItems().forEach((item: WrongQuestionItem) => {
        const name = this.safeText(item.knowledgePoint, '未标注');
        map.set(name, (map.get(name) ?? 0) + 1);
      });
    }
    const result: WrongStatItem[] = [];
    map.forEach((count: number, name: string) => {
      result.push({ name, count });
    });
    return result.sort((a: WrongStatItem, b: WrongStatItem) => b.count - a.count);
  }

  private categoryStatsTotal(): number {
    return this.activeWrongCount();
  }

  private percentWidth(count: number): string {
    const total = this.categoryStatsTotal();
    if (total <= 0) {
      return '0%';
    }
    return `${Math.min(100, Math.round((count / total) * 100))}%`;
  }

  private percentText(count: number): string {
    const total = this.categoryStatsTotal();
    if (total <= 0) {
      return '0%';
    }
    return `${Math.round((count / total) * 100)}%`;
  }

  @Builder
  private WrongPieCard() {
    Column({ space: 12 }) {
      Text('错题分布')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#0F172A')
        .width('100%')

      Text('按当前错题集中的科目占比统计')
        .fontSize(12)
        .fontColor('#64748B')
        .width('100%')

      if (this.activeWrongCount() === 0) {
        Text('暂无分布数据')
          .fontSize(13)
          .fontColor('#64748B')
          .width('100%')
      } else {
        Column({ space: 8 }) {
          Row() {
            ForEach(this.categoryStats(), (item: WrongStatItem, index: number) => {
              Text('')
                .height(14)
                .layoutWeight(item.count)
                .backgroundColor(WRONG_CHART_COLORS[index % WRONG_CHART_COLORS.length])
            }, (item: WrongStatItem) => `category-${item.name}-summary`)
          }
          .width('100%')
          .height(14)
          .clip(true)
          .borderRadius(999)
          .backgroundColor('#E2E8F0')
          .margin({ bottom: 4 })

          ForEach(this.categoryStats(), (item: WrongStatItem, index: number) => {
            Row({ space: 10 }) {
              Text('')
                .width(12)
                .height(12)
                .borderRadius(6)
                .backgroundColor(WRONG_CHART_COLORS[index % WRONG_CHART_COLORS.length])

              Text(item.name)
                .fontSize(13)
                .fontColor('#0F172A')
                .layoutWeight(1)

              Text(`${item.count} 题 · ${this.percentText(item.count)}`)
                .fontSize(12)
                .fontColor('#64748B')
            }
            .width('100%')

            Row() {
              Text('')
                .height(8)
                .layoutWeight(item.count)
                .borderRadius(999)
                .backgroundColor(WRONG_CHART_COLORS[index % WRONG_CHART_COLORS.length])

              if (this.categoryStatsTotal() > item.count) {
                Text('')
                  .height(8)
                  .layoutWeight(this.categoryStatsTotal() - item.count)
                  .backgroundColor('#E2E8F0')
              }
            }
            .width('100%')
            .height(8)
            .borderRadius(999)
            .clip(true)
            .backgroundColor('#E2E8F0')
          }, (item: WrongStatItem) => `category-${item.name}`)
        }
        .width('100%')
      }
    }
    .padding(16)
    .borderRadius(22)
    .backgroundColor('#FFFFFF')
    .width('100%')
  }

  @Builder
  private KnowledgePieCard() {
    Column({ space: 12 }) {
      Text('知识点分布')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#0F172A')
        .width('100%')

      Text('按当前错题集中的知识点占比统计')
        .fontSize(12)
        .fontColor('#64748B')
        .width('100%')

      if (this.activeWrongCount() === 0) {
        Text('暂无分布数据')
          .fontSize(13)
          .fontColor('#64748B')
          .width('100%')
      } else {
        Column({ space: 8 }) {
          Row() {
            ForEach(this.knowledgeStats(), (item: WrongStatItem, index: number) => {
              Text('')
                .height(14)
                .layoutWeight(item.count)
                .backgroundColor(WRONG_CHART_COLORS[index % WRONG_CHART_COLORS.length])
            }, (item: WrongStatItem) => `knowledge-${item.name}-summary`)
          }
          .width('100%')
          .height(14)
          .clip(true)
          .borderRadius(999)
          .backgroundColor('#E2E8F0')
          .margin({ bottom: 4 })

          ForEach(this.knowledgeStats(), (item: WrongStatItem, index: number) => {
            Row({ space: 10 }) {
              Text('')
                .width(12)
                .height(12)
                .borderRadius(6)
                .backgroundColor(WRONG_CHART_COLORS[index % WRONG_CHART_COLORS.length])

              Text(item.name)
                .fontSize(13)
                .fontColor('#0F172A')
                .layoutWeight(1)

              Text(`${item.count} 题 · ${this.percentText(item.count)}`)
                .fontSize(12)
                .fontColor('#64748B')
            }
            .width('100%')

            Row() {
              Text('')
                .height(8)
                .layoutWeight(item.count)
                .borderRadius(999)
                .backgroundColor(WRONG_CHART_COLORS[index % WRONG_CHART_COLORS.length])

              if (this.categoryStatsTotal() > item.count) {
                Text('')
                  .height(8)
                  .layoutWeight(this.categoryStatsTotal() - item.count)
                  .backgroundColor('#E2E8F0')
              }
            }
            .width('100%')
            .height(8)
            .borderRadius(999)
            .clip(true)
            .backgroundColor('#E2E8F0')
          }, (item: WrongStatItem) => `knowledge-${item.name}`)
        }
        .width('100%')
      }
    }
    .padding(16)
    .borderRadius(22)
    .backgroundColor('#FFFFFF')
    .width('100%')
  }

  @Builder
  private WrongCard(item: WrongQuestionItem) {
    Column({ space: 8 }) {
      Row() {
        Text(item.category)
          .fontSize(12)
          .fontColor('#1D4ED8')
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(999)
          .backgroundColor('#DBEAFE')

        Blank()

        Text(`错 ${item.wrongCount} 次`)
          .fontSize(12)
          .fontColor('#B42318')
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(999)
          .backgroundColor('#FFF1F2')
      }
      .width('100%')

      Text(item.questionText)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor('#0F172A')
        .width('100%')

      Text(`${item.difficulty} | ${item.knowledgePoint} | ${item.source}`)
        .fontSize(12)
        .fontColor('#64748B')
        .width('100%')

      Text(`最近答案：${item.latestUserAnswer}，正确答案：${item.correctAnswer}`)
        .fontSize(13)
        .fontColor('#B42318')
        .width('100%')

      Text(`解析：${item.analysis.length > 0 ? item.analysis : '暂无解析'}`)
        .fontSize(13)
        .fontColor('#475569')
        .width('100%')

      Text(`最近出错：${formatLocalDateTime(item.latestAt)}`)
        .fontSize(12)
        .fontColor('#94A3B8')
        .width('100%')
    }
    .padding(16)
    .borderRadius(22)
    .backgroundColor('#FFFFFF')
    .width('100%')
  }

  @Builder
  private BackendWrongCard(item: BackendWrongQuestion) {
    Column({ space: 8 }) {
      Row() {
        Text(item.category)
          .fontSize(12)
          .fontColor('#047857')
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(999)
          .backgroundColor('#D1FAE5')

        Blank()

        Text(`累计错 ${item.wrongCount} 次`)
          .fontSize(12)
          .fontColor('#B42318')
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(999)
          .backgroundColor('#FFF1F2')
      }
      .width('100%')

      Text(item.questionText)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor('#0F172A')
        .width('100%')

      Text(`${item.difficulty} | ${item.knowledgePoint} | ${item.source}`)
        .fontSize(12)
        .fontColor('#64748B')
        .width('100%')

      Text(`正确答案：${item.correctAnswer}`)
        .fontSize(13)
        .fontColor('#B42318')
        .width('100%')

      Text(`解析：${item.analysis.length > 0 ? item.analysis : '暂无解析'}`)
        .fontSize(13)
        .fontColor('#475569')
        .width('100%')
    }
    .padding(16)
    .borderRadius(22)
    .backgroundColor('#FFFFFF')
    .width('100%')
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Column({ space: 10 }) {
          Text('错题本')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0F172A')
            .width('100%')

          Text(`汇总当前昵称“${this.nickname}”的个人错题，便于针对薄弱知识点复盘。`)
            .fontSize(14)
            .fontColor('#475569')
            .width('100%')
        }
        .padding(20)
        .borderRadius(28)
        .linearGradient({
          angle: 135,
          colors: [['#FFF1F2', 0], ['#E0F2FE', 0.58], ['#F8FAFC', 1]]
        })
        .width('100%')

        if (!this.loggedIn) {
          Column({ space: 12 }) {
            Text('请先登录')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')

            Text('返回首页输入昵称后，即可查看个人错题本。')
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
        Row({ space: 12 }) {
          Column({ space: 4 }) {
            Text('错题数量')
              .fontSize(12)
              .fontColor('#64748B')
              .width('100%')
            Text(`${this.activeWrongCount()}`)
              .fontSize(26)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')
              .width('100%')
          }
          .layoutWeight(1)
          .padding(16)
          .borderRadius(22)
          .backgroundColor('#FFFFFF')

          Column({ space: 4 }) {
            Text('可重练题数')
              .fontSize(12)
              .fontColor('#64748B')
              .width('100%')
            Text(`${this.availableRetryCount}`)
              .fontSize(26)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')
              .width('100%')
          }
          .layoutWeight(1)
          .padding(16)
          .borderRadius(22)
          .backgroundColor('#FFFFFF')
        }
        .width('100%')

        this.WrongPieCard()

        this.KnowledgePieCard()

        Button('错题重练')
          .width('100%')
          .height(52)
          .backgroundColor(this.availableRetryCount > 0 ? '#0F172A' : '#CBD5E1')
          .fontColor('#FFFFFF')
          .borderRadius(18)
          .onClick(() => {
            this.retryWrongQuestions();
          })

        Column({ space: 10 }) {
          Row() {
            Text(this.backendAvailable ? '个人错题复盘' : '设备错题记录')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.backendAvailable ? '#047857' : '#1D4ED8')

            Blank()

            Button('重新加载')
              .type(ButtonType.Normal)
              .height(34)
              .backgroundColor('#D1FAE5')
              .fontColor('#047857')
              .borderRadius(999)
              .onClick(() => {
                this.refreshBackendWrongItems();
                safeShowToast(this.getUIContext(), '正在重新加载错题');
              })
          }
          .width('100%')

          Text(this.backendStatusText)
            .fontSize(13)
            .fontColor(this.backendAvailable ? '#047857' : '#B54708')
            .width('100%')

          Text(this.backendAvailable ? '错题按当前昵称汇总，排行榜仍展示所有用户的训练成绩。' : '当前仅展示设备错题记录，请稍后重试。')
            .fontSize(12)
            .fontColor('#64748B')
            .width('100%')
        }
        .padding(18)
        .borderRadius(24)
        .backgroundColor('#FFFFFF')
        .width('100%')

        if (this.backendAvailable && this.activeBackendWrongItems().length > 0) {
          Column({ space: 12 }) {
            ForEach(this.activeBackendWrongItems(), (item: BackendWrongQuestion) => {
              this.BackendWrongCard(item)
            })
          }
          .width('100%')
        }

        if (this.activeWrongCount() === 0) {
          Column({ space: 12 }) {
            Text(this.backendAvailable ? '当前暂无错题' : '当前暂无设备错题')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')
            Text(this.backendAvailable ? '完成一次答题提交后，系统会自动汇总答错或未作答的题目。' : '完成一次答题后，系统会把答错或未作答的题目汇总到这里。')
              .fontSize(14)
              .fontColor('#64748B')
              .width('100%')
          }
          .padding(20)
          .borderRadius(24)
          .backgroundColor('#FFFFFF')
          .width('100%')
        } else if (!this.backendAvailable) {
          Column({ space: 12 }) {
            ForEach(this.wrongItems, (item: WrongQuestionItem) => {
              this.WrongCard(item)
            })
          }
          .width('100%')
        }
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

export default WrongBook;
