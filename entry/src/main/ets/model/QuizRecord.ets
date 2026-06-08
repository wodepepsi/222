export interface QuizRecordDetail {
  questionId: number;
  questionText: string;
  userAnswer: string;
  correctAnswer: string;
  analysis: string;
  category: string;
  difficulty: string;
  knowledgePoint: string;
  year: string;
  source: string;
  isCorrect: boolean;
}

export interface QuizRecord {
  id: number;
  userId?: number;
  nickname: string;
  paperId?: string;
  paperTitle?: string;
  paperMode?: string;
  totalCount: number;
  correctCount: number;
  score: number;
  submittedAt: string;
  details: QuizRecordDetail[];
}
