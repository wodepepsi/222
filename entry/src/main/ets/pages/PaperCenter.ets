import { Question } from '../model/Question';
import { BackendPaper, BackendSyncService } from '../services/BackendSyncService';
import { AppState } from '../store/AppState';
import { safePushUrl, safeShowToast } from '../utils/SafeUiHelpers';
import { isLoggedIn } from '../utils/AuthGuard';

interface QuizStartParams {
  mode?: string;
  paperId?: string;
  paperTitle?: string;
  paperMode?: string;
}

@Entry
@Component
struct PaperCenter {
  @State backendPapers: BackendPaper[] = [];
  @State backendStatusText: string = '正在准备试卷库';
  @State backendReady: boolean = false;
  @State loggedIn: boolean = false;

  aboutToAppear(): void {
    this.loggedIn = isLoggedIn();
    if (!this.loggedIn) {
      this.backendStatusText = '请先在首页输入昵称进入系统';
      return;
    }
    this.refreshBackendPapers();
  }

  private refreshBackendPapers(): void {
    if (!this.loggedIn) {
      safeShowToast(this.getUIContext(), '请先输入昵称进入系统');
      return;
    }
    this.backendStatusText = '正在加载试卷库';
    this.backendReady = false;
    BackendSyncService.fetchPapers()
      .then((papers: BackendPaper[]) => {
        this.backendPapers = papers;
        this.backendReady = true;
        this.backendStatusText = `已加载 ${papers.length} 个训练入口`;
      })
      .catch((err: Object) => {
        this.backendPapers = [];
        this.backendReady = false;
        this.backendStatusText = `试卷库暂不可用：${this.buildErrorText(err)}`;
      });
  }

  private buildErrorText(err: Object): string {
    try {
      return JSON.stringify(err);
    } catch (_) {
      return `${err}`;
    }
  }

  private startBackendPaper(paper: BackendPaper): void {
    if (!this.loggedIn) {
      safeShowToast(this.getUIContext(), '请先输入昵称进入系统');
      return;
    }
    if (paper.questionCount === 0) {
      safeShowToast(this.getUIContext(), '当前试卷暂无可用题目');
      return;
    }

    this.backendStatusText = `正在生成：${paper.title}`;
    BackendSyncService.generatePaper(paper, AppState.currentUser.id, AppState.currentUser.nickname)
      .then((questions: Question[]) => {
        if (questions.length === 0) {
          safeShowToast(this.getUIContext(), '本次组卷没有可用题目');
          this.backendStatusText = '本次组卷没有可用题目';
          return;
        }

        AppState.setActivePaperQuestions(questions);
        const params: QuizStartParams = {
          mode: 'backend-paper',
          paperId: paper.paperId !== undefined ? `${paper.paperId}` : paper.id,
          paperTitle: paper.title,
          paperMode: paper.mode ?? ''
        };
        this.backendStatusText = `组卷成功，共 ${questions.length} 题`;
        safePushUrl(this.getUIContext(), 'pages/Quiz', params);
      })
      .catch((err: Object) => {
        this.backendStatusText = `组卷失败：${this.buildErrorText(err)}`;
        safeShowToast(this.getUIContext(), '组卷失败，请稍后重试');
      });
  }

  @Builder
  private BackendPaperCard(paper: BackendPaper) {
    Column({ space: 10 }) {
      Row() {
        Text(paper.title)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#0F172A')

        Blank()

        Text(`${paper.questionCount} 题`)
          .fontSize(12)
          .fontColor('#047857')
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(999)
          .backgroundColor('#D1FAE5')
      }
      .width('100%')

      Text(paper.description)
        .fontSize(13)
        .fontColor('#64748B')
        .width('100%')

      Text(paper.mode === 'weakness' ? '规则：根据错题与薄弱知识点生成' : '类型：固定训练卷')
        .fontSize(12)
        .fontColor('#047857')
        .width('100%')

      Button('开始训练')
        .width('100%')
        .height(46)
        .backgroundColor(paper.questionCount > 0 ? '#047857' : '#CBD5E1')
        .fontColor('#FFFFFF')
        .borderRadius(16)
        .onClick(() => {
          this.startBackendPaper(paper);
        })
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
          Text('试卷中心')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0F172A')
            .width('100%')

          Text('面向 408 考研训练选择模拟卷、专项卷或薄弱项强化练习。')
            .fontSize(14)
            .fontColor('#475569')
            .width('100%')
        }
        .padding(20)
        .borderRadius(28)
        .linearGradient({
          angle: 135,
          colors: [['#E0F2FE', 0], ['#ECFDF5', 0.58], ['#F8FAFC', 1]]
        })
        .width('100%')

        if (!this.loggedIn) {
          Column({ space: 12 }) {
            Text('请先登录')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')

            Text('返回首页输入昵称后，即可进入试卷中心开始训练。')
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
          Row() {
            Text('训练试卷')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor('#047857')

            Blank()

            Button('重新加载')
              .type(ButtonType.Normal)
              .height(34)
              .backgroundColor('#D1FAE5')
              .fontColor('#047857')
              .borderRadius(999)
              .onClick(() => {
                this.refreshBackendPapers();
                safeShowToast(this.getUIContext(), '正在重新加载试卷');
              })
          }
          .width('100%')

          Text(this.backendStatusText)
            .fontSize(13)
            .fontColor('#047857')
            .width('100%')

          Text('试卷会根据当前题库与训练规则生成，适合模拟练习和专项复盘。')
            .fontSize(12)
            .fontColor('#64748B')
            .width('100%')
        }
        .padding(18)
        .borderRadius(24)
        .backgroundColor('#FFFFFF')
        .width('100%')

        if (this.backendPapers.length > 0) {
          Column({ space: 12 }) {
            ForEach(this.backendPapers, (paper: BackendPaper) => {
              this.BackendPaperCard(paper)
            })
          }
          .width('100%')
        } else {
          Column({ space: 12 }) {
            Text(this.backendReady ? '当前暂无试卷' : '试卷库暂不可用')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')

            Text(this.backendReady ? '题库准备完成后，这里会展示可训练的试卷。' : '请稍后重试，或确认训练服务已开启。')
              .fontSize(14)
              .fontColor('#64748B')
              .width('100%')

            Button('重新加载试卷')
              .width('100%')
              .height(48)
              .backgroundColor('#047857')
              .fontColor('#FFFFFF')
              .borderRadius(16)
              .onClick(() => {
                this.refreshBackendPapers();
              })
          }
          .padding(20)
          .borderRadius(24)
          .backgroundColor('#FFFFFF')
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

export default PaperCenter;
