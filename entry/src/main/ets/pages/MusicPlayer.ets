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

@Entry
@Component
struct MusicPlayer {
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
  }

  private async initialize(): Promise<void> {
    // 确保 musicManager 已初始化
    let context = AppStorage.get<common.UIAbilityContext>('context');
    if (!this.musicManager && context) {
      this.musicManager = MusicManager.getInstance(context);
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

    // 注册回调：时间更新直接更新 UI（高精度同步）
    if (this.musicManager) {
      this.musicManager.setOnTimeUpdateCallback((time: number) => {
        // 使用AVPlayer的精确时间，避免手动计算误差
        this.currentTime = time;
        // 同时更新播放状态，确保UI及时响应
        if (this.musicManager) {
          this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
        }
        // 手动触发歌词更新，确保实时响应
        this.updateLyricView();
      });
      // 注册回调：状态变化更新播放状态
      this.musicManager.setOnStateChangeCallback((state: PlaybackState) => {
        this.isPlaying = state === PlaybackState.PLAYING;
        if (this.isPlaying) {
          this.startTimer();
        } else {
          this.stopTimer();
        }
      });

      this.currentMusic = this.musicManager.getCurrentMusic();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      this.playMode = this.musicManager.getPlayMode();
    }

    const settings = await this.settingsManager.loadSettings();
    this.showLyrics = settings.showLyrics;
    this.notificationEnabled = settings.notificationEnabled;
    this.vibrationEnabled = settings.vibrationEnabled;

    // 加载当前音乐的歌词
    if (this.currentMusic?.lyricPath) {
      await this.loadLyrics(this.currentMusic.lyricPath);
    }

    // 如果正在播放，启动计时器
    if (this.isPlaying) {
      this.startTimer();
    }
  }

  private async loadLyrics(lyricPath: string): Promise<void> {
    if (!lyricPath || !this.musicManager) return;
    
    this.isLoadingLyrics = true;
    try {
      const lyricText = await this.musicManager.loadLyrics(lyricPath);
      if (lyricText) {
        this.lyrics = this.musicManager.parseLyrics(lyricText);
        console.info(`MusicPlayer: Loaded ${this.lyrics.length} lyrics from ${lyricPath}`);
      } else {
        this.lyrics = [];
        console.info('MusicPlayer: No lyrics found or empty lyrics file');
      }
    } catch (error) {
      console.error('MusicPlayer: Failed to load lyrics', error);
      this.lyrics = [];
    } finally {
      this.isLoadingLyrics = false;
    }
  }

  private async togglePlayPause(): Promise<void> {
    if (!this.musicManager) return;
    try {
      await this.musicManager.togglePlayPause();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;

      if (this.isPlaying) {
        this.playStartTime = Date.now() - this.currentTime;
        this.startTimer();
        if (this.notificationEnabled && this.currentMusic && this.notificationManager) {
          await this.notificationManager.sendMusicNotification(this.currentMusic, true);
        }
        if (this.vibrationEnabled && this.vibratorManager) {
          await this.vibratorManager.vibrate(VibrateMode.LIGHT);
        }
      } else {
        this.stopTimer();
        const playDuration = (Date.now() - this.playStartTime) / 1000;
        if (this.currentMusic && playDuration > 5 && this.historyManager) {
          await this.historyManager.addHistory(this.currentMusic, playDuration);
        }
        if (this.notificationEnabled && this.notificationManager) {
          await this.notificationManager.cancelMusicNotification();
        }
      }
    } catch (error) {
      console.error('MusicPlayer: togglePlayPause failed', error);
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
    }
  }

  private async playNext(): Promise<void> {
    if (!this.musicManager) return;
    try {
      await this.musicManager.playNext();
      this.currentMusic = this.musicManager.getCurrentMusic();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      this.currentTime = 0;
      this.playStartTime = Date.now();

      // 加载新歌曲的歌词
      if (this.currentMusic?.lyricPath) {
        await this.loadLyrics(this.currentMusic.lyricPath);
      } else {
        this.lyrics = [];
      }

      if (this.isPlaying && this.notificationEnabled && this.currentMusic && this.notificationManager) {
        await this.notificationManager.sendMusicNotification(this.currentMusic, true);
      }
      if (this.isPlaying && this.vibrationEnabled && this.vibratorManager) {
        await this.vibratorManager.vibrate(VibrateMode.LIGHT);
      }
    } catch (error) {
      console.error('MusicPlayer: playNext failed', error);
      this.currentMusic = this.musicManager.getCurrentMusic();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
    }
  }

  private async playPrevious(): Promise<void> {
    if (!this.musicManager) return;
    try {
      await this.musicManager.playPrevious();
      this.currentMusic = this.musicManager.getCurrentMusic();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      this.currentTime = 0;
      this.playStartTime = Date.now();

      // 加载新歌曲的歌词
      if (this.currentMusic?.lyricPath) {
        await this.loadLyrics(this.currentMusic.lyricPath);
      } else {
        this.lyrics = [];
      }

      if (this.isPlaying && this.notificationEnabled && this.currentMusic && this.notificationManager) {
        await this.notificationManager.sendMusicNotification(this.currentMusic, true);
      }
      if (this.isPlaying && this.vibrationEnabled && this.vibratorManager) {
        await this.vibratorManager.vibrate(VibrateMode.LIGHT);
      }
    } catch (error) {
      console.error('MusicPlayer: playPrevious failed', error);
      this.currentMusic = this.musicManager.getCurrentMusic();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
    }
  }

  private setPlayMode(mode: PlayMode): void {
    if (!this.musicManager) return;
    this.musicManager.setPlayMode(mode);
    this.playMode = mode;
  }

  private startTimer(): void {
    this.stopTimer();
    // 使用更精确的计时器（100ms间隔），确保UI及时响应
    this.timer = setInterval(() => {
      if (this.musicManager) {
        // 检查播放状态变化
        const state = this.musicManager.getCurrentState();
        const newIsPlaying = state === PlaybackState.PLAYING;
        if (newIsPlaying !== this.isPlaying) {
          this.isPlaying = newIsPlaying;
        }
        
        // 同步当前音乐信息（可能因自动切歌而变化）
        const curMusic = this.musicManager.getCurrentMusic();
        if (curMusic && (!this.currentMusic || curMusic.id !== this.currentMusic.id)) {
          this.currentMusic = curMusic;
          if (curMusic.lyricPath) {
            this.loadLyrics(curMusic.lyricPath);
          }
        }
      }
    }, 100);
  }

  private stopTimer(): void {
    if (this.timer !== -1) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private async onSliderChange(value: number): Promise<void> {
    if (!this.musicManager) return;
    
    this.currentTime = value;
    this.playStartTime = Date.now() - value;
    
    try {
      await this.musicManager.seekTo(value);
    } catch (error) {
      console.error('MusicPlayer: Failed to seek', error);
    }
    
    // 手动触发歌词更新
    this.updateLyricView();
  }

  private updateLyricView(): void {
    // 这个方法会在currentTime变化时被调用，确保歌词及时更新
    // 由于LyricView使用@Prop currentTime，当currentTime变化时会自动触发重新渲染
    // 这里主要是为了确保歌词组件能及时响应时间变化
  }

  build() {
    Column({ space: 0 }) {
      Row({ space: 12 }) {
        Image($r('app.media.ic_back'))
          .width(24)
          .height(24)
          .fillColor('#333333')
          .onClick(() => {
            this.getUIContext().getRouter().back();
          })

        Text('音乐播放器')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .layoutWeight(1)

        Image($r('app.media.ic_settings'))
          .width(24)
          .height(24)
          .fillColor('#666666')
          .onClick(() => {
            this.getUIContext().getRouter().pushUrl({
              url: PageRoutes.SETTINGS
            });
          })
      }
      .width('100%')
      .padding({ left: 24, right: 24, top: 16, bottom: 16 })

      Scroll() {
        Column({ space: 24 }) {
          Column({ space: 16 }) {
            Image(this.currentMusic?.coverPath && this.currentMusic.coverPath !== 'startIcon.png'
              ? $rawfile(this.currentMusic.coverPath)
              : $r('app.media.ic_music_note'))
              .width(200)
              .height(200)
              .borderRadius(16)
              .objectFit(ImageFit.Cover)
              .backgroundColor('#F0F0F0')

            Text(this.currentMusic?.title || '未播放')
              .fontSize(24)
              .fontWeight(FontWeight.Bold)
              .fontColor('#333333')
              .textAlign(TextAlign.Center)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')

            Text(this.currentMusic?.artist || '未知歌手')
              .fontSize(16)
              .fontColor('#666666')
              .textAlign(TextAlign.Center)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')

            Row({ space: 16 }) {
              Text(this.formatTime(this.currentTime))
                .fontSize(12)
                .fontColor('#999999')

              Slider({
                value: this.currentTime,
                min: 0,
                max: this.currentMusic?.duration || 0,
                style: SliderStyle.OutSet
              })
                .blockColor('#FFFFFF')
                .trackColor('#F0F0F0')
                .selectedColor('#FF6B35')
                .showSteps(false)
                .layoutWeight(1)
                .onChange((value: number, mode: SliderChangeMode) => {
                  if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
                    this.onSliderChange(value);
                  }
                })

              Text(this.formatTime(this.currentMusic?.duration || 0))
                .fontSize(12)
                .fontColor('#999999')
            }
            .width('100%')

            Row({ space: 24 }) {
              Image($r('app.media.ic_previous'))
                .width(32)
                .height(32)
                .fillColor('#666666')
                .onClick(() => {
                  this.playPrevious();
                })

              Image(this.isPlaying ? $r('app.media.ic_pause') : $r('app.media.ic_play'))
                .width(64)
                .height(64)
                .fillColor('#FF6B35')
                .onClick(() => {
                  this.togglePlayPause();
                })

              Image($r('app.media.ic_next'))
                .width(32)
                .height(32)
                .fillColor('#666666')
                .onClick(() => {
                  this.playNext();
                })
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)

            Row({ space: 12 }) {
              Image($r('app.media.ic_loop'))
                .width(24)
                .height(24)
                .fillColor(this.playMode === PlayMode.LOOP ? '#FF6B35' : '#CCCCCC')
                .onClick(() => {
                  this.setPlayMode(PlayMode.LOOP);
                })

              Image($r('app.media.ic_random'))
                .width(24)
                .height(24)
                .fillColor(this.playMode === PlayMode.RANDOM ? '#FF6B35' : '#CCCCCC')
                .onClick(() => {
                  this.setPlayMode(PlayMode.RANDOM);
                })

              Image($r('app.media.ic_single'))
                .width(24)
                .height(24)
                .fillColor(this.playMode === PlayMode.SINGLE ? '#FF6B35' : '#CCCCCC')
                .onClick(() => {
                  this.setPlayMode(PlayMode.SINGLE);
                })

              Image($r('app.media.ic_sequence'))
                .width(24)
                .height(24)
                .fillColor(this.playMode === PlayMode.SEQUENCE ? '#FF6B35' : '#CCCCCC')
                .onClick(() => {
                  this.setPlayMode(PlayMode.SEQUENCE);
                })
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)
          }
          .width('100%')
          .padding(24)
          .backgroundColor('#FFFFFF')
          .borderRadius(16)
          .shadow({ radius: 8, color: '#1A000000', offsetX: 0, offsetY: 4 })

          if (this.showLyrics) {
            Column({ space: 8 }) {
              if (this.isLoadingLyrics) {
                Row({ space: 8 }) {
                  LoadingProgress()
                    .width(20)
                    .height(20)
                    .color('#FF6B35')
                  Text('正在加载歌词...')
                    .fontSize(14)
                    .fontColor('#666666')
                }
                .width('100%')
                .justifyContent(FlexAlign.Center)
                .padding(16)
              } else {
                LyricView({
                  lyrics: this.lyrics,
                  currentTime: this.currentTime,
                  autoScroll: true,
                  onLyricClick: (time: number) => {
                    this.onSliderChange(time);
                  }
                })
              }
            }
            .width('100%')
          }
        }
        .width('100%')
        .padding(24)
      }
      .scrollable(ScrollDirection.Vertical)
      .scrollBar(BarState.Off)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F8F9FA')
  }

  private formatTime(milliseconds: number): string {
    const totalSeconds = Math.floor(milliseconds / 1000);
    const minutes = Math.floor(totalSeconds / 60);
    const secs = totalSeconds % 60;
    return `${minutes}:${secs.toString().padStart(2, '0')}`;
  }
}