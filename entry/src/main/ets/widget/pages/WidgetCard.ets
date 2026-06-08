class WidgetStorageData {
  title: string = '\u0034\u0030\u0038 \u7b54\u9898\u7ec3\u4e60';
  subtitle: string = '\u9898\u5e93\u4e0e\u6700\u8fd1\u6210\u7ee9\u4e00\u76ee\u4e86\u7136';
  questionCountLabel: string = '\u9898\u5e93\u9898\u91cf';
  questionCountValue: string = '0';
  latestScoreLabel: string = '\u6700\u8fd1\u6210\u7ee9';
  latestScoreValue: string = '\u6682\u65e0';
}

const widgetStorage = new LocalStorage(new WidgetStorageData());

@Entry(widgetStorage)
@Component
struct WidgetCard {
  @LocalStorageProp('title') title: string = '\u0034\u0030\u0038 \u7b54\u9898\u7ec3\u4e60';
  @LocalStorageProp('subtitle') subtitle: string = '\u9898\u5e93\u4e0e\u6700\u8fd1\u6210\u7ee9\u4e00\u76ee\u4e86\u7136';
  @LocalStorageProp('questionCountLabel') questionCountLabel: string = '\u9898\u5e93\u9898\u91cf';
  @LocalStorageProp('questionCountValue') questionCountValue: string = '0';
  @LocalStorageProp('latestScoreLabel') latestScoreLabel: string = '\u6700\u8fd1\u6210\u7ee9';
  @LocalStorageProp('latestScoreValue') latestScoreValue: string = '\u6682\u65e0';

  private readonly actionType: string = 'router';
  private readonly abilityName: string = 'EntryAbility';

  private quizTargetPage(): string {
    return 'pages/PaperCenter';
  }

  @Builder
  private StatBlock(label: string, value: string, bgColor: string, valueColor: string, targetPage: string) {
    FormLink({
      action: this.actionType,
      abilityName: this.abilityName,
      params: {
        targetPage
      }
    }) {
      Column({ space: 2 }) {
        Text(label)
          .fontSize(10)
          .fontColor('#5B6475')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Text(value)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(valueColor)
          .maxLines(1)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 10, right: 10, top: 8, bottom: 8 })
      .borderRadius(14)
      .backgroundColor(bgColor)
    }
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  private ActionButton(label: string, targetPage: string, bgColor: string, fontColor: string) {
    FormLink({
      action: this.actionType,
      abilityName: this.abilityName,
      params: {
        targetPage
      }
    }) {
      Text(label)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(fontColor)
        .maxLines(1)
        .textAlign(TextAlign.Center)
        .width('100%')
        .padding({ top: 8, bottom: 8 })
        .backgroundColor(bgColor)
        .borderRadius(14)
    }
    .width('100%')
    .layoutWeight(1)
  }

  build() {
    Column({ space: 8 }) {
      FormLink({
        action: this.actionType,
        abilityName: this.abilityName,
        params: {
          targetPage: 'pages/Index'
        }
      }) {
        Column({ space: 2 }) {
          Text(this.title)
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0F172A')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')

          Text(this.subtitle)
            .fontSize(10)
            .fontColor('#475569')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')

      Row({ space: 8 }) {
        this.StatBlock(this.questionCountLabel, this.questionCountValue, '#DBEAFE', '#1D4ED8', 'pages/PaperCenter')
        this.StatBlock(this.latestScoreLabel, this.latestScoreValue, '#DCFCE7', '#166534', 'pages/History')
      }
      .width('100%')

      Row({ space: 8 }) {
        this.ActionButton('开始训练', this.quizTargetPage(), '#0F172A', '#FFFFFF')
        this.ActionButton('查看记录', 'pages/History', '#E2E8F0', '#0F172A')
      }
      .width('100%')
    }
    .height('100%')
    .width('100%')
    .padding(12)
    .backgroundColor('#F8FAFC')
    .borderRadius(24)
  }
}
