import { hdsEffect } from '@kit.UIDesignKit';
import { RESPONSIVE_BREAKPOINT_LARGE, RESPONSIVE_BREAKPOINT_MEDIUM } from '../../config/constants';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';
import { pressLightFieldFilter, pressVisualEffect } from '../../ui/theme/visualEffects';
import { SearchRecommendationCard } from '../search/SearchAppCards';
import type { MarketApp } from '../../models/types';

@Component
export struct QuerySuggestionsSection {
    @Prop history: string[] = [];
    @Prop recommendedApps: MarketApp[] = [];
    @Prop refreshingRecommendations: boolean = false;
    onSelectHistory: (value: string) => void = (): void => {};
    onClearHistory: () => void = (): void => {};
    onSelectApp: (app: MarketApp) => void = (): void => {};
    onRefreshRecommendations?: () => void;
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());

    aboutToDisappear(): void {
        this.interaction.dispose();
    }

    @Builder
    private historyTag(value: string, index: number): void {
        Button({ stateEffect: false }) {
            Text(value)
                .fontSize(13)
                .fontColor($r('app.color.diff_content'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .height(36)
        .padding({ left: 14, right: 14 })
        .constraintSize({ maxWidth: 260 })
        .margin({ right: 8, bottom: 8 })
        .backgroundColor($r('app.color.v3_surface_alt'))
        .scale({
            x: this.interaction.pressedKey === `history-${index}` ? 0.97 : 1,
            y: this.interaction.pressedKey === `history-${index}` ? 0.97 : 1,
        })
        .visualEffect(pressVisualEffect(
            this.interaction.pressedKey === `history-${index}`,
            hdsEffect.PointLightIlluminatedType.BORDER,
            5,
            84,
        ))
        .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === `history-${index}`))
        .onTouch((event: TouchEvent): void => this.interaction.touch(`history-${index}`, event))
        .onClick((): void => {
            this.interaction.activate(`history-${index}`);
            this.onSelectHistory(value);
        })
        .accessibilityText(`搜索历史${value}`)
    }

    build() {
        Column({ space: 14 }) {
            if (this.history.length > 0) {
                Column({ space: 10 }) {
                    Row() {
                        Text('搜索历史')
                            .fontSize(18)
                            .fontWeight(FontWeight.Bold)
                            .fontColor($r('app.color.v3_text_primary'))
                            .layoutWeight(1)
                        Button('删除全部', { stateEffect: false })
                            .height(34)
                            .fontSize(12)
                            .fontColor($r('app.color.diff_content'))
                            .backgroundColor(Color.Transparent)
                            .onClick((): void => {
                                this.interaction.activate('clear-history');
                                this.onClearHistory();
                            })
                            .accessibilityText('删除全部搜索历史')
                    }.width('100%')

                    Flex({ wrap: FlexWrap.Wrap }) {
                        ForEach(this.history, (value: string, index: number) => {
                            this.historyTag(value, index)
                        }, (value: string, index: number) => `${value}-${index}`)
                    }.width('100%')
                }.width('100%')
            }

            if (this.recommendedApps.length > 0) {
                Column({ space: 10 }) {
                    Row() {
                        Text('搜索推荐')
                            .fontSize(18)
                            .fontWeight(FontWeight.Bold)
                            .fontColor($r('app.color.v3_text_primary'))
                            .layoutWeight(1)
                        if (this.onRefreshRecommendations) {
                            Button(this.refreshingRecommendations ? '换一批…' : '换一批', { stateEffect: false })
                                .height(34)
                                .fontSize(12)
                                .fontColor($r('app.color.diff_content'))
                                .backgroundColor(Color.Transparent)
                                .enabled(!this.refreshingRecommendations)
                                .onClick((): void => {
                                    this.interaction.activate('refresh-rec');
                                    this.onRefreshRecommendations?.();
                                })
                                .accessibilityText('换一批推荐应用')
                        }
                    }.width('100%')

                    GridRow({
                        columns: { xs: 2, sm: 3, md: 4 },
                        gutter: { x: 10, y: 10 },
                        breakpoints: {
                            value: [RESPONSIVE_BREAKPOINT_MEDIUM, RESPONSIVE_BREAKPOINT_LARGE],
                            reference: BreakpointsReference.WindowSize,
                        },
                    }) {
                        ForEach(this.recommendedApps, (app: MarketApp) => {
                            GridCol({ span: 1 }) {
                                SearchRecommendationCard({
                                    app,
                                    onOpen: (target: MarketApp): void => {
                                        this.interaction.activate(`rec-${target.app_id}`);
                                        this.onSelectApp(target);
                                    },
                                })
                            }
                        }, (app: MarketApp) => `${app.app_id}-${app.updated_at}`)
                    }.width('100%')
                }.width('100%')
            }
        }
        .width('100%')
    }
}
