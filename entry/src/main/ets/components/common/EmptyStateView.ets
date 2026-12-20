@Component
export struct EmptyStateView {
    @Prop message: string = '暂无数据';

    build() {
        Column() {
            Image($r('app.media.empty'))
                .borderRadius($r('sys.float.corner_radius_level6'))
                .accessibilityText(this.message)
            Text(this.message)
                .fontWeight(800)
                .fontSize(30)
                .margin({ top: 10 })
                .fontColor($r('app.color.diff_content'))
        }
        .width('100%')
        .padding({ top: 36, bottom: 24 })
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .accessibilityGroup(true)
        .accessibilityText(this.message)
    }
}
