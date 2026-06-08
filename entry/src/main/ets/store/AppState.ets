import { Question } from '../model/Question';
import { QuizRecord } from '../model/QuizRecord';
import { UserProfile } from '../model/UserProfile';
import { LocalDatabaseService } from '../services/LocalDatabaseService';

const QUESTION_COUNT_KEY: string = 'questionCount';
const RECORD_COUNT_KEY: string = 'recordCount';

class AppStateStore {
  currentUser: UserProfile = {
    id: 0,
    nickname: '',
    loginType: 'nickname'
  };

  questions: Question[] = [];
  activePaperQuestions: Question[] = [];
  records: QuizRecord[] = [];
  leftHandMode: boolean = false;
  floatingNavVisible: boolean = true;
  autoHandDetectionEnabled: boolean = false;
  detectedHandStatus: string = 'unknown';
  windowWidth: number = 360;
  windowHeight: number = 780;

  private syncUiSnapshot(): void {
    AppStorage.setOrCreate<number>(QUESTION_COUNT_KEY, this.questions.length);
    AppStorage.setOrCreate<number>(RECORD_COUNT_KEY, this.records.length);
  }

  hydrateFromPersistence(): void {
    this.currentUser = {
      id: LocalDatabaseService.loadUserId(this.currentUser.id),
      nickname: LocalDatabaseService.loadNickname(this.currentUser.nickname),
      loginType: LocalDatabaseService.loadLoginType(this.currentUser.loginType)
    };
    this.leftHandMode = LocalDatabaseService.loadLeftHandMode(this.leftHandMode);
    this.floatingNavVisible = LocalDatabaseService.loadFloatingNavVisible(this.floatingNavVisible);
    this.autoHandDetectionEnabled = LocalDatabaseService.loadAutoHandDetectionEnabled(this.autoHandDetectionEnabled);
    this.records = LocalDatabaseService.loadRecords();
    this.questions = LocalDatabaseService.loadQuestions();
    this.syncUiSnapshot();
  }

  setWindowRect(width: number, height: number): void {
    this.windowWidth = width;
    this.windowHeight = height;
  }

  setQuestions(questions: Question[]): void {
    this.questions = questions;
    this.syncUiSnapshot();
  }

  setActivePaperQuestions(questions: Question[]): void {
    this.activePaperQuestions = questions;
  }

  setRecords(records: QuizRecord[]): void {
    this.records = records;
    this.syncUiSnapshot();
  }

  addRecord(record: QuizRecord): void {
    const nextRecords: QuizRecord[] = [record];
    this.records.forEach((item: QuizRecord) => {
      nextRecords.push(item);
    });
    this.records = nextRecords;
    this.syncUiSnapshot();
  }

  clearRecords(): void {
    this.records = [];
    this.syncUiSnapshot();
  }

  updateNickname(nickname: string): void {
    const nextNickname: string = nickname.trim().length > 0 ? nickname.trim() : this.currentUser.nickname;
    this.currentUser = {
      id: this.currentUser.id,
      nickname: nextNickname,
      loginType: this.currentUser.loginType
    };
    LocalDatabaseService.saveNickname(nextNickname);
  }

  setCurrentUser(id: number, nickname: string, loginType: string): void {
    const nextUserId = id > 0 ? id : this.currentUser.id;
    const nextNickname = nickname.trim().length > 0 ? nickname.trim() : this.currentUser.nickname;
    const nextLoginType = loginType.trim().length > 0 ? loginType.trim() : 'nickname';
    this.currentUser = {
      id: nextUserId,
      nickname: nextNickname,
      loginType: nextLoginType
    };
    LocalDatabaseService.saveUserId(nextUserId);
    LocalDatabaseService.saveNickname(nextNickname);
    LocalDatabaseService.saveLoginType(nextLoginType);
  }

  clearCurrentUser(): void {
    this.currentUser = {
      id: 0,
      nickname: '',
      loginType: 'nickname'
    };
    LocalDatabaseService.saveUserId(0);
    LocalDatabaseService.saveNickname('');
    LocalDatabaseService.saveLoginType('nickname');
  }

  toggleHandMode(): void {
    this.leftHandMode = !this.leftHandMode;
    LocalDatabaseService.saveLeftHandMode(this.leftHandMode);
  }

  setLeftHandMode(enabled: boolean): void {
    this.leftHandMode = enabled;
    LocalDatabaseService.saveLeftHandMode(this.leftHandMode);
  }

  toggleFloatingNavVisible(): void {
    this.floatingNavVisible = !this.floatingNavVisible;
    LocalDatabaseService.saveFloatingNavVisible(this.floatingNavVisible);
  }

  setAutoHandDetectionEnabled(enabled: boolean): void {
    this.autoHandDetectionEnabled = enabled;
    LocalDatabaseService.saveAutoHandDetectionEnabled(enabled);
  }

  setDetectedHandStatus(status: string): void {
    this.detectedHandStatus = status;
  }
}

export const AppState: AppStateStore = new AppStateStore();
