import { hdsEffect } from '@kit.UIDesignKit';
import {
    CONTENT_MAX_WIDTH,
    CONTINUATION_ROUTE_MAIN,
    DEFAULT_SHOW_DISCOVERY_QUERY_TOOLS,
    MAIN_TAB_DISCOVERY,
    RESPONSIVE_BREAKPOINT_LARGE,
    RESPONSIVE_BREAKPOINT_MEDIUM,
} from '../../config/constants';
import { DiscoveryEnter } from '../../components/discovery/DiscoveryEnter';
import { DiscoveryShortcuts } from '../../components/discovery/DiscoveryShortcuts';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';
import { pressLightFieldFilter, pressSurfaceShadow, pressVisualEffect } from '../../ui/theme/visualEffects';
import {
    openInviteRecords,
    openLiveAppInfo,
    openMarketRanking,
    openPrivacyQuery,
    openWearableQuery,
} from '../../ui/navigation/discoveryNavigation';
import {
    flushContinuationScroll,
    getContinuationState,
    setContinuationScrollDistance,
    setContinuationView,
} from '../../state/appState';
import { scrollByAxis } from '../../ui/interaction/scroll';

interface DiscoverySectionItem {
    key: string;
    title: string;
    subtitle: string;
    icon: Resource;
    accentColor: Resource;
}

interface DiscoveryToolItem {
    key: string;
    title: string;
    subtitle: string;
    icon: Resource;
}

@Component
export struct DiscoveryPage {
    @Consume('pageStack') private pageStack: NavPathStack;
    @Prop @Watch('onActiveChanged') active: boolean = false;
    @Prop @Watch('scrollToTop') scrollToTopVersion: number = 0;
    @StorageLink('showDiscoveryQueryTools') private showDiscoveryQueryTools: boolean = DEFAULT_SHOW_DISCOVERY_QUERY_TOOLS;
    private scroller: Scroller = new Scroller();
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @State private isWideLayout: boolean = false;
    private alive: boolean = false;
    private lastScrollOffset: number = 0;
    private restoredScroll: boolean = false;
    private restoreScrollTimer: number = -1;
    private readonly sections: DiscoverySectionItem[] = [
        {
            key: 'reputation',
            title: '口碑',
            subtitle: '评分净变化排行',
            icon: $r('sys.symbol.hand_thumbsup'),
            accentColor: $r('app.color.v3_accent_orange'),
        },
        {
            key: 'daily',
            title: '每日',
            subtitle: '每日累计下载记录',
            icon: $r('sys.symbol.calendar'),
            accentColor: $r('app.color.diff_content'),
        },
        {
            key: 'invite',
            title: '邀请测试',
            subtitle: '邀测收录与短链解析',
            icon: $r('sys.symbol.paperplane'),
            accentColor: $r('app.color.v3_accent_green'),
        },
        {
            key: 'developers',
            title: '开发者',
            subtitle: '开发者应用数量榜',
            icon: $r('sys.symbol.person_2'),
            accentColor: $r('app.color.v3_accent_purple'),
        },
    ];
    private readonly tools: DiscoveryToolItem[] = [
        {
            key: 'privacy',
            title: '应用隐私查询',
            subtitle: '隐私简介、数据收集与权限',
            icon: $r('app.media.privacy'),
        },
        {
            key: 'wearable',
            title: '穿戴应用查询',
            subtitle: '手表版本、SDK 与截图',
            icon: $r('app.media.watch'),
        },
        {
            key: 'appinfo',
            title: '实时应用元数据',
            subtitle: '实时版本、兼容设备与 SHA256',
            icon: $r('app.media.app_data'),
        },
    ];

    aboutToAppear(): void {
        this.alive = true;
        if (this.active) setContinuationView(MAIN_TAB_DISCOVERY, this.lastScrollOffset);
    }

    aboutToDisappear(): void {
        this.alive = false;
        this.interaction.dispose();
        flushContinuationScroll();
        if (this.restoreScrollTimer >= 0) {
            clearTimeout(this.restoreScrollTimer);
            this.restoreScrollTimer = -1;
        }
    }

    private onActiveChanged(): void {
        if (this.active) {
            setContinuationView(MAIN_TAB_DISCOVERY, this.lastScrollOffset);
        } else {
            this.interaction.dispose();
        }
    }

    private scrollToTop(): void {
        if (!this.active) return;
        try {
            this.scroller.scrollTo({ xOffset: 0, yOffset: 0, animation: { duration: 300 } });
        } catch (error) {
            console.warn('[Dashboard][pages/main/DiscoveryPage][WARN]', `返回顶部失败: ${JSON.stringify(error)}`);
        }
    }

    private openSection(key: string): void {
        if (key === 'reputation') {
            openMarketRanking(this.pageStack, { kind: 'reputation', days: 1 });
        } else if (key === 'daily') {
            openMarketRanking(this.pageStack, { kind: 'daily' });
        } else if (key === 'invite') {
            openInviteRecords(this.pageStack);
        } else if (key === 'developers') {
            openMarketRanking(this.pageStack, { kind: 'developers' });
        }
    }

    private openTool(key: string): void {
        if (key === 'privacy') {
            openPrivacyQuery(this.pageStack);
        } else if (key === 'wearable') {
            openWearableQuery(this.pageStack);
        } else if (key === 'appinfo') {
            openLiveAppInfo(this.pageStack);
        }
    }

    private restoreScrollPosition(): void {
        if (this.restoredScroll) return;
        this.restoredScroll = true;
        const continuation = getContinuationState();
        if (continuation.mainTab !== MAIN_TAB_DISCOVERY || continuation.routeName !== CONTINUATION_ROUTE_MAIN ||
            continuation.scrollDistance <= 0) return;
        this.lastScrollOffset = continuation.scrollDistance;
        this.restoreScrollTimer = setTimeout((): void => {
            this.restoreScrollTimer = -1;
            if (!this.alive) return;
            try {
                this.scroller.scrollTo({
                    xOffset: 0,
                    yOffset: continuation.scrollDistance,
                    animation: { duration: 0 },
                });
            } catch (error) {
                console.warn('[Dashboard][pages/main/DiscoveryPage][WARN]',
                    `恢复滚动位置失败: ${JSON.stringify(error)}`);
            }
        }, 80);
    }

    private saveScrollPosition(): void {
        if (!this.active) return;
        try {
            this.lastScrollOffset = this.scroller.currentOffset().yOffset;
            setContinuationScrollDistance(this.lastScrollOffset);
        } catch (error) {
            console.warn('[Dashboard][pages/main/DiscoveryPage][WARN]',
                `保存滚动位置失败: ${JSON.stringify(error)}`);
        }
    }

    @Builder
    private cardHeader(title: string, caption: string): void {
        Row({ space: 8 }) {
            Text(title)
                .fontSize(17)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.v3_text_primary'))
                .layoutWeight(1)
            Text(caption)
                .fontSize(12)
                .fontColor($r('app.color.v3_text_secondary'))
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    private symbolBadge(icon: Resource, accentColor: Resource): void {
        Stack() {
            SymbolGlyph(icon)
                .fontSize(20)
                .fontColor([accentColor])
                .accessibilityLevel('no')
        }
        .width(36)
        .height(36)
        .borderRadius(10)
        .backgroundColor($r('app.color.v3_surface'))
        .alignContent(Alignment.Center)
    }

    @Builder
    private mediaBadge(icon: Resource): void {
        Stack() {
            Image(icon)
                .width(22)
                .height(22)
                .objectFit(ImageFit.Contain)
                .accessibilityLevel('no')
        }
        .width(36)
        .height(36)
        .borderRadius(10)
        .backgroundColor($r('app.color.v3_surface'))
        .alignContent(Alignment.Center)
    }

    @Builder
    private sectionTile(item: DiscoverySectionItem): void {
        Column({ space: 10 }) {
            Row({ space: 8 }) {
                this.symbolBadge(item.icon, item.accentColor)
                Blank()
                SymbolGlyph($r('sys.symbol.chevron_right'))
                    .fontSize(16)
                    .fontColor([$r('app.color.v3_text_secondary')])
                    .accessibilityLevel('no')
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Column({ space: 2 }) {
                Text(item.title)
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.v3_text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(item.subtitle)
                    .fontSize(12)
                    .fontColor($r('app.color.v3_text_secondary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding(12)
        .borderRadius(12)
        .backgroundColor($r('app.color.v3_surface_alt'))
        .shadow(pressSurfaceShadow(this.interaction.pressedKey === `section-${item.key}`))
        .scale({
            x: this.interaction.pressedKey === `section-${item.key}` ? 0.97 : 1,
            y: this.interaction.pressedKey === `section-${item.key}` ? 0.97 : 1,
        })
        .visualEffect(pressVisualEffect(
            this.interaction.pressedKey === `section-${item.key}`,
            hdsEffect.PointLightIlluminatedType.BORDER_CONTENT,
            5,
            84,
        ))
        .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === `section-${item.key}`))

        .onTouch((event: TouchEvent): void => this.interaction.touch(`section-${item.key}`, event))
        .onClick((): void => {
            this.interaction.activate(`section-${item.key}`);
            this.openSection(item.key);
        })
        .accessibilityGroup(true)
        .accessibilityText(`${item.title}，${item.subtitle}，点击进入`)
    }

    @Builder
    private toolTileWide(item: DiscoveryToolItem): void {
        Column({ space: 10 }) {
            Row({ space: 8 }) {
                this.mediaBadge(item.icon)
                Blank()
                SymbolGlyph($r('sys.symbol.chevron_right'))
                    .fontSize(16)
                    .fontColor([$r('app.color.v3_text_secondary')])
                    .accessibilityLevel('no')
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Column({ space: 2 }) {
                Text(item.title)
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.v3_text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(item.subtitle)
                    .fontSize(12)
                    .fontColor($r('app.color.v3_text_secondary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding(12)
        .borderRadius(12)
        .backgroundColor($r('app.color.v3_surface_alt'))
        .shadow(pressSurfaceShadow(this.interaction.pressedKey === `tool-${item.key}`))
        .scale({
            x: this.interaction.pressedKey === `tool-${item.key}` ? 0.97 : 1,
            y: this.interaction.pressedKey === `tool-${item.key}` ? 0.97 : 1,
        })
        .visualEffect(pressVisualEffect(
            this.interaction.pressedKey === `tool-${item.key}`,
            hdsEffect.PointLightIlluminatedType.BORDER_CONTENT,
            5,
            84,
        ))
        .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === `tool-${item.key}`))

        .onTouch((event: TouchEvent): void => this.interaction.touch(`tool-${item.key}`, event))
        .onClick((): void => {
            this.interaction.activate(`tool-${item.key}`);
            this.openTool(item.key);
        })
        .accessibilityGroup(true)
        .accessibilityText(`${item.title}，${item.subtitle}，点击进入`)
    }

    @Builder
    private toolTileNarrow(item: DiscoveryToolItem): void {
        Row({ space: 12 }) {
            this.mediaBadge(item.icon)
            Column({ space: 2 }) {
                Text(item.title)
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.v3_text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(item.subtitle)
                    .fontSize(12)
                    .fontColor($r('app.color.v3_text_secondary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            SymbolGlyph($r('sys.symbol.chevron_right'))
                .fontSize(16)
                .fontColor([$r('app.color.v3_text_secondary')])
                .accessibilityLevel('no')
        }
        .width('100%')
        .padding(12)
        .borderRadius(12)
        .backgroundColor($r('app.color.v3_surface_alt'))
        .shadow(pressSurfaceShadow(this.interaction.pressedKey === `tool-${item.key}`))
        .scale({
            x: this.interaction.pressedKey === `tool-${item.key}` ? 0.97 : 1,
            y: this.interaction.pressedKey === `tool-${item.key}` ? 0.97 : 1,
        })
        .visualEffect(pressVisualEffect(
            this.interaction.pressedKey === `tool-${item.key}`,
            hdsEffect.PointLightIlluminatedType.BORDER_CONTENT,
            5,
            84,
        ))
        .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === `tool-${item.key}`))

        .onTouch((event: TouchEvent): void => this.interaction.touch(`tool-${item.key}`, event))
        .onClick((): void => {
            this.interaction.activate(`tool-${item.key}`);
            this.openTool(item.key);
        })
        .accessibilityGroup(true)
        .accessibilityText(`${item.title}，${item.subtitle}，点击进入`)
    }

    @Builder
    private sectionsCardBody(): void {
        Column({ space: 12 }) {
            this.cardHeader('精选版块', '榜单与邀测')
            GridRow({
                columns: { xs: 4, sm: 8, md: 12 },
                gutter: { x: 10, y: 10 },
                breakpoints: {
                    value: [RESPONSIVE_BREAKPOINT_MEDIUM, RESPONSIVE_BREAKPOINT_LARGE],
                    reference: BreakpointsReference.WindowSize,
                },
            }) {
                ForEach(this.sections, (item: DiscoverySectionItem) => {
                    GridCol({ span: { xs: 2, sm: 4, md: 3 } }) {
                        this.sectionTile(item)
                    }
                }, (item: DiscoverySectionItem) => item.key)
            }
            .width('100%')
            .accessibilityText('精选版块：口碑、每日、邀请测试和开发者')
        }
        .width('100%')
        .padding(16)
        .borderRadius(18)
        .backgroundColor($r('app.color.v3_surface'))
        .border({ width: 1, color: $r('app.color.nd_card_border') })
        .shadow({ radius: 8, color: $r('app.color.v3_shadow'), offsetY: 2 })
    }

    @Builder
    private toolboxCardBody(): void {
        Column({ space: 12 }) {
            this.cardHeader('应用查询工具', '实时公开查询')
            if (this.isWideLayout) {
                GridRow({
                    columns: { xs: 4, sm: 8, md: 12 },
                    gutter: { x: 10, y: 10 },
                    breakpoints: {
                        value: [RESPONSIVE_BREAKPOINT_MEDIUM, RESPONSIVE_BREAKPOINT_LARGE],
                        reference: BreakpointsReference.WindowSize,
                    },
                }) {
                    ForEach(this.tools, (item: DiscoveryToolItem) => {
                        GridCol({ span: { xs: 4, sm: 8, md: 4 } }) {
                            this.toolTileWide(item)
                        }
                    }, (item: DiscoveryToolItem) => item.key)
                }
                .width('100%')
            } else {
                Column({ space: 10 }) {
                    ForEach(this.tools, (item: DiscoveryToolItem) => {
                        this.toolTileNarrow(item)
                    }, (item: DiscoveryToolItem) => item.key)
                }
                .width('100%')
            }
        }
        .width('100%')
        .padding(16)
        .borderRadius(18)
        .backgroundColor($r('app.color.v3_surface'))
        .border({ width: 1, color: $r('app.color.nd_card_border') })
        .shadow({ radius: 8, color: $r('app.color.v3_shadow'), offsetY: 2 })
        .accessibilityText('应用查询工具：应用隐私查询、穿戴应用查询、实时应用元数据')
    }

    build() {
        Scroll(this.scroller) {
            Column({ space: 14 }) {
                Blank().height(100)
                DiscoveryShortcuts()
                DiscoveryEnter({ order: 1, content: (): void => { this.sectionsCardBody(); } })
                if (this.showDiscoveryQueryTools) {
                    DiscoveryEnter({ order: 2, content: (): void => { this.toolboxCardBody(); } })
                }
                Blank().height(112)
            }
            .width('100%')
            .constraintSize({ maxWidth: CONTENT_MAX_WIDTH })
            .padding({ left: 14, right: 14 })
            .onAppear((): void => this.restoreScrollPosition())
        }
        .width('100%')
        .height('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        .backgroundColor($r('app.color.background'))
        .onDidScroll((): void => this.saveScrollPosition())
        .onScrollStop((): void => flushContinuationScroll())
        .onAxisEvent((event: AxisEvent): void => scrollByAxis(this.scroller, event))
        .onAreaChange((_oldValue: Area, newValue: Area): void => {
            this.isWideLayout = Number(newValue.width) >= 840;
        })
        .accessibilityText(this.showDiscoveryQueryTools ? '发现页，包含发现应用、精选版块和应用查询工具' : '发现页，包含发现应用和精选版块')
    }
}
