import { FloatingNav } from '../components/FloatingNav';
import common from '@ohos.app.ability.common';
import { AppState } from '../store/AppState';
import { HandAwarenessService } from '../services/HandAwarenessService';
import { BackendSyncService, BackendUser } from '../services/BackendSyncService';
import { safePushUrl, safeShowToast } from '../utils/SafeUiHelpers';

const FLOATING_NAV_WIDTH: number = 56;
const FLOATING_NAV_HEIGHT: number = 420;
const FLOATING_NAV_MARGIN: number = 12;
const FLOATING_NAV_BOTTOM: number = 92;
const FLOATING_NAV_MIN_TOP: number = 220;
const FLOATING_NAV_SWITCH_ANIMATION_DURATION: number = 280;

@Entry
@Component
struct Index {
  @State nickname: string = AppState.currentUser.nickname;
  @State currentUserId: number = AppState.currentUser.id;
  @State currentUserNickname: string = AppState.currentUser.nickname;
  @State leftHandMode: boolean = AppState.leftHandMode;
  @State floatingNavVisible: boolean = AppState.floatingNavVisible;
  @State autoHandDetectionEnabled: boolean = AppState.autoHandDetectionEnabled;
  @State detectedHandStatus: string = AppState.detectedHandStatus;
  @State handDetectionRefreshing: boolean = false;
  @State userStatusText: string = '请输入昵称后进入系统';
  @State userRefreshing: boolean = false;
  @State windowWidth: number = AppState.windowWidth;
  @State windowHeight: number = AppState.windowHeight;

  private refreshHomeState(): void {
    AppState.hydrateFromPersistence();
    this.nickname = AppState.currentUser.nickname;
    this.currentUserId = AppState.currentUser.id;
    this.currentUserNickname = AppState.currentUser.nickname;
    this.leftHandMode = AppState.leftHandMode;
    this.floatingNavVisible = AppState.floatingNavVisible;
    this.autoHandDetectionEnabled = AppState.autoHandDetectionEnabled;
    this.detectedHandStatus = AppState.detectedHandStatus;
    this.windowWidth = AppState.windowWidth;
    this.windowHeight = AppState.windowHeight;
  }

  aboutToAppear(): void {
    this.refreshHomeState();
  }

  onPageShow(): void {
    this.refreshHomeState();
    void this.restoreAutoHandDetectionIfNeeded();
  }

  onPageHide(): void {
    HandAwarenessService.stopOperatingHandSubscription();
  }

  aboutToDisappear(): void {
    HandAwarenessService.stopOperatingHandSubscription();
  }

  private syncNickname(): void {
    AppState.updateNickname(this.nickname);
  }

  private buildErrorText(err: Object): string {
    try {
      return JSON.stringify(err);
    } catch (_) {
      return `${err}`;
    }
  }

  private saveCurrentNicknameAsBackendUser(): void {
    const nickname = this.nickname.trim();
    if (nickname.length === 0) {
      safeShowToast(this.getUIContext(), '请先输入昵称');
      return;
    }
    this.userRefreshing = true;
    this.userStatusText = '正在登录';
    BackendSyncService.saveUser(nickname, 'App 昵称用户')
      .then((user: BackendUser) => {
        AppState.setCurrentUser(user.id, user.nickname, user.loginProvider);
        this.nickname = user.nickname;
        this.currentUserId = user.id;
        this.currentUserNickname = user.nickname;
        this.userRefreshing = false;
        this.userStatusText = '已登录';
        safeShowToast(this.getUIContext(), '登录成功');
      })
      .catch((err: Object) => {
        this.userRefreshing = false;
        this.userStatusText = `登录失败：${this.buildErrorText(err)}`;
      });
  }

  private logoutCurrentUser(): void {
    AppState.clearCurrentUser();
    this.nickname = '';
    this.currentUserId = 0;
    this.currentUserNickname = '';
    this.userStatusText = '已退出，请重新输入昵称登录';
    safeShowToast(this.getUIContext(), '已退出登录');
  }

  private syncHandMode(): void {
    if (this.autoHandDetectionEnabled) {
      return;
    }
    this.setLeftHandModeWithAnimation(!this.leftHandMode);
  }

  private syncFloatingNavVisible(): void {
    AppState.toggleFloatingNavVisible();
    this.floatingNavVisible = AppState.floatingNavVisible;
  }

  private navigate(url: string): void {
    safePushUrl(this.getUIContext(), url);
  }

  private navigateAfterLogin(url: string): void {
    if (this.currentUserId === 0) {
      safeShowToast(this.getUIContext(), '请先输入昵称进入系统');
      return;
    }
    this.navigate(url);
  }

  private getHostAbilityContext(): common.UIAbilityContext | null {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return null;
    }
    return hostContext as common.UIAbilityContext;
  }

  private setLeftHandModeWithAnimation(enabled: boolean): void {
    if (this.leftHandMode === enabled) {
      AppState.setLeftHandMode(enabled);
      return;
    }
    this.getUIContext().animateTo({
      duration: FLOATING_NAV_SWITCH_ANIMATION_DURATION,
      curve: Curve.EaseInOut
    }, () => {
      AppState.setLeftHandMode(enabled);
      this.leftHandMode = enabled;
    });
  }

  private updateDetectedHandStatus(status: string): void {
    AppState.setDetectedHandStatus(status);
    this.detectedHandStatus = status;
  }

  private handleDetectedHandStatus(status: string): void {
    if (status === 'unknown') {
      this.handDetectionRefreshing = true;
      if (this.detectedHandStatus === 'unknown') {
        this.updateDetectedHandStatus('unknown');
      }
      return;
    }
    this.handDetectionRefreshing = false;
    this.updateDetectedHandStatus(status);
    this.setLeftHandModeWithAnimation(status === 'left');
  }

  private disableAutoHandDetection(showToast: boolean): void {
    HandAwarenessService.stopOperatingHandSubscription();
    AppState.setAutoHandDetectionEnabled(false);
    this.autoHandDetectionEnabled = false;
    this.handDetectionRefreshing = false;
    this.updateDetectedHandStatus('unknown');
    if (showToast) {
      safeShowToast(this.getUIContext(), '已关闭自动左右手识别，当前恢复为手动切换');
    }
  }

  private async enableAutoHandDetection(): Promise<void> {
    const hostContext = this.getHostAbilityContext();
    if (hostContext === null) {
      safeShowToast(this.getUIContext(), '当前页面上下文不可用，暂时无法开启自动识别');
      return;
    }

    const permissionState = await HandAwarenessService.requestHandAwarenessPermissions(hostContext);
    if (!permissionState.motionGranted && !permissionState.gestureGranted) {
      this.disableAutoHandDetection(false);
      safeShowToast(this.getUIContext(), '未获得运动感知权限，已回退为手动切换');
      return;
    }

    const source = HandAwarenessService.startBestEffortSubscription((status: string): void => {
      this.handleDetectedHandStatus(status);
    });
    if (source === 'none') {
      this.disableAutoHandDetection(false);
      safeShowToast(this.getUIContext(), '当前设备暂不支持自动左右手识别，已回退为手动切换');
      return;
    }

    AppState.setAutoHandDetectionEnabled(true);
    this.autoHandDetectionEnabled = true;
    this.handleDetectedHandStatus(HandAwarenessService.getRecentOperatingHandStatus());
    safeShowToast(this.getUIContext(), '已开启自动左右手识别');
  }

  private async toggleAutoHandDetection(): Promise<void> {
    if (this.autoHandDetectionEnabled) {
      this.disableAutoHandDetection(true);
      return;
    }
    await this.enableAutoHandDetection();
  }

  private async restoreAutoHandDetectionIfNeeded(): Promise<void> {
    if (!this.autoHandDetectionEnabled) {
      return;
    }
    const hostContext = this.getHostAbilityContext();
    if (hostContext === null) {
      return;
    }
    const permissionState = HandAwarenessService.getPermissionGrantState(hostContext);
    if (!permissionState.motionGranted && !permissionState.gestureGranted) {
      this.disableAutoHandDetection(false);
      return;
    }
    const source = HandAwarenessService.startBestEffortSubscription((status: string): void => {
      this.handleDetectedHandStatus(status);
    });
    if (source === 'none') {
      this.disableAutoHandDetection(false);
      return;
    }
    this.handleDetectedHandStatus(HandAwarenessService.getRecentOperatingHandStatus());
  }

  private floatingNavX(): number {
    if (this.leftHandMode) {
      return FLOATING_NAV_MARGIN;
    }
    const nextX = this.windowWidth - FLOATING_NAV_WIDTH - FLOATING_NAV_MARGIN;
    return nextX > FLOATING_NAV_MARGIN ? nextX : FLOATING_NAV_MARGIN;
  }

  private floatingNavY(): number {
    const nextY = this.windowHeight - FLOATING_NAV_HEIGHT - FLOATING_NAV_BOTTOM;
    return nextY > FLOATING_NAV_MIN_TOP ? nextY : FLOATING_NAV_MIN_TOP;
  }

  private floatingNavStatusText(): string {
    if (!this.floatingNavVisible) {
      return '\u60ac\u6d6e\u5bfc\u822a\u5df2\u9690\u85cf';
    }
    return this.leftHandMode ? '\u5de6\u624b\u60ac\u6d6e\u5bfc\u822a' : '\u53f3\u624b\u60ac\u6d6e\u5bfc\u822a';
  }

  private floatingNavLayoutText(): string {
    if (!this.floatingNavVisible) {
      return '\u5df2\u5173\u95ed';
    }
    return this.leftHandMode ? '\u5de6\u4fa7\u4e2d\u4e0b' : '\u53f3\u4fa7\u4e2d\u4e0b';
  }

  private autoHandDisplayText(): string {
    if (!this.autoHandDetectionEnabled) {
      return '手动切换';
    }
    if (this.detectedHandStatus === 'left') {
      return this.handDetectionRefreshing ? '自动识别：左手更新中' : '自动识别：左手';
    }
    if (this.detectedHandStatus === 'right') {
      return this.handDetectionRefreshing ? '自动识别：右手更新中' : '自动识别：右手';
    }
    return this.handDetectionRefreshing ? '自动识别准备中' : '自动识别已开启';
  }

  private autoHandHintDisplayText(): string {
    if (!this.autoHandDetectionEnabled) {
      return '未开启自动识别时，可手动切换悬浮导航到左手或右手位置。';
    }
    if (this.handDetectionRefreshing) {
      if (this.detectedHandStatus === 'left') {
        return '检测到换手动作，等待系统确认中，当前先保持左侧悬浮导航。';
      }
      if (this.detectedHandStatus === 'right') {
        return '检测到换手动作，等待系统确认中，当前先保持右侧悬浮导航。';
      }
      return '已开启自动识别，换手后请稍等系统返回稳定结果。';
    }
    if (this.detectedHandStatus === 'left') {
      return '已识别为左手握持或操作，悬浮导航会优先停靠左侧。';
    }
    if (this.detectedHandStatus === 'right') {
      return '已识别为右手握持或操作，悬浮导航会优先停靠右侧。';
    }
    return '已开启自动识别，等待系统返回左右手状态。';
  }

  build() {
    Stack() {
      Scroll() {
        Column({ space: 18 }) {
          Column({ space: 12 }) {
            Text('\u8ba1\u7b97\u673a\u8003\u7814 408 \u7b54\u9898\u7cfb\u7edf')
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
              .width('100%')

            Text('面向 408 考研训练的试卷练习、错题复盘、成绩分析与排行展示应用。')
              .fontSize(14)
              .fontColor('#E2E8F0')
              .width('100%')

            Row({ space: 10 }) {
              Text('408题库训练')
                .fontSize(12)
                .fontColor('#E2E8F0')
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .borderRadius(999)
                .backgroundColor('#1E293B')

              Text(this.floatingNavStatusText())
                .fontSize(12)
                .fontColor('#0F172A')
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .borderRadius(999)
                .backgroundColor('#F8FAFC')

              Text(this.autoHandDisplayText())
                .fontSize(12)
                .fontColor('#0F172A')
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .borderRadius(999)
                .backgroundColor('#DBEAFE')
            }
            .width('100%')
          }
          .padding(22)
          .borderRadius(30)
          .linearGradient({
            angle: 135,
            colors: [['#0F172A', 0], ['#1D4ED8', 0.58], ['#38BDF8', 1]]
          })
          .width('100%')

          Button('演示配置')
            .width('100%')
            .height(46)
            .type(ButtonType.Normal)
            .backgroundColor('#F1F5F9')
            .fontColor('#475569')
            .borderRadius(16)
            .onClick(() => {
              this.navigate('pages/Import');
            })

          Column({ space: 12 }) {
            Column({ space: 4 }) {
              Text(this.currentUserId > 0 ? '欢迎回来' : '昵称登录')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor('#0F172A')
                .width('100%')

              Text(this.currentUserId > 0 ? this.currentUserNickname : '输入昵称即可进入系统')
                .fontSize(12)
                .fontColor(this.currentUserId > 0 ? '#047857' : '#64748B')
                .width('100%')
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')

            if (this.currentUserId === 0) {
              TextInput({ placeholder: '\u8bf7\u8f93\u5165\u6635\u79f0', text: this.nickname })
                .backgroundColor('#F8FAFC')
                .height(52)
                .borderRadius(18)
                .onChange((value: string) => {
                  this.nickname = value;
                  this.syncNickname();
                })

              Button('进入系统')
                .width('100%')
                .height(46)
                .type(ButtonType.Normal)
                .backgroundColor('#ECFDF5')
                .fontColor('#047857')
                .borderRadius(16)
                .enabled(!this.userRefreshing)
                .onClick(() => {
                  this.saveCurrentNicknameAsBackendUser();
                })
            } else {
              Button('退出登录')
                .width('100%')
                .height(46)
                .type(ButtonType.Normal)
                .backgroundColor('#F8FAFC')
                .fontColor('#475569')
                .borderRadius(16)
                .onClick(() => {
                  this.logoutCurrentUser();
                })
            }

            Text(this.userStatusText)
              .fontSize(12)
              .fontColor(this.userStatusText.includes('失败') ? '#B42318' : '#64748B')
              .width('100%')

            Text('登录后可进行试卷练习、查看个人错题和作答记录。')
              .fontSize(12)
              .fontColor('#64748B')
              .width('100%')
          }
          .padding(18)
          .borderRadius(24)
          .backgroundColor('#FFFFFF')
          .width('100%')

          if (this.currentUserId === 0) {
            Column({ space: 10 }) {
              Text('登录后开始学习')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor('#0F172A')
                .width('100%')

              Text('输入昵称进入系统后，可使用试卷练习、错题复盘、作答记录和成绩排行。')
                .fontSize(13)
                .fontColor('#64748B')
                .width('100%')
            }
            .padding(18)
            .borderRadius(24)
            .backgroundColor('#FFFFFF')
            .width('100%')
          } else {
            Column({ space: 12 }) {
              Text('学习入口')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor('#0F172A')
                .width('100%')

              Button('试卷中心')
                .width('100%')
                .height(54)
                .backgroundColor('#0F172A')
                .fontColor('#FFFFFF')
                .borderRadius(18)
                .onClick(() => {
                  this.navigateAfterLogin('pages/PaperCenter');
                })

              Row({ space: 12 }) {
                Button('错题本')
                  .layoutWeight(1)
                  .height(50)
                  .type(ButtonType.Normal)
                  .backgroundColor('#FFF1F2')
                  .fontColor('#B42318')
                  .borderRadius(16)
                  .onClick(() => {
                    this.navigateAfterLogin('pages/WrongBook');
                  })

                Button('\u4f5c\u7b54\u8bb0\u5f55')
                  .layoutWeight(1)
                  .height(50)
                  .type(ButtonType.Normal)
                  .backgroundColor('#ECFCCB')
                  .fontColor('#3F6212')
                  .borderRadius(16)
                  .onClick(() => {
                    this.navigateAfterLogin('pages/History');
                  })
              }
              .width('100%')

              Button('学习分析')
                .width('100%')
                .height(50)
                .type(ButtonType.Normal)
                .backgroundColor('#DBEAFE')
                .fontColor('#1D4ED8')
                .borderRadius(16)
                .onClick(() => {
                  this.navigateAfterLogin('pages/Analysis');
                })

              Button('成绩排行')
                .width('100%')
                .height(50)
                .type(ButtonType.Normal)
                .backgroundColor('#FEF3C7')
                .fontColor('#B45309')
                .borderRadius(16)
                .onClick(() => {
                  this.navigateAfterLogin('pages/Ranking');
                })
            }
            .padding(18)
            .borderRadius(24)
            .backgroundColor('#FFFFFF')
            .width('100%')
          }

          Column({ space: 12 }) {
            Text('\u4f7f\u7528\u504f\u597d')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')
              .width('100%')

            Text('\u9996\u9875\u652f\u6301\u60ac\u6d6e\u5bfc\u822a\u4f4d\u7f6e\u548c\u663e\u793a\u72b6\u6001\u8c03\u6574\u3002\u5176\u4ed6\u9875\u9762\u4fdd\u6301\u5e38\u89c4\u5168\u5c4f\u5e03\u5c40\uff0c\u4fdd\u8bc1\u7b54\u9898\u6d41\u7a0b\u6e05\u6670\u7a33\u5b9a\u3002')
              .fontSize(13)
              .fontColor('#475569')
              .width('100%')

            Column({ space: 8 }) {
              Row() {
                Text('自动识别握持手')
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#0F172A')

                Blank()

                Text(this.autoHandDisplayText())
                  .fontSize(12)
                  .fontColor('#1D4ED8')
                  .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                  .borderRadius(999)
                  .backgroundColor('#DBEAFE')
              }
              .width('100%')

              Text(this.autoHandHintDisplayText())
                .fontSize(12)
                .fontColor('#64748B')
                .width('100%')

              Button(this.autoHandDetectionEnabled ? '关闭自动识别' : '开启自动识别')
                .width('100%')
                .height(48)
                .type(ButtonType.Normal)
                .backgroundColor(this.autoHandDetectionEnabled ? '#DBEAFE' : '#E0F2FE')
                .fontColor('#0F172A')
                .borderRadius(16)
                .onClick(() => {
                  void this.toggleAutoHandDetection();
                })
            }
            .padding(16)
            .borderRadius(20)
            .backgroundColor('#F8FAFC')
            .width('100%')

            Row({ space: 12 }) {
              Column({ space: 4 }) {
                Text('\u5f53\u524d\u72b6\u6001')
                  .fontSize(12)
                  .fontColor('#64748B')
                Text(this.floatingNavLayoutText())
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#0F172A')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Button(this.leftHandMode ? '\u5207\u6362\u5230\u53f3\u624b\u60ac\u6d6e\u5bfc\u822a' : '\u5207\u6362\u5230\u5de6\u624b\u60ac\u6d6e\u5bfc\u822a')
                .layoutWeight(1)
                .type(ButtonType.Normal)
                .height(48)
                .backgroundColor(this.autoHandDetectionEnabled ? '#E2E8F0' : '#F8FAFC')
                .fontColor(this.autoHandDetectionEnabled ? '#94A3B8' : '#0F172A')
                .borderRadius(16)
                .enabled(!this.autoHandDetectionEnabled)
                .opacity(this.autoHandDetectionEnabled ? 0.65 : 1)
                .onClick(() => {
                  this.syncHandMode();
                })
            }
            .width('100%')

            Button(this.floatingNavVisible ? '\u9690\u85cf\u60ac\u6d6e\u5bfc\u822a' : '\u663e\u793a\u60ac\u6d6e\u5bfc\u822a')
              .width('100%')
              .height(48)
              .type(ButtonType.Normal)
              .backgroundColor('#E2E8F0')
              .fontColor('#0F172A')
              .borderRadius(16)
              .onClick(() => {
                this.syncFloatingNavVisible();
              })
          }
          .padding(18)
          .borderRadius(24)
          .backgroundColor('#FFFFFF')
          .width('100%')
        }
        .padding({ top: 20, right: 20, bottom: 140, left: 20 })
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#EEF4FF')

      if (this.floatingNavVisible) {
        FloatingNav({ currentPage: 'pages/Index' })
          .position({ x: this.floatingNavX(), y: this.floatingNavY() })
          .animation({
            duration: FLOATING_NAV_SWITCH_ANIMATION_DURATION,
            curve: Curve.EaseInOut
          })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#EEF4FF')
  }
}
