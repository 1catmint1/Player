// 应用设置
export interface AppSettings {
  theme: string;
  language: string;
  autoPlay: boolean;
  showLyrics: boolean;
  lyricFontSize: number;
  lyricBgOpacity: number;
  notificationEnabled: boolean;
  vibrationEnabled: boolean;
}

// 震动模式枚举
export enum VibrateMode {
  LIGHT = 'light',
  MEDIUM = 'medium',
  HEAVY = 'heavy'
}
