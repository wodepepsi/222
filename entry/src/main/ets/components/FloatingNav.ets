import { safePushUrl } from '../utils/SafeUiHelpers';
import { safeShowToast } from '../utils/SafeUiHelpers';
import { isLoggedIn } from '../utils/AuthGuard';

interface FloatingNavItem {
  label: string;
  shortLabel: string;
  route: string;
  bgColor: string;
  accentColor: string;
  loginRequired: boolean;
}

const MAIN_BUTTON_SIZE: number = 54;
const MAIN_BUTTON_FACE_SIZE: number = 40;
const MENU_ITEM_SIZE: number = 48;
const NAV_CONTAINER_WIDTH: number = 56;
const NAV_CONTAINER_HEIGHT: number = 420;
const MENU_ANIMATION_DURATION: number = 360;
const MENU_TRANSLATE_Y: number = 18;
const MENU_ITEM_STAGGER: number = 42;
const MENU_PANEL_CORNER: number = 28;

const NAV_ITEMS: FloatingNavItem[] = [
  { label: '首页', shortLabel: '首', route: 'pages/Index', bgColor: '#E0F2FE', accentColor: '#0369A1', loginRequired: false },
  { label: '试卷', shortLabel: '卷', route: 'pages/PaperCenter', bgColor: '#DBEAFE', accentColor: '#1D4ED8', loginRequired: true },
  { label: '错题', shortLabel: '错', route: 'pages/WrongBook', bgColor: '#DCFCE7', accentColor: '#15803D', loginRequired: true },
  { label: '分析', shortLabel: '析', route: 'pages/Analysis', bgColor: '#E0E7FF', accentColor: '#4338CA', loginRequired: true },
  { label: '排行', shortLabel: '排', route: 'pages/Ranking', bgColor: '#FDE68A', accentColor: '#B45309', loginRequired: true },
  { label: '记录', shortLabel: '记', route: 'pages/History', bgColor: '#FCE7F3', accentColor: '#BE185D', loginRequired: true }
];

@Component
export struct FloatingNav {
  currentPage: string = '';
  @State expanded: boolean = false;
  @State menuVisible: boolean = false;
  private collapseTimerId: number = -1;

  private isCurrent(route: string): boolean {
    return route === this.currentPage;
  }

  private navigate(item: FloatingNavItem): void {
    if (this.isCurrent(item.route)) {
      this.closeMenu();
      return;
    }
    if (item.loginRequired && !isLoggedIn()) {
      this.closeMenu();
      safeShowToast(this.getUIContext(), '请先输入昵称进入系统');
      return;
    }
    this.closeMenu();
    safePushUrl(this.getUIContext(), item.route);
  }

  private toggleExpanded(): void {
    if (this.expanded) {
      this.closeMenu();
      return;
    }
    this.openMenu();
  }

  private openMenu(): void {
    this.clearCollapseTimer();
    this.menuVisible = true;
    this.getUIContext().animateTo({
      duration: MENU_ANIMATION_DURATION,
      curve: Curve.EaseOut
    }, () => {
      this.expanded = true;
    });
  }

  private closeMenu(): void {
    this.clearCollapseTimer();
    this.getUIContext().animateTo({
      duration: MENU_ANIMATION_DURATION,
      curve: Curve.EaseOut
    }, () => {
      this.expanded = false;
    });
    this.collapseTimerId = setTimeout(() => {
      this.menuVisible = false;
      this.collapseTimerId = -1;
    }, MENU_ANIMATION_DURATION);
  }

  private clearCollapseTimer(): void {
    if (this.collapseTimerId < 0) {
      return;
    }
    clearTimeout(this.collapseTimerId);
    this.collapseTimerId = -1;
  }

  private menuItemDelay(index: number): number {
    if (this.expanded) {
      return index * MENU_ITEM_STAGGER;
    }
    return (NAV_ITEMS.length - index - 1) * 18;
  }

  aboutToDisappear(): void {
    this.clearCollapseTimer();
  }

  @Builder
  private AccentDot(color: string) {
    Circle()
      .width(6)
      .height(6)
      .fill(color)
  }

  @Builder
  private MainButtonFace() {
    Stack() {
      Circle()
        .width(MAIN_BUTTON_FACE_SIZE)
        .height(MAIN_BUTTON_FACE_SIZE)
        .fill(this.expanded ? '#182234' : '#1D4ED8')
        .stroke('#FFFFFF26')
        .strokeWidth(1)

      Circle()
        .width(30)
        .height(30)
        .fill('#FFFFFF14')
        .stroke('#FFFFFF20')
        .strokeWidth(1)

      Column({ space: 4 }) {
        Row({ space: 4 }) {
          this.AccentDot('#FFFFFF')
          this.AccentDot('#BFDBFE')
        }

        Row({ space: 4 }) {
          this.AccentDot('#93C5FD')
          this.AccentDot('#FFFFFF')
        }
      }
      .opacity(this.expanded ? 0 : 1)
      .scale({ x: this.expanded ? 0.72 : 1, y: this.expanded ? 0.72 : 1 })
      .rotate({ angle: this.expanded ? 90 : 0 })
      .animation({
        duration: MENU_ANIMATION_DURATION,
        curve: Curve.EaseOut
      })

      Text('×')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor('#FFFFFF')
        .opacity(this.expanded ? 1 : 0)
        .scale({ x: this.expanded ? 1 : 0.72, y: this.expanded ? 1 : 0.72 })
        .rotate({ angle: this.expanded ? 0 : -90 })
        .animation({
          duration: MENU_ANIMATION_DURATION,
          curve: Curve.EaseOut
        })
    }
    .rotate({ angle: this.expanded ? 45 : 0 })
    .animation({
      duration: MENU_ANIMATION_DURATION,
      curve: Curve.EaseOut
    })
  }

  @Builder
  private MenuItem(item: FloatingNavItem, index: number) {
    Button() {
      Column({ space: 1 }) {
        Text(item.shortLabel)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.isCurrent(item.route) ? '#FFFFFF' : item.accentColor)

        Text(item.label)
          .fontSize(10)
          .fontColor(this.isCurrent(item.route) ? '#E2E8F0' : '#475569')
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    }
    .type(ButtonType.Normal)
    .width(MENU_ITEM_SIZE)
    .height(MENU_ITEM_SIZE)
    .borderRadius(24)
    .backgroundColor(this.isCurrent(item.route) ? '#0F172A' : item.bgColor)
    .shadow({
      radius: 12,
      color: '#220F172A',
      offsetX: 0,
      offsetY: 5
    })
    .scale({ x: this.expanded ? 1 : 0.84, y: this.expanded ? 1 : 0.84 })
    .opacity(this.expanded ? 1 : 0)
    .translate({ x: 0, y: this.expanded ? 0 : MENU_TRANSLATE_Y })
    .animation({
      duration: MENU_ANIMATION_DURATION,
      curve: Curve.EaseOut,
      delay: this.menuItemDelay(index)
    })
    .enabled(this.expanded)
    .onClick(() => {
      this.navigate(item);
    })
  }

  build() {
    Column({ space: 10 }) {
      if (this.menuVisible) {
        Column({ space: 10 }) {
          ForEach(NAV_ITEMS, (item: FloatingNavItem, index: number) => {
            this.MenuItem(item, index)
          }, (item: FloatingNavItem) => item.route)
        }
        .padding({ left: 4, right: 4, top: 6, bottom: 4 })
        .borderRadius(MENU_PANEL_CORNER)
        .backgroundColor('#7AF8FAFC')
        .border({
          width: 1,
          color: '#B8FFFFFF'
        })
        .backdropBlur(24)
        .shadow({
          radius: 28,
          color: '#26111C2D',
          offsetX: 0,
          offsetY: 12
        })
        .opacity(this.expanded ? 1 : 0)
        .scale({ x: this.expanded ? 1 : 0.92, y: this.expanded ? 1 : 0.92 })
        .translate({ x: 0, y: this.expanded ? 0 : MENU_TRANSLATE_Y })
        .animation({
          duration: MENU_ANIMATION_DURATION,
          curve: Curve.EaseOut
        })
      }

      Button() {
        Stack() {
          Circle()
            .fill('#60BFDBFE')
            .width(this.expanded ? 62 : 50)
            .height(this.expanded ? 62 : 50)
            .blur(12)
            .opacity(this.expanded ? 0.95 : 0.45)
            .animation({
              duration: MENU_ANIMATION_DURATION,
              curve: Curve.EaseOut
            })

          Circle()
            .fill(this.expanded ? '#0F172A' : '#2563EB')
            .width(MAIN_BUTTON_SIZE)
            .height(MAIN_BUTTON_SIZE)
            .stroke('#FFFFFF28')
            .strokeWidth(1)

          Circle()
            .fill('#FFFFFF10')
            .width(46)
            .height(46)

          this.MainButtonFace()
        }
      }
      .type(ButtonType.Normal)
      .width(MAIN_BUTTON_SIZE)
      .height(MAIN_BUTTON_SIZE)
      .backgroundColor(Color.Transparent)
      .borderRadius(MAIN_BUTTON_SIZE / 2)
      .scale({ x: this.expanded ? 1.05 : 1, y: this.expanded ? 1.05 : 1 })
      .rotate({ angle: this.expanded ? 6 : 0 })
      .animation({
        duration: MENU_ANIMATION_DURATION,
        curve: Curve.EaseOut
      })
      .shadow({
        radius: 22,
        color: this.expanded ? '#33111827' : '#332563EB',
        offsetX: 0,
        offsetY: 10
      })
      .onClick(() => {
        this.toggleExpanded();
      })
    }
    .width(NAV_CONTAINER_WIDTH)
    .height(NAV_CONTAINER_HEIGHT)
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.End)
  }
}
