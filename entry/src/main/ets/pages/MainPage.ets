import { PlayerPage } from '../components/PlayerPage';
import { HistoryPage } from '../components/HistoryPage';
import { TabItem } from '../types/TabItem';

@Entry
@Component
struct MainPage {
  @State currentIndex: number = 0;
  @State historyRefresh: number = 0; // 历史页刷新信号

  private tabItems: TabItem[] = [
    { title: '播放', icon: $r('app.media.ic_play'), page: 'player' },
    { title: '历史', icon: $r('app.media.ic_history'), page: 'history' }
  ];

  build() {
    Column({ space: 0 }) {
      // 内容区域
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.currentIndex === 0) {
          PlayerPage()
        } else if (this.currentIndex === 1) {
          HistoryPage({ currentIndex: this.currentIndex, historyRefresh: this.historyRefresh })
        }
      }
      .width('100%')
      .layoutWeight(1)

      // 底部导航栏
      this.TabBarComponent()
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F8F9FA')
  }

  @Builder
  TabBarComponent() {
    Row() {
      ForEach(this.tabItems, (item: TabItem, index: number) => {
        Column({ space: 4 }) {
          Image(item.icon)
            .width(24)
            .height(24)
            .fillColor(this.currentIndex === index ? '#FF6B35' : '#999999')

          Text(item.title)
            .fontSize(12)
            .fontColor(this.currentIndex === index ? '#FF6B35' : '#999999')
            .fontWeight(this.currentIndex === index ? FontWeight.Medium : FontWeight.Normal)
        }
        .layoutWeight(1)
        .padding({ top: 8, bottom: 8 })
        .onClick(() => {
          if (index === 1) {
            // 切换到历史页时触发刷新
            this.historyRefresh++;
          }
          this.currentIndex = index;
        })
      }, (item: TabItem) => item.title)
    }
    .width('100%')
    .height(56)
    .backgroundColor('#FFFFFF')
    .border({ width: { top: 1 }, color: '#E0E0E0' })
  }
}
