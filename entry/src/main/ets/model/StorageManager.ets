import { BusinessError } from '@ohos.base';
import preferences from '@ohos.data.preferences';
import { Context } from '@kit.AbilityKit';

export class StorageManager {
  private static instance: StorageManager | null = null;
  private preferences: preferences.Preferences | null = null;
  private readonly STORE_NAME = 'music_player_data';

  public static getInstance(): StorageManager {
    if (!StorageManager.instance) {
      StorageManager.instance = new StorageManager();
    }
    return StorageManager.instance;
  }

  public async initialize(context: Context): Promise<void> {
    try {
      this.preferences = await preferences.getPreferences(context, this.STORE_NAME);
      console.info('StorageManager: Preferences initialized successfully');
    } catch (error) {
      console.error('StorageManager: Failed to initialize preferences', error);
    }
  }

  public async setString(key: string, value: string): Promise<void> {
    if (!this.preferences) {
      console.error('StorageManager: Preferences not initialized');
      return;
    }
    try {
      await this.preferences.put(key, value);
      await this.preferences.flush();
      console.info(`StorageManager: Saved string data for key: ${key}`);
    } catch (error) {
      console.error(`StorageManager: Failed to save string data for key: ${key}`, error);
    }
  }

  public async getString(key: string, defaultValue: string = ''): Promise<string> {
    if (!this.preferences) {
      console.error('StorageManager: Preferences not initialized');
      return defaultValue;
    }
    try {
      const value = await this.preferences.get(key, defaultValue);
      return value as string;
    } catch (error) {
      console.error(`StorageManager: Failed to get string data for key: ${key}`, error);
      return defaultValue;
    }
  }

  public async setObject<T>(key: string, value: T): Promise<void> {
    try {
      const jsonString = JSON.stringify(value);
      await this.setString(key, jsonString);
    } catch (error) {
      console.error(`StorageManager: Failed to serialize object for key: ${key}`, error);
    }
  }

  public async getObject<T>(key: string, defaultValue: T): Promise<T> {
    try {
      const jsonString = await this.getString(key, '');
      if (jsonString) {
        return JSON.parse(jsonString) as T;
      }
      return defaultValue;
    } catch (error) {
      console.error(`StorageManager: Failed to parse object for key: ${key}`, error);
      return defaultValue;
    }
  }

  public async setNumber(key: string, value: number): Promise<void> {
    await this.setString(key, value.toString());
  }

  public async getNumber(key: string, defaultValue: number = 0): Promise<number> {
    const value = await this.getString(key, defaultValue.toString());
    return parseFloat(value) || defaultValue;
  }

  public async setBoolean(key: string, value: boolean): Promise<void> {
    await this.setString(key, value.toString());
  }

  public async getBoolean(key: string, defaultValue: boolean = false): Promise<boolean> {
    const value = await this.getString(key, defaultValue.toString());
    return value === 'true';
  }

  public async delete(key: string): Promise<void> {
    if (!this.preferences) {
      console.error('StorageManager: Preferences not initialized');
      return;
    }
    try {
      await this.preferences.delete(key);
      await this.preferences.flush();
      console.info(`StorageManager: Deleted data for key: ${key}`);
    } catch (error) {
      console.error(`StorageManager: Failed to delete data for key: ${key}`, error);
    }
  }

  public async clear(): Promise<void> {
    if (!this.preferences) {
      console.error('StorageManager: Preferences not initialized');
      return;
    }
    try {
      await this.preferences.clear();
      await this.preferences.flush();
      console.info('StorageManager: Cleared all data');
    } catch (error) {
      console.error('StorageManager: Failed to clear data', error);
    }
  }

  public async has(key: string): Promise<boolean> {
    if (!this.preferences) {
      return false;
    }
    try {
      const value = await this.preferences.get(key, '');
      return value !== '';
    } catch (error) {
      console.error(`StorageManager: Failed to check existence for key: ${key}`, error);
      return false;
    }
  }
}
