import common from '@ohos.app.ability.common';
import fileIo from '@ohos.file.fs';
import picker from '@ohos.file.picker';
import { util } from '@kit.ArkTS';
import { Question } from '../model/Question';
import { AppState } from '../store/AppState';
import { LocalDatabaseService } from './LocalDatabaseService';
import { WidgetCardService } from './WidgetCardService';

interface RawQuestionOptionMap {
  A?: string;
  B?: string;
  C?: string;
  D?: string;
}

interface RawQuestion {
  id?: number | string;
  question?: string;
  options?: RawQuestionOptionMap;
  answer?: string;
  analysis?: string;
  year?: string;
  category?: string;
  difficulty?: string;
  knowledgePoint?: string;
  source?: string;
}

export interface QuestionImportResult {
  totalCount: number;
  importedCount: number;
  invalidCount: number;
  duplicateCount: number;
  ignoredCount: number;
  issueMessages: string[];
}

interface QuestionValidationResult {
  questions: Question[];
  result: QuestionImportResult;
}

function describeError(err: Object): string {
  try {
    return JSON.stringify(err);
  } catch (_) {
    return `${err}`;
  }
}

function normalizeText(value: string | number | undefined): string {
  if (typeof value === 'string') {
    return value.trim();
  }
  if (typeof value === 'number') {
    return value.toString();
  }
  return '';
}

function normalizeId(value: number | string | undefined): number {
  if (typeof value === 'number' && Number.isInteger(value) && value > 0) {
    return value;
  }

  if (typeof value === 'string') {
    const trimmed = value.trim();
    if (trimmed.length === 0) {
      return 0;
    }

    const parsed = Number.parseInt(trimmed, 10);
    if (!Number.isNaN(parsed) && parsed > 0 && parsed.toString() === trimmed) {
      return parsed;
    }
  }

  return 0;
}

function normalizeAnswer(value: string | undefined): string {
  return normalizeText(value).toUpperCase();
}

function normalizeQuestionMetadata(question: Question): Question {
  return {
    id: question.id,
    question: question.question,
    options: question.options,
    answer: question.answer,
    analysis: normalizeText(question.analysis),
    year: normalizeText(question.year),
    category: normalizeText(question.category).length > 0 ? normalizeText(question.category) : '未分类',
    difficulty: normalizeText(question.difficulty).length > 0 ? normalizeText(question.difficulty) : '基础',
    knowledgePoint: normalizeText(question.knowledgePoint).length > 0 ? normalizeText(question.knowledgePoint) : '未标注',
    source: normalizeText(question.source)
  };
}

function normalizeQuestionList(questions: Question[]): Question[] {
  const normalized: Question[] = [];
  questions.forEach((question: Question) => {
    normalized.push(normalizeQuestionMetadata(question));
  });
  return normalized;
}

function hasSeenId(seenIds: number[], id: number): boolean {
  for (let i = 0; i < seenIds.length; i += 1) {
    if (seenIds[i] === id) {
      return true;
    }
  }
  return false;
}

function pushIssue(issueMessages: string[], message: string): void {
  if (issueMessages.length < 5) {
    issueMessages.push(message);
  }
}

function validateQuestions(list: RawQuestion[]): QuestionValidationResult {
  const questions: Question[] = [];
  const seenIds: number[] = [];
  let invalidCount: number = 0;
  let duplicateCount: number = 0;
  const issueMessages: string[] = [];

  list.forEach((item: RawQuestion, index: number) => {
    const id = normalizeId(item.id);
    const rawOptions = item.options;
    const questionText = normalizeText(item.question);
    const answer = normalizeAnswer(item.answer);
    const optionA = rawOptions !== undefined ? normalizeText(rawOptions.A) : '';
    const optionB = rawOptions !== undefined ? normalizeText(rawOptions.B) : '';
    const optionC = rawOptions !== undefined ? normalizeText(rawOptions.C) : '';
    const optionD = rawOptions !== undefined ? normalizeText(rawOptions.D) : '';

    const reasons: string[] = [];
    if (id === 0) {
      reasons.push('id 必须是正整数');
    }
    if (questionText.length === 0) {
      reasons.push('question 不能为空');
    }
    if (optionA.length === 0 || optionB.length === 0 || optionC.length === 0 || optionD.length === 0) {
      reasons.push('options 必须完整包含 A/B/C/D');
    }
    if (!(answer === 'A' || answer === 'B' || answer === 'C' || answer === 'D')) {
      reasons.push('answer 只能是 A/B/C/D');
    }
    if (id > 0 && hasSeenId(seenIds, id)) {
      reasons.push('id 重复');
      duplicateCount += 1;
    }

    if (reasons.length > 0) {
      invalidCount += 1;
      pushIssue(issueMessages, `第 ${index + 1} 条：${reasons.join('；')}`);
      return;
    }

    seenIds.push(id);
    const question: Question = {
      id,
      question: questionText,
      options: {
        A: optionA,
        B: optionB,
        C: optionC,
        D: optionD
      },
      answer,
      analysis: normalizeText(item.analysis),
      year: normalizeText(item.year),
      category: normalizeText(item.category).length > 0 ? normalizeText(item.category) : '未分类',
      difficulty: normalizeText(item.difficulty).length > 0 ? normalizeText(item.difficulty) : '基础',
      knowledgePoint: normalizeText(item.knowledgePoint).length > 0 ? normalizeText(item.knowledgePoint) : '未标注',
      source: normalizeText(item.source)
    };
    questions.push(question);
  });

  const importResult: QuestionImportResult = {
    totalCount: list.length,
    importedCount: questions.length,
    invalidCount,
    duplicateCount,
    ignoredCount: invalidCount,
    issueMessages
  };

  return {
    questions,
    result: importResult
  };
}

function parseQuestionPayload(textContent: string): QuestionValidationResult {
  let parsed: Object;
  try {
    parsed = JSON.parse(textContent) as Object;
  } catch (err) {
    throw new Error(`题库文件不是合法 JSON：${describeError(err as Object)}`);
  }

  if (!Array.isArray(parsed)) {
    throw new Error('题库文件格式错误，根节点必须是数组');
  }

  const validated = validateQuestions(parsed as RawQuestion[]);
  if (validated.result.importedCount === 0) {
    throw new Error('题库校验未通过，没有可导入题目');
  }
  return validated;
}

function persistQuestions(validated: QuestionValidationResult): QuestionImportResult {
  LocalDatabaseService.saveQuestions(validated.questions);
  AppState.setQuestions(validated.questions);
  void WidgetCardService.refreshPublishedForms();
  return validated.result;
}

export class QuestionBankService {
  private static appContext: common.UIAbilityContext | null = null;

  static init(context: common.UIAbilityContext): void {
    QuestionBankService.appContext = context;
  }

  static getQuestions(): Question[] {
    const persistedQuestions = LocalDatabaseService.loadQuestions();
    if (persistedQuestions.length > 0) {
      const normalizedQuestions = normalizeQuestionList(persistedQuestions);
      AppState.setQuestions(normalizedQuestions);
      return normalizedQuestions;
    }

    const normalizedQuestions = normalizeQuestionList(AppState.questions);
    AppState.setQuestions(normalizedQuestions);
    return normalizedQuestions;
  }

  static clearQuestions(): void {
    LocalDatabaseService.clearQuestions();
    AppState.setQuestions([]);
    void WidgetCardService.refreshPublishedForms();
  }

  static async pickQuestionFileUri(): Promise<string> {
    const context = QuestionBankService.appContext;
    if (context === null) {
      throw new Error('应用上下文未初始化');
    }

    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['JSON 文件|.json'];

      const documentPicker = new picker.DocumentViewPicker(context);
      const uris = await documentPicker.select(options);
      if (uris.length === 0) {
        throw new Error('未选择题库文件');
      }
      return uris[0];
    } catch (err) {
      throw new Error(`选择题库文件失败：${describeError(err as Object)}`);
    }
  }

  static async importQuestionsFromJsonText(textContent: string): Promise<QuestionImportResult> {
    const validated = parseQuestionPayload(textContent);
    return persistQuestions(validated);
  }

  static async importQuestionsFromFileUri(fileUri: string): Promise<QuestionImportResult> {
    try {
      const textContent = await fileIo.readText(fileUri, { encoding: 'utf-8' });
      return QuestionBankService.importQuestionsFromJsonText(textContent);
    } catch (err) {
      throw new Error(`读取题库文件失败：${describeError(err as Object)}`);
    }
  }

  static async importQuestionsFromRawFile(fileName: string): Promise<QuestionImportResult> {
    if (QuestionBankService.appContext === null || QuestionBankService.appContext.resourceManager === undefined) {
      throw new Error('应用上下文未初始化');
    }

    try {
      const rawFile = QuestionBankService.appContext.resourceManager.getRawFileContentSync(fileName);
      const textDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      const textContent = textDecoder.decodeToString(rawFile);
      return QuestionBankService.importQuestionsFromJsonText(textContent);
    } catch (err) {
      throw new Error(`读取内置题库失败：${describeError(err as Object)}`);
    }
  }
}
