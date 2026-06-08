import common from '@ohos.app.ability.common';
import { formBindingData, formProvider } from '@kit.FormKit';
import { QuizRecord } from '../model/QuizRecord';
import { LocalDatabaseService } from './LocalDatabaseService';

export interface WidgetCardSnapshot {
  title: string;
  subtitle: string;
  questionCountLabel: string;
  questionCountValue: string;
  latestScoreLabel: string;
  latestScoreValue: string;
}

function describeError(err: Object): string {
  try {
    return JSON.stringify(err);
  } catch (_) {
    return `${err}`;
  }
}

function buildLatestScore(records: QuizRecord[]): string {
  if (records.length === 0) {
    return '暂无';
  }
  return `${records[0].score} 分`;
}

function buildFormData(): WidgetCardSnapshot {
  return WidgetCardService.buildSnapshot();
}

export class WidgetCardService {
  static init(context: common.Context): void {
    LocalDatabaseService.init(context);
  }

  static buildSnapshot(): WidgetCardSnapshot {
    const questions = LocalDatabaseService.loadQuestions();
    const records = LocalDatabaseService.loadRecords();

    return {
      title: '408 答题练习',
      subtitle: '题库与最近成绩一目了然',
      questionCountLabel: '题库题量',
      questionCountValue: `${questions.length}`,
      latestScoreLabel: '最近成绩',
      latestScoreValue: buildLatestScore(records)
    };
  }

  static async refreshPublishedForms(): Promise<void> {
    if (!LocalDatabaseService.isReady()) {
      return;
    }

    try {
      const runningForms = await formProvider.getPublishedRunningFormInfos();
      if (runningForms.length === 0) {
        return;
      }

      const formData = formBindingData.createFormBindingData(buildFormData());
      for (let i = 0; i < runningForms.length; i += 1) {
        try {
          await formProvider.updateForm(runningForms[i].formId, formData);
        } catch (err) {
          console.error(`Failed to update widget form ${runningForms[i].formId}: ${describeError(err as Object)}`);
        }
      }
    } catch (err) {
      console.error(`Failed to refresh widget forms: ${describeError(err as Object)}`);
    }
  }
}
