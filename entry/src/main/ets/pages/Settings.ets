import { SettingsManager } from '../model/SettingsManager';
import { AppSettings } from '../types/Settings';
import { SettingItem } from '../components/SettingItem';
import router from '@ohos.router';

@Entry
@Component
struct SettingsPage {
  @State settings: AppSettings = SettingsManager.getInstance().getCurrentSettings();

  private onBackClick(): void {
    this.getUIContext().getRouter().back();
  }

  private onThemeChange(): void {
    // 切换主题逻辑
    console.log('切换主题');
  }

  private onLanguageChange(): void {
    // 切换语言逻辑
    console.log('切换语言');
  }

  private onAutoPlayChange(value: boolean): void {
    this.settings.autoPlay = value;
    SettingsManager.getInstance().saveSettings(this.settings);
  }

  private onShowLyricsChange(value: boolean): void {
    this.settings.showLyrics = value;
    SettingsManager.getInstance().saveSettings(this.settings);
  }

  private onNotificationChange(value: boolean): void {
    this.settings.notificationEnabled = value;
    SettingsManager.getInstance().saveSettings(this.settings);
  }

  private onVibrationChange(value: boolean): void {
    this.settings.vibrationEnabled = value;
    SettingsManager.getInstance().saveSettings(this.settings);
  }

  build() {
    Column() {
      // 顶部标题栏
      Row() {
        // 返回按钮
        Image($r('app.media.ic_back'))
          .width(24)
          .height(24)
          .margin({ left: 16, right: 16 })
          .onClick(() => {
            this.onBackClick();
          })
        
        Text('设置')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .layoutWeight(1)
      }
      .width('100%')
      .height(56)
      .backgroundColor('#FFFFFF')
      .alignItems(VerticalAlign.Center)

      // 设置内容
      Scroll() {
        Column({ space: 16 }) {
          // 显示设置
          Column({ space: 8 }) {
            Text('显示设置')
              .fontSize(14)
              .fontColor('#666666')
              .alignSelf(ItemAlign.Start)

            SettingItem({
              title: '主题',
              subtitle: this.settings.theme === 'light' ? '浅色' : '深色',
              showSwitch: false,
              switchValue: false,
              onItemClick: () => this.onThemeChange()
            })

            SettingItem({
              title: '语言',
              subtitle: this.settings.language === 'zh' ? '简体中文' : 'English',
              showSwitch: false,
              switchValue: false,
              onItemClick: () => this.onLanguageChange()
            })
          }

          // 播放设置
          Column({ space: 8 }) {
            Text('播放设置')
              .fontSize(14)
              .fontColor('#666666')
              .alignSelf(ItemAlign.Start)

            SettingItem({
              title: '自动播放',
              subtitle: '打开应用时自动播放音乐',
              showSwitch: true,
              switchValue: this.settings.autoPlay,
              onSwitchChange: (value: boolean) => this.onAutoPlayChange(value)
            })

            SettingItem({
              title: '显示歌词',
              subtitle: '在播放器页面显示歌词',
              showSwitch: true,
              switchValue: this.settings.showLyrics,
              onSwitchChange: (value: boolean) => this.onShowLyricsChange(value)
            })
          }

          // 系统设置
          Column({ space: 8 }) {
            Text('系统设置')
              .fontSize(14)
              .fontColor('#666666')
              .alignSelf(ItemAlign.Start)

            SettingItem({
              title: '播放通知',
              subtitle: '在通知栏显示播放状态',
              showSwitch: true,
              switchValue: this.settings.notificationEnabled,
              onSwitchChange: (value: boolean) => this.onNotificationChange(value)
            })

            SettingItem({
              title: '启用震动',
              subtitle: '播放控制时提供震动反馈',
              showSwitch: true,
              switchValue: this.settings.vibrationEnabled,
              onSwitchChange: (value: boolean) => this.onVibrationChange(value)
            })
          }
        }
        .width('100%')
        .padding(16)
      }
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }
}