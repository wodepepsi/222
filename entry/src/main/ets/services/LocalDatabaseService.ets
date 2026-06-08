import dataPreferences from '@ohos.data.preferences';
import common from '@ohos.app.ability.common';
import { Question } from '../model/Question';
import { QuizRecord } from '../model/QuizRecord';

const STORE_NAME: string = 'cxpp2_store';
const QUESTIONS_KEY: string = 'questions';
const RECORDS_KEY: string = 'records';
const USER_ID_KEY: string = 'userId';
const NICKNAME_KEY: string = 'nickname';
const LOGIN_TYPE_KEY: string = 'loginType';
const LEFT_HAND_MODE_KEY: string = 'leftHandMode';
const FLOATING_NAV_VISIBLE_KEY: string = 'floatingNavVisible';
const AUTO_HAND_DETECTION_ENABLED_KEY: string = 'autoHandDetectionEnabled';
const BACKEND_BASE_URL_KEY: string = 'backendBaseUrl';

let preferenceStore: dataPreferences.Preferences | null = null;

function describeError(err: Object): string {
  try {
    return JSON.stringify(err);
  } catch (_) {
    return `${err}`;
  }
}

function flushStore(): void {
  if (preferenceStore === null) {
    return;
  }
  try {
    preferenceStore.flush().catch((err: Error) => {
      console.error(`Failed to flush preferences: ${describeError(err as Object)}`);
    });
  } catch (err) {
    console.error(`Failed to flush preferences: ${describeError(err as Object)}`);
  }
}

function parseQuestionList(raw: string): Question[] {
  if (raw.length === 0) {
    return [];
  }

  try {
    return JSON.parse(raw) as Question[];
  } catch (err) {
    console.error(`Failed to parse question list: ${describeError(err as Object)}`);
    return [];
  }
}

function parseRecordList(raw: string): QuizRecord[] {
  if (raw.length === 0) {
    return [];
  }

  try {
    return JSON.parse(raw) as QuizRecord[];
  } catch (err) {
    console.error(`Failed to parse record list: ${describeError(err as Object)}`);
    return [];
  }
}

export class LocalDatabaseService {
  static init(context: common.Context): void {
    if (preferenceStore !== null) {
      return;
    }

    try {
      const options: dataPreferences.Options = { name: STORE_NAME };
      preferenceStore = dataPreferences.getPreferencesSync(context, options);
    } catch (err) {
      console.error(`Failed to init preferences: ${describeError(err as Object)}`);
    }
  }

  static isReady(): boolean {
    return preferenceStore !== null;
  }

  static saveQuestions(questions: Question[]): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.putSync(QUESTIONS_KEY, JSON.stringify(questions));
      flushStore();
    } catch (err) {
      console.error(`Failed to save questions: ${describeError(err as Object)}`);
    }
  }

  static loadQuestions(): Question[] {
    if (preferenceStore === null) {
      return [];
    }
    try {
      const raw = preferenceStore.getSync(QUESTIONS_KEY, '[]') as string;
      return parseQuestionList(raw);
    } catch (err) {
      console.error(`Failed to load questions: ${describeError(err as Object)}`);
      return [];
    }
  }

  static clearQuestions(): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.putSync(QUESTIONS_KEY, '[]');
      flushStore();
    } catch (err) {
      console.error(`Failed to clear questions: ${describeError(err as Object)}`);
    }
  }

  static saveRecords(records: QuizRecord[]): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.putSync(RECORDS_KEY, JSON.stringify(records));
      flushStore();
    } catch (err) {
      console.error(`Failed to save records: ${describeError(err as Object)}`);
    }
  }

  static loadRecords(): QuizRecord[] {
    if (preferenceStore === null) {
      return [];
    }
    try {
      const raw = preferenceStore.getSync(RECORDS_KEY, '[]') as string;
      return parseRecordList(raw);
    } catch (err) {
      console.error(`Failed to load records: ${describeError(err as Object)}`);
      return [];
    }
  }

  static clearRecords(): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.putSync(RECORDS_KEY, '[]');
      flushStore();
    } catch (err) {
      console.error(`Failed to clear records: ${describeError(err as Object)}`);
    }
  }

  static saveNickname(nickname: string): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.putSync(NICKNAME_KEY, nickname);
      flushStore();
    } catch (err) {
      console.error(`Failed to save nickname: ${describeError(err as Object)}`);
    }
  }

  static saveUserId(userId: number): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.putSync(USER_ID_KEY, userId);
      flushStore();
    } catch (err) {
      console.error(`Failed to save user id: ${describeError(err as Object)}`);
    }
  }

  static loadUserId(defaultValue: number): number {
    if (preferenceStore === null) {
      return defaultValue;
    }
    try {
      return preferenceStore.getSync(USER_ID_KEY, defaultValue) as number;
    } catch (err) {
      console.error(`Failed to load user id: ${describeError(err as Object)}`);
      return defaultValue;
    }
  }

  static loadNickname(defaultValue: string): string {
    if (preferenceStore === null) {
      return defaultValue;
    }
    try {
      return preferenceStore.getSync(NICKNAME_KEY, defaultValue) as string;
    } catch (err) {
      console.error(`Failed to load nickname: ${describeError(err as Object)}`);
      return defaultValue;
    }
  }

  static saveLeftHandMode(enabled: boolean): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.putSync(LEFT_HAND_MODE_KEY, enabled);
      flushStore();
    } catch (err) {
      console.error(`Failed to save left hand mode: ${describeError(err as Object)}`);
    }
  }

  static loadLeftHandMode(defaultValue: boolean): boolean {
    if (preferenceStore === null) {
      return defaultValue;
    }
    try {
      return preferenceStore.getSync(LEFT_HAND_MODE_KEY, defaultValue) as boolean;
    } catch (err) {
      console.error(`Failed to load left hand mode: ${describeError(err as Object)}`);
      return defaultValue;
    }
  }

  static saveFloatingNavVisible(enabled: boolean): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.putSync(FLOATING_NAV_VISIBLE_KEY, enabled);
      flushStore();
    } catch (err) {
      console.error(`Failed to save floating nav visibility: ${describeError(err as Object)}`);
    }
  }

  static loadFloatingNavVisible(defaultValue: boolean): boolean {
    if (preferenceStore === null) {
      return defaultValue;
    }
    try {
      return preferenceStore.getSync(FLOATING_NAV_VISIBLE_KEY, defaultValue) as boolean;
    } catch (err) {
      console.error(`Failed to load floating nav visibility: ${describeError(err as Object)}`);
      return defaultValue;
    }
  }

  static saveLoginType(loginType: string): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.putSync(LOGIN_TYPE_KEY, loginType);
      flushStore();
    } catch (err) {
      console.error(`Failed to save login type: ${describeError(err as Object)}`);
    }
  }

  static loadLoginType(defaultValue: string): string {
    if (preferenceStore === null) {
      return defaultValue;
    }
    try {
      return preferenceStore.getSync(LOGIN_TYPE_KEY, defaultValue) as string;
    } catch (err) {
      console.error(`Failed to load login type: ${describeError(err as Object)}`);
      return defaultValue;
    }
  }

  static saveAutoHandDetectionEnabled(enabled: boolean): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.putSync(AUTO_HAND_DETECTION_ENABLED_KEY, enabled);
      flushStore();
    } catch (err) {
      console.error(`Failed to save auto hand detection status: ${describeError(err as Object)}`);
    }
  }

  static loadAutoHandDetectionEnabled(defaultValue: boolean): boolean {
    if (preferenceStore === null) {
      return defaultValue;
    }
    try {
      return preferenceStore.getSync(AUTO_HAND_DETECTION_ENABLED_KEY, defaultValue) as boolean;
    } catch (err) {
      console.error(`Failed to load auto hand detection status: ${describeError(err as Object)}`);
      return defaultValue;
    }
  }

  static saveBackendBaseUrl(baseUrl: string): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.putSync(BACKEND_BASE_URL_KEY, baseUrl);
      flushStore();
    } catch (err) {
      console.error(`Failed to save backend base url: ${describeError(err as Object)}`);
    }
  }

  static loadBackendBaseUrl(defaultValue: string): string {
    if (preferenceStore === null) {
      return defaultValue;
    }
    try {
      return preferenceStore.getSync(BACKEND_BASE_URL_KEY, defaultValue) as string;
    } catch (err) {
      console.error(`Failed to load backend base url: ${describeError(err as Object)}`);
      return defaultValue;
    }
  }

  static clearAll(): void {
    if (preferenceStore === null) {
      return;
    }
    try {
      preferenceStore.clearSync();
      flushStore();
    } catch (err) {
      console.error(`Failed to clear preferences: ${describeError(err as Object)}`);
    }
  }
}
