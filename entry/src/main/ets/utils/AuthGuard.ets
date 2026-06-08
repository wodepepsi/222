import { AppState } from '../store/AppState';

export function isLoggedIn(): boolean {
  AppState.hydrateFromPersistence();
  return AppState.currentUser.id > 0;
}

export function currentNickname(): string {
  AppState.hydrateFromPersistence();
  return AppState.currentUser.nickname;
}
