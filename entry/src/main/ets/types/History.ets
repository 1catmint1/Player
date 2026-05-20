import { MusicInfo } from './Music';

// 播放历史项
export interface PlayHistoryItem {
  id: string;
  musicInfo: MusicInfo;
  playTime: number;
  playDuration: number;
  playCount: number;
}

// 历史统计
export interface HistoryStatistics {
  totalCount: number;
  totalDuration: number;
  topMusicList: MusicInfo[];
  timeDistribution: TimeDistribution[];
}

// 时间分布
export interface TimeDistribution {
  hour: number;
  count: number;
}
