import { PlayHistoryItem, HistoryStatistics, TimeDistribution } from '../types/History';
import { MusicInfo } from '../types/Music';
import { StorageManager } from './StorageManager';
import { StorageKeys } from '../utils/Constants';
import common from '@ohos.app.ability.common';

export class HistoryManager {
  private static instance: HistoryManager | null = null;
  private storageManager: StorageManager;
  private context: common.UIAbilityContext | null = null;

  public static getInstance(): HistoryManager {
    if (!HistoryManager.instance) {
      HistoryManager.instance = new HistoryManager();
    }
    return HistoryManager.instance;
  }

  private constructor() {
    this.storageManager = StorageManager.getInstance();
  }

  public async initialize(context: common.UIAbilityContext): Promise<void> {
    this.context = context;
    await this.storageManager.initialize(context);
  }

  public async addHistory(musicInfo: MusicInfo, duration: number): Promise<void> {
    try {
      const history = await this.getHistoryList();

      // 查找是否已存在
      let existingIndex = -1;
      for (let i = 0; i < history.length; i++) {
        if (history[i].musicInfo.id === musicInfo.id) {
          existingIndex = i;
          break;
        }
      }

      if (existingIndex >= 0) {
        // 更新已有记录
        const existingItem = history[existingIndex];
        existingItem.playTime = Date.now();
        existingItem.playDuration += duration;
        existingItem.playCount += 1;
        // 移到列表开头
        const item = history[existingIndex];
        for (let i = existingIndex; i > 0; i--) {
          history[i] = history[i - 1];
        }
        history[0] = item;
      } else {
        // 添加新记录
        const newItem: PlayHistoryItem = {
          id: `history_${Date.now()}`,
          musicInfo: musicInfo,
          playTime: Date.now(),
          playDuration: duration,
          playCount: 1
        };
        // 在开头插入
        for (let i = history.length; i > 0; i--) {
          history[i] = history[i - 1];
        }
        history[0] = newItem;
      }

      // 限制最多100条
      while (history.length > 100) {
        history.pop();
      }

      await this.storageManager.setObject(StorageKeys.PLAY_HISTORY, history);
      console.info('HistoryManager: Play history saved successfully');
    } catch (error) {
      console.error('HistoryManager: Failed to save play history', error);
    }
  }

  public async getHistoryList(): Promise<PlayHistoryItem[]> {
    try {
      const history = await this.storageManager.getObject<PlayHistoryItem[]>(StorageKeys.PLAY_HISTORY, []);
      // 检测并清除包含乱码的历史记录
      let hasGarbled = false;
      const cleanHistory: PlayHistoryItem[] = [];
      for (let i = 0; i < history.length; i++) {
        const item = history[i];
        if (this.isGarbledText(item.musicInfo.title) || this.isGarbledText(item.musicInfo.artist)) {
          hasGarbled = true;
          console.info(`HistoryManager: Removing garbled history item: ${item.musicInfo.title}`);
        } else {
          cleanHistory.push(item);
        }
      }
      if (hasGarbled) {
        await this.storageManager.setObject(StorageKeys.PLAY_HISTORY, cleanHistory);
        console.info('HistoryManager: Cleaned up garbled history records');
      }
      return cleanHistory;
    } catch (error) {
      console.error('HistoryManager: Failed to get play history', error);
      return [];
    }
  }

  // 检测乱码文本：包含 UTF-8 逐字节解码产生的典型乱码字符
  private isGarbledText(text: string): boolean {
    if (!text) return false;
    // 乱码特征：包含 â, ¡, £, ¬, ±, ç, è, é, ê, ë 等拉丁扩展字符
    // 这些是 UTF-8 多字节字符被逐字节 fromCharCode 解码后的典型产物
    const garbledChars = ['â', '¡', '£', '¬', '±', 'ç', 'è', 'é', 'ê', 'ë', 'ï', '¼', '¿', 'ã', 'ð'];
    for (let i = 0; i < garbledChars.length; i++) {
      if (text.indexOf(garbledChars[i]) >= 0) {
        return true;
      }
    }
    return false;
  }

  public async deleteHistory(id: string): Promise<void> {
    try {
      const history = await this.getHistoryList();
      // 查找并删除
      let index = -1;
      for (let i = 0; i < history.length; i++) {
        if (history[i].id === id) {
          index = i;
          break;
        }
      }
      if (index >= 0) {
        // 移除元素
        for (let i = index; i < history.length - 1; i++) {
          history[i] = history[i + 1];
        }
        history.pop();
        await this.storageManager.setObject(StorageKeys.PLAY_HISTORY, history);
        console.info(`HistoryManager: History item ${id} deleted successfully`);
      }
    } catch (error) {
      console.error('HistoryManager: Failed to delete history item', error);
    }
  }

  public async clearHistory(): Promise<void> {
    try {
      await this.storageManager.delete(StorageKeys.PLAY_HISTORY);
      console.info('HistoryManager: Play history cleared successfully');
    } catch (error) {
      console.error('HistoryManager: Failed to clear play history', error);
    }
  }

  public async getStatistics(): Promise<HistoryStatistics> {
    try {
      const history = await this.getHistoryList();
      const totalCount = history.length;

      // 计算总播放时长
      let totalDuration = 0;
      for (let i = 0; i < history.length; i++) {
        totalDuration += history[i].playDuration;
      }

      // 获取播放次数最多的前10首
      const sorted: PlayHistoryItem[] = [];
      for (let i = 0; i < history.length; i++) {
        sorted.push(history[i]);
      }
      sorted.sort((a, b) => b.playCount - a.playCount);
      const topMusicList: MusicInfo[] = [];
      const limit = sorted.length < 10 ? sorted.length : 10;
      for (let i = 0; i < limit; i++) {
        topMusicList.push(sorted[i].musicInfo);
      }

      // 计算时间分布
      const timeDistribution: TimeDistribution[] = [];
      for (let i = 0; i < history.length; i++) {
        const hour = new Date(history[i].playTime).getHours();
        let found = false;
        for (let j = 0; j < timeDistribution.length; j++) {
          if (timeDistribution[j].hour === hour) {
            timeDistribution[j].count += 1;
            found = true;
            break;
          }
        }
        if (!found) {
          const td: TimeDistribution = { hour: hour, count: 1 };
          timeDistribution.push(td);
        }
      }
      timeDistribution.sort((a, b) => a.hour - b.hour);

      return {
        totalCount: totalCount,
        totalDuration: totalDuration,
        topMusicList: topMusicList,
        timeDistribution: timeDistribution
      };
    } catch (error) {
      console.error('HistoryManager: Failed to get statistics', error);
      return {
        totalCount: 0,
        totalDuration: 0,
        topMusicList: [],
        timeDistribution: []
      };
    }
  }
}
