import { MusicManager } from '../model/MusicManager';
import { MusicInfo, PlaybackState } from '../types/Music';
import { Context } from '@kit.AbilityKit';
import router from '@ohos.router';
import common from '@ohos.app.ability.common';

@Entry
@Component
struct AudioTest {
  @State currentMusic: MusicInfo | null = null;
  @State isPlaying: boolean = false;
  @State currentTime: number = 0;
  @State duration: number = 0;
  @State playList: MusicInfo[] = [];
  @State logMessages: string[] = [];
  @State testResults: string[] = [];

  private musicManager: MusicManager | null = null;
  private timer: number = -1;

  constructor() {
    super();
    let context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.musicManager = MusicManager.getInstance(context);
  }

  aboutToAppear(): void {
    this.initialize();
  }

  aboutToDisappear(): void {
    this.stopTimer();
  }

  private async initialize(): Promise<void> {
    this.addLog('初始化音频测试...');
    
    if (!this.musicManager) {
      let context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      this.musicManager = MusicManager.getInstance(context);
    }
    
    try {
      await this.musicManager.initialize();
      this.playList = this.musicManager.getPlayList();
      this.currentMusic = this.musicManager.getCurrentMusic();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      
      this.addLog(`初始化成功，加载了 ${this.playList.length} 首歌曲`);
      
      if (this.playList.length > 0) {
        this.addLog(`第一首歌曲: ${this.playList[0].title} - ${this.playList[0].artist}`);
        this.addLog(`初始时长: ${this.playList[0].duration}ms`);
      }
      
    } catch (error) {
      this.addLog(`初始化失败: ${error}`);
    }
  }

  private addLog(message: string): void {
    const timestamp = new Date().toLocaleTimeString();
    this.logMessages.unshift(`[${timestamp}] ${message}`);
    if (this.logMessages.length > 20) {
      this.logMessages.pop();
    }
    console.info(`AudioTest: ${message}`);
  }

  private addTestResult(result: string): void {
    this.testResults.push(result);
  }

  private async testPlayFirstSong(): Promise<void> {
    if (!this.musicManager || this.playList.length === 0) return;
    
    this.addLog('测试播放第一首歌曲...');
    
    try {
      const firstSong = this.playList[0];
      this.addLog(`尝试播放: ${firstSong.title}`);
      
      await this.musicManager.playMusic(firstSong);
      this.currentMusic = firstSong;
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      
      if (this.isPlaying) {
        this.addLog('播放成功！');
        this.addTestResult('✅ 音频播放测试通过');
        
        // 启动计时器更新进度
        this.startTimer();
        
        // 等待一段时间后检查时长是否更新
        setTimeout(async () => {
          if (this.currentMusic && this.currentMusic.duration !== 180000) {
            this.addLog(`✅ 时长同步成功: ${this.currentMusic.duration}ms`);
            this.addTestResult('✅ 时长同步测试通过');
          } else {
            this.addLog('❌ 时长同步失败，仍为硬编码值');
            this.addTestResult('❌ 时长同步测试失败');
          }
        }, 2000);
        
      } else {
        this.addLog('❌ 播放失败');
        this.addTestResult('❌ 音频播放测试失败');
      }
      
    } catch (error) {
      this.addLog(`播放失败: ${error}`);
      this.addTestResult('❌ 音频播放测试失败');
    }
  }

  private async togglePlayPause(): Promise<void> {
    if (!this.musicManager) return;
    
    try {
      await this.musicManager.togglePlayPause();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      
      if (this.isPlaying) {
        this.addLog('继续播放');
        this.startTimer();
      } else {
        this.addLog('暂停播放');
        this.stopTimer();
      }
      
    } catch (error) {
      this.addLog(`播放控制失败: ${error}`);
    }
  }

  private async testNextSong(): Promise<void> {
    if (!this.musicManager || this.playList.length < 2) return;
    
    this.addLog('测试播放下一首歌曲...');
    
    try {
      await this.musicManager.playNext();
      this.currentMusic = this.musicManager.getCurrentMusic();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      
      if (this.isPlaying && this.currentMusic) {
        this.addLog(`切换到: ${this.currentMusic.title}`);
        this.addTestResult('✅ 切歌测试通过');
        
        // 重置计时器
        this.stopTimer();
        this.currentTime = 0;
        if (this.isPlaying) {
          this.startTimer();
        }
        
      } else {
        this.addLog('❌ 切歌失败');
        this.addTestResult('❌ 切歌测试失败');
      }
      
    } catch (error) {
      this.addLog(`切歌失败: ${error}`);
      this.addTestResult('❌ 切歌测试失败');
    }
  }

  private startTimer(): void {
    this.stopTimer();
    this.timer = setInterval(async () => {
      if (this.musicManager && this.isPlaying) {
        try {
          // 优先使用AVPlayer的精确时间
          const realTime = await this.musicManager.getCurrentTime();
          if (realTime > 0) {
            this.currentTime = realTime;
          }
          
          if (this.currentMusic) {
            this.duration = this.currentMusic.duration;
          }
          
        } catch (error) {
          console.warn('AudioTest: Failed to get current time, using fallback');
          // 备用方案：基于上次时间的增量计算
          this.currentTime += 100;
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

  private formatTime(milliseconds: number): string {
    const totalSeconds = Math.floor(milliseconds / 1000);
    const minutes = Math.floor(totalSeconds / 60);
    const secs = totalSeconds % 60;
    return `${minutes}:${secs.toString().padStart(2, '0')}`;
  }

  private goBack(): void {
    this.getUIContext().getRouter().back();
  }

  build() {
    Column({ space: 0 }) {
      // 标题栏
      Row({ space: 12 }) {
        Image($r('app.media.ic_back'))
          .width(24)
          .height(24)
          .fillColor('#333333')
          .onClick(() => this.goBack())

        Text('音频播放测试')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 24, right: 24, top: 16, bottom: 16 })

      Scroll() {
        Column({ space: 16 }) {
          // 测试结果
          if (this.testResults.length > 0) {
            Column({ space: 8 }) {
              Text('测试结果')
                .fontSize(18)
                .fontWeight(FontWeight.Medium)
                .fontColor('#333333')

              ForEach(this.testResults, (result: string) => {
                Text(result)
                  .fontSize(14)
                  .fontColor(result.startsWith('✅') ? '#34C759' : '#FF3B30')
                  .width('100%')
                  .padding(8)
                  .backgroundColor(result.startsWith('✅') ? '#E8F5E8' : '#FFE5E5')
                  .borderRadius(4)
              })
            }
            .width('100%')
            .padding(16)
            .backgroundColor('#FFFFFF')
            .borderRadius(12)
          }

          // 播放控制
          Column({ space: 12 }) {
            Text('播放控制')
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .fontColor('#333333')

            Row({ space: 8 }) {
              Button('测试播放')
                .fontSize(14)
                .fontColor('#FFFFFF')
                .backgroundColor('#007AFF')
                .borderRadius(8)
                .layoutWeight(1)
                .onClick(() => {
                  this.testPlayFirstSong();
                })

              Button(this.isPlaying ? '暂停' : '播放')
                .fontSize(14)
                .fontColor('#FFFFFF')
                .backgroundColor(this.isPlaying ? '#FF9500' : '#34C759')
                .borderRadius(8)
                .layoutWeight(1)
                .onClick(() => {
                  this.togglePlayPause();
                })

              Button('下一首')
                .fontSize(14)
                .fontColor('#FFFFFF')
                .backgroundColor('#5856D6')
                .borderRadius(8)
                .layoutWeight(1)
                .onClick(() => {
                  this.testNextSong();
                })
            }
            .width('100%')

            // 播放信息
            if (this.currentMusic) {
              Column({ space: 8 }) {
                Text(this.currentMusic.title)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#333333')

                Text(this.currentMusic.artist)
                  .fontSize(14)
                  .fontColor('#666666')

                Row({ space: 16 }) {
                  Text(this.formatTime(this.currentTime))
                    .fontSize(12)
                    .fontColor('#999999')

                  Slider({
                    value: this.currentTime,
                    min: 0,
                    max: this.duration || 1,
                    style: SliderStyle.OutSet
                  })
                    .blockColor('#FFFFFF')
                    .trackColor('#F0F0F0')
                    .selectedColor('#007AFF')
                    .showSteps(false)
                    .layoutWeight(1)

                  Text(this.formatTime(this.duration))
                    .fontSize(12)
                    .fontColor('#999999')
                }
                .width('100%')

                Text(`时长: ${this.duration}ms`)
                  .fontSize(12)
                  .fontColor('#999999')
              }
              .width('100%')
              .padding(16)
              .backgroundColor('#F8F9FA')
              .borderRadius(8)
            }
          }
          .width('100%')
          .padding(16)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)

          // 日志输出
          Column({ space: 12 }) {
            Row({ space: 8 }) {
              Text('调试日志')
                .fontSize(18)
                .fontWeight(FontWeight.Medium)
                .fontColor('#333333')
                .layoutWeight(1)

              Button('清空日志')
                .fontSize(12)
                .fontColor('#666666')
                .backgroundColor('#F5F5F5')
                .borderRadius(12)
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .onClick(() => {
                  this.logMessages = [];
                })
            }
            .width('100%')

            Scroll() {
              Column({ space: 4 }) {
                ForEach(this.logMessages, (log: string) => {
                  Text(log)
                    .fontSize(12)
                    .fontColor('#666666')
                    .width('100%')
                    .textAlign(TextAlign.Start)
                })
              }
              .width('100%')
            }
            .height(200)
            .backgroundColor('#F8F9FA')
            .borderRadius(8)
            .padding(8)
          }
          .width('100%')
          .padding(16)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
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
}