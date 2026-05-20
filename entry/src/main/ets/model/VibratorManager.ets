import { BusinessError } from '@ohos.base';
import { vibrator } from '@kit.SensorServiceKit';
import { VibrateMode } from '../types/Settings';

export class VibratorManager {
  private static instance: VibratorManager | null = null;
  private isSupported: boolean = false;

  public static getInstance(): VibratorManager {
    if (!VibratorManager.instance) {
      VibratorManager.instance = new VibratorManager();
    }
    return VibratorManager.instance;
  }

  public async initialize(): Promise<void> {
    try {
      this.isSupported = await vibrator.isSupportEffect('time');
      console.info(`VibratorManager: Vibration supported: ${this.isSupported}`);
    } catch (error) {
      console.error('VibratorManager: Failed to check vibration support', error);
      this.isSupported = false;
    }
  }

  public async vibrate(mode: VibrateMode): Promise<void> {
    if (!this.isSupported) {
      console.warn('VibratorManager: Vibration not supported');
      return;
    }
    try {
      const duration = this.getDuration(mode);
      const effect: vibrator.VibrateTime = {
        type: 'time',
        duration: duration
      };
      const attribute: vibrator.VibrateAttribute = {
        id: 0,
        usage: 'alarm'
      };
      await vibrator.startVibration(effect, attribute);
      console.info(`VibratorManager: Vibrate with mode: ${mode}, duration: ${duration}`);
    } catch (error) {
      console.error('VibratorManager: Failed to vibrate', error);
    }
  }

  public async vibrateWithDuration(duration: number): Promise<void> {
    if (!this.isSupported) {
      console.warn('VibratorManager: Vibration not supported');
      return;
    }
    try {
      const effect: vibrator.VibrateTime = {
        type: 'time',
        duration: duration
      };
      const attribute: vibrator.VibrateAttribute = {
        id: 0,
        usage: 'alarm'
      };
      await vibrator.startVibration(effect, attribute);
      console.info(`VibratorManager: Vibrate with duration: ${duration}`);
    } catch (error) {
      console.error('VibratorManager: Failed to vibrate', error);
    }
  }

  public async stopVibration(): Promise<void> {
    try {
      await vibrator.stopVibration(vibrator.VibratorStopMode.VIBRATOR_STOP_MODE_TIME);
      console.info('VibratorManager: Vibration stopped');
    } catch (error) {
      console.error('VibratorManager: Failed to stop vibration', error);
    }
  }

  public isVibrationSupported(): boolean {
    return this.isSupported;
  }

  private getDuration(mode: VibrateMode): number {
    switch (mode) {
      case VibrateMode.LIGHT:
        return 100;
      case VibrateMode.MEDIUM:
        return 300;
      case VibrateMode.HEAVY:
        return 500;
      default:
        return 300;
    }
  }
}