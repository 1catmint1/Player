import { LyricInfo } from '../types/Music';

@Component
export struct LyricView {
  @Prop lyrics: LyricInfo[] = [];
  @Prop @Watch('onTimeChange') currentTime: number = 0;
  @Prop autoScroll: boolean = true;
  @State currentLyricIndex: number = -1;
  private scroller: Scroller = new Scroller();

  onLyricClick?: (time: number) => void;

  // 监听 currentTime 变化
  onTimeChange(): void {
    this.updateCurrentLyric();
  }

  aboutToAppear(): void {
    this.updateCurrentLyric();
  }

  private updateCurrentLyric(): void {
    if (this.lyrics.length === 0) {
      this.currentLyricIndex = -1;
      return;
    }
    
    // 找到当前时间对应的歌词索引
    let newIndex = -1;
    for (let i = this.lyrics.length - 1; i >= 0; i--) {
      if (this.currentTime >= this.lyrics[i].time) {
        newIndex = i;
        break;
      }
    }
    
    if (newIndex !== this.currentLyricIndex) {
      this.currentLyricIndex = newIndex;
      
      // 自动滚动到当前歌词位置
      if (this.autoScroll && newIndex >= 0) {
        // 滚动到当前歌词，使其居中显示
        this.scroller.scrollToIndex(newIndex, true, ScrollAlign.CENTER);
      }
    }
  }

  private formatTime(time: number): string {
    const minutes = Math.floor(time / 60000);
    const seconds = Math.floor((time % 60000) / 1000);
    const milliseconds = Math.floor((time % 1000) / 10);
    return `${minutes}:${seconds.toString().padStart(2, '0')}.${milliseconds.toString().padStart(2, '0')}`;
  }

  private getCurrentLyricText(): string {
    if (this.currentLyricIndex < 0 || this.currentLyricIndex >= this.lyrics.length) {
      return '无';
    }
    return this.lyrics[this.currentLyricIndex].text || '无';
  }

  build() {
    Column({ space: 0 }) {
      if (this.lyrics.length > 0) {
        Text('歌词')
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')
          .margin({ bottom: 16 })
          .alignSelf(ItemAlign.Start)
      }

      List({ space: 12, scroller: this.scroller }) {
        if (this.lyrics.length === 0) {
          ListItem() {
            Column({ space: 8 }) {
              Image($r('app.media.ic_music_note'))
                .width(48)
                .height(48)
                .fillColor('#CCCCCC')
              Text('暂无歌词')
                .fontSize(14)
                .fontColor('#999999')
            }
            .width('100%')
            .height(200)
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
          }
        } else {
          ForEach(this.lyrics, (lyric: LyricInfo, index: number) => {
            ListItem() {
              Column({ space: 4 }) {
                Text(lyric.text)
                  .fontSize(this.currentLyricIndex === index ? 22 : 16)
                  .fontWeight(this.currentLyricIndex === index ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.currentLyricIndex === index ? '#FF6B35' : '#666666')
                  .textAlign(TextAlign.Center)
                  .width('100%')
                  .opacity(this.currentLyricIndex === index ? 1 : 0.6)
                  .textShadow({
                    radius: this.currentLyricIndex === index ? 4 : 0,
                    color: this.currentLyricIndex === index ? '#FFD9D0' : '#00000000',
                    offsetX: 0,
                    offsetY: 2
                  })
                  .animation({
                    duration: 300,
                    curve: Curve.EaseInOut
                  })

                if (this.currentLyricIndex === index) {
                  Text(this.formatTime(lyric.time))
                    .fontSize(12)
                    .fontColor('#FF6B35')
                    .textAlign(TextAlign.Center)
                    .width('100%')
                }
              }
              .padding({ top: 12, bottom: 12, left: 16, right: 16 })
              .backgroundColor(this.currentLyricIndex === index ? '#FFF5F0' : '#00000000')
              .borderRadius(12)
              .width('100%')
              .animation({
                duration: 300,
                curve: Curve.EaseInOut
              })
              .onClick(() => {
                if (this.onLyricClick) {
                  this.onLyricClick(lyric.time);
                }
              })
            }
          })
        }
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .margin({ bottom: 16 })

      if (this.lyrics.length > 0) {
        Row({ space: 8 }) {
          Text('当前时间:')
            .fontSize(12)
            .fontColor('#666666')
          Text(this.formatTime(this.currentTime))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#333333')
          Text('当前歌词:')
            .fontSize(12)
            .fontColor('#666666')
          Text(this.getCurrentLyricText())
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FF6B35')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
        .width('100%')
        .padding(8)
        .backgroundColor('#F5F5F5')
        .borderRadius(4)
      }
    }
    .width('100%')
    .height('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
  }
}
