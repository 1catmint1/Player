import { MusicInfo } from '../types/Music';
import { StorageKeys } from '../utils/Constants';
import { StorageManager } from '../model/StorageManager';
import { DeviceMusicScanner } from '../model/DeviceMusicScanner';
import { BusinessError } from '@ohos.base';
import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';

@Entry
@Component
struct FilePickerTest {
  @State selectedFiles: string[] = [];
  @State isLoading: boolean = false;
  @State errorMessage: string = '';
  @State musicList: MusicInfo[] = [];

  private deviceMusicScanner: DeviceMusicScanner | null = null;
  private storageManager: StorageManager | null = null;

  constructor() {
    super();
    let context = AppStorage.get<common.UIAbilityContext>('context');
    if (context) {
      this.deviceMusicScanner = DeviceMusicScanner.getInstance(context);
    }
    this.storageManager = StorageManager.getInstance();
  }

  async aboutToAppear(): Promise<void> {
    if (!this.storageManager) return;
    let context = AppStorage.get<common.UIAbilityContext>('context');
    if (context) {
      await this.storageManager.initialize(context);
    }
    await this.loadSavedMusic();
  }

  private async loadSavedMusic(): Promise<void> {
    if (!this.deviceMusicScanner) return;
    try {
      this.musicList = await this.deviceMusicScanner.getDeviceMusicList();
    } catch (error) {
      console.error('Failed to load saved music:', error);
    }
  }

  private async testDocumentPicker(): Promise<void> {
    console.info('FilePickerTest: Testing DocumentViewPicker...');
    this.isLoading = true;
    this.errorMessage = '';
    
    try {
      // 确保 storageManager 已初始化
      if (!this.storageManager) {
        let context = AppStorage.get<common.UIAbilityContext>('context');
        this.storageManager = StorageManager.getInstance();
        if (context) {
          await this.storageManager.initialize(context);
        }
      }

      const documentPicker = new picker.DocumentViewPicker();
      const documentSelectOptions = new picker.DocumentSelectOptions();
      
      console.info('FilePickerTest: About to call documentPicker.select()');
      const uris = await documentPicker.select(documentSelectOptions);
      console.info(`FilePickerTest: Selected ${uris.length} files`);
      
      this.selectedFiles = uris;
      
      // 解析音频文件
      const audioUris = this.filterAudioFiles(uris);
      console.info(`FilePickerTest: Found ${audioUris.length} audio files`);
      
      if (audioUris.length > 0) {
        await this.parseAndSaveMusicFiles(audioUris);
      }
      
    } catch (error) {
      console.error('FilePickerTest: Failed to select files', error);
      this.errorMessage = `选择文件失败: ${(error as BusinessError).message || String(error)}`;
    } finally {
      this.isLoading = false;
    }
  }

  private async testAudioPicker(): Promise<void> {
    console.info('FilePickerTest: Testing AudioViewPicker...');
    this.isLoading = true;
    this.errorMessage = '';
    
    try {
      // 确保 storageManager 已初始化
      if (!this.storageManager) {
        let context = AppStorage.get<common.UIAbilityContext>('context');
        this.storageManager = StorageManager.getInstance();
        if (context) {
          await this.storageManager.initialize(context);
        }
      }

      // 尝试使用AudioViewPicker
      const audioPicker = new picker.AudioViewPicker();
      const audioSelectOptions = new picker.AudioSelectOptions();
      
      console.info('FilePickerTest: About to call audioPicker.select()');
      const uris = await audioPicker.select(audioSelectOptions);
      console.info(`FilePickerTest: Selected ${uris.length} audio files`);
      
      this.selectedFiles = uris;
      
      if (uris.length > 0) {
        await this.parseAndSaveMusicFiles(uris);
      }
      
    } catch (error) {
      console.error('FilePickerTest: Failed to select audio files', error);
      this.errorMessage = `选择音频文件失败: ${(error as BusinessError).message || String(error)}`;
    } finally {
      this.isLoading = false;
    }
  }

  private filterAudioFiles(uris: string[]): string[] {
    const result: string[] = [];
    const supportedExtensions = ['.mp3', '.flac', '.wav', '.m4a', '.aac', '.ogg', '.wma'];
    for (let i = 0; i < uris.length; i++) {
      const fileName = this.extractFileNameFromUri(uris[i]);
      const extension = fileName.substring(fileName.lastIndexOf('.')).toLowerCase();
      let supported = false;
      for (let j = 0; j < supportedExtensions.length; j++) {
        if (supportedExtensions[j] === extension) {
          supported = true;
          break;
        }
      }
      if (supported) {
        result.push(uris[i]);
      }
    }
    return result;
  }

  private extractFileNameFromUri(uri: string): string {
    const parts = uri.split('/');
    return parts[parts.length - 1];
  }

  private async parseAndSaveMusicFiles(uris: string[]): Promise<void> {
    const musicList: MusicInfo[] = [];
    
    for (const uri of uris) {
      try {
        const fileName = this.extractFileNameFromUri(uri);
        const nameWithoutExtension = fileName.substring(0, fileName.lastIndexOf('.'));
        
        const musicInfo: MusicInfo = {
          id: this.generateMusicId(uri),
          title: nameWithoutExtension,
          artist: '未知艺术家',
          album: '未知专辑',
          duration: 180000,
          filePath: uri,
          lyricPath: '',
          coverPath: '',
          source: 'device'
        };
        
        musicList.push(musicInfo);
        console.info(`FilePickerTest: Parsed audio file: ${musicInfo.title}`);
      } catch (error) {
        console.warn(`FilePickerTest: Failed to parse audio file ${uri}`, error);
      }
    }
    
    if (musicList.length > 0) {
      if (this.storageManager) {
        await this.storageManager.setObject(StorageKeys.DEVICE_MUSIC_LIST, musicList);
      }
      this.musicList = musicList;
      console.info(`FilePickerTest: Saved ${musicList.length} music files to storage`);
    }
  }

  private generateMusicId(uri: string): string {
    let hash = 0;
    for (let i = 0; i < uri.length; i++) {
      const char = uri.charCodeAt(i);
      hash = ((hash << 5) - hash) + char;
      hash = hash & hash;
    }
    return 'device_' + Math.abs(hash).toString();
  }

  private async clearMusicList(): Promise<void> {
    if (this.storageManager) {
      await this.storageManager.setObject(StorageKeys.DEVICE_MUSIC_LIST, []);
    }
    this.musicList = [];
    this.selectedFiles = [];
    console.info('FilePickerTest: Cleared music list');
  }

  private goBack(): void {
    this.getUIContext().getRouter().back();
  }

  build() {
    Column({ space: 20 }) {
      // 标题栏
      Row({ space: 12 }) {
        Image($r('app.media.ic_back'))
          .width(24)
          .height(24)
          .fillColor('#333333')
          .onClick(() => this.goBack())

        Text('文件选择器测试')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 24, right: 24, top: 16, bottom: 16 })

      Scroll() {
        Column({ space: 16 }) {
          // 测试按钮
          Column({ space: 12 }) {
            Text('测试文件选择器')
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .fontColor('#333333')

            Button('测试文档选择器 (DocumentViewPicker)')
              .width('100%')
              .height(48)
              .fontSize(16)
              .fontColor('#FFFFFF')
              .backgroundColor('#007AFF')
              .borderRadius(8)
              .onClick(() => {
                this.testDocumentPicker();
              })

            Button('测试音频选择器 (AudioViewPicker)')
              .width('100%')
              .height(48)
              .fontSize(16)
              .fontColor('#FFFFFF')
              .backgroundColor('#34C759')
              .borderRadius(8)
              .onClick(() => {
                this.testAudioPicker();
              })

            if (this.isLoading) {
              Row({ space: 8 }) {
                LoadingProgress()
                  .width(20)
                  .height(20)
                  .color('#007AFF')
                Text('正在加载...')
                  .fontSize(14)
                  .fontColor('#666666')
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
              .padding(16)
            }

            if (this.errorMessage) {
              Text(this.errorMessage)
                .fontSize(14)
                .fontColor('#FF3B30')
                .width('100%')
                .padding(12)
                .backgroundColor('#FFE5E5')
                .borderRadius(8)
            }
          }
          .width('100%')
          .padding(16)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)

          // 选中的文件列表
          if (this.selectedFiles.length > 0) {
            Column({ space: 12 }) {
              Text(`选中的文件 (${this.selectedFiles.length}个)`)
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor('#333333')

              ForEach(this.selectedFiles, (fileUri: string, index?: number) => {
                Text(`${(index || 0) + 1}. ${this.extractFileNameFromUri(fileUri)}`)
                  .fontSize(14)
                  .fontColor('#666666')
                  .width('100%')
                  .padding(8)
                  .backgroundColor('#F5F5F5')
                  .borderRadius(4)
              })
            }
            .width('100%')
            .padding(16)
            .backgroundColor('#FFFFFF')
            .borderRadius(12)
          }

          // 保存的音乐列表
          if (this.musicList.length > 0) {
            Column({ space: 12 }) {
              Row({ space: 8 }) {
                Text(`保存的音乐 (${this.musicList.length}首)`)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#333333')
                  .layoutWeight(1)

                Button('清空')
                  .fontSize(12)
                  .fontColor('#FF3B30')
                  .backgroundColor('#FFE5E5')
                  .borderRadius(12)
                  .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                  .onClick(() => {
                    this.clearMusicList();
                  })
              }
              .width('100%')

              ForEach(this.musicList, (music: MusicInfo, index?: number) => {
                Column({ space: 4 }) {
                  Text(`${(index || 0) + 1}. ${music.title}`)
                    .fontSize(14)
                    .fontColor('#333333')
                    .width('100%')

                  Text(`艺术家: ${music.artist} | 专辑: ${music.album}`)
                    .fontSize(12)
                    .fontColor('#666666')
                    .width('100%')
                }
                .width('100%')
                .padding(12)
                .backgroundColor('#F5F5F5')
                .borderRadius(6)
              })
            }
            .width('100%')
            .padding(16)
            .backgroundColor('#FFFFFF')
            .borderRadius(12)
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
}