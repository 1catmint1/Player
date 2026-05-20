import { MusicManager } from '../model/MusicManager';
import { HistoryManager } from '../model/HistoryManager';
import { MusicInfo, PlaybackState, PlayMode, LyricInfo } from '../types/Music';
import { PlayHistoryItem } from '../types/History';
import { PageRoutes } from '../utils/Constants';
import { MusicCard } from '../components/MusicCard';
import { LyricView } from '../components/LyricView';
import { Context } from '@kit.AbilityKit';
import router from '@ohos.router';
import common from '@ohos.app.ability.common';
import image from '@ohos.multimedia.image';

@Entry
@Component
struct Index {
  @State currentTab: number = 0; // 当前选中的 tab: 0=音乐库, 1=正在播放, 2=最近播放
  @State currentMusic: MusicInfo | null = null;
  @State isPlaying: boolean = false;
  @State playMode: PlayMode = PlayMode.SEQUENCE;
  @State playList: MusicInfo[] = [];
  @State recommendList: MusicInfo[] = [];
  @State recentList: PlayHistoryItem[] = [];
  @State recentPlayList: MusicInfo[] = []; // 简单的最近播放列表
  @State showAllSongs: boolean = false;
  @State isSearching: boolean = false;
  @State searchResults: MusicInfo[] = [];
  @State searchText: string = '';
  @State isRefreshing: boolean = false;
  // 歌词相关状态
  @State lyrics: LyricInfo[] = [];
  @State currentTime: number = 0;
  @State showLyrics: boolean = true;
  @State isLoadingLyrics: boolean = false;
  @State albumCover: image.PixelMap | null = null; // 从音频文件提取的封面

  private musicManager: MusicManager | null = null;
  private historyManager: HistoryManager | null = null;
  private timer: number = -1;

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

  // 页面显示时刷新数据
  onPageShow(): void {
    this.loadData();
  }

  aboutToDisappear(): void {
    this.stopTimer();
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
        // 注册回调
        this.musicManager.setOnTimeUpdateCallback((time: number) => {
          this.currentTime = time;
          if (this.musicManager) {
            this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
          }
        });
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
        // 加载歌词
        if (this.currentMusic?.lyricPath) {
          await this.loadLyrics(this.currentMusic.lyricPath);
        }
      }
      if (context && this.historyManager) {
        await this.historyManager.initialize(context);
      }
      await this.loadData();
      // 如果正在播放，启动计时器
      if (this.isPlaying) {
        this.startTimer();
      }
    } catch (error) {
      console.error('Failed to initialize app:', error);
    }
  }

  private startTimer(): void {
    this.stopTimer();
    this.timer = setInterval(() => {
      if (this.musicManager) {
        const state = this.musicManager.getCurrentState();
        const newIsPlaying = state === PlaybackState.PLAYING;
        if (newIsPlaying !== this.isPlaying) {
          this.isPlaying = newIsPlaying;
        }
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

  private async loadLyrics(lyricPath: string): Promise<void> {
    if (!lyricPath || !this.musicManager) return;
    this.isLoadingLyrics = true;
    try {
      const lyricText = await this.musicManager.loadLyrics(lyricPath);
      if (lyricText) {
        this.lyrics = this.musicManager.parseLyrics(lyricText);
      } else {
        this.lyrics = [];
      }
    } catch (error) {
      console.error('Index: Failed to load lyrics', error);
      this.lyrics = [];
    } finally {
      this.isLoadingLyrics = false;
    }
  }

  private async onSliderChange(value: number): Promise<void> {
    if (!this.musicManager) return;
    this.currentTime = value;
    try {
      await this.musicManager.seekTo(value);
    } catch (error) {
      console.error('Index: Failed to seek', error);
    }
  }

  private setPlayMode(mode: PlayMode): void {
    if (!this.musicManager) return;
    this.musicManager.setPlayMode(mode);
    this.playMode = mode;
  }

  private formatTime(milliseconds: number): string {
    const totalSeconds = Math.floor(milliseconds / 1000);
    const minutes = Math.floor(totalSeconds / 60);
    const seconds = totalSeconds % 60;
    return `${minutes.toString().padStart(2, '0')}:${seconds.toString().padStart(2, '0')}`;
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

  private navigateToPlayHistory(): void {
    this.getUIContext().getRouter().pushUrl({
      url: PageRoutes.PLAY_HISTORY
    });
  }

  private navigateToSettings(): void {
    this.getUIContext().getRouter().pushUrl({
      url: PageRoutes.SETTINGS
    });
  }

  private navigateToFilePickerTest(): void {
    this.getUIContext().getRouter().pushUrl({
      url: PageRoutes.FILE_PICKER_TEST
    });
  }

  private navigateToAudioTest(): void {
    this.getUIContext().getRouter().pushUrl({
      url: PageRoutes.AUDIO_TEST
    });
  }

  private async clearCache(): Promise<void> {
    if (!this.musicManager) return;
    try {
      await this.musicManager.clearCache();
      await this.loadData(); // 重新加载数据
      console.info('Cache cleared successfully');
    } catch (error) {
      console.error('Failed to clear cache:', error);
    }
  }

  private async deleteHistoryItem(id: string): Promise<void> {
    if (!this.historyManager) return;
    try {
      await this.historyManager.deleteHistory(id);
      await this.loadData();
    } catch (error) {
      console.error('Failed to delete history item:', error);
    }
  }

  private async playMusic(music: MusicInfo): Promise<void> {
    if (!this.musicManager || !this.historyManager) return;
    try {
      // 如果点击的是当前正在播放的歌曲，切换暂停/播放
      if (this.currentMusic && this.currentMusic.id === music.id) {
        await this.musicManager.togglePlayPause();
        this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
        return;
      }
      // 否则播放新歌曲
      await this.musicManager.playMusic(music);
      this.currentMusic = music;
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      this.currentTime = 0;
      
      // 尝试从音频文件提取封面
      this.albumCover = null; // 先清空之前的封面
      if (music.filePath && music.source === 'local') {
        const cover = await this.musicManager.extractAlbumCover(music.filePath);
        if (cover) {
          this.albumCover = cover;
          console.info('Index: Using embedded album cover');
        }
      }
      
      // 加载歌词
      if (music.lyricPath) {
        await this.loadLyrics(music.lyricPath);
      } else {
        this.lyrics = [];
      }
      // 启动计时器
      if (this.isPlaying) {
        this.startTimer();
      }
    } catch (error) {
      console.error('Index: Failed to play music:', error);
      this.currentMusic = music;
      this.isPlaying = false;
    }
    // 无论成功失败都添加到最近播放列表
    this.addToRecentPlayList(music);
  }

  private addToRecentPlayList(music: MusicInfo): void {
    // 创建新数组以触发状态更新
    let newList: MusicInfo[] = [];
    // 先添加当前歌曲
    newList.push(music);
    // 添加其他歌曲（排除相同ID的）
    for (let i = 0; i < this.recentPlayList.length && newList.length < 50; i++) {
      if (this.recentPlayList[i].id !== music.id) {
        newList.push(this.recentPlayList[i]);
      }
    }
    this.recentPlayList = newList;
  }

  private async togglePlayPause(): Promise<void> {
    if (!this.musicManager) return;
    try {
      await this.musicManager.togglePlayPause();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      if (this.isPlaying) {
        this.startTimer();
      } else {
        this.stopTimer();
      }
    } catch (error) {
      console.error('Index: Failed to toggle play/pause:', error);
    }
  }

  private async playPrevious(): Promise<void> {
    if (!this.musicManager || !this.historyManager) return;
    try {
      await this.musicManager.playPrevious();
      this.currentMusic = this.musicManager.getCurrentMusic();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      this.currentTime = 0;
      // 加载歌词
      if (this.currentMusic?.lyricPath) {
        await this.loadLyrics(this.currentMusic.lyricPath);
      } else {
        this.lyrics = [];
      }
      if (this.currentMusic && this.historyManager) {
        await this.historyManager.addHistory(this.currentMusic, 0);
      }
      await this.loadData();
    } catch (error) {
      console.error('Index: Failed to play previous:', error);
    }
  }

  private async playNext(): Promise<void> {
    if (!this.musicManager || !this.historyManager) return;
    try {
      await this.musicManager.playNext();
      this.currentMusic = this.musicManager.getCurrentMusic();
      this.isPlaying = this.musicManager.getCurrentState() === PlaybackState.PLAYING;
      this.currentTime = 0;
      // 加载歌词
      if (this.currentMusic?.lyricPath) {
        await this.loadLyrics(this.currentMusic.lyricPath);
      } else {
        this.lyrics = [];
      }
      if (this.currentMusic && this.historyManager) {
        await this.historyManager.addHistory(this.currentMusic, 0);
      }
      await this.loadData();
    } catch (error) {
      console.error('Index: Failed to play next:', error);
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
        Text('音悦')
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

          // Text('测试')
          //   .fontSize(14)
          //   .fontColor('#666666')
          //   .fontWeight(FontWeight.Medium)
          //   .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          //   .backgroundColor('#F0F0F0')
          //   .borderRadius(4)
          //   .onClick(() => this.navigateToAudioTest())
        }

        Image($r('app.media.ic_settings'))
          .width(24)
          .height(24)
          .fillColor('#666666')
          .onClick(() => this.navigateToSettings())
      }
      .width('100%')
      .padding({ left: 24, right: 24, top: 16, bottom: 16 })

      // 搜索栏
      Row() {
        // 搜索图标
        Image($r('app.media.ic_search'))
          .width(20)
          .height(20)
          .margin({ left: 12, right: 8 })

        // 搜索输入框
        TextInput({ placeholder: '搜索歌曲、歌手、专辑...', text: this.searchText })
          .layoutWeight(1)
          .fontSize(16)
          .fontColor('#333333')
          .backgroundColor('#00000000')
          .onChange((value: string) => {
            this.onSearchInput(value);
          })

        // 清除按钮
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
      .margin({ left: 24, right: 24, bottom: 8 })

      Scroll() {
        Column({ space: 24 }) {
          if (this.isSearching) {
            this.SearchResultsSection()
          } else {
            this.MainContent()
          }
        }
        .width('100%')
        .padding({ left: 24, right: 24, top: 8, bottom: 24 })
      }
      .scrollable(ScrollDirection.Vertical)
      .scrollBar(BarState.Off)
      .layoutWeight(1)

      // 底部导航栏
      this.TabBar()
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F8F9FA')
  }

  @Builder
  TabBar() {
    Row() {
      // 音乐库 (tab 0)
      Column({ space: 4 }) {
        Image($r('app.media.ic_music'))
          .width(24)
          .height(24)
          .fillColor(this.currentTab === 0 ? '#FF6B35' : '#999999')

        Text('音乐库')
          .fontSize(12)
          .fontColor(this.currentTab === 0 ? '#FF6B35' : '#999999')
          .fontWeight(this.currentTab === 0 ? FontWeight.Medium : FontWeight.Normal)
      }
      .layoutWeight(1)
      .padding({ top: 8, bottom: 8 })
      .onClick(() => {
        this.currentTab = 0;
      })

      // 正在播放 (tab 1)
      Column({ space: 4 }) {
        Image($r('app.media.ic_play'))
          .width(24)
          .height(24)
          .fillColor(this.currentTab === 1 ? '#FF6B35' : '#999999')

        Text('正在播放')
          .fontSize(12)
          .fontColor(this.currentTab === 1 ? '#FF6B35' : '#999999')
          .fontWeight(this.currentTab === 1 ? FontWeight.Medium : FontWeight.Normal)
      }
      .layoutWeight(1)
      .padding({ top: 8, bottom: 8 })
      .onClick(() => {
        this.currentTab = 1;
      })

      // 最近播放 (tab 2)
      Column({ space: 4 }) {
        Image($r('app.media.ic_history'))
          .width(24)
          .height(24)
          .fillColor(this.currentTab === 2 ? '#FF6B35' : '#999999')

        Text('最近播放')
          .fontSize(12)
          .fontColor(this.currentTab === 2 ? '#FF6B35' : '#999999')
          .fontWeight(this.currentTab === 2 ? FontWeight.Medium : FontWeight.Normal)
      }
      .layoutWeight(1)
      .padding({ top: 8, bottom: 8 })
      .onClick(() => {
        this.currentTab = 2;
        this.loadData(); // 切换到最近播放时刷新数据
      })
    }
    .width('100%')
    .height(56)
    .backgroundColor('#FFFFFF')
    .border({ width: { top: 1 }, color: '#E0E0E0' })
  }

  @Builder
  MainContent() {
    Column({ space: 24 }) {
      if (this.currentTab === 0) {
        // 音乐库 tab
        this.MusicLibrarySection()
      } else if (this.currentTab === 1) {
        // 正在播放 tab - 直接显示播放器内容
        this.PlayerSection()
      } else if (this.currentTab === 2) {
        // 最近播放 tab
        if (this.recentPlayList.length > 0) {
          this.RecentSection()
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
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  PlayerSection() {
    if (this.currentMusic) {
      Column({ space: 16 }) {
        // 封面 - 优先显示从音频提取的封面
        if (this.albumCover) {
          Image(this.albumCover)
            .width(200)
            .height(200)
            .borderRadius(16)
            .objectFit(ImageFit.Cover)
            .backgroundColor('#F0F0F0')
        } else {
          Image(this.currentMusic.coverPath && this.currentMusic.coverPath !== 'startIcon.png'
            ? $rawfile(this.currentMusic.coverPath)
            : $r('app.media.ic_music_note'))
            .width(200)
            .height(200)
            .borderRadius(16)
            .objectFit(ImageFit.Cover)
            .backgroundColor('#F0F0F0')
        }

        // 歌曲信息
        Text(this.currentMusic.title)
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Center)

        Text(this.currentMusic.artist)
          .fontSize(16)
          .fontColor('#666666')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Center)

        // 进度条
        Row({ space: 16 }) {
          Text(this.formatTime(this.currentTime))
            .fontSize(12)
            .fontColor('#999999')

          Slider({
            value: this.currentTime,
            min: 0,
            max: this.currentMusic.duration || 0,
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

          Text(this.formatTime(this.currentMusic.duration || 0))
            .fontSize(12)
            .fontColor('#999999')
        }
        .width('100%')

        // 播放控制按钮
        Row({ space: 24 }) {
          Image($r('app.media.ic_previous'))
            .width(32)
            .height(32)
            .fillColor('#666666')
            .onClick(() => this.playPrevious())

          Image(this.isPlaying ? $r('app.media.ic_pause') : $r('app.media.ic_play'))
            .width(64)
            .height(64)
            .fillColor('#FF6B35')
            .onClick(() => this.togglePlayPause())

          Image($r('app.media.ic_next'))
            .width(32)
            .height(32)
            .fillColor('#666666')
            .onClick(() => this.playNext())
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)

        // 播放模式
        Row({ space: 12 }) {
          Image($r('app.media.ic_loop'))
            .width(24)
            .height(24)
            .fillColor(this.playMode === PlayMode.LOOP ? '#FF6B35' : '#CCCCCC')
            .onClick(() => this.setPlayMode(PlayMode.LOOP))

          Image($r('app.media.ic_random'))
            .width(24)
            .height(24)
            .fillColor(this.playMode === PlayMode.RANDOM ? '#FF6B35' : '#CCCCCC')
            .onClick(() => this.setPlayMode(PlayMode.RANDOM))

          Image($r('app.media.ic_single'))
            .width(24)
            .height(24)
            .fillColor(this.playMode === PlayMode.SINGLE ? '#FF6B35' : '#CCCCCC')
            .onClick(() => this.setPlayMode(PlayMode.SINGLE))

          Image($r('app.media.ic_sequence'))
            .width(24)
            .height(24)
            .fillColor(this.playMode === PlayMode.SEQUENCE ? '#FF6B35' : '#CCCCCC')
            .onClick(() => this.setPlayMode(PlayMode.SEQUENCE))
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
      .padding(24)
      .backgroundColor('#FFFFFF')
      .borderRadius(16)
      .shadow({ radius: 8, color: '#1A000000', offsetX: 0, offsetY: 4 })

      // 歌词显示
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
    } else {
      Column({ space: 16 }) {
        Image($r('app.media.ic_play'))
          .width(80)
          .height(80)
          .fillColor('#CCCCCC')

        Text('暂无播放中的音乐')
          .fontSize(16)
          .fontColor('#666666')

        Text('请从音乐库选择歌曲播放')
          .fontSize(14)
          .fontColor('#999999')
      }
      .width('100%')
      .padding(40)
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
    .alignItems(HorizontalAlign.Start)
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
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        List({ space: 12 }) {
          ForEach(this.showAllSongs ? this.playList : this.playList.slice(0, 5), (music: MusicInfo) => {
            ListItem() {
              MusicCard({
                musicInfo: music,
                isPlaying: this.currentMusic?.id === music.id && this.isPlaying,
                onCardClick: () => { this.playMusic(music); }
              })
            }
          }, (music: MusicInfo) => music.id)

          if (this.playList.length > 5) {
            ListItem() {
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
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }



  @Builder
  RecentSection() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Text('最近播放')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')

        Text(`${this.recentPlayList.length}首`)
          .fontSize(14)
          .fontColor('#999999')
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      List({ space: 12 }) {
        ForEach(this.recentPlayList, (music: MusicInfo) => {
          ListItem() {
            MusicCard({
              musicInfo: music,
              isPlaying: this.currentMusic?.id === music.id && this.isPlaying,
              onCardClick: () => { this.playMusic(music); }
            })
          }
        }, (music: MusicInfo) => music.id)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }
}