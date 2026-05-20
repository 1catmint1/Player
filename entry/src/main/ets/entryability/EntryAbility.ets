import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { MusicManager } from '../model/MusicManager';
import { HistoryManager } from '../model/HistoryManager';
import { NotificationManager } from '../model/NotificationManager';
import { VibratorManager } from '../model/VibratorManager';
import { SettingsManager } from '../model/SettingsManager';
import { StorageManager } from '../model/StorageManager';
import common from '@ohos.app.ability.common';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    // 存储context到AppStorage
    AppStorage.setOrCreate<common.UIAbilityContext>('context', this.context);
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
    this.initManagers();
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }

  async initManagers() {
    let storageManager = StorageManager.getInstance();
    await storageManager.initialize(this.context);
    let notificationManager = NotificationManager.getInstance();
    await notificationManager.createNotificationChannel();
    let vibratorManager = VibratorManager.getInstance();
    await vibratorManager.initialize();
    let musicManager = MusicManager.getInstance(this.context);
    await musicManager.initialize();
    let settingsManager = SettingsManager.getInstance();
    await settingsManager.loadSettings();
    let historyManager = HistoryManager.getInstance();
    await historyManager.getHistoryList();
  }
}