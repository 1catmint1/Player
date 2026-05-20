import { PlayHistoryItem } from '../types/History';
import { MusicInfo } from '../types/Music';

@Component
export struct HistoryCard {
  @Prop historyItem: PlayHistoryItem;
  onPlayClick?: () => void;
  onDeleteClick?: () => void;

  private formatDuration(duration: number): string {
    const minutes = Math.floor(duration / 60);
    const seconds = duration % 60;
    return `${minutes}:${seconds.toString().padStart(2, '0')}`;
  }

  private formatTime(timestamp: number): string {
    const date = new Date(timestamp);
    const now = new Date();
    const diff = now.getTime() - date.getTime();
    const days = Math.floor(diff / (1000 * 60 * 60 * 24));
    if (days === 0) {
      return '今天';
    } else if (days === 1) {
      return '昨天';
    } else if (days < 7) {
      return `${days}天前`;
    } else {
      return `${date.getMonth() + 1}/${date.getDate()}`;
    }
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 12 }) {
        Image($r('app.media.ic_music_note'))
          .width(48)
          .height(48)
          .borderRadius(8)
          .backgroundColor('#F0F0F0')
          .objectFit(ImageFit.Cover)

        Column({ space: 4 }) {
          Text(this.historyItem.musicInfo.title)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#333333')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')

          Text(this.historyItem.musicInfo.artist)
            .fontSize(12)
            .fontColor('#666666')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Column() {
          Text(this.formatDuration(this.historyItem.playDuration))
            .fontSize(12)
            .fontColor('#999999')
        }
        .alignItems(HorizontalAlign.End)

        Image($r('app.media.ic_play'))
          .width(24)
          .height(24)
          .fillColor('#FF6B35')
          .onClick(() => {
            if (this.onPlayClick) {
              this.onPlayClick();
            }
          })

        Image($r('app.media.ic_settings'))
          .width(24)
          .height(24)
          .fillColor('#999999')
          .onClick(() => {
            if (this.onDeleteClick) {
              this.onDeleteClick();
            }
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .backgroundColor('#FFFFFF')
      .borderRadius(12)
      .shadow({ radius: 4, color: '#1A000000', offsetX: 0, offsetY: 2 })
    }
    .width('100%')
  }
}