export interface QuestionOptionMap {
  A: string;
  B: string;
  C: string;
  D: string;
}

export interface Question {
  id: number;
  question: string;
  options: QuestionOptionMap;
  answer: string;
  analysis: string;
  year: string;
  category: string;
  difficulty: string;
  knowledgePoint: string;
  source: string;
}
