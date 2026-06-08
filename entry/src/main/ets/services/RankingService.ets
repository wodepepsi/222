import { QuizRecord } from '../model/QuizRecord';
import { RecordService } from './RecordService';

const DEMO_RANKING_RECORDS: QuizRecord[] = [
  {
    id: 900001,
    nickname: '演示用户-林深',
    totalCount: 20,
    correctCount: 18,
    score: 90,
    submittedAt: '2026-04-11T10:15:00.000Z',
    details: []
  },
  {
    id: 900002,
    nickname: '演示用户-周舟',
    totalCount: 20,
    correctCount: 17,
    score: 85,
    submittedAt: '2026-04-10T15:40:00.000Z',
    details: []
  },
  {
    id: 900003,
    nickname: '演示用户-许诺',
    totalCount: 20,
    correctCount: 16,
    score: 80,
    submittedAt: '2026-04-09T08:20:00.000Z',
    details: []
  }
];

function sortRecords(records: QuizRecord[]): QuizRecord[] {
  return records.sort((a: QuizRecord, b: QuizRecord) => {
    if (b.score !== a.score) {
      return b.score - a.score;
    }
    if (b.correctCount !== a.correctCount) {
      return b.correctCount - a.correctCount;
    }
    return b.id - a.id;
  });
}

export class RankingService {
  static getRanking(): QuizRecord[] {
    return RankingService.getLocalRanking();
  }

  static getLocalRanking(): QuizRecord[] {
    const rankingRecords: QuizRecord[] = [];
    RecordService.getRecords().forEach((item: QuizRecord) => {
      rankingRecords.push(item);
    });
    return sortRecords(rankingRecords);
  }

  static getDemoRanking(): QuizRecord[] {
    const rankingRecords: QuizRecord[] = [];
    DEMO_RANKING_RECORDS.forEach((item: QuizRecord) => {
      rankingRecords.push(item);
    });
    return sortRecords(rankingRecords);
  }
}