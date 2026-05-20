import { MusicManager } from '../model/MusicManager';
import { HistoryManager } from '../model/HistoryManager';
import { MusicInfo, PlaybackState } from '../types/Music';
import { PlayHistoryItem } from '../types/History';
import { PageRoutes } from '../utils/Constants';
import { MusicCard } from '../components/MusicCard';
import { Context } from '@kit.AbilityKit';
import router from '@ohos.router';
import common from '@ohos.app.ability.common';

@Component
export struct HomePage {
  @State currentMusic: MusicInfo | null = null;
  @State isPlaying: boolean = false;
  @State playList: MusicInfo[] = [];
  @State recommendList: MusicInfo[] = [];
  @State recentList: PlayHistoryItem[] = [];
  @State showAllSongs: boolean = false;
  @State isSearching: boolean = false;
  @State searchResults: MusicInfo[] = [];
  @State searchText: string = '';

  private musicManager: MusicManager | null = null;
  private historyManager: HistoryManager | null = null;

  constructor() {
    super();
    let context = AppStorage.get<common.UIAbilityContext>('context');
    if (context) {
      this.musicManager = MusicManager.getInstance(context);
    }
    this.historyManager = HistoryManager.getInstance();
  }

  aboutToAppear(): void {
    this.initializeApp();
  }

  private async initializeApp(): Promise<void> {
    try {
      let context = AppStorage.get<common.UIAbilityContext>('context');
      if (!this.musicManager && context) {
        this.musicManager = MusicManager.getInstance(context);
      }
      if (!this.historyManager) {
        this.historyManager = HistoryManager.getInstance();
      }
      if (this.musicManager) {
        await this.musicManager.initialize();
      }
      if (context && this.historyManager) {
        await this.historyManager.initialize(context);
      }
      await this.loadData();
    } catch (error) {
      console.error('Failed to initialize app:', error);
    }
  }

  private async loadData(): Promise<void> {
    if (!this.musicManager || !this.historyManager) return;
    this.playList = this.musicManager.getPlayList();
    this.recommendList = this.playList.slice(0, 5);
    this.currentMusic = this.musicManager.getCurrentMusic();
    this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
    this.recentList = await this.historyManager.getHistoryList();
  }

  private navigateToMusicPlayer(): void {
    this.getUIContext().getRouter().pushUrl({
      url: PageRoutes.MUSIC_PLAYER
    });
  }

  private async clearCache(): Promise<void> {
    if (!this.musicManager) return;
    try {
      await this.musicManager.clearCache();
      await this.loadData();
      console.info('Cache cleared successfully');
    } catch (error) {
      console.error('Failed to clear cache:', error);
    }
  }

  private async playMusic(music: MusicInfo): Promise<void> {
    if (!this.musicManager) return;
    try {
      if (this.currentMusic && this.currentMusic.id === music.id) {
        await this.musicManager.togglePlayPause();
        this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
        return;
      }
      await this.musicManager.playMusic(music);
      this.currentMusic = music;
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      // 立即添加到播放历史
      if (this.historyManager) {
        await this.historyManager.addHistory(music, 0);
      }
      await this.loadData();
    } catch (error) {
      console.error('Index: Failed to play music:', error);
      this.currentMusic = music;
      this.isPlaying = false;
    }
  }

  private onSearchInput(value: string): void {
    this.searchText = value;
    this.performSearch();
  }

  private performSearch(): void {
    if (!this.searchText.trim()) {
      this.searchResults = [];
      this.isSearching = false;
      return;
    }

    const query = this.searchText.toLowerCase();
    if (!this.musicManager) return;
    const allMusicList = this.musicManager.getAllMusicList();
    const results: MusicInfo[] = [];
    for (let i = 0; i < allMusicList.length; i++) {
      const music = allMusicList[i];
      if (music.title.toLowerCase().indexOf(query) >= 0 ||
        music.artist.toLowerCase().indexOf(query) >= 0 ||
        music.album.toLowerCase().indexOf(query) >= 0) {
        results.push(music);
      }
    }

    this.searchResults = results;
    this.isSearching = true;
  }

  private onClearSearch(): void {
    this.searchText = '';
    this.searchResults = [];
    this.isSearching = false;
  }

  build() {
    Column({ space: 0 }) {
      // 顶部标题栏
      Row({ space: 12 }) {
        Text('音乐播放器')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .layoutWeight(1)

        Row({ space: 8 }) {
          Text('清除缓存')
            .fontSize(14)
            .fontColor('#666666')
            .fontWeight(FontWeight.Medium)
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .backgroundColor('#F0F0F0')
            .borderRadius(4)
            .onClick(() => this.clearCache())
        }
      }
      .width('100%')
      .padding({ left: 24, right: 24, top: 16, bottom: 16 })

      // 搜索栏
      Row() {
        Image($r('app.media.ic_search'))
          .width(20)
          .height(20)
          .margin({ left: 12, right: 8 })

        TextInput({ placeholder: '搜索歌曲、歌手、专辑...', text: this.searchText })
          .layoutWeight(1)
          .fontSize(16)
          .fontColor('#333333')
          .backgroundColor('#00000000')
          .onChange((value: string) => {
            this.onSearchInput(value);
          })

        if (this.searchText) {
          Image($r('app.media.ic_clear'))
            .width(20)
            .height(20)
            .margin({ left: 8, right: 12 })
            .onClick(() => {
              this.onClearSearch();
            })
        }
      }
      .width('100%')
      .height(48)
      .backgroundColor('#FFFFFF')
      .borderRadius(24)
      .border({
        width: 1,
        color: '#E0E0E0',
        style: BorderStyle.Solid
      })
      .alignItems(VerticalAlign.Center)
      .margin({ left: 24, right: 24, bottom: 16 })

      Scroll() {
        Column({ space: 24 }) {
          if (this.isSearching) {
            this.SearchResultsSection()
          } else {
            this.MainContent()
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

  @Builder
  MainContent() {
    Column({ space: 24 }) {
      this.QuickFunctionCards()

      if (this.currentMusic) {
        this.CurrentPlayingSection()
      }

      this.MusicLibrarySection()

      if (this.recentList.length > 0) {
        this.RecentSection()
      }
    }
  }

  @Builder
  SearchResultsSection() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Text('搜索结果')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')

        Text(`${this.searchResults.length}首`)
          .fontSize(14)
          .fontColor('#999999')
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.searchResults.length === 0) {
        Column({ space: 16 }) {
          Image($r('app.media.ic_music_note'))
            .width(64)
            .height(64)
            .fillColor('#CCCCCC')

          Text('没有找到相关歌曲')
            .fontSize(16)
            .fontColor('#666666')

          Text('尝试搜索其他关键词')
            .fontSize(14)
            .fontColor('#999999')
        }
        .width('100%')
        .padding(40)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        Column({ space: 12 }) {
          ForEach(this.searchResults, (music: MusicInfo) => {
            MusicCard({
              musicInfo: music,
              isPlaying: this.currentMusic?.id === music.id && this.isPlaying,
              onCardClick: () => { this.playMusic(music); }
            })
          }, (music: MusicInfo) => music.id)
        }
        .width('100%')
      }
    }
    .width('100%')
  }

  @Builder
  QuickFunctionCards() {
    Column({ space: 16 }) {
      Text('快速功能')
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .fontColor('#333333')
        .alignSelf(ItemAlign.Start)

      Row({ space: 16 }) {
        Column({ space: 12 }) {
          Image($r('app.media.ic_music'))
            .width(48)
            .height(48)
            .fillColor('#FF6B35')

          Text('音乐播放器')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#333333')

          Text('享受高品质音乐')
            .fontSize(12)
            .fontColor('#666666')
        }
        .width('50%')
        .padding(20)
        .backgroundColor('#FFFFFF')
        .borderRadius(16)
        .shadow({ radius: 8, color: '#1A000000', offsetX: 0, offsetY: 4 })
        .onClick(() => this.navigateToMusicPlayer())

        Column({ space: 12 }) {
          Image($r('app.media.ic_history'))
            .width(48)
            .height(48)
            .fillColor('#66BB6A')

          Text('播放历史')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#333333')

          Text('查看播放记录')
            .fontSize(12)
            .fontColor('#666666')
        }
        .width('50%')
        .padding(20)
        .backgroundColor('#FFFFFF')
        .borderRadius(16)
        .shadow({ radius: 8, color: '#1A000000', offsetX: 0, offsetY: 4 })
      }
      .width('100%')
    }
    .width('100%')
  }

  @Builder
  CurrentPlayingSection() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Text('正在播放')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')

        Text(this.isPlaying ? '播放中' : '已暂停')
          .fontSize(14)
          .fontColor('#FF6B35')
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Column({ space: 12 }) {
        Image($r('app.media.ic_play'))
          .width(120)
          .height(120)
          .fillColor('#FF6B35')

        Text(this.currentMusic?.title)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .textAlign(TextAlign.Center)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        Text(this.currentMusic?.artist)
          .fontSize(14)
          .fontColor('#666666')
          .textAlign(TextAlign.Center)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
      .width('100%')
      .padding(24)
      .backgroundColor('#FFFFFF')
      .borderRadius(16)
      .shadow({ radius: 8, color: '#1A000000', offsetX: 0, offsetY: 4 })
      .onClick(() => {
        this.navigateToMusicPlayer();
      })
    }
    .width('100%')
  }

  @Builder
  MusicLibrarySection() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Text('音乐库')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')
          .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      this.LocalMusicSection()
    }
    .width('100%')
  }

  @Builder
  LocalMusicSection() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Text('本地音乐')
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')

        Text(`${this.playList.length}首`)
          .fontSize(14)
          .fontColor('#999999')
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.playList.length === 0) {
        Column({ space: 16 }) {
          Image($r('app.media.ic_music_note'))
            .width(48)
            .height(48)
            .fillColor('#CCCCCC')

          Text('暂无本地音乐')
            .fontSize(14)
            .fontColor('#666666')

          Text('请检查资源文件')
            .fontSize(12)
            .fontColor('#999999')
        }
        .width('100%')
        .padding(20)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        Column({ space: 12 }) {
          ForEach(this.showAllSongs ? this.playList : this.playList.slice(0, 5), (music: MusicInfo) => {
            MusicCard({
              musicInfo: music,
              isPlaying: this.currentMusic?.id === music.id && this.isPlaying,
              onCardClick: () => { this.playMusic(music); }
            })
          }, (music: MusicInfo) => music.id)

          if (this.playList.length > 5) {
            Row({ space: 8 }) {
              Text(this.showAllSongs ? '收起' : `查看更多 (${this.playList.length - 5}首)`)
                .fontSize(14)
                .fontColor('#FF6B35')
                .fontWeight(FontWeight.Medium)

              Image($r('app.media.ic_next'))
                .width(16)
                .height(16)
                .fillColor('#FF6B35')
                .rotate({ angle: this.showAllSongs ? 90 : 0 })
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)
            .padding(12)
            .backgroundColor('#FFFFFF')
            .borderRadius(8)
            .shadow({ radius: 4, color: '#1A000000', offsetX: 0, offsetY: 2 })
            .onClick(() => {
              this.showAllSongs = !this.showAllSongs;
            })
          }
        }
        .width('100%')
      }
    }
    .width('100%')
  }

  @Builder
  RecentSection() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Text('最近播放')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')

        Text(`${this.recentList.length}首`)
          .fontSize(14)
          .fontColor('#999999')
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Column({ space: 12 }) {
        ForEach(this.recentList.slice(0, 5), (historyItem: PlayHistoryItem) => {
          Column({ space: 8 }) {
            Row({ space: 12 }) {
              Image($r('app.media.ic_music_note'))
                .width(48)
                .height(48)
                .borderRadius(8)
                .backgroundColor('#F0F0F0')
                .objectFit(ImageFit.Cover)

              Column({ space: 4 }) {
                Text(historyItem.musicInfo.title)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#333333')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')

                Text(historyItem.musicInfo.artist)
                  .fontSize(12)
                  .fontColor('#666666')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .backgroundColor('#FFFFFF')
            .borderRadius(12)
            .shadow({ radius: 4, color: '#1A000000', offsetX: 0, offsetY: 2 })
            .onClick(() => {
              this.playMusic(historyItem.musicInfo);
            })
          }
          .width('100%')
        })
      }
      .width('100%')
    }
    .width('100%')
  }
}
