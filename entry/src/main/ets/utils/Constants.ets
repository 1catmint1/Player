import { MusicInfo } from '../types/Music';
import { AppSettings } from '../types/Settings';

// 存储键值常量
export class StorageKeys {
  static readonly MUSIC_LIST = 'music_list';
  static readonly PLAYER_STATE = 'player_state';
  static readonly PLAY_HISTORY = 'play_history';
  static readonly APP_SETTINGS = 'app_settings';
  static readonly DEVICE_MUSIC_LIST = 'device_music_list';
}

// 默认音乐列表 - 现在由MusicManager动态扫描rawfile目录生成
export const DEFAULT_MUSIC_LIST: MusicInfo[] = [
  // 保留默认列表作为备份，实际使用时会动态扫描rawfile目录
  {
    id: '1',
    title: '晴天',
    artist: '周杰伦',
    album: '叶惠美',
    duration: 258,
    filePath: 'song_1.flac',
    coverPath: 'startIcon.png',
    lyricPath: 'song_1_lyrics.lrc',
    source: 'local'
  },
  {
    id: '2',
    title: '七里香',
    artist: '周杰伦',
    album: '七里香',
    duration: 299,
    filePath: 'song_2.flac',
    coverPath: 'startIcon.png',
    lyricPath: 'song_2_lyrics.lrc',
    source: 'local'
  },
  {
    id: '3',
    title: '青花瓷',
    artist: '周杰伦',
    album: '我很忙',
    duration: 236,
    filePath: 'song_3.flac',
    coverPath: 'startIcon.png',
    lyricPath: 'song_3_lyrics.lrc',
    source: 'local'
  }
];

// 通知ID常量
export class NotificationIds {
  static readonly MUSIC_PLAYING = 1001;
}

// 页面路由路径
export class PageRoutes {
  static readonly INDEX = 'pages/Index';
  static readonly MUSIC_PLAYER = 'pages/MusicPlayer';
  static readonly PLAY_HISTORY = 'pages/PlayHistory';
  static readonly SETTINGS = 'pages/Settings';
  static readonly FILE_PICKER_TEST = 'pages/FilePickerTest';
  static readonly AUDIO_TEST = 'pages/AudioTest';
}

// 默认用户设置
export const DEFAULT_SETTINGS: AppSettings = {
  theme: 'light',
  language: 'zh',
  autoPlay: true,
  showLyrics: true,
  lyricFontSize: 16,
  lyricBgOpacity: 80,
  notificationEnabled: true,
  vibrationEnabled: true
};

// 音乐文件扩展名数组
export const MusicFileExtensions: string[] = ['.flac', '.mp3', '.wav'];

// 歌词文件扩展名数组
export const LyricFileExtensions: string[] = ['.lrc'];