import { HistoryManager } from '../model/HistoryManager';
import { HistoryStatistics, PlayHistoryItem } from '../types/History';
import { MusicInfo } from '../types/Music';
import { HistoryCard } from '../components/HistoryCard';
import { Context } from '@kit.AbilityKit';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';

@Entry
@Component
struct PlayHistory {
  @State historyList: PlayHistoryItem[] = [];
  @State statistics: HistoryStatistics = {
    totalCount: 0,
    totalDuration: 0,
    topMusicList: [],
    timeDistribution: []
  };

  private historyManager: HistoryManager | null = null;

  constructor() {
    super();
    this.historyManager = HistoryManager.getInstance();
  }

  aboutToAppear(): void {
    this.loadHistory();
  }

  private async loadHistory(): Promise<void> {
    if (!this.historyManager) return;
    try {
      let context = AppStorage.get<common.UIAbilityContext>('context');
      if (context) {
        await this.historyManager.initialize(context);
      }
      this.historyList = await this.historyManager.getHistoryList();
      this.statistics = await this.historyManager.getStatistics();
    } catch (error) {
      console.error('PlayHistory: Failed to load history', error);
    }
  }

  private async playMusic(historyItem: PlayHistoryItem): Promise<void> {
    router.pushUrl({
      url: 'pages/MusicPlayer',
      params: {
        music: historyItem.musicInfo
      }
    });
  }

  private async deleteHistory(historyItem: PlayHistoryItem): Promise<void> {
    if (!this.historyManager) return;
    await this.historyManager.deleteHistory(historyItem.id);
    await this.loadHistory();
  }

  private async clearHistory(): Promise<void> {
    if (!this.historyManager) return;
    await this.historyManager.clearHistory();
    await this.loadHistory();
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

        Text('播放历史')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .layoutWeight(1)

        Text('清空')
          .fontSize(14)
          .fontColor('#FF6B35')
          .onClick(() => {
            this.clearHistory();
          })
      }
      .width('100%')
      .padding({ left: 24, right: 24, top: 16, bottom: 16 })

      if (this.statistics.totalCount > 0) {
        this.StatisticsSection()
      }

      if (this.historyList.length > 0) {
        Scroll() {
          Column({ space: 12 }) {
            ForEach(this.historyList, (historyItem: PlayHistoryItem) => {
              HistoryCard({
                historyItem: historyItem,
                onPlayClick: () => { this.playMusic(historyItem); },
                onDeleteClick: () => { this.deleteHistory(historyItem); }
              })
            }, (historyItem: PlayHistoryItem) => historyItem.id)
          }
          .width('100%')
          .padding(24)
        }
        .scrollable(ScrollDirection.Vertical)
        .scrollBar(BarState.Off)
        .layoutWeight(1)
      } else {
        Column({ space: 8 }) {
          Image($r('app.media.ic_history'))
            .width(80)
            .height(80)
            .fillColor('#CCCCCC')

          Text('暂无播放记录')
            .fontSize(16)
            .fontColor('#999999')

          Text('开始播放音乐后，这里会显示您的播放历史')
            .fontSize(14)
            .fontColor('#CCCCCC')
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F8F9FA')
  }

  @Builder
  StatisticsSection() {
    Column({ space: 16 }) {
      Text('播放统计')
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .fontColor('#333333')
        .alignSelf(ItemAlign.Start)

      Row({ space: 16 }) {
        Column({ space: 8 }) {
          Text(`${this.statistics.totalCount}`)
            .fontSize(32)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FF6B35')

          Text('总播放次数')
            .fontSize(14)
            .fontColor('#666666')
        }
        .width('50%')
        .padding(20)
        .backgroundColor('#FFFFFF')
        .borderRadius(12)
        .shadow({ radius: 4, color: '#1A000000', offsetX: 0, offsetY: 2 })

        Column({ space: 8 }) {
          Text(this.formatDuration(this.statistics.totalDuration))
            .fontSize(32)
            .fontWeight(FontWeight.Bold)
            .fontColor('#66BB6A')

          Text('总播放时长')
            .fontSize(14)
            .fontColor('#666666')
        }
        .width('50%')
        .padding(20)
        .backgroundColor('#FFFFFF')
        .borderRadius(12)
        .shadow({ radius: 4, color: '#1A000000', offsetX: 0, offsetY: 2 })
      }
      .width('100%')

      if (this.statistics.topMusicList.length > 0) {
        Column({ space: 12 }) {
          Text('最常播放')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#333333')
            .alignSelf(ItemAlign.Start)

          Column({ space: 8 }) {
            ForEach(this.statistics.topMusicList.slice(0, 5), (music: MusicInfo, index: number) => {
              Row({ space: 12 }) {
                Text(`${index + 1}`)
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(index < 3 ? '#FF6B35' : '#999999')
                  .width(24)

                Text(music.title)
                  .fontSize(14)
                  .fontColor('#333333')
                  .layoutWeight(1)

                Text(music.artist)
                  .fontSize(12)
                  .fontColor('#999999')
              }
              .width('100%')
              .padding(12)
              .backgroundColor('#FFFFFF')
              .borderRadius(8)
            })
          }
          .width('100%')
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding(24)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
    .shadow({ radius: 8, color: '#1A000000', offsetX: 0, offsetY: 4 })
    .margin({ bottom: 16 })
  }

  private formatDuration(seconds: number): string {
    const hours = Math.floor(seconds / 3600);
    const minutes = Math.floor((seconds % 3600) / 60);
    if (hours > 0) {
      return `${hours}小时${minutes}分钟`;
    } else {
      return `${minutes}分钟`;
    }
  }
}
