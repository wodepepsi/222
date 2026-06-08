import { QuizRecord, QuizRecordDetail } from '../model/QuizRecord';
import { AppState } from '../store/AppState';
import { BackendSyncService } from './BackendSyncService';
import { LocalDatabaseService } from './LocalDatabaseService';
import { WidgetCardService } from './WidgetCardService';

export interface RecordPaperInfo {
  paperId?: string;
  paperTitle?: string;
  paperMode?: string;
}

function describeError(err: Object): string {
  try {
    return JSON.stringify(err);
  } catch (_) {
    return `${err}`;
  }
}

export class RecordService {
  static saveRecord(correctCount: number, totalCount: number, details: QuizRecordDetail[], paperInfo?: RecordPaperInfo): QuizRecord {
    const score = Math.round((correctCount / totalCount) * 100);
    const record: QuizRecord = {
      id: Date.now(),
      userId: AppState.currentUser.id,
      nickname: AppState.currentUser.nickname,
      paperId: paperInfo?.paperId ?? '',
      paperTitle: paperInfo?.paperTitle ?? '未标注试卷',
      paperMode: paperInfo?.paperMode ?? '',
      totalCount,
      correctCount,
      score,
      submittedAt: new Date().toISOString(),
      details
    };

    AppState.addRecord(record);
    LocalDatabaseService.saveRecords(AppState.records);
    void WidgetCardService.refreshPublishedForms();
    void BackendSyncService.submitRecord(record).catch((err: Error) => {
      console.error(`Failed to submit record to backend: ${describeError(err as Object)}`);
    });
    return record;
  }

  static getRecords(): QuizRecord[] {
    const persistedRecords = LocalDatabaseService.loadRecords();
    if (persistedRecords.length > 0) {
      AppState.setRecords(persistedRecords);
      return persistedRecords;
    }
    AppState.setRecords(AppState.records);
    return AppState.records;
  }

  static getRecordById(recordId: number): QuizRecord | null {
    const records = RecordService.getRecords();
    for (let i = 0; i < records.length; i += 1) {
      if (records[i].id === recordId) {
        return records[i];
      }
    }
    return null;
  }

  static clearRecords(): void {
    AppState.clearRecords();
    LocalDatabaseService.clearRecords();
    void WidgetCardService.refreshPublishedForms();
  }
}
