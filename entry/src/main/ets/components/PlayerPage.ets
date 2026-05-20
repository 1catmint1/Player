import { MusicManager } from '../model/MusicManager';
import { HistoryManager } from '../model/HistoryManager';
import { NotificationManager } from '../model/NotificationManager';
import { VibratorManager } from '../model/VibratorManager';
import { SettingsManager } from '../model/SettingsManager';
import { MusicInfo, PlaybackState, PlayMode, LyricInfo } from '../types/Music';
import { PageRoutes } from '../utils/Constants';
import { LyricView } from '../components/LyricView';
import { Context } from '@kit.AbilityKit';
import { VibrateMode } from '../types/Settings';
import router from '@ohos.router';
import common from '@ohos.app.ability.common';
import fileIO from '@ohos.fileio';
import util from '@ohos.util';

@Component
export struct PlayerPage {
  @State currentMusic: MusicInfo | null = null;
  @State isPlaying: boolean = false;
  @State playMode: PlayMode = PlayMode.SEQUENCE;
  @State lyrics: LyricInfo[] = [];
  @State currentTime: number = 0;
  @State showLyrics: boolean = true;
  @State notificationEnabled: boolean = true;
  @State vibrationEnabled: boolean = true;
  @State isLoadingLyrics: boolean = false;

  private musicManager: MusicManager | null = null;
  private historyManager: HistoryManager | null = null;
  private notificationManager: NotificationManager | null = null;
  private vibratorManager: VibratorManager | null = null;
  private settingsManager: SettingsManager | null = null;
  private playStartTime: number = 0;
  private timer: number = -1;

  constructor() {
    super();
    let context = AppStorage.get<common.UIAbilityContext>('context');
    if (context) {
      this.musicManager = MusicManager.getInstance(context);
    }
    this.historyManager = HistoryManager.getInstance();
    this.notificationManager = NotificationManager.getInstance();
    this.vibratorManager = VibratorManager.getInstance();
    this.settingsManager = SettingsManager.getInstance();
  }

  aboutToAppear(): void {
    this.initialize();
  }

  aboutToDisappear(): void {
    this.stopTimer();
    // 页面销毁时保存播放历史
    this.savePlayHistory();
  }

  // 保存播放历史
  private savePlayHistory(): void {
    if (this.currentMusic && this.playStartTime > 0) {
      const playDuration = (Date.now() - this.playStartTime) / 1000;
      if (playDuration > 5 && this.historyManager) {
        // 异步保存，不阻塞页面销毁
        this.historyManager.addHistory(this.currentMusic, playDuration);
      }
    }
  }

  private async initialize(): Promise<void> {
    let context = AppStorage.get<common.UIAbilityContext>('context');
    if (!this.musicManager && context) {
      this.musicManager = MusicManager.getInstance(context);
    }
    // 确保 MusicManager 已初始化
    if (this.musicManager && context) {
      await this.musicManager.initialize();
    }
    if (!this.historyManager) {
      this.historyManager = HistoryManager.getInstance();
      if (context) {
        await this.historyManager.initialize(context);
      }
    }
    if (!this.settingsManager) {
      this.settingsManager = SettingsManager.getInstance();
    }

    if (this.musicManager) {
      this.musicManager.setOnTimeUpdateCallback((time: number) => {
        this.currentTime = time;
        if (this.musicManager) {
          this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
        }
        this.updateLyricView();
      });
      this.musicManager.setOnStateChangeCallback((state: PlaybackState) => {
        this.isPlaying = state === PlaybackState.PLAYING;
        if (this.isPlaying) {
          // 播放开始时重置计时
          this.playStartTime = Date.now();
          this.startTimer();
        } else {
          this.stopTimer();
        }
      });

      this.currentMusic = this.musicManager.getCurrentMusic();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      this.playMode = this.musicManager.getPlayMode();

      // 如果已经在播放状态，初始化播放开始时间
      if (this.isPlaying) {
        this.playStartTime = Date.now();
      }
    }

    const settings = await this.settingsManager.loadSettings();
    this.showLyrics = settings.showLyrics;
    this.notificationEnabled = settings.notificationEnabled;
    this.vibrationEnabled = settings.vibrationEnabled;

    if (this.currentMusic) {
      await this.loadLyrics(this.currentMusic);
    }
  }

  private async loadLyrics(music: MusicInfo): Promise<void> {
    if (!music.lyricPath || !this.musicManager) {
      this.lyrics = [];
      return;
    }

    this.isLoadingLyrics = true;
    try {
      const lyricText = await this.musicManager.loadLyrics(music.lyricPath);
      if (lyricText) {
        this.lyrics = this.musicManager.parseLyrics(lyricText);
        console.info(`PlayerPage: Loaded ${this.lyrics.length} lyrics from ${music.lyricPath}`);
      } else {
        this.lyrics = [];
        console.info('PlayerPage: No lyrics found or empty lyrics file');
      }
    } catch (error) {
      console.error('PlayerPage: Failed to load lyrics', error);
      this.lyrics = [];
    } finally {
      this.isLoadingLyrics = false;
    }
  }

  private updateLyricView(): void {
    // 歌词更新逻辑
  }

  private startTimer(): void {
    this.stopTimer();
    // 如果 playStartTime 未设置，则初始化
    if (this.playStartTime === 0) {
      this.playStartTime = Date.now();
    }
    this.timer = setInterval(() => {
      // 定时器逻辑
    }, 1000);
  }

  private stopTimer(): void {
    if (this.timer !== -1) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private async togglePlayPause(): Promise<void> {
    if (!this.musicManager) return;
    await this.musicManager.togglePlayPause();
    this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;

    // 暂停时保存播放历史
    if (!this.isPlaying && this.currentMusic && this.playStartTime > 0) {
      const playDuration = (Date.now() - this.playStartTime) / 1000;
      if (playDuration > 5 && this.historyManager) {
        await this.historyManager.addHistory(this.currentMusic, playDuration);
      }
    } else if (this.isPlaying) {
      // 开始播放时重置计时
      this.playStartTime = Date.now();
    }
  }

  private async playPrevious(): Promise<void> {
    if (!this.musicManager) return;

    // 切换歌曲前保存当前播放历史
    if (this.currentMusic && this.playStartTime > 0) {
      const playDuration = (Date.now() - this.playStartTime) / 1000;
      if (playDuration > 5 && this.historyManager) {
        await this.historyManager.addHistory(this.currentMusic, playDuration);
      }
    }

    await this.musicManager.playPrevious();
    this.currentMusic = this.musicManager.getCurrentMusic();
    this.playStartTime = Date.now(); // 重置计时
    if (this.currentMusic) {
      await this.loadLyrics(this.currentMusic);
      // 立即添加新歌曲到历史记录
      if (this.historyManager) {
        await this.historyManager.addHistory(this.currentMusic, 0);
      }
    }
  }

  private async playNext(): Promise<void> {
    if (!this.musicManager) return;

    // 切换歌曲前保存当前播放历史
    if (this.currentMusic && this.playStartTime > 0) {
      const playDuration = (Date.now() - this.playStartTime) / 1000;
      if (playDuration > 5 && this.historyManager) {
        await this.historyManager.addHistory(this.currentMusic, playDuration);
      }
    }

    await this.musicManager.playNext();
    this.currentMusic = this.musicManager.getCurrentMusic();
    this.playStartTime = Date.now(); // 重置计时
    if (this.currentMusic) {
      await this.loadLyrics(this.currentMusic);
      // 立即添加新歌曲到历史记录
      if (this.historyManager) {
        await this.historyManager.addHistory(this.currentMusic, 0);
      }
    }
  }

  private async togglePlayMode(): Promise<void> {
    if (!this.musicManager) return;
    this.musicManager.switchPlayMode();
    this.playMode = this.musicManager.getPlayMode();
  }

  build() {
    Column({ space: 0 }) {
      // 顶部标题栏
      Row() {
        Text('音乐播放')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 24, right: 24, top: 16, bottom: 16 })

      if (this.currentMusic) {
        // 播放器内容
        Column({ space: 24 }) {
          // 专辑封面
          Image($r('app.media.ic_music_note'))
            .width(200)
            .height(200)
            .borderRadius(16)
            .backgroundColor('#F0F0F0')

          // 歌曲信息
          Column({ space: 8 }) {
            Text(this.currentMusic.title)
              .fontSize(24)
              .fontWeight(FontWeight.Bold)
              .fontColor('#333333')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Text(this.currentMusic.artist)
              .fontSize(16)
              .fontColor('#666666')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)

          // 进度条
          Row() {
            Text(this.formatTime(this.currentTime))
              .fontSize(12)
              .fontColor('#999999')

            Progress({
              value: this.currentTime,
              total: this.currentMusic.duration * 1000,
              type: ProgressType.Linear
            })
              .layoutWeight(1)
              .color('#FF6B35')
              .backgroundColor('#E0E0E0')

            Text(this.formatTime(this.currentMusic.duration * 1000))
              .fontSize(12)
              .fontColor('#999999')
          }
          .width('100%')
          .padding({ left: 24, right: 24 })

          // 播放控制按钮
          Row({ space: 32 }) {
            // 上一首
            Image($r('app.media.ic_previous'))
              .width(48)
              .height(48)
              .fillColor('#333333')
              .onClick(() => this.playPrevious())

            // 播放/暂停
            Image(this.isPlaying ? $r('app.media.ic_pause') : $r('app.media.ic_play'))
              .width(64)
              .height(64)
              .fillColor('#FF6B35')
              .onClick(() => this.togglePlayPause())

            // 下一首
            Image($r('app.media.ic_next'))
              .width(48)
              .height(48)
              .fillColor('#333333')
              .onClick(() => this.playNext())
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)

          // 播放模式
          Row({ space: 16 }) {
            Text(this.getPlayModeText())
              .fontSize(14)
              .fontColor('#666666')
              .onClick(() => this.togglePlayMode())
          }
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        // 无音乐时的提示
        Column({ space: 16 }) {
          Image($r('app.media.ic_music_note'))
            .width(80)
            .height(80)
            .fillColor('#CCCCCC')

          Text('暂无播放中的音乐')
            .fontSize(16)
            .fontColor('#666666')

          Text('请从音乐库中选择歌曲')
            .fontSize(14)
            .fontColor('#999999')
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F8F9FA')
  }

  private formatTime(ms: number): string {
    const totalSeconds = Math.floor(ms / 1000);
    const minutes = Math.floor(totalSeconds / 60);
    const seconds = totalSeconds % 60;
    return `${minutes.toString().padStart(2, '0')}:${seconds.toString().padStart(2, '0')}`;
  }

  private getPlayModeText(): string {
    switch (this.playMode) {
      case PlayMode.SEQUENCE:
        return '顺序播放';
      case PlayMode.LOOP:
        return '单曲循环';
      case PlayMode.RANDOM:
        return '随机播放';
      default:
        return '顺序播放';
    }
  }
}
