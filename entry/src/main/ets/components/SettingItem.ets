@Component
export struct SettingItem {
  @Prop title: string;
  @Prop subtitle?: string = '';
  @Prop showSwitch: boolean = false;
  @Prop switchValue: boolean = false;
  onSwitchChange?: (value: boolean) => void;
  onItemClick?: () => void;

  build() {
    Row({ space: 12 }) {
      Column({ space: 4 }) {
        Text(this.title)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')
          .alignSelf(ItemAlign.Start)

        if (this.subtitle) {
          Text(this.subtitle)
            .fontSize(12)
            .fontColor('#999999')
            .alignSelf(ItemAlign.Start)
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (this.showSwitch) {
        Toggle({ type: ToggleType.Switch, isOn: this.switchValue })
          .selectedColor('#FF6B35')
          .onChange((isOn: boolean) => {
            if (this.onSwitchChange) {
              this.onSwitchChange(isOn);
            }
          })
      } else {
        Image($r('app.media.ic_next'))
          .width(20)
          .height(20)
          .fillColor('#CCCCCC')
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
    .onClick(() => {
      if (this.onItemClick && !this.showSwitch) {
        this.onItemClick();
      }
    })
  }
}