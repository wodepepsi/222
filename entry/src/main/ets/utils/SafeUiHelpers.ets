import { UIContext } from '@ohos.arkui.UIContext';

interface SafeRouteOptions {
  url: string;
  params?: Object;
}

function describeError(err: Object): string {
  try {
    return JSON.stringify(err);
  } catch (_) {
    return `${err}`;
  }
}

export function safeShowToast(uiContext: UIContext, message: string): void {
  try {
    uiContext.getPromptAction().showToast({ message });
  } catch (err) {
    console.error(`Failed to show toast: ${describeError(err as Object)}`);
  }
}

export function safePushUrl(uiContext: UIContext, url: string, params?: Object): void {
  try {
    const options: SafeRouteOptions = params === undefined ? { url } : { url, params };
    uiContext.getRouter().pushUrl(options).catch((err: Error) => {
      console.error(`Failed to navigate to ${url}: ${describeError(err as Object)}`);
    });
  } catch (err) {
    console.error(`Failed to navigate to ${url}: ${describeError(err as Object)}`);
  }
}

export function safeReplaceUrl(uiContext: UIContext, url: string, params?: Object): void {
  try {
    const options: SafeRouteOptions = params === undefined ? { url } : { url, params };
    uiContext.getRouter().replaceUrl(options).catch((err: Error) => {
      console.error(`Failed to replace route to ${url}: ${describeError(err as Object)}`);
    });
  } catch (err) {
    console.error(`Failed to replace route to ${url}: ${describeError(err as Object)}`);
  }
}

export function safeBack(uiContext: UIContext): void {
  try {
    uiContext.getRouter().back();
  } catch (err) {
    console.error(`Failed to go back: ${describeError(err as Object)}`);
  }
}

export function safeGetParams<T extends Object>(uiContext: UIContext, defaultValue: T): T {
  try {
    return uiContext.getRouter().getParams() as T;
  } catch (err) {
    console.error(`Failed to get route params: ${describeError(err as Object)}`);
    return defaultValue;
  }
}
