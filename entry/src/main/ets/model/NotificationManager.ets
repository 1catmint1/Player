import { BusinessError } from '@ohos.base';
import { notificationManager } from '@kit.NotificationKit';
import { MusicInfo } from '../types/Music';
import { NotificationIds } from '../utils/Constants';

export class NotificationManager {
  private static instance: NotificationManager | null = null;

  public static getInstance(): NotificationManager {
    if (!NotificationManager.instance) {
      NotificationManager.instance = new NotificationManager();
    }
    return NotificationManager.instance;
  }

  public async createNotificationChannel(): Promise<void> {
    try {
      await notificationManager.addSlot(notificationManager.SlotType.SERVICE_INFORMATION);
      console.info('NotificationManager: Notification channel created successfully');
    } catch (error) {
      console.error('NotificationManager: Failed to create notification channel', error);
    }
  }

  public async sendMusicNotification(musicInfo: MusicInfo, isPlaying: boolean = true): Promise<void> {
    try {
      const notificationRequest: notificationManager.NotificationRequest = {
        id: NotificationIds.MUSIC_PLAYING,
        content: {
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: {
            title: musicInfo.title,
            text: musicInfo.artist,
            additionalText: isPlaying ? '播放中' : '已暂停'
          }
        }
      };
      await notificationManager.publish(notificationRequest);
      console.info('NotificationManager: Music notification sent successfully');
    } catch (error) {
      console.error('NotificationManager: Failed to send music notification', error);
    }
  }

  public async updateMusicNotification(musicInfo: MusicInfo, isPlaying: boolean): Promise<void> {
    await this.sendMusicNotification(musicInfo, isPlaying);
  }

  public async cancelMusicNotification(): Promise<void> {
    try {
      await notificationManager.cancel(NotificationIds.MUSIC_PLAYING);
      console.info(`NotificationManager: Notification ${NotificationIds.MUSIC_PLAYING} cancelled successfully`);
    } catch (error) {
      console.error(`NotificationManager: Failed to cancel notification ${NotificationIds.MUSIC_PLAYING}`,
        error);
    }
  }

  public async cancelAllNotifications(): Promise<void> {
    try {
      await notificationManager.cancelAll();
      console.info('NotificationManager: All notifications cancelled successfully');
    } catch (error) {
      console.error('NotificationManager: Failed to cancel all notifications', error);
    }
  }

  public async checkNotificationPermission(): Promise<boolean> {
    try {
      const result = await notificationManager.isNotificationEnabled();
      console.info(`NotificationManager: Notification permission status: ${result}`);
      return result;
    } catch (error) {
      console.error('NotificationManager: Failed to check notification permission', error);
      return false;
    }
  }

  public async requestNotificationPermission(): Promise<void> {
    try {
      await notificationManager.requestEnableNotification();
      console.info('NotificationManager: Notification permission requested');
    } catch (error) {
      console.error('NotificationManager: Failed to request notification permission', error);
    }
  }
}