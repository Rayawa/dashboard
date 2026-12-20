import type { AppPermissionItem } from '../../models/miaomiaoTypes';

@Component
export struct PermissionsCard {
    @Prop permissions: AppPermissionItem[] = [];

    build() {
        if (this.permissions.length > 0) {
            Column({ space: 8 }) {
                Text(`权限清单（${this.permissions.length}）`)
                    .fontSize(16)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.v3_text_primary'))
                    .width('100%')
                ForEach(this.permissions, (perm: AppPermissionItem, index: number) => {
                    Column({ space: 2 }) {
                        Text(perm.label || perm.permission_str)
                            .fontSize(13)
                            .fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.v3_text_primary'))
                        if (perm.permission_str) {
                            Text(perm.permission_str)
                                .fontSize(11)
                                .fontColor($r('app.color.diff_content'))
                        }
                        if (perm.description) {
                            Text(perm.description)
                                .fontSize(12)
                                .lineHeight(18)
                                .fontColor($r('app.color.v3_text_secondary'))
                        }
                    }
                    .width('100%')
                    .padding(10)
                    .borderRadius(10)
                    .backgroundColor($r('app.color.v3_surface_alt'))
                    .alignItems(HorizontalAlign.Start)
                    .accessibilityGroup(true)
                    .accessibilityText(`${perm.label || perm.permission_str}，${perm.description || ''}`)
                }, (perm: AppPermissionItem, index: number) => `${perm.permission_str}-${index}`)
            }
            .width('100%')
            .padding(16)
            .borderRadius(18)
            .backgroundColor($r('app.color.v3_surface'))
            .border({ width: 1, color: $r('app.color.nd_card_border') })
            .shadow({ radius: 8, color: $r('app.color.v3_shadow'), offsetY: 2 })
            .accessibilityText(`权限清单，共${this.permissions.length}项`)
        }
    }
}
