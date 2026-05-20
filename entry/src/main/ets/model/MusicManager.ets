import { MusicInfo, PlaybackState, PlayMode, LyricInfo } from '../types/Music';
import { StorageManager } from './StorageManager';
import { StorageKeys, DEFAULT_MUSIC_LIST } from '../utils/Constants';
import media from '@ohos.multimedia.media';
import image from '@ohos.multimedia.image';
import fileIO from '@ohos.fileio';
import common from '@ohos.app.ability.common';
import util from '@ohos.util';

interface PlayerState {
  currentIndex: number;
  playMode: PlayMode;
  currentMusic: MusicInfo | null;
}

interface SongInfo {
  title: string;
  artist: string;
}

export class MusicManager {
  private static instance: MusicManager | null = null;
  private storageManager: StorageManager;
  private avPlayer: media.AVPlayer | null = null;
  private currentMusic: MusicInfo | null = null;
  private currentState: PlaybackState = PlaybackState.IDLE;
  private currentPlaybackTime: number = 0; // AVPlayer 报告的当前播放时间
  private onTimeUpdateCallback: ((time: number) => void) | null = null;
  private onStateChangeCallback: ((state: PlaybackState) => void) | null = null;
  private onMusicChangeCallback: ((music: MusicInfo) => void) | null = null;
  private playMode: PlayMode = PlayMode.SEQUENCE;
  private playList: MusicInfo[] = [];
  private currentIndex: number = -1;
  private isInitialized: boolean = false;
  private context: common.UIAbilityContext;
  private rawFd: number = -1;
  private isPrepared: boolean = false;
  private durationUpdateTimeout: number = -1;

  public static getInstance(context: common.UIAbilityContext): MusicManager {
    if (!MusicManager.instance) {
      MusicManager.instance = new MusicManager(context);
    }
    return MusicManager.instance;
  }

  private constructor(context: common.UIAbilityContext) {
    this.context = context;
    this.storageManager = StorageManager.getInstance();
  }

  public async initialize(): Promise<void> {
    if (this.isInitialized) {
      return;
    }
    try {
      // 初始化存储管理器
      await this.storageManager.initialize(this.context);
      
      // 创建AVPlayer实例
      this.avPlayer = await media.createAVPlayer();
      this.setupPlayerCallbacks();
      await this.scanLocalMusic(); // 扫描本地音乐文件
      await this.loadPlayerState();
      this.isInitialized = true;
      console.info('MusicManager: Music player initialized successfully with AVPlayer');
    } catch (error) {
      console.error('MusicManager: Failed to initialize music player', error);
    }
  }

  private setupPlayerCallbacks(): void {
    if (!this.avPlayer) return;
    
    // 状态变化监听
    this.avPlayer.on('stateChange', async (state: string, reason: media.StateChangeReason) => {
      console.info(`MusicManager: stateChange - ${state}, reason: ${reason}`);
      
      switch (state) {
        case 'idle':
          this.currentState = PlaybackState.IDLE;
          this.isPrepared = false;
          break;
        case 'initialized':
          // fdSrc设置后自动进入initialized状态
          this.currentState = PlaybackState.IDLE;
          this.isPrepared = false;
          break;
        case 'prepared':
          this.currentState = PlaybackState.IDLE;
          this.isPrepared = true;
          
          // 在prepared状态获取真实音频时长
          if (this.avPlayer && this.currentMusic) {
            // 延迟获取时长，确保音频文件完全加载
            this.durationUpdateTimeout = setTimeout(async () => {
              try {
                const realDuration = this.avPlayer!.duration;
                if (realDuration && realDuration > 0) {
                  console.info(`MusicManager: Got real duration: ${realDuration}ms`);
                  this.updateMusicDuration(realDuration);
                }
              } catch (error) {
                console.error('MusicManager: Failed to get duration', error);
              }
            }, 500);
          }
          break;
        case 'playing':
          this.currentState = PlaybackState.PLAYING;
          if (this.onStateChangeCallback) {
            this.onStateChangeCallback(PlaybackState.PLAYING);
          }
          break;
        case 'paused':
          this.currentState = PlaybackState.PAUSED;
          if (this.onStateChangeCallback) {
            this.onStateChangeCallback(PlaybackState.PAUSED);
          }
          break;
        case 'completed':
          this.currentState = PlaybackState.STOPPED;
          if (this.onStateChangeCallback) {
            this.onStateChangeCallback(PlaybackState.STOPPED);
          }
          // 自动播放下一首
          this.playNext();
          break;
        case 'stopped':
          this.currentState = PlaybackState.STOPPED;
          break;
        case 'error':
          this.currentState = PlaybackState.IDLE;
          console.error('MusicManager: AVPlayer error occurred');
          break;
      }
    });

    // 时间更新监听
    this.avPlayer.on('timeUpdate', (currentTime: number) => {
      this.currentPlaybackTime = currentTime;
      if (this.onTimeUpdateCallback) {
        this.onTimeUpdateCallback(currentTime);
      }
    });

    // 时长更新监听
    this.avPlayer.on('durationUpdate', (duration: number) => {
      console.info(`MusicManager: durationUpdate - duration: ${duration}ms`);
      if (this.currentMusic && duration > 0) {
        this.updateMusicDuration(duration);
      }
    });
  }

  private updateMusicDuration(duration: number): void {
    if (!this.currentMusic) return;
    
    // 只更新时长如果与原值不同
    if (this.currentMusic.duration !== duration) {
      console.info(`MusicManager: Updating duration from ${this.currentMusic.duration} to ${duration}`);
      this.currentMusic.duration = duration;
      
      // 更新播放列表中的时长
      for (let i = 0; i < this.playList.length; i++) {
        if (this.playList[i].id === this.currentMusic.id) {
          this.playList[i].duration = duration;
          break;
        }
      }
      
      // 保存更新后的播放列表到存储
      this.savePlayList();
    }
  }

  /**
   * 扫描本地音乐文件
   * 从 song_mapping.txt（rawfile）解析歌曲列表，音频文件从rawfile目录获取
   */
  private async scanLocalMusic(): Promise<void> {
    try {
      console.info('MusicManager: Scanning local music files from rawfile...');

      // 从映射文件读取歌曲信息
      const mappingContent = await this.loadMappingFile();
      const musicFiles: MusicInfo[] = [];

      if (mappingContent) {
        // 从映射文件中解析所有歌曲（支持 .flac 和 .mp3 格式）
        const lines = mappingContent.split('\n');
        for (const line of lines) {
          // 匹配 song_X.flac 或 song_X.mp3
          const match = line.match(/song_(\d+)\.(flac|mp3) ->/);
          if (match) {
            const songNumber = parseInt(match[1]);
            const fileExt = match[2]; // 文件扩展名 (flac 或 mp3)
            const songInfo = this.parseSongInfoFromMappingEx(mappingContent, songNumber, fileExt);
            
            // 检查rawfile目录下是否存在对应的音频文件
            const audioFileName = `song_${songNumber}.${fileExt}`;
            const audioFileExists = await this.checkRawFileExists(audioFileName);
            
            if (audioFileExists) {
              // 为每首歌曲生成对应的封面文件名
              const coverFileName = this.getCoverFileName(songNumber);
              const coverExists = await this.checkRawFileExists(coverFileName);
              
              const musicInfo: MusicInfo = {
                id: songNumber.toString(),
                title: songInfo.title,
                artist: songInfo.artist,
                album: '本地音乐',
                duration: 0, // 初始为0，播放时获取真实时长
                filePath: audioFileName,
                lyricPath: `song_${songNumber}_lyrics.lrc`,
                coverPath: coverExists ? coverFileName : 'startIcon.png',
                source: 'local'
              };
              musicFiles.push(musicInfo);
              console.info(`MusicManager: Found audio file for ${audioFileName}`);
            } else {
              console.warn(`MusicManager: Audio file ${audioFileName} not found in rawfile`);
            }
          }
        }
      }

      // 按歌曲编号排序
      musicFiles.sort((a, b) => parseInt(a.id) - parseInt(b.id));

      if (musicFiles.length > 0) {
        this.playList = musicFiles;
        await this.savePlayList();
        console.info(`MusicManager: Loaded ${this.playList.length} music files from rawfile`);
      } else {
        console.warn('MusicManager: No local music files found in rawfile, using default list');
        this.playList = this.getDefaultLocalMusicList();
      }
    } catch (error) {
      console.error('MusicManager: Failed to scan local music', error);
      this.playList = this.getDefaultLocalMusicList();
    }
  }

  /**
   * 获取封面文件名
   */
  private getCoverFileName(songNumber: number): string {
    const coverNames = [
      `song_${songNumber}_cover.jpg`,
      `song_${songNumber}_cover.png`,
      `cover_${songNumber}.jpg`,
      `cover_${songNumber}.png`,
      'startIcon.png'
    ];
    
    for (const name of coverNames) {
      if (this.checkRawFileExistsSync(name)) {
        return name;
      }
    }
    
    return 'startIcon.png';
  }

  /**
   * 检查rawfile目录下文件是否存在（同步版本）
   */
  private checkRawFileExistsSync(filename: string): boolean {
    try {
      this.context.resourceManager.getRawFdSync(filename);
      return true;
    } catch (error) {
      return false;
    }
  }

  /**
   * 检查rawfile目录下文件是否存在
   */
  private async checkRawFileExists(filename: string): Promise<boolean> {
    return this.checkRawFileExistsSync(filename);
  }

  /**
   * 获取默认本地音乐列表（带 source: 'local'）
   */
  private getDefaultLocalMusicList(): MusicInfo[] {
    const result: MusicInfo[] = [];
    for (let i = 0; i < DEFAULT_MUSIC_LIST.length; i++) {
      const m = DEFAULT_MUSIC_LIST[i];
      const info: MusicInfo = {
        id: m.id,
        title: m.title,
        artist: m.artist,
        album: m.album,
        duration: m.duration,
        filePath: m.filePath,
        coverPath: m.coverPath,
        lyricPath: m.lyricPath,
        source: 'local'
      };
      result.push(info);
    }
    return result;
  }

  /**
   * 保存播放列表到存储
   */
  private async savePlayList(): Promise<void> {
    try {
      await this.storageManager.setObject(StorageKeys.MUSIC_LIST, this.playList);
    } catch (error) {
      console.error('MusicManager: Failed to save play list', error);
    }
  }

  /**
   * 加载映射文件内容
   * 从 rawfile 目录读取（HarmonyOS 中 getRawFileContent 只能访问 rawfile 目录）
   */
  private async loadMappingFile(): Promise<string> {
    try {
      const rawFile = await this.context.resourceManager.getRawFileContent('song_mapping.txt');
      const uint8Array = new Uint8Array(rawFile);
      // 使用 TextDecoder 正确解码 UTF-8 编码的文本
      const decoder = util.TextDecoder.create('utf-8');
      const mappingText: string = decoder.decode(uint8Array);
      console.info('MusicManager: Mapping file loaded successfully');
      return mappingText;
    } catch (error) {
      console.warn('MusicManager: Failed to load mapping file, using default parsing', error);
      return '';
    }
  }

  /**
   * 从映射文件中解析歌曲信息
   */
  private parseSongInfoFromMapping(mappingContent: string, songNumber: number): SongInfo {
    const lines = mappingContent.split('\n');
    for (const line of lines) {
      if (line.indexOf(`song_${songNumber}.flac ->`) >= 0) {
        const parts = line.split(' -> ');
        if (parts.length === 2) {
          const originalName = parts[1].trim();
          // 解析歌曲名和艺术家
          const titleMatch = originalName.match(/^(.+?) - (.+?)\.flac$/);
          if (titleMatch) {
            const songInfo: SongInfo = {
              title: titleMatch[1],
              artist: titleMatch[2]
            };
            return songInfo;
          } else {
            // 如果没有艺术家信息，只提取歌曲名
            const simpleTitle = originalName.replace('.flac', '');
            const songInfo: SongInfo = {
              title: simpleTitle,
              artist: '未知艺术家'
            };
            return songInfo;
          }
        }
      }
    }
    
    // 如果没有找到映射，返回默认信息
    const defaultSongInfo: SongInfo = {
      title: `歌曲 ${songNumber}`,
      artist: '未知艺术家'
    };
    return defaultSongInfo;
  }

  /**
   * 从映射文件中解析歌曲信息（支持多种格式）
   */
  private parseSongInfoFromMappingEx(mappingContent: string, songNumber: number, fileExt: string): SongInfo {
    const lines = mappingContent.split('\n');
    for (const line of lines) {
      if (line.indexOf(`song_${songNumber}.${fileExt} ->`) >= 0) {
        const parts = line.split(' -> ');
        if (parts.length === 2) {
          const originalName = parts[1].trim();
          // 解析歌曲名和艺术家（支持 .flac 和 .mp3）
          const titleMatch = originalName.match(new RegExp(`^(.+?) - (.+?)\\.${fileExt}$`));
          if (titleMatch) {
            const songInfo: SongInfo = {
              title: titleMatch[1],
              artist: titleMatch[2]
            };
            return songInfo;
          } else {
            // 如果没有艺术家信息，只提取歌曲名
            const simpleTitle = originalName.replace(`.${fileExt}`, '');
            const songInfo: SongInfo = {
              title: simpleTitle,
              artist: '未知艺术家'
            };
            return songInfo;
          }
        }
      }
    }
    
    // 如果没有找到映射，返回默认信息
    const defaultSongInfo: SongInfo = {
      title: `歌曲 ${songNumber}`,
      artist: '未知艺术家'
    };
    return defaultSongInfo;
  }

  private async loadPlayerState(): Promise<void> {
    try {
      // 先加载播放列表，确保时长信息是最新的
      const savedList = await this.storageManager.getObject<MusicInfo[]>(StorageKeys.MUSIC_LIST, []);
      if (savedList.length > 0) {
        // 合并保存的时长信息
        for (let i = 0; i < savedList.length; i++) {
          for (let j = 0; j < this.playList.length; j++) {
            if (savedList[i].id === this.playList[j].id && savedList[i].duration > 0) {
              this.playList[j].duration = savedList[i].duration;
              break;
            }
          }
        }
      }
      
      const state = await this.storageManager.getObject<PlayerState>(StorageKeys.PLAYER_STATE, {
        currentIndex: -1,
        playMode: PlayMode.SEQUENCE,
        currentMusic: null
      });
      if (state) {
        this.currentIndex = state.currentIndex || -1;
        this.playMode = state.playMode || PlayMode.SEQUENCE;
        if (state.currentMusic && this.currentIndex >= 0) {
          this.currentMusic = state.currentMusic;
        }
      }
    } catch (error) {
      console.error('MusicManager: Failed to load player state', error);
    }
  }

  private async savePlayerState(): Promise<void> {
    try {
      const state: PlayerState = {
        currentMusic: this.currentMusic,
        currentIndex: this.currentIndex,
        playMode: this.playMode
      };
      await this.storageManager.setObject(StorageKeys.PLAYER_STATE, state);
    } catch (error) {
      console.error('MusicManager: Failed to save player state', error);
    }
  }

  private findMusicIndex(musicId: string): number {
    for (let i = 0; i < this.playList.length; i++) {
      if (this.playList[i].id === musicId) {
        return i;
      }
    }
    return -1;
  }

  public async playMusic(music: MusicInfo): Promise<void> {
    if (!this.avPlayer) {
      console.error('MusicManager: AVPlayer not initialized');
      return;
    }
    
    try {
      // 先设置当前音乐信息
      this.currentMusic = music;
      this.currentIndex = this.findMusicIndex(music.id);
      this.currentPlaybackTime = 0; // 重置播放时间
      
      console.info(`MusicManager: Attempting to play audio from: ${music.filePath}`);
      
      // 清理之前的超时器
      if (this.durationUpdateTimeout !== -1) {
        clearTimeout(this.durationUpdateTimeout);
        this.durationUpdateTimeout = -1;
      }

      // 重置播放器状态（根据当前AVPlayer状态判断）
      const currentAvState = this.avPlayer.state;
      console.info(`MusicManager: Current AVPlayer state: ${currentAvState}`);
      
      if (currentAvState !== 'idle' && currentAvState !== 'initialized') {
        await this.avPlayer.reset();
        // 等待reset完成，状态变为idle
        await this.waitForAvState('idle', 3000);
      }
      
      // 播放本地资源文件（rawfile 目录下的资源）
      console.info(`MusicManager: Opening rawfile: ${music.filePath}`);
      const rawFd = this.context.resourceManager.getRawFdSync(music.filePath);
      
      // 使用AVFileDescriptor设置fdSrc
      const fdDescriptor: media.AVFileDescriptor = {
        fd: rawFd.fd,
        offset: rawFd.offset,
        length: rawFd.length
      };
      
      this.avPlayer.fdSrc = fdDescriptor;
      this.rawFd = rawFd.fd;

      // 等待状态变为initialized（设置fdSrc后会自动进入initialized状态）
      await this.waitForAvState('initialized', 3000);
      
      // 准备播放器
      await this.avPlayer.prepare();
      await this.savePlayerState();
      console.info(`MusicManager: Set fdSrc for local music: ${music.title}`);
      
      // 开始播放
      await this.avPlayer.play();
      
      // 通知音乐变化
      if (this.onMusicChangeCallback) {
        this.onMusicChangeCallback(music);
      }
      
    } catch (error) {
      console.error('MusicManager: Failed to play music', error);
      throw new Error('Failed to play music');
    }
  }

  // 等待AVPlayer进入指定状态
  private waitForAvState(targetState: string, timeoutMs: number): Promise<void> {
    return new Promise((resolve, reject) => {
      if (!this.avPlayer) {
        reject(new Error('AVPlayer not initialized'));
        return;
      }

      // 检查当前状态
      if (this.avPlayer.state === targetState) {
        resolve();
        return;
      }

      const timeoutId = setTimeout(() => {
        clearInterval(checkInterval);
        reject(new Error(`Timeout waiting for state: ${targetState}, current: ${this.avPlayer?.state}`));
      }, timeoutMs);

      // 轮询检查状态
      const checkInterval = setInterval(() => {
        if (this.avPlayer && this.avPlayer.state === targetState) {
          clearTimeout(timeoutId);
          clearInterval(checkInterval);
          resolve();
        }
      }, 20);
    });
  }

  public async togglePlayPause(): Promise<void> {
    if (!this.avPlayer) {
      console.error('MusicManager: AVPlayer not initialized, cannot toggle play/pause');
      return;
    }
    try {
      if (this.currentState === PlaybackState.PLAYING) {
        await this.avPlayer.pause();
      } else if (this.currentState === PlaybackState.PAUSED && this.currentMusic) {
        await this.avPlayer.play();
      } else if (this.currentMusic) {
        // IDLE 或其他状态，重新播放当前音乐
        await this.playMusic(this.currentMusic);
      }
    } catch (error) {
      console.error('MusicManager: Failed to toggle play/pause', error);
    }
  }

  public async playNext(): Promise<void> {
    if (this.playList.length === 0) return;
    let nextIndex: number;
    switch (this.playMode) {
      case PlayMode.SEQUENCE:
        nextIndex = (this.currentIndex + 1) % this.playList.length;
        break;
      case PlayMode.RANDOM:
        nextIndex = Math.floor(Math.random() * this.playList.length);
        break;
      case PlayMode.LOOP:
      case PlayMode.SINGLE:
        nextIndex = this.currentIndex;
        break;
      default:
        nextIndex = (this.currentIndex + 1) % this.playList.length;
    }
    
    // 确保索引有效
    if (nextIndex < 0 || nextIndex >= this.playList.length) {
      nextIndex = 0;
    }
    
    await this.playMusic(this.playList[nextIndex]);
  }

  public async playPrevious(): Promise<void> {
    if (this.playList.length === 0) return;
    let prevIndex: number;
    if (this.playMode === PlayMode.RANDOM) {
      prevIndex = Math.floor(Math.random() * this.playList.length);
    } else {
      prevIndex = this.currentIndex > 0 ? this.currentIndex - 1 : this.playList.length - 1;
    }
    
    // 确保索引有效
    if (prevIndex < 0 || prevIndex >= this.playList.length) {
      prevIndex = 0;
    }
    
    await this.playMusic(this.playList[prevIndex]);
  }

  public setPlayMode(mode: PlayMode): void {
    this.playMode = mode;
    this.savePlayerState();
    console.info(`MusicManager: Play mode set to: ${this.playMode}`);
  }

  public switchPlayMode(): void {
    const modes = [PlayMode.SEQUENCE, PlayMode.LOOP, PlayMode.RANDOM, PlayMode.SINGLE];
    let currentIndex = 0;
    for (let i = 0; i < modes.length; i++) {
      if (modes[i] === this.playMode) {
        currentIndex = i;
        break;
      }
    }
    this.playMode = modes[(currentIndex + 1) % modes.length];
    this.savePlayerState();
    console.info(`MusicManager: Play mode switched to: ${this.playMode}`);
  }

  /**
   * 获取所有音乐列表（仅本地）
   */
  public getAllMusicList(): MusicInfo[] {
    return [...this.playList];
  }

  public getCurrentState(): PlaybackState {
    return this.currentState;
  }

  public getCurrentMusic(): MusicInfo | null {
    return this.currentMusic;
  }

  public setOnTimeUpdateCallback(callback: (time: number) => void): void {
    this.onTimeUpdateCallback = callback;
  }

  public setOnStateChangeCallback(callback: (state: PlaybackState) => void): void {
    this.onStateChangeCallback = callback;
  }

  public setOnMusicChangeCallback(callback: (music: MusicInfo) => void): void {
    this.onMusicChangeCallback = callback;
  }

  public getPlayList(): MusicInfo[] {
    return this.playList;
  }

  public getPlayMode(): PlayMode {
    return this.playMode;
  }

  public parseLyrics(lyricText: string): LyricInfo[] {
    const lyrics: LyricInfo[] = [];
    const lines = lyricText.split('\n');
    for (let i = 0; i < lines.length; i++) {
      // 支持多种时间格式：[mm:ss.xxx] 或 [mm:ss:xxx] 或 [mm:ss]
      const match = lines[i].match(/\[(\d+):(\d+)(?:\.|:)?(\d*)\](.*)/);
      if (match) {
        const minutes = parseInt(match[1]);
        const seconds = parseInt(match[2]);
        let milliseconds = parseInt(match[3] || '0');
        const text = match[4].trim();
        
        // 处理毫秒位数：如果是2位，补0；如果是1位，补00
        if (milliseconds < 10 && match[3].length === 1) {
          milliseconds *= 100;
        } else if (milliseconds < 100 && match[3].length === 2) {
          milliseconds *= 10;
        }
        
        // 修复：正确的毫秒计算（不再乘以10）
        const time = minutes * 60000 + seconds * 1000 + milliseconds;
        
        // 只添加有内容的歌词行
        if (text && text.length > 0) {
          const lyricInfo: LyricInfo = { time: time, text: text };
          lyrics.push(lyricInfo);
        }
      }
    }
    // 按时间排序，确保歌词顺序正确
    lyrics.sort((a, b) => a.time - b.time);
    
    console.info(`MusicManager: Parsed ${lyrics.length} lyrics with corrected time calculation`);
    return lyrics;
  }

  /**
   * 加载歌词文件内容
   */
  public async loadLyrics(lyricPath: string): Promise<string> {
    try {
      const rawFile = await this.context.resourceManager.getRawFileContent(lyricPath);
      const uint8Array = new Uint8Array(rawFile);
      // 使用 TextDecoder 正确解码 UTF-8 编码的文本
      const decoder = util.TextDecoder.create('utf-8');
      const lyricText: string = decoder.decode(uint8Array);
      return lyricText;
    } catch (error) {
      console.error(`MusicManager: Failed to load lyrics from ${lyricPath}`, error);
      return '';
    }
  }

  /**
   * 获取当前播放时间（毫秒）
   */
  public async getCurrentTime(): Promise<number> {
    return this.currentPlaybackTime;
  }

  /**
   * 跳转到指定时间
   */
  public async seekTo(time: number): Promise<void> {
    if (!this.avPlayer) {
      return;
    }
    try {
      await this.avPlayer.seek(time);
    } catch (error) {
      console.error('MusicManager: Failed to seek', error);
    }
  }

  /**
   * 清除缓存数据
   */
  public async clearCache(): Promise<void> {
    try {
      // 清除播放列表中的时长缓存
      for (let i = 0; i < this.playList.length; i++) {
        this.playList[i].duration = 0;
      }
      await this.savePlayList();
      
      // 清除播放状态
      await this.storageManager.delete(StorageKeys.PLAYER_STATE);
      
      console.info('MusicManager: Cache cleared successfully');
    } catch (error) {
      console.error('MusicManager: Failed to clear cache', error);
    }
  }

  /**
   * 从音频文件中提取专辑封面
   * @param filePath 音频文件路径（rawfile中的相对路径）
   * @returns PixelMap 封面图片，如果没有封面则返回null
   */
  public async extractAlbumCover(filePath: string): Promise<image.PixelMap | null> {
    try {
      console.info(`MusicManager: Extracting album cover from ${filePath}`);
      
      // 创建 AVMetadataExtractor 实例
      const avMetadataExtractor = await media.createAVMetadataExtractor();
      
      // 设置数据源（rawfile）
      const rawFd = this.context.resourceManager.getRawFdSync(filePath);
      const fdDescriptor: media.AVFileDescriptor = {
        fd: rawFd.fd,
        offset: rawFd.offset,
        length: rawFd.length
      };
      avMetadataExtractor.fdSrc = fdDescriptor;
      
      // 获取专辑封面
      const pixelMap = await avMetadataExtractor.fetchAlbumCover();
      
      // 释放资源
      await avMetadataExtractor.release();
      
      if (pixelMap) {
        console.info(`MusicManager: Successfully extracted album cover from ${filePath}`);
        return pixelMap;
      } else {
        console.info(`MusicManager: No embedded cover found in ${filePath}`);
        return null;
      }
    } catch (error) {
      console.error(`MusicManager: Failed to extract album cover from ${filePath}`, error);
      return null;
    }
  }

  /**
   * 检查音频文件是否有内嵌封面
   * @param filePath 音频文件路径
   * @returns 是否有内嵌封面
   */
  public async hasEmbeddedCover(filePath: string): Promise<boolean> {
    try {
      const avMetadataExtractor = await media.createAVMetadataExtractor();
      const rawFd = this.context.resourceManager.getRawFdSync(filePath);
      const fdDescriptor: media.AVFileDescriptor = {
        fd: rawFd.fd,
        offset: rawFd.offset,
        length: rawFd.length
      };
      avMetadataExtractor.fdSrc = fdDescriptor;
      
      // 尝试获取封面
      const pixelMap = await avMetadataExtractor.fetchAlbumCover();
      await avMetadataExtractor.release();
      
      return pixelMap !== null && pixelMap !== undefined;
    } catch (error) {
      return false;
    }
  }

  public async release(): Promise<void> {
    // 清理超时器
    if (this.durationUpdateTimeout !== -1) {
      clearTimeout(this.durationUpdateTimeout);
      this.durationUpdateTimeout = -1;
    }
    
    if (this.avPlayer) {
      this.avPlayer.release();
      this.avPlayer = null;
    }
    this.isInitialized = false;
    console.info('MusicManager: Resources released');
  }
}