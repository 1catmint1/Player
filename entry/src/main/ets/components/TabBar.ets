import { TabItem } from '../types/TabItem';

@Component
export struct TabBar {
  @Prop tabItems: TabItem[] = [];
  @Link currentIndex: number;

  build() {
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
