import { MusicInfo } from '../types/Music';
import { StorageKeys } from '../utils/Constants';
import { StorageManager } from './StorageManager';
import { BusinessError } from '@ohos.base';
import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';
import common from '@ohos.app.ability.common';

/**
 * 设备音乐扫描器
 * 负责扫描设备存储中的音乐文件
 */
export class DeviceMusicScanner {
  private static instance: DeviceMusicScanner | null = null;
  private storageManager: StorageManager;
  private context: common.UIAbilityContext;

  // 支持的音频文件扩展名
  private static readonly SUPPORTED_AUDIO_EXTENSIONS: string[] = [
    '.mp3', '.flac', '.wav', '.m4a', '.aac', '.ogg', '.wma'
  ];

  public static getInstance(context: common.UIAbilityContext): DeviceMusicScanner {
    if (!DeviceMusicScanner.instance) {
      DeviceMusicScanner.instance = new DeviceMusicScanner(context);
    }
    return DeviceMusicScanner.instance;
  }

  private constructor(context: common.UIAbilityContext) {
    this.context = context;
    this.storageManager = StorageManager.getInstance();
  }

  /**
   * 初始化存储管理器
   */
  public async initialize(): Promise<void> {
    await this.storageManager.initialize(this.context);
  }

  /**
   * 使用系统音频选择器选择音乐文件（AudioViewPicker 直接只显示音频文件）
   */
  public async selectMusicFiles(): Promise<MusicInfo[]> {
    try {
      console.info('DeviceMusicScanner: Starting music file selection...');

      // 确保 storageManager 已初始化
      await this.storageManager.initialize(this.context);

      // 使用 AudioViewPicker 直接选择音频文件
      const audioPicker = new picker.AudioViewPicker();
      const audioSelectOptions = new picker.AudioSelectOptions();

      console.info('DeviceMusicScanner: About to call audioPicker.select()');

      // 显示选择器并获取结果（返回的 URI 直接就是音频文件，无需过滤）
      const uris = await audioPicker.select(audioSelectOptions);
      console.info(`DeviceMusicScanner: Selected ${uris.length} audio files`);

      // 将URI转换为音乐信息
      const musicList: MusicInfo[] = [];
      for (const uri of uris) {
        try {
          const musicInfo = await this.parseAudioFile(uri);
          if (musicInfo) {
            musicList.push(musicInfo);
          }
        } catch (error) {
          console.warn(`DeviceMusicScanner: Failed to parse audio file ${uri}`, error);
        }
      }

      // 读取已有列表，追加新选择的歌曲（去重，已存在的用新数据替换）
      const existingList = await this.getDeviceMusicList();
      const mergedList: MusicInfo[] = [];
      // 先添加已有列表中不在新列表中的项
      for (let i = 0; i < existingList.length; i++) {
        let inNewList = false;
        for (let j = 0; j < musicList.length; j++) {
          if (existingList[i].id === musicList[j].id) {
            inNewList = true;
            break;
          }
        }
        if (!inNewList) {
          mergedList.push(existingList[i]);
        }
      }
      // 添加所有新解析的项（替换旧的）
      for (let i = 0; i < musicList.length; i++) {
        mergedList.push(musicList[i]);
      }

      // 保存合并后的列表
      if (mergedList.length > 0) {
        await this.storageManager.setObject(StorageKeys.DEVICE_MUSIC_LIST, mergedList);
        console.info(`DeviceMusicScanner: Saved ${mergedList.length} music files to storage (added ${musicList.length} new)`);
      }

      return mergedList;
    } catch (error) {
      console.error('DeviceMusicScanner: Failed to select music files', error);
      throw new Error('Failed to select music files');
    }
  }

  /**
   * 过滤音频文件
   */
  private filterAudioFiles(uris: string[]): string[] {
    const result: string[] = [];
    for (let i = 0; i < uris.length; i++) {
      const fileName = this.extractFileNameFromUri(uris[i]);
      if (DeviceMusicScanner.isSupportedAudioFile(fileName)) {
        result.push(uris[i]);
      }
    }
    return result;
  }

  /**
   * 从音频文件URI解析音乐信息
   * AudioViewPicker 返回的 URI 格式为 file://media/Audio/N/xxx
   * 尝试从 URI 中提取可读信息，如果无法提取则使用序号
   */
  private async parseAudioFile(uri: string): Promise<MusicInfo | null> {
    try {
      // 从URI中提取文件名
      const fileName = this.extractFileNameFromUri(uri);

      // 判断文件名是否为纯数字（媒体库ID），如果是则使用更友好的显示名
      let title = '';
      let artist = '未知艺术家';
      let album = '未知专辑';

      // 尝试从 URI 路径中提取音频序号
      // URI 格式: file://media/Audio/1/xxx 或 file://media/Audio/1
      const audioMatch = uri.match(/\/Audio\/(\d+)/);
      if (audioMatch) {
        // 文件名是数字ID，使用"音频 N"作为标题
        title = `音频 ${audioMatch[1]}`;
      } else {
        // 非数字ID，尝试从文件名提取
        title = this.extractTitleFromFileName(fileName);
      }

      // 尝试从文件名中提取更多信息
      const tempInfo: MusicInfo = {
        id: '', title: title, artist: '未知艺术家', album: '未知专辑',
        duration: 180000, filePath: uri, lyricPath: '', coverPath: '', source: 'device'
      };
      this.enhanceMusicInfoFromFileName(tempInfo, fileName);
      // 如果 enhanceMusicInfoFromFileName 提取到了更好的标题，使用它
      if (tempInfo.title && tempInfo.title !== title && !this.isNumeric(tempInfo.title)) {
        title = tempInfo.title;
      }
      if (tempInfo.artist !== '未知艺术家') {
        artist = tempInfo.artist;
      }

      const musicInfo: MusicInfo = {
        id: this.generateMusicId(uri),
        title: title,
        artist: artist,
        album: album,
        duration: 180000,
        filePath: uri,
        lyricPath: '',
        coverPath: '',
        source: 'device'
      };

      console.info(`DeviceMusicScanner: Parsed audio file: ${musicInfo.title}`);
      return musicInfo;
    } catch (error) {
      console.error(`DeviceMusicScanner: Failed to parse audio file ${uri}`, error);
      return null;
    }
  }

  /**
   * 判断字符串是否为纯数字
   */
  private isNumeric(str: string): boolean {
    for (let i = 0; i < str.length; i++) {
      const c = str.charCodeAt(i);
      if (c < 48 || c > 57) { // '0' = 48, '9' = 57
        return false;
      }
    }
    return str.length > 0;
  }

  /**
   * 从URI中提取文件名（对URL编码的字符进行解码）
   */
  private extractFileNameFromUri(uri: string): string {
    const parts = uri.split('/');
    const encodedName = parts[parts.length - 1];
    // 尝试解码URL编码的文件名（如 %E6%B0%B4 -> 水）
    try {
      return decodeURIComponent(encodedName);
    } catch (e) {
      return encodedName;
    }
  }

  /**
   * 获取文件扩展名
   */
  private getFileExtension(fileName: string): string {
    const lastDotIndex = fileName.lastIndexOf('.');
    if (lastDotIndex === -1) return '';
    return fileName.substring(lastDotIndex).toLowerCase();
  }

  /**
   * 从文件名中提取标题
   */
  private extractTitleFromFileName(fileName: string): string {
    const lastDotIndex = fileName.lastIndexOf('.');
    const nameWithoutExtension = lastDotIndex === -1 ? fileName : fileName.substring(0, lastDotIndex);
    
    // 尝试从文件名中移除常见的艺术家和专辑信息
    const patterns = [
      /^(.+?) - (.+)$/, // "艺术家 - 歌曲名" 格式
      /^(.+?)_(.+)$/,   // "艺术家_歌曲名" 格式
      /^(.+?)\s+-\s+(.+)$/, // "艺术家 - 歌曲名" 带空格格式
      /^(.+?)——(.+)$/ // "艺术家——歌曲名" 中文格式
    ];
    
    for (const pattern of patterns) {
      const match = nameWithoutExtension.match(pattern);
      if (match && match.length >= 3) {
        return match[2].trim(); // 返回歌曲名部分
      }
    }
    
    return nameWithoutExtension; // 如果没有匹配到模式，返回完整文件名
  }

  /**
   * 从文件名中增强音乐信息
   */
  private enhanceMusicInfoFromFileName(musicInfo: MusicInfo, fileName: string): void {
    const nameWithoutExtension = fileName.substring(0, fileName.lastIndexOf('.'));
    
    // 尝试匹配常见的命名格式
    const patterns = [
      /^(.+?) - (.+)$/, // "艺术家 - 歌曲名" 格式
      /^(.+?)_(.+)$/,   // "艺术家_歌曲名" 格式
      /^(.+?)\s+-\s+(.+)$/, // "艺术家 - 歌曲名" 带空格格式
      /^(.+?)——(.+)$/ // "艺术家——歌曲名" 中文格式
    ];
    
    for (const pattern of patterns) {
      const match = nameWithoutExtension.match(pattern);
      if (match && match.length >= 3) {
        musicInfo.artist = match[1].trim();
        musicInfo.title = match[2].trim();
        return;
      }
    }
  }

  /**
   * 生成音乐ID（基于URI的哈希）
   */
  private generateMusicId(uri: string): string {
    let hash = 0;
    for (let i = 0; i < uri.length; i++) {
      const char = uri.charCodeAt(i);
      hash = ((hash << 5) - hash) + char;
      hash = hash & hash; // 转换为32位整数
    }
    return 'device_' + Math.abs(hash).toString();
  }

  /**
   * 获取已保存的设备音乐列表
   */
  public async getDeviceMusicList(): Promise<MusicInfo[]> {
    try {
      const musicList = await this.storageManager.getObject<MusicInfo[]>(StorageKeys.DEVICE_MUSIC_LIST, []);
      console.info(`DeviceMusicScanner: Loaded ${musicList.length} music files from storage`);
      return musicList;
    } catch (error) {
      console.error('DeviceMusicScanner: Failed to load device music list', error);
      return [];
    }
  }

  /**
   * 清除设备音乐列表
   */
  public async clearDeviceMusicList(): Promise<void> {
    try {
      await this.storageManager.setObject(StorageKeys.DEVICE_MUSIC_LIST, []);
      console.info('DeviceMusicScanner: Cleared device music list');
    } catch (error) {
      console.error('DeviceMusicScanner: Failed to clear device music list', error);
    }
  }

  /**
   * 检查文件是否为支持的音频格式
   */
  public static isSupportedAudioFile(fileName: string): boolean {
    const extension = fileName.substring(fileName.lastIndexOf('.')).toLowerCase();
    const exts = DeviceMusicScanner.SUPPORTED_AUDIO_EXTENSIONS;
    for (let i = 0; i < exts.length; i++) {
      if (exts[i] === extension) {
        return true;
      }
    }
    return false;
  }
}