import { HistoryManager } from '../model/HistoryManager';
import { HistoryStatistics, PlayHistoryItem } from '../types/History';
import { MusicInfo } from '../types/Music';
import { HistoryCard } from '../components/HistoryCard';
import { Context } from '@kit.AbilityKit';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';

@Component
export struct HistoryPage {
  @Prop currentIndex: number = 0; // 接收当前页签索引
  @Prop @Watch('onHistoryRefresh') historyRefresh: number = 0; // 刷新信号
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

  // 监听页签变化，切换到历史页时刷新数据
  onHistoryRefresh(): void {
    if (this.currentIndex === 1) {
      this.loadHistory();
    }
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
      console.error('HistoryPage: Failed to load history', error);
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
      // 顶部标题栏
      Row({ space: 12 }) {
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
                onPlayClick: () => this.playMusic(historyItem),
                onDeleteClick: () => this.deleteHistory(historyItem)
              })
            }, (historyItem: PlayHistoryItem) => historyItem.id)
          }
          .width('100%')
          .padding(24)
        }
        .layoutWeight(1)
        .scrollable(ScrollDirection.Vertical)
        .scrollBar(BarState.Off)
      } else {
        Column({ space: 16 }) {
          Image($r('app.media.ic_history'))
            .width(80)
            .height(80)
            .fillColor('#CCCCCC')

          Text('暂无播放历史')
            .fontSize(16)
            .fontColor('#666666')

          Text('播放音乐后会在这里显示')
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
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FF6B35')

          Text('总播放次数')
            .fontSize(12)
            .fontColor('#666666')
        }
        .layoutWeight(1)
        .padding(16)
        .backgroundColor('#FFFFFF')
        .borderRadius(12)

        Column({ space: 8 }) {
          Text(this.formatDuration(this.statistics.totalDuration))
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FF6B35')

          Text('总播放时长')
            .fontSize(12)
            .fontColor('#666666')
        }
        .layoutWeight(1)
        .padding(16)
        .backgroundColor('#FFFFFF')
        .borderRadius(12)
      }
      .width('100%')
    }
    .width('100%')
    .padding(24)
    .backgroundColor('#FFFFFF')
    .margin({ bottom: 16 })
  }

  private formatDuration(ms: number): string {
    const hours = Math.floor(ms / (1000 * 60 * 60));
    const minutes = Math.floor((ms % (1000 * 60 * 60)) / (1000 * 60));
    if (hours > 0) {
      return `${hours}h${minutes}m`;
    }
    return `${minutes}m`;
  }
}
