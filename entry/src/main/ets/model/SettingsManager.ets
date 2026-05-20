import { StorageManager } from './StorageManager';
import { StorageKeys, DEFAULT_SETTINGS } from '../utils/Constants';
import { AppSettings } from '../types/Settings';

export class SettingsManager {
  private static instance: SettingsManager | null = null;
  private storageManager: StorageManager;
  private currentSettings: AppSettings;

  public static getInstance(): SettingsManager {
    if (!SettingsManager.instance) {
      SettingsManager.instance = new SettingsManager();
    }
    return SettingsManager.instance;
  }

  private constructor() {
    this.storageManager = StorageManager.getInstance();
    this.currentSettings = DEFAULT_SETTINGS;
  }

  public async loadSettings(): Promise<AppSettings> {
    try {
      const settings = await this.storageManager.getObject<AppSettings>(StorageKeys.APP_SETTINGS, DEFAULT_SETTINGS);
      this.currentSettings = settings;
      console.info('SettingsManager: Settings loaded successfully');
      return settings;
    } catch (error) {
      console.error('SettingsManager: Failed to load settings', error);
      return this.currentSettings;
    }
  }

  public async saveSettings(settings: AppSettings): Promise<void> {
    try {
      this.currentSettings = settings;
      await this.storageManager.setObject(StorageKeys.APP_SETTINGS, settings);
      console.info('SettingsManager: Settings saved successfully');
    } catch (error) {
      console.error('SettingsManager: Failed to save settings', error);
    }
  }

  public async updateTheme(theme: string): Promise<void> {
    this.currentSettings.theme = theme;
    await this.saveSettings(this.currentSettings);
  }

  public async updateLanguage(language: string): Promise<void> {
    this.currentSettings.language = language;
    await this.saveSettings(this.currentSettings);
  }

  public async updateAutoPlay(autoPlay: boolean): Promise<void> {
    this.currentSettings.autoPlay = autoPlay;
    await this.saveSettings(this.currentSettings);
  }

  public async updateShowLyrics(showLyrics: boolean): Promise<void> {
    this.currentSettings.showLyrics = showLyrics;
    await this.saveSettings(this.currentSettings);
  }

  public async updateLyricFontSize(fontSize: number): Promise<void> {
    this.currentSettings.lyricFontSize = fontSize;
    await this.saveSettings(this.currentSettings);
  }

  public async updateLyricBgOpacity(opacity: number): Promise<void> {
    this.currentSettings.lyricBgOpacity = opacity;
    await this.saveSettings(this.currentSettings);
  }

  public async updateNotificationEnabled(enabled: boolean): Promise<void> {
    this.currentSettings.notificationEnabled = enabled;
    await this.saveSettings(this.currentSettings);
  }

  public async updateVibrationEnabled(enabled: boolean): Promise<void> {
    this.currentSettings.vibrationEnabled = enabled;
    await this.saveSettings(this.currentSettings);
  }

  public getCurrentSettings(): AppSettings {
    return this.currentSettings;
  }
}
