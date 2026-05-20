// 音乐信息接口
export interface MusicInfo {
  id: string;
  title: string;
  artist: string;
  album: string;
  duration: number;
  filePath: string;
  coverPath?: string;
  lyricPath?: string;
  source?: 'local' | 'device'; // 音乐来源：本地资源或设备文件
  hasEmbeddedCover?: boolean; // 是否有内嵌封面
}

// 歌词信息接口
export interface LyricInfo {
  time: number;
  text: string;
}

// 播放状态枚举
export enum PlaybackState {
  IDLE = 'idle',
  PLAYING = 'playing',
  PAUSED = 'paused',
  STOPPED = 'stopped',
  BUFFERING = 'buffering'
}

// 播放模式枚举
export enum PlayMode {
  SEQUENCE = 'sequence',
  LOOP = 'loop',
  RANDOM = 'random',
  SINGLE = 'single'
}