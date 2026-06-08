import motion from '@ohos.multimodalAwareness.motion';
import abilityAccessCtrl from '@ohos.abilityAccessCtrl';
import common from '@ohos.app.ability.common';

const MOTION_PERMISSION: 'ohos.permission.ACTIVITY_MOTION' = 'ohos.permission.ACTIVITY_MOTION';
const GESTURE_PERMISSION: 'ohos.permission.DETECT_GESTURE' = 'ohos.permission.DETECT_GESTURE';

export type HandDetectionStatus = 'left' | 'right' | 'unknown';
export type HandDetectionSource = 'holding' | 'operating' | 'none';

interface HandPermissionGrantState {
  motionGranted: boolean;
  gestureGranted: boolean;
}

function describeError(err: Object): string {
  try {
    return JSON.stringify(err);
  } catch (_) {
    return `${err}`;
  }
}

let appContextRef: common.UIAbilityContext | null = null;
const atManager = abilityAccessCtrl.createAtManager();
let operatingHandCallbackRef: ((status: motion.OperatingHandStatus) => void) | null = null;
let holdingHandCallbackRef: ((status: motion.HoldingHandStatus) => void) | null = null;
let statusListenerRef: ((status: HandDetectionStatus) => void) | null = null;
let subscriptionSourceRef: HandDetectionSource = 'none';

function resolveContext(context?: common.UIAbilityContext): common.UIAbilityContext | null {
  if (context !== undefined) {
    return context;
  }
  return appContextRef;
}

function mapOperatingHandStatus(status: motion.OperatingHandStatus): HandDetectionStatus {
  if (status === motion.OperatingHandStatus.LEFT_HAND_OPERATED) {
    return 'left';
  }
  if (status === motion.OperatingHandStatus.RIGHT_HAND_OPERATED) {
    return 'right';
  }
  return 'unknown';
}

function mapHoldingHandStatus(status: motion.HoldingHandStatus): HandDetectionStatus {
  if (status === motion.HoldingHandStatus.LEFT_HAND_HELD) {
    return 'left';
  }
  if (status === motion.HoldingHandStatus.RIGHT_HAND_HELD) {
    return 'right';
  }
  return 'unknown';
}

export class HandAwarenessService {
  static init(context: common.UIAbilityContext): void {
    appContextRef = context;
  }

  static hasMotionPermission(context?: common.UIAbilityContext): boolean {
    const appContext = resolveContext(context);
    if (appContext === null) {
      return false;
    }
    try {
      return atManager.checkAccessTokenSync(appContext.applicationInfo.accessTokenId, MOTION_PERMISSION) ===
        abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
    } catch (err) {
      console.error(`Failed to check motion permission: ${describeError(err as Object)}`);
      return false;
    }
  }

  static hasGesturePermission(context?: common.UIAbilityContext): boolean {
    const appContext = resolveContext(context);
    if (appContext === null) {
      return false;
    }
    try {
      return atManager.checkAccessTokenSync(appContext.applicationInfo.accessTokenId, GESTURE_PERMISSION) ===
        abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
    } catch (err) {
      console.error(`Failed to check gesture permission: ${describeError(err as Object)}`);
      return false;
    }
  }

  static getPermissionGrantState(context?: common.UIAbilityContext): HandPermissionGrantState {
    return {
      motionGranted: HandAwarenessService.hasMotionPermission(context),
      gestureGranted: HandAwarenessService.hasGesturePermission(context)
    };
  }

  static async requestHandAwarenessPermissions(context?: common.UIAbilityContext): Promise<HandPermissionGrantState> {
    const appContext = resolveContext(context);
    if (appContext === null) {
      return {
        motionGranted: false,
        gestureGranted: false
      };
    }

    const currentState = HandAwarenessService.getPermissionGrantState(appContext);
    if (currentState.motionGranted && currentState.gestureGranted) {
      return currentState;
    }

    try {
      await atManager.requestPermissionsFromUser(appContext, [MOTION_PERMISSION, GESTURE_PERMISSION]);
      return HandAwarenessService.getPermissionGrantState(appContext);
    } catch (err) {
      console.error(`Failed to request hand awareness permissions: ${describeError(err as Object)}`);
      return HandAwarenessService.getPermissionGrantState(appContext);
    }
  }

  static getRecentOperatingHandStatus(): HandDetectionStatus {
    try {
      return mapOperatingHandStatus(motion.getRecentOperatingHandStatus());
    } catch (err) {
      console.error(`Failed to get recent operating hand status: ${describeError(err as Object)}`);
      return 'unknown';
    }
  }

  static getCurrentSubscriptionSource(): HandDetectionSource {
    return subscriptionSourceRef;
  }

  static startBestEffortSubscription(
    listener: (status: HandDetectionStatus) => void,
    context?: common.UIAbilityContext
  ): HandDetectionSource {
    HandAwarenessService.stopOperatingHandSubscription();
    statusListenerRef = listener;

    const permissionState = HandAwarenessService.getPermissionGrantState(context);

    if (permissionState.gestureGranted) {
      try {
        const holdingCallback = (status: motion.HoldingHandStatus): void => {
          if (statusListenerRef === null) {
            return;
          }
          statusListenerRef(mapHoldingHandStatus(status));
        };
        holdingHandCallbackRef = holdingCallback;
        motion.on('holdingHandChanged', holdingCallback);
        subscriptionSourceRef = 'holding';
        return 'holding';
      } catch (err) {
        console.error(`Failed to subscribe holding hand change event: ${describeError(err as Object)}`);
        holdingHandCallbackRef = null;
      }
    }

    if (!permissionState.motionGranted && !permissionState.gestureGranted) {
      statusListenerRef = null;
      return 'none';
    }

    try {
      const operatingCallback = (status: motion.OperatingHandStatus): void => {
        if (statusListenerRef === null) {
          return;
        }
        statusListenerRef(mapOperatingHandStatus(status));
      };
      operatingHandCallbackRef = operatingCallback;
      motion.on('operatingHandChanged', operatingCallback);
      subscriptionSourceRef = 'operating';
      return 'operating';
    } catch (err) {
      console.error(`Failed to subscribe operating hand change event: ${describeError(err as Object)}`);
      operatingHandCallbackRef = null;
      statusListenerRef = null;
      subscriptionSourceRef = 'none';
      return 'none';
    }
  }

  static stopOperatingHandSubscription(): void {
    if (holdingHandCallbackRef !== null) {
      try {
        motion.off('holdingHandChanged', holdingHandCallbackRef);
      } catch (err) {
        console.error(`Failed to unsubscribe holding hand change event: ${describeError(err as Object)}`);
      }
      holdingHandCallbackRef = null;
    }

    if (operatingHandCallbackRef !== null) {
      try {
        motion.off('operatingHandChanged', operatingHandCallbackRef);
      } catch (err) {
        console.error(`Failed to unsubscribe operating hand change event: ${describeError(err as Object)}`);
      }
      operatingHandCallbackRef = null;
    }

    subscriptionSourceRef = 'none';
    statusListenerRef = null;
  }
}
