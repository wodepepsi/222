import { Question } from '../model/Question';
import { QuizRecordDetail } from '../model/QuizRecord';
import { QuestionBankService } from '../services/QuestionBankService';
import { RecordService } from '../services/RecordService';
import { AppState } from '../store/AppState';
import { safeGetParams, safePushUrl, safeShowToast } from '../utils/SafeUiHelpers';

interface ResultRouteParams {
  recordId: number;
}

interface QuizRouteParams {
  mode?: string;
  category?: string;
  difficulty?: string;
  limit?: number;
  questionIds?: string;
  paperId?: string;
  paperTitle?: string;
  paperMode?: string;
}

@Entry
@Component
struct Quiz {
  @State questions: Question[] = [];
  @State currentIndex: number = 0;
  @State selectedOption: string = '';
  @State quizTitle: string = '全部题目练习';
  @State quizHint: string = '覆盖当前题库中的全部单选题。';
  @State optionA: string = '';
  @State optionB: string = '';
  @State optionC: string = '';
  @State optionD: string = '';
  private selectedAnswers: Map<number, string> = new Map<number, string>();

  aboutToAppear(): void {
    const params = safeGetParams<QuizRouteParams>(this.getUIContext(), {} as QuizRouteParams);
    this.questions = this.buildQuizQuestions(params);
    this.quizTitle = this.buildQuizTitle(params);
    this.quizHint = this.buildQuizHint(params);
    this.syncSelectedOption();
  }

  private buildQuizQuestions(params: QuizRouteParams): Question[] {
    if (params.mode === 'backend-paper') {
      return AppState.activePaperQuestions;
    }

    const allQuestions = QuestionBankService.getQuestions();
    if (params.questionIds !== undefined && params.questionIds.length > 0) {
      return this.pickQuestionsByIds(allQuestions, params.questionIds);
    }

    const filtered: Question[] = [];
    allQuestions.forEach((question: Question) => {
      if (params.category !== undefined && params.category.length > 0 && question.category !== params.category) {
        return;
      }
      if (params.difficulty !== undefined && params.difficulty.length > 0 && question.difficulty !== params.difficulty) {
        return;
      }
      filtered.push(question);
    });

    if (params.mode === 'random') {
      return this.pickRandomQuestions(filtered, params.limit ?? 10);
    }
    return filtered;
  }

  private pickQuestionsByIds(source: Question[], idsText: string): Question[] {
    const selected: Question[] = [];
    const ids = idsText.split(',');
    ids.forEach((idText: string) => {
      const id = Number.parseInt(idText, 10);
      if (Number.isNaN(id)) {
        return;
      }
      for (let i = 0; i < source.length; i += 1) {
        if (source[i].id === id) {
          selected.push(source[i]);
          break;
        }
      }
    });
    return selected;
  }

  private pickRandomQuestions(source: Question[], limit: number): Question[] {
    const pool: Question[] = [];
    source.forEach((item: Question) => {
      pool.push(item);
    });

    for (let i = pool.length - 1; i > 0; i -= 1) {
      const j = Math.floor(Math.random() * (i + 1));
      const current = pool[i];
      pool[i] = pool[j];
      pool[j] = current;
    }

    const selected: Question[] = [];
    const targetCount = limit > pool.length ? pool.length : limit;
    for (let i = 0; i < targetCount; i += 1) {
      selected.push(pool[i]);
    }
    return selected;
  }

  private buildQuizTitle(params: QuizRouteParams): string {
    if (params.category !== undefined && params.category.length > 0) {
      return `${params.category} 专项训练`;
    }
    if (params.difficulty !== undefined && params.difficulty.length > 0) {
      return `${params.difficulty} 难度训练`;
    }
    if (params.mode === 'random') {
      return '408 随机组卷';
    }
    if (params.mode === 'wrong') {
      return '错题重练';
    }
    if (params.mode === 'backend-paper') {
      return '智能组卷训练';
    }
    return '全部题目练习';
  }

  private buildQuizHint(params: QuizRouteParams): string {
    if (params.category !== undefined && params.category.length > 0) {
      return '按 408 科目筛选题目，用于专项训练和薄弱科目复盘。';
    }
    if (params.difficulty !== undefined && params.difficulty.length > 0) {
      return '按题目难度筛选题目，用于分层练习。';
    }
    if (params.mode === 'random') {
      return '从当前题库中随机抽题，模拟小型练习卷。';
    }
    if (params.mode === 'wrong') {
      return '从错题本中抽取可重练题目，用于针对性复盘。';
    }
    if (params.mode === 'backend-paper') {
      return '本次试卷按训练规则生成，适合阶段练习和专项复盘。';
    }
    return '覆盖当前题库中的全部单选题。';
  }

  private emptyQuestionHint(): string {
    const params = safeGetParams<QuizRouteParams>(this.getUIContext(), {} as QuizRouteParams);
    if (params.mode === 'backend-paper') {
      return '本次组卷题目未加载，请返回试卷中心重新选择试卷。';
    }
    return '当前没有可作答题目，请返回试卷中心重新选择试卷。';
  }

  private emptyQuestionActionText(): string {
    const params = safeGetParams<QuizRouteParams>(this.getUIContext(), {} as QuizRouteParams);
    if (params.mode === 'backend-paper') {
      return '返回试卷中心';
    }
    return '返回试卷中心';
  }

  private navigateFromEmptyState(): void {
    const params = safeGetParams<QuizRouteParams>(this.getUIContext(), {} as QuizRouteParams);
    if (params.mode === 'backend-paper') {
      safePushUrl(this.getUIContext(), 'pages/PaperCenter');
      return;
    }
    safePushUrl(this.getUIContext(), 'pages/PaperCenter');
  }

  private safeText(value: string | undefined, fallback: string): string {
    if (value !== undefined && value.length > 0) {
      return value;
    }
    return fallback;
  }

  private currentQuestion(): Question | null {
    if (this.questions.length === 0) {
      return null;
    }
    return this.questions[this.currentIndex];
  }

  private syncSelectedOption(): void {
    const question = this.currentQuestion();
    if (question === null) {
      this.selectedOption = '';
      this.optionA = '';
      this.optionB = '';
      this.optionC = '';
      this.optionD = '';
      return;
    }
    this.selectedOption = this.selectedAnswers.get(question.id) ?? '';
    this.optionA = question.options.A;
    this.optionB = question.options.B;
    this.optionC = question.options.C;
    this.optionD = question.options.D;
  }

  private saveAnswer(option: string): void {
    const question = this.currentQuestion();
    if (question === null) {
      return;
    }
    this.selectedAnswers.set(question.id, option);
    this.selectedOption = option;
  }

  private nextQuestion(): void {
    if (this.currentIndex < this.questions.length - 1) {
      this.currentIndex += 1;
      this.syncSelectedOption();
    }
  }

  private previousQuestion(): void {
    if (this.currentIndex > 0) {
      this.currentIndex -= 1;
      this.syncSelectedOption();
    }
  }

  private answeredCount(): number {
    return this.selectedAnswers.size;
  }

  private optionBackground(option: string): string {
    return this.selectedOption === option ? '#DBEAFE' : '#FFFFFF';
  }

  private optionFontColor(option: string): string {
    return this.selectedOption === option ? '#1D4ED8' : '#0F172A';
  }

  private optionText(option: string): string {
    const question = this.currentQuestion();
    if (question === null) {
      return '';
    }
    if (option === 'A') {
      return this.optionA;
    }
    if (option === 'B') {
      return this.optionB;
    }
    if (option === 'C') {
      return this.optionC;
    }
    if (option === 'D') {
      return this.optionD;
    }
    return '';
  }

  private buildRecordDetails(): QuizRecordDetail[] {
    const details: QuizRecordDetail[] = [];
    this.questions.forEach((question: Question) => {
      const selectedAnswer = this.selectedAnswers.get(question.id) ?? '';
      const detail: QuizRecordDetail = {
        questionId: question.id,
        questionText: question.question,
        userAnswer: selectedAnswer,
        correctAnswer: question.answer,
        analysis: question.analysis,
        category: question.category,
        difficulty: question.difficulty,
        knowledgePoint: question.knowledgePoint,
        year: question.year,
        source: question.source,
        isCorrect: selectedAnswer === question.answer
      };
      details.push(detail);
    });
    return details;
  }

  private submitQuiz(): void {
    if (this.answeredCount() === 0) {
      safeShowToast(this.getUIContext(), '请至少作答 1 题后再提交');
      return;
    }

    const details = this.buildRecordDetails();
    let correctCount: number = 0;
    details.forEach((detail: QuizRecordDetail) => {
      if (detail.isCorrect) {
        correctCount += 1;
      }
    });

    const params = safeGetParams<QuizRouteParams>(this.getUIContext(), {} as QuizRouteParams);
    const record = RecordService.saveRecord(correctCount, this.questions.length, details, {
      paperId: params.paperId ?? params.mode ?? 'unknown',
      paperTitle: params.paperTitle ?? this.quizTitle,
      paperMode: params.paperMode ?? params.mode ?? ''
    });
    const routeParams: ResultRouteParams = { recordId: record.id };
    safePushUrl(this.getUIContext(), 'pages/Result', routeParams);
  }

  private jumpToQuestion(index: number): void {
    if (index < 0 || index >= this.questions.length) {
      return;
    }
    this.currentIndex = index;
    this.syncSelectedOption();
  }

  private questionNumberBackground(question: Question, index: number): string {
    if (index === this.currentIndex) {
      return '#2563EB';
    }
    if ((this.selectedAnswers.get(question.id) ?? '').length > 0) {
      return '#DCFCE7';
    }
    return '#F8FAFC';
  }

  private questionNumberColor(question: Question, index: number): string {
    if (index === this.currentIndex) {
      return '#FFFFFF';
    }
    if ((this.selectedAnswers.get(question.id) ?? '').length > 0) {
      return '#166534';
    }
    return '#475569';
  }

  @Builder
  private OptionButton(option: string) {
    Row({ space: 12 }) {
      Text(option)
        .width(30)
        .height(30)
        .textAlign(TextAlign.Center)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.optionFontColor(option))
        .borderRadius(999)
        .backgroundColor(this.selectedOption === option ? '#BFDBFE' : '#E2E8F0')

      Text(this.optionText(option))
        .fontSize(16)
        .fontColor(this.optionFontColor(option))
        .layoutWeight(1)
        .maxLines(3)
    }
      .alignItems(VerticalAlign.Center)
      .width('100%')
      .padding(14)
      .backgroundColor(this.optionBackground(option))
      .borderRadius(18)
      .onClick(() => {
        this.saveAnswer(option);
      })
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Column({ space: 10 }) {
          Text(this.quizTitle)
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0F172A')
            .width('100%')

          Text(this.quizHint)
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

        if (this.questions.length === 0 || this.currentQuestion() === null) {
          Column({ space: 12 }) {
            Text('题库为空')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')

            Text(this.emptyQuestionHint())
              .fontSize(14)
              .fontColor('#64748B')
              .width('100%')

            Button(this.emptyQuestionActionText())
              .width('100%')
              .height(48)
              .backgroundColor('#0F172A')
              .fontColor('#FFFFFF')
              .borderRadius(16)
              .onClick(() => {
                this.navigateFromEmptyState();
              })
          }
          .padding(20)
          .borderRadius(24)
          .backgroundColor('#FFFFFF')
          .width('100%')
        } else {
          Row({ space: 12 }) {
            Column({ space: 4 }) {
              Text('作答进度')
                .fontSize(12)
                .fontColor('#64748B')
                .width('100%')
              Text(`${this.currentIndex + 1} / ${this.questions.length}`)
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor('#0F172A')
                .width('100%')
            }
            .layoutWeight(1)
            .padding(16)
            .borderRadius(22)
            .backgroundColor('#FFFFFF')

            Column({ space: 4 }) {
              Text('已完成')
                .fontSize(12)
                .fontColor('#64748B')
                .width('100%')
              Text(`${this.answeredCount()} 题`)
                .fontSize(24)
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

          Column({ space: 14 }) {
            Text(`第 ${this.currentIndex + 1} 题`)
              .fontSize(14)
              .fontColor('#2563EB')
              .fontWeight(FontWeight.Medium)
              .width('100%')

            Row({ space: 8 }) {
              Text(this.safeText(this.currentQuestion()!.category, '未分类'))
                .fontSize(12)
                .fontColor('#1D4ED8')
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .borderRadius(999)
                .backgroundColor('#DBEAFE')

              Text(this.safeText(this.currentQuestion()!.difficulty, '基础'))
                .fontSize(12)
                .fontColor('#166534')
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .borderRadius(999)
                .backgroundColor('#DCFCE7')

              Text(this.safeText(this.currentQuestion()!.year, '年份未标注'))
                .fontSize(12)
                .fontColor('#92400E')
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .borderRadius(999)
                .backgroundColor('#FEF3C7')
            }
            .width('100%')

            Text(this.currentQuestion()!.question)
              .fontSize(21)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')
              .width('100%')

            this.OptionButton('A')
            this.OptionButton('B')
            this.OptionButton('C')
            this.OptionButton('D')

            Text(`知识点：${this.safeText(this.currentQuestion()!.knowledgePoint, '未标注')}`)
              .fontSize(13)
              .fontColor('#64748B')
              .width('100%')
          }
          .padding(20)
          .borderRadius(24)
          .backgroundColor('#FFFFFF')
          .width('100%')

          Column({ space: 12 }) {
            Text('题目序号')
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')
              .width('100%')

            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.questions, (item: Question, index: number) => {
                Text(`${index + 1}`)
                  .width(44)
                  .height(38)
                  .textAlign(TextAlign.Center)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .margin({ right: 8, bottom: 8 })
                  .backgroundColor(this.questionNumberBackground(item, index))
                  .fontColor(this.questionNumberColor(item, index))
                  .borderRadius(14)
                  .onClick(() => {
                    this.jumpToQuestion(index);
                  })
              })
            }
            .width('100%')
          }
          .padding(18)
          .borderRadius(24)
          .backgroundColor('#FFFFFF')
          .width('100%')

          Row({ space: 12 }) {
            Button('上一题')
              .layoutWeight(1)
              .height(50)
              .type(ButtonType.Normal)
              .backgroundColor('#E2E8F0')
              .fontColor('#0F172A')
              .borderRadius(16)
              .onClick(() => {
                this.previousQuestion();
              })

            Button('下一题')
              .layoutWeight(1)
              .height(50)
              .backgroundColor('#2563EB')
              .fontColor('#FFFFFF')
              .borderRadius(16)
              .onClick(() => {
                this.nextQuestion();
              })
          }
          .width('100%')

          Button('提前交卷 / 提交并查看结果')
            .width('100%')
            .height(52)
            .backgroundColor('#0F172A')
            .fontColor('#FFFFFF')
            .borderRadius(18)
            .onClick(() => {
              this.submitQuiz();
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

export default Quiz;
