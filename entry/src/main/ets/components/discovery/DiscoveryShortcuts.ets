import { DiscoveryEnter } from './DiscoveryEnter';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';
import { DiscoveryButtonStyle } from '../../ui/theme/DiscoveryTheme';
import { pressSurfaceShadow } from '../../ui/theme/visualEffects';
import { LengthMetrics } from '@kit.ArkUI';
import { openAppCollection, openMarketRanking, openMarketTopic } from '../../ui/navigation/discoveryNavigation';
import { DISCOVERY_PRESETS } from '../../domain/discovery/DiscoveryQuery';
import type { DiscoveryPreset } from '../../domain/discovery/DiscoveryQuery';

@Component
export struct DiscoveryShortcuts {
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @Consume('pageStack') private pageStack: NavPathStack;
    aboutToDisappear(): void { this.interaction.dispose(); }

    @Builder
    private shortcutButton(label: string, key: string, action: () => void, accessibilityLabel: string = ''): void {
        Button(label, { stateEffect: false })
            .height(36)
            .padding({ left: 12, right: 12 })
            .borderRadius(12)
            .fontSize(13)
            .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === key))
            .shadow(pressSurfaceShadow(this.interaction.pressedKey === key))
            .onTouch((event: TouchEvent): void => this.interaction.touch(key, event))
            .onClick((): void => {
                this.interaction.activate(key);
                action();
            })
            .accessibilityText(accessibilityLabel || label)
    }

    @Builder
    private body(): void {
        Column({ space: 12 }) {
            Row({ space: 8 }) {
                Text('发现应用')
                    .fontSize(17)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.v3_text_primary'))
                    .layoutWeight(1)
                Text('快捷入口')
                    .fontSize(12)
                    .fontColor($r('app.color.v3_text_secondary'))
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(8) } }) {
                ForEach(DISCOVERY_PRESETS, (preset: DiscoveryPreset) => {
                    this.shortcutButton(
                        preset.title,
                        `preset-${preset.key}`,
                        (): void => {
                            openAppCollection(this.pageStack, { title: preset.title, preset: preset.key });
                        },
                        `浏览${preset.title}`,
                    )
                }, (preset: DiscoveryPreset) => preset.key)
                this.shortcutButton(
                    '全部榜单',
                    'discovery-1',
                    (): void => { openMarketRanking(this.pageStack, { kind: 'downloads' }); },
                    '打开全部排行榜',
                )
                this.shortcutButton(
                    '累计评分榜',
                    'discovery-ratings',
                    (): void => { openMarketRanking(this.pageStack, { kind: 'ratings' }); },
                    '打开累计评分排行榜',
                )
                this.shortcutButton(
                    '分类增长',
                    'discovery-2',
                    (): void => { openMarketRanking(this.pageStack, { kind: 'category' }); },
                    '打开分类增长排行榜',
                )
                this.shortcutButton(
                    '专题浏览',
                    'discovery-3',
                    (): void => { openMarketTopic(this.pageStack); },
                    '打开专题浏览页面',
                )
            }
            .width('100%')
        }
        .width('100%')
        .padding(16)
        .borderRadius(18)
        .backgroundColor($r('app.color.v3_surface'))
        .border({ width: 1, color: $r('app.color.nd_card_border') })
        .shadow({ radius: 8, color: $r('app.color.v3_shadow'), offsetY: 2 })
    }

    build() {
        DiscoveryEnter({ order: 0, content: (): void => { this.body(); } })
    }
}
