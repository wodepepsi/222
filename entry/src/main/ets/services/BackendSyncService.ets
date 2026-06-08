import http from '@ohos.net.http';
import { Question, QuestionOptionMap } from '../model/Question';
import { QuizRecord } from '../model/QuizRecord';
import { LocalDatabaseService } from './LocalDatabaseService';
import { QuestionBankService, QuestionImportResult } from './QuestionBankService';

const DEFAULT_BACKEND_BASE_URL: string = 'http://192.168.43.14:4080';

interface BackendQuestionListResponse {
  items?: Question[];
}

interface BackendRecordListResponse {
  items?: QuizRecord[];
}

export interface BackendUser {
  id: number;
  nickname: string;
  note: string;
  loginProvider: string;
  externalUserId: string;
  recordCount: number;
  bestScore: number;
  latestSubmittedAt: string;
}

interface BackendUserListResponse {
  items?: BackendUser[];
}

interface BackendUserSaveRequest {
  userId?: number;
  nickname: string;
  note?: string;
  loginProvider?: string;
  externalUserId?: string;
}

export interface BackendPaper {
  id: string;
  paperId?: number;
  title: string;
  description: string;
  mode?: string;
  category?: string;
  difficulty?: string;
  limit?: number;
  questionCount: number;
}

interface BackendPaperGenerateRequest {
  mode?: string;
  paperId?: number;
  category?: string;
  difficulty?: string;
  limit?: number;
  userId?: number;
  nickname?: string;
}

interface BackendPaperListResponse {
  items?: BackendPaper[];
}

export interface BackendWrongQuestion {
  questionId: number;
  questionText: string;
  options?: QuestionOptionMap;
  correctAnswer: string;
  analysis: string;
  category: string;
  difficulty: string;
  knowledgePoint: string;
  source: string;
  wrongCount: number;
}

interface BackendWrongQuestionListResponse {
  items?: BackendWrongQuestion[];
}

export interface BackendAnalysisMetric {
  name: string;
  totalCount: number;
  correctCount: number;
  accuracy: number;
}

export interface BackendWeakKnowledgePoint {
  name: string;
  wrongCount: number;
}

export interface BackendUserAnalysisOverview {
  recordCount: number;
  bestScore: number;
  averageScore: number;
  totalCount: number;
  correctCount: number;
  accuracy: number;
  latestScore: number;
  latestSubmittedAt: string;
}

export interface BackendUserAnalysis {
  user: BackendUser;
  recordCount?: number;
  bestScore?: number;
  averageScore?: number;
  totalCount?: number;
  correctCount?: number;
  accuracy?: number;
  latestScore?: number;
  latestSubmittedAt?: string;
  overview: BackendUserAnalysisOverview;
  categoryRows: BackendAnalysisMetric[];
  difficultyRows: BackendAnalysisMetric[];
  weakKnowledgePoints: BackendWeakKnowledgePoint[];
}

export interface BackendQuestionSyncResult {
  baseUrl: string;
  fetchedCount: number;
  importResult: QuestionImportResult;
}

interface ErrorLike {
  message?: string;
}

function describeError(err: Object): string {
  const error = err as ErrorLike;
  if (error.message !== undefined && error.message.length > 0) {
    return error.message;
  }

  try {
    return JSON.stringify(err);
  } catch (_) {
    return `${err}`;
  }
}

function normalizeBaseUrl(value: string): string {
  const trimmed = value.trim();
  if (trimmed.length === 0) {
    return DEFAULT_BACKEND_BASE_URL;
  }

  let baseUrl = trimmed;
  if (!baseUrl.startsWith('http://') && !baseUrl.startsWith('https://')) {
    baseUrl = `http://${baseUrl}`;
  }

  while (baseUrl.endsWith('/')) {
    baseUrl = baseUrl.substring(0, baseUrl.length - 1);
  }
  return baseUrl;
}

function encodeQueryValue(value: string): string {
  return encodeURIComponent(value);
}

async function requestJson(url: string, method: http.RequestMethod, body?: Object): Promise<Object> {
  const request = http.createHttp();
  const options: http.HttpRequestOptions = {
    method,
    expectDataType: http.HttpDataType.STRING,
    readTimeout: 10000,
    connectTimeout: 6000,
    header: {
      'Content-Type': 'application/json'
    }
  };
  if (body !== undefined) {
    options.extraData = JSON.stringify(body);
  }

  try {
    const response = await request.request(url, options);

    if (response.responseCode < 200 || response.responseCode >= 300) {
      throw new Error(`HTTP ${response.responseCode}`);
    }

    const text = response.result as string;
    return JSON.parse(text) as Object;
  } catch (err) {
    throw new Error(`请求后端失败：${describeError(err as Object)}`);
  } finally {
    request.destroy();
  }
}

async function getJson(url: string): Promise<Object> {
  return requestJson(url, http.RequestMethod.GET);
}

async function postJson(url: string, body: Object): Promise<Object> {
  return requestJson(url, http.RequestMethod.POST, body);
}

function parseQuestionList(payload: Object): Question[] {
  const data = payload as BackendQuestionListResponse;
  if (data.items === undefined || !Array.isArray(data.items)) {
    throw new Error('后端题库接口返回格式错误，缺少 items 数组');
  }
  return data.items;
}

function parseRecordList(payload: Object): QuizRecord[] {
  const data = payload as BackendRecordListResponse;
  if (data.items === undefined || !Array.isArray(data.items)) {
    throw new Error('后端成绩接口返回格式错误，缺少 items 数组');
  }
  return data.items;
}

function parseUserList(payload: Object): BackendUser[] {
  const data = payload as BackendUserListResponse;
  if (data.items === undefined || !Array.isArray(data.items)) {
    throw new Error('后端用户接口返回格式错误，缺少 items 数组');
  }
  return data.items;
}

function parseUser(payload: Object): BackendUser {
  return payload as BackendUser;
}

function parsePaperList(payload: Object): BackendPaper[] {
  const data = payload as BackendPaperListResponse;
  if (data.items === undefined || !Array.isArray(data.items)) {
    throw new Error('后端试卷接口返回格式错误，缺少 items 数组');
  }
  return data.items;
}

function parseWrongQuestionList(payload: Object): BackendWrongQuestion[] {
  const data = payload as BackendWrongQuestionListResponse;
  if (data.items === undefined || !Array.isArray(data.items)) {
    throw new Error('后端错题接口返回格式错误，缺少 items 数组');
  }
  return data.items;
}

function parseUserAnalysis(payload: Object): BackendUserAnalysis {
  return payload as BackendUserAnalysis;
}

export class BackendSyncService {
  static getDefaultBackendBaseUrl(): string {
    return DEFAULT_BACKEND_BASE_URL;
  }

  static loadBackendBaseUrl(): string {
    return LocalDatabaseService.loadBackendBaseUrl(DEFAULT_BACKEND_BASE_URL);
  }

  static saveBackendBaseUrl(value: string): string {
    const baseUrl = normalizeBaseUrl(value);
    LocalDatabaseService.saveBackendBaseUrl(baseUrl);
    return baseUrl;
  }

  static async checkHealth(baseUrlValue: string): Promise<void> {
    const baseUrl = BackendSyncService.saveBackendBaseUrl(baseUrlValue);
    await getJson(`${baseUrl}/api/health`);
  }

  static async syncQuestions(baseUrlValue: string): Promise<BackendQuestionSyncResult> {
    const baseUrl = BackendSyncService.saveBackendBaseUrl(baseUrlValue);
    const payload = await getJson(`${baseUrl}/api/questions`);
    const questions = parseQuestionList(payload);
    if (questions.length === 0) {
      throw new Error('后端当前没有题目，请先在电脑端导入题库');
    }

    const importResult = await QuestionBankService.importQuestionsFromJsonText(JSON.stringify(questions));
    return {
      baseUrl,
      fetchedCount: questions.length,
      importResult
    };
  }

  static async submitRecord(record: QuizRecord): Promise<void> {
    const baseUrl = BackendSyncService.loadBackendBaseUrl();
    await postJson(`${baseUrl}/api/records`, record);
  }

  static async fetchRecords(userId?: number, nickname?: string): Promise<QuizRecord[]> {
    const baseUrl = BackendSyncService.loadBackendBaseUrl();
    let url = `${baseUrl}/api/records`;
    const params: string[] = [];
    if (userId !== undefined && userId > 0) {
      params.push(`userId=${userId}`);
    }
    if (nickname !== undefined && nickname.trim().length > 0) {
      params.push(`nickname=${encodeQueryValue(nickname.trim())}`);
    }
    if (params.length > 0) {
      url = `${url}?${params.join('&')}`;
    }
    const payload = await getJson(url);
    return parseRecordList(payload);
  }

  static async fetchUsers(): Promise<BackendUser[]> {
    const baseUrl = BackendSyncService.loadBackendBaseUrl();
    const payload = await getJson(`${baseUrl}/api/users`);
    return parseUserList(payload);
  }

  static async saveUser(nickname: string, note?: string, userId?: number): Promise<BackendUser> {
    const request: BackendUserSaveRequest = {
      nickname,
      loginProvider: 'nickname'
    };
    if (note !== undefined) {
      request.note = note;
    }
    if (userId !== undefined && userId > 0) {
      request.userId = userId;
    }
    const baseUrl = BackendSyncService.loadBackendBaseUrl();
    const payload = await postJson(`${baseUrl}/api/users`, request);
    return parseUser(payload);
  }

  static async fetchPapers(): Promise<BackendPaper[]> {
    const baseUrl = BackendSyncService.loadBackendBaseUrl();
    const payload = await getJson(`${baseUrl}/api/papers`);
    return parsePaperList(payload);
  }

  static async generatePaper(paper: BackendPaper, userId?: number, nickname?: string): Promise<Question[]> {
    const baseUrl = BackendSyncService.loadBackendBaseUrl();
    const request: BackendPaperGenerateRequest = {};
    if (paper.mode !== undefined && paper.mode.length > 0) {
      request.mode = paper.mode;
    }
    if (paper.paperId !== undefined && paper.paperId > 0) {
      request.paperId = paper.paperId;
    }
    if (paper.category !== undefined && paper.category.length > 0) {
      request.category = paper.category;
    }
    if (paper.difficulty !== undefined && paper.difficulty.length > 0) {
      request.difficulty = paper.difficulty;
    }
    if (paper.mode === 'random' && paper.questionCount > 0) {
      request.limit = paper.questionCount;
    } else if (paper.limit !== undefined && paper.limit > 0) {
      request.limit = paper.limit;
    }
    if (userId !== undefined && userId > 0) {
      request.userId = userId;
    }
    if (nickname !== undefined && nickname.trim().length > 0) {
      request.nickname = nickname.trim();
    }

    const payload = await postJson(`${baseUrl}/api/papers/generate`, request);
    return parseQuestionList(payload);
  }

  static async fetchWrongQuestions(userId?: number, nickname?: string): Promise<BackendWrongQuestion[]> {
    const baseUrl = BackendSyncService.loadBackendBaseUrl();
    let url = `${baseUrl}/api/wrong-questions`;
    const params: string[] = [];
    if (userId !== undefined && userId > 0) {
      params.push(`userId=${userId}`);
    }
    if (nickname !== undefined && nickname.trim().length > 0) {
      params.push(`nickname=${encodeQueryValue(nickname.trim())}`);
    }
    if (params.length > 0) {
      url = `${url}?${params.join('&')}`;
    }
    const payload = await getJson(url);
    return parseWrongQuestionList(payload);
  }

  static async fetchUserAnalysis(userId: number): Promise<BackendUserAnalysis> {
    if (userId <= 0) {
      throw new Error('请先输入昵称进入系统');
    }
    const baseUrl = BackendSyncService.loadBackendBaseUrl();
    const payload = await getJson(`${baseUrl}/api/users/${userId}/analysis`);
    return parseUserAnalysis(payload);
  }
}
