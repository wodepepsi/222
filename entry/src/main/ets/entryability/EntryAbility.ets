import UIAbility from '@ohos.app.ability.UIAbility';
import { Want } from '@kit.AbilityKit';
import window from '@ohos.window';
import { LocalDatabaseService } from '../services/LocalDatabaseService';
import { CompressedQuestionBankService } from '../services/CompressedQuestionBankService';
import { QuestionBankService } from '../services/QuestionBankService';
import { AppState } from '../store/AppState';
import { WidgetCardService } from '../services/WidgetCardService';
import { HandAwarenessService } from '../services/HandAwarenessService';

interface NormalizedWindowSize {
  width: number;
  height: number;
}

function normalizeWindowSize(windowRect: window.Rect, density: number): NormalizedWindowSize {
  if (density <= 0) {
    return {
      width: windowRect.width,
      height: windowRect.height
    };
  }

  return {
    width: Math.round(windowRect.width / density),
    height: Math.round(windowRect.height / density)
  };
}

function describeError(err: Object): string {
  try {
    return JSON.stringify(err);
  } catch (_) {
    return `${err}`;
  }
}

function resolveTargetPage(want?: Want): string {
  const targetPage = want?.parameters?.targetPage;
  if (typeof targetPage === 'string' && (
    targetPage === 'pages/PaperCenter'
    || targetPage === 'pages/Quiz'
    || targetPage === 'pages/History'
    || targetPage === 'pages/Ranking'
    || targetPage === 'pages/WrongBook'
    || targetPage === 'pages/Analysis'
    || targetPage === 'pages/Import'
  )) {
    return targetPage;
  }
  return 'pages/Index';
}

export default class EntryAbility extends UIAbility {
  private windowStageRef: window.WindowStage | null = null;
  private targetPage: string = 'pages/Index';

  onCreate(want: Want): void {
    this.targetPage = resolveTargetPage(want);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    this.windowStageRef = windowStage;
    LocalDatabaseService.init(this.context);
    QuestionBankService.init(this.context);
    CompressedQuestionBankService.init(this.context);
    WidgetCardService.init(this.context);
    HandAwarenessService.init(this.context);
    AppState.hydrateFromPersistence();

    try {
      const mainWindow = windowStage.getMainWindowSync();
      const windowProperties = mainWindow.getWindowProperties();
      const densityInfo = mainWindow.getWindowDensityInfo();
      const density = densityInfo.customDensity > 0 ? densityInfo.customDensity : densityInfo.defaultDensity;
      const normalizedSize = normalizeWindowSize(windowProperties.windowRect, density);
      AppState.setWindowRect(normalizedSize.width, normalizedSize.height);
    } catch (err) {
      console.error(`Failed to get window info: ${describeError(err as Object)}`);
    }

    windowStage.loadContent(this.targetPage, (err) => {
      if (err.code) {
        console.error(`Failed to load the content. Cause: ${describeError(err as Object)}`);
      }
    });
  }

  onNewWant(want: Want): void {
    this.targetPage = resolveTargetPage(want);
    if (this.windowStageRef === null) {
      return;
    }

    this.windowStageRef.loadContent(this.targetPage, (err) => {
      if (err.code) {
        console.error(`Failed to load the content. Cause: ${describeError(err as Object)}`);
      }
    });
  }
}
