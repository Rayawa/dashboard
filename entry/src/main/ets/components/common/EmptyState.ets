@Component
export struct EmptyState {
    @Prop message: string = '暂无数据';

    build() {
        Column() {
            Image($r('app.media.empty'))
                .width('100%')
                .constraintSize({ maxWidth: 320, maxHeight: 240 })
                .aspectRatio(4 / 3)
                .objectFit(ImageFit.Contain)
                .borderRadius($r('sys.float.corner_radius_level6'))
                .accessibilityLevel('no')
            Text(this.message).fontWeight(800).fontSize(30).margin({ top: 10 })
                .fontColor($r('app.color.diff_content')).textAlign(TextAlign.Center)
        }
        .width('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
        .accessibilityGroup(true).accessibilityText(this.message)
    }
}
