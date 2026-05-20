import { MusicInfo } from '../types/Music';

@Component
export struct MusicCard {
  @Prop musicInfo: MusicInfo;
  @Prop isPlaying: boolean = false;
  @Prop showPlayButton: boolean = true;
  onPlayClick?: () => void;
  onCardClick?: () => void;

  private formatDuration(duration: number): string {
    const totalSeconds = Math.floor(duration / 1000);
    const minutes = Math.floor(totalSeconds / 60);
    const seconds = totalSeconds % 60;
    return `${minutes}:${seconds.toString().padStart(2, '0')}`;
  }

  // 获取标题首字用于显示
  private getTitleInitial(): string {
    if (this.musicInfo.title && this.musicInfo.title.length > 0) {
      return this.musicInfo.title.charAt(0);
    }
    return '音';
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 12 }) {
        // 封面区域显示标题首字
        Column() {
          Text(this.getTitleInitial())
            .fontSize(20)
            .fontColor('#FFFFFF')
            .fontWeight(FontWeight.Bold)
        }
        .width(48)
        .height(48)
        .borderRadius(8)
        .backgroundColor('#FF6B35')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)

        Column({ space: 4 }) {
          Text(this.musicInfo.title)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#333333')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')

          Text(`${this.musicInfo.artist} · ${this.musicInfo.album}`)
            .fontSize(12)
            .fontColor('#666666')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')

          Text(this.formatDuration(this.musicInfo.duration))
            .fontSize(11)
            .fontColor('#999999')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        if (this.showPlayButton) {
          Column() {
            if (this.isPlaying) {
              Text('⏸')
                .fontSize(16)
                .fontColor('#FF6B35')
            } else {
              Text('▶')
                .fontSize(16)
                .fontColor('#666666')
            }
          }
          .width(40)
          .height(40)
          .backgroundColor(this.isPlaying ? '#FFF0EB' : '#F5F5F5')
          .borderRadius(20)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .onClick(() => {
            if (this.onPlayClick) {
              this.onPlayClick();
            } else if (this.onCardClick) {
              this.onCardClick();
            }
          })
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .backgroundColor('#FFFFFF')
      .borderRadius(12)
      .shadow({ radius: 4, color: '#1A000000', offsetX: 0, offsetY: 2 })
      .onClick(() => {
        if (this.onCardClick) {
          this.onCardClick();
        }
      })
    }
    .width('100%')
  }
}
