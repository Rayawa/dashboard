import type { HomeStat } from '../../models/homeTypes';
import { RollingNumber } from '../../components/home/RollingNumber';
import { HomeStatCard } from '../../components/home/HomeStatCard';
import { RecentAppCard } from '../../components/home/RecentAppCard';
import { RequestScope } from '../../services/cache/CachedRequest';
import { validCacheTimestamp } from '../../services/cache/CachePolicy';
import { getCacheGeneration } from '../../services/cache/CacheService';
import { IdleTask } from '../../utils/runtime/FrameScheduler';
import { openMarketRanking, openMarketTopic } from '../../ui/navigation/discoveryNavigation';
import { curves, PromptAction } from '@kit.ArkUI';
import { hdsEffect } from '@kit.UIDesignKit';
import {
    CACHE_TTL_HOME_MS,
    CACHE_TTL_LIST_MS,
    CONTENT_MAX_WIDTH,
    CONTINUATION_ROUTE_MAIN,
    MAIN_TAB_HOME,
    RESPONSIVE_BREAKPOINT_LARGE,
    RESPONSIVE_BREAKPOINT_MEDIUM,
} from '../../config/constants';
import { flushContinuationScroll, setContinuationScrollDistance, getContinuationState, setContinuationView, setDetailTarget } from '../../state/appState';
import { fetchAppsPage, fetchMarketInfo } from '../../services/api/MarketApi';
import { subscribeSyncStatus } from '../../services/api/SyncStatusStream';
import { formatDateTime } from '../../utils/format/format';
import { showToastSafely } from '../../ui/feedback/safeUi';
import {
    cancelStaggerEnterAnimation,
    contentEnterTransition,
    startStaggerEnterAnimation,
} from '../../ui/animation/motion';
import { pressLightFieldFilter, pressVisualEffect } from '../../ui/theme/visualEffects';
import { scrollByAxis } from '../../ui/interaction/scroll';
import { vibration } from '../../utils/device/vibration';
import { getDeviceName } from '../../services/storage/storage';
import type {
    AppRouteTarget,
    BaseAPIResponse,
    MarketApp,
    MarketInfo,
    PageInfo,
    SyncStatusInfo,
} from '../../models/types';
import { SyncStatusCard } from '../../components/home/SyncStatusCard';

@Component
export struct HomePage {
    @Prop @Watch('onRefreshRequested') refreshVersion: number = 0;
    private onRefreshRequested(): void { if (this.refreshVersion > 0) this.load(true); }
    @Consume('pageStack') private pageStack: NavPathStack;
    @Prop @Watch('onScrollToTopVersionChanged') scrollToTopVersion: number = 0;
    @Prop @Watch('onActiveChanged') active: boolean = false;
    onOpenAppDetail?: (target: AppRouteTarget) => void;
    private prompt: PromptAction = this.getUIContext().getPromptAction();
    private scroller: Scroller = new Scroller();
    @StorageLink('username') private username: string = '';
    @StorageLink('vibrationLevel') private vibrationLevel: number = 1;
    @State private market: MarketInfo | undefined = undefined;
    @State private liveSyncStatus: SyncStatusInfo | undefined = undefined;
    @State private liveSyncUpdated: string = '';
    @State private syncStreamLive: boolean = false;
    @State private loading: boolean = false;
    @State private errorMessage: string = '';
    @State private stale: boolean = false;
    @State private cachedAt: number = 0;
    @State private lastUpdated: string = '';
    @State private loaded: boolean = false;
    @State private recentApps: MarketApp[] = [];
    @State private contentWidth: number = 0;
    @State private animStep: number = 0;
    @State private displayCardPressed: string = '';
    private requestScope: RequestScope = new RequestScope();
    private syncStatusScope?: RequestScope;
    private alive: boolean = false;
    private loadToken: number = 0;
    private auxiliaryTask?: IdleTask;
    private auxiliaryStarted: boolean = false;
    private marketCacheGeneration: number = -1;
    private recentAppsCacheGeneration: number = -1;
    private recentAppsCachedAt: number = 0;
    private lastScrollOffset: number = 0;
    private restoredScroll: boolean = false;
    private reloadAfterCurrent: boolean = false;
    private enterAnimationPlayed: boolean = false;
    private enterAnimationTimers: number[] = [];
    private restoreScrollTimer: number = -1;

    aboutToAppear(): void {
        this.alive = true;
        if (this.requestScope.cancelled) this.requestScope = new RequestScope();
        if (this.active) this.startSyncStatus();
    }

    private startSyncStatus(): void {
        if (!this.alive || !this.active || this.syncStatusScope) return;
        const scope = new RequestScope();
        this.syncStatusScope = scope;
        subscribeSyncStatus(scope, (status): void => {
            if (!this.alive || !this.active || scope.cancelled) return;
            this.liveSyncStatus = status;
            this.liveSyncUpdated = new Date().toISOString();
            this.syncStreamLive = true;
        }, (): void => {
            if (!scope.cancelled) this.syncStreamLive = false;
        });
    }

    private stopSyncStatus(): void {
        this.syncStatusScope?.cancel();
        this.syncStatusScope = undefined;
        this.liveSyncStatus = undefined;
        this.liveSyncUpdated = '';
        this.syncStreamLive = false;
    }

    private onActiveChanged(): void {
        if (this.active) setContinuationView(MAIN_TAB_HOME, this.lastScrollOffset);
        if (!this.active) {
            this.stopSyncStatus();
            this.auxiliaryTask?.cancel(); this.requestScope.cancel(); this.loadToken++;
            this.loading = false; this.reloadAfterCurrent = false; this.auxiliaryStarted = false; return;
        }
        if (this.requestScope.cancelled) this.requestScope = new RequestScope();
        this.startSyncStatus();
        if (this.alive && (!this.loaded || this.marketCacheGeneration !== getCacheGeneration() ||
            !validCacheTimestamp(this.cachedAt, Date.now(), CACHE_TTL_HOME_MS))) {
            this.load(false);
            return;
        }
        if (this.loaded) {
            this.startPageAnimationOnce();
            if (!this.auxiliaryStarted && !this.recentAppsFresh()) {
                const token = this.loadToken;
                this.auxiliaryTask = new IdleTask(this.getUIContext(), (): void => {
                    if (!this.alive || !this.active || token !== this.loadToken) return;
                    this.auxiliaryStarted = true;
                    this.loadRecentApps(false, token);
                });
            }
        }
    }

    private recentAppsFresh(): boolean {
        return this.recentAppsCacheGeneration === getCacheGeneration() &&
            validCacheTimestamp(this.recentAppsCachedAt, Date.now(), CACHE_TTL_LIST_MS);
    }

    private startPageAnimationOnce(): void {
        if (this.enterAnimationPlayed) return;
        this.enterAnimationPlayed = true;
        this.animStep = 0;
        this.enterAnimationTimers = startStaggerEnterAnimation(this.getUIContext(), 3, (step: number): void => {
            this.animStep = step;
        });
    }

    aboutToDisappear(): void {
        this.stopSyncStatus();
        this.requestScope.cancel();
        this.alive = false; this.loadToken++; this.auxiliaryTask?.cancel();
        flushContinuationScroll();
        cancelStaggerEnterAnimation(this.enterAnimationTimers);
        this.enterAnimationTimers = [];
        if (this.restoreScrollTimer >= 0) {
            clearTimeout(this.restoreScrollTimer);
            this.restoreScrollTimer = -1;
        }
    }

    private onScrollToTopVersionChanged(): void {
        if (this.scrollToTopVersion <= 0) {
            return;
        }
        try {
            this.scroller.scrollTo({ xOffset: 0, yOffset: 0, animation: { duration: 300 } });
        } catch (error) {
            console.warn('[Dashboard][pages/main/HomePage][WARN]', `返回顶部失败: ${JSON.stringify(error)}`);
        }
    }

    private greeting(): string {
        const hour = new Date().getHours();
        if (hour >= 6 && hour < 12) {
            return '上午好';
        }
        if (hour >= 12 && hour < 18) {
            return '下午好';
        }
        return '晚上好';
    }

    private async load(force: boolean): Promise<void> {
        if (!this.alive || !this.active) return;
        if (this.loading) { this.reloadAfterCurrent = this.reloadAfterCurrent || force; return; }
        const token = ++this.loadToken;
        const cacheGeneration = getCacheGeneration();
        const syncUpdatedAt = this.liveSyncUpdated;
        this.loading = true; this.errorMessage = '';
        try {
            const result = await fetchMarketInfo(force, this.requestScope);
            if (!this.alive || token !== this.loadToken) return;
            if (!result.data.success || !result.data.data) throw new Error('市场概览数据不可用');
            this.market = result.data.data; this.stale = result.stale;
            if (!result.fromCache && syncUpdatedAt === this.liveSyncUpdated) {
                this.liveSyncStatus = undefined;
                this.liveSyncUpdated = '';
            }
            this.cachedAt = result.cachedAt; this.lastUpdated = result.data.timestamp; this.loaded = true;
            this.marketCacheGeneration = cacheGeneration;
            this.startPageAnimationOnce();
        } catch (error) {
            if (!this.alive || token !== this.loadToken) return;
            this.errorMessage = `加载失败：${(error as Error).message}`;
        } finally {
            if (this.alive && token === this.loadToken) {
                this.loading = false;
                this.auxiliaryTask?.cancel();
                if (force || !this.recentAppsFresh()) {
                    this.auxiliaryTask = new IdleTask(this.getUIContext(), (): void => {
                        if (!this.alive || !this.active || token !== this.loadToken) return;
                        this.auxiliaryStarted = true;
                        this.loadRecentApps(force, token);
                    });
                }
                if (this.reloadAfterCurrent) { this.reloadAfterCurrent = false; this.load(true); }
            }
        }
    }

    private async loadRecentApps(force: boolean, token: number): Promise<void> {
        const cacheGeneration = getCacheGeneration();
        try {
            const result = await fetchAppsPage({
                page: 1,
                pageSize: 12,
                sort: 'listed_at',
                desc: true,
                force,
            }, this.requestScope);
            if (!this.alive || token !== this.loadToken) return;
            const response = result.data as BaseAPIResponse<PageInfo<MarketApp>>;
            if (response.success && response.data) {
                this.recentApps = response.data.data ?? [];
                this.recentAppsCachedAt = result.cachedAt;
                this.recentAppsCacheGeneration = cacheGeneration;
            }
        } catch (error) {
            console.warn('[Dashboard][pages/main/HomePage][WARN]',
                `新收录应用加载失败: ${(error as Error).message}`);
        }
    }

    private openDetail(app: MarketApp): void {
        const target: AppRouteTarget = {
            appId: app.app_id,
            packageName: app.pkg_name,
            previewApp: app,
        };
        try {
            setDetailTarget(target);
            this.onOpenAppDetail?.(target);
        } catch (error) {
            console.error('[Dashboard][pages/main/HomePage][ERROR]', `打开应用详情失败: ${JSON.stringify(error)}`);
            showToastSafely(this.prompt, '暂时无法打开应用详情', 1800, 'HomePage');
        }
    }

    private stats(): HomeStat[] {
        if (!this.market) {
            return [];
        }
        return [
            { label: '开发者', value: this.market.developer_count, color: $r('app.color.v3_accent_purple') },
            { label: '专题', value: this.market.substance_count, color: $r('app.color.v3_accent_orange') },
        ];
    }

    @Builder
    private totalRelationCard(): void {
        if (this.market) {
            Column({ space: 14 }) {
                Column({ space: 4 }) {
                    Text('应用总数').fontSize(16).fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.v3_text_primary'))
                    RollingNumber({
                        value: this.market.app_count.apps + this.market.app_count.atomic_services,
                        fontSize: 34,
                        color: $r('app.color.diff_content'),
                        accessibilityLabel: '应用总数',
                    })
                }.width('100%').alignItems(HorizontalAlign.Start)
                Row({ space: 12 }) {
                    Column({ space: 4 }) {
                        Text('应用').fontSize(12).fontColor($r('app.color.v3_text_secondary'))
                        RollingNumber({
                            value: this.market.app_count.apps,
                            fontSize: 20,
                            color: $r('app.color.diff_content'),
                            accessibilityLabel: '应用',
                        })
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                    Column({ space: 4 }) {
                        Text('元服务').fontSize(12).fontColor($r('app.color.v3_text_secondary'))
                        RollingNumber({
                            value: this.market.app_count.atomic_services,
                            fontSize: 20,
                            color: $r('app.color.v3_accent_cyan'),
                            accessibilityLabel: '元服务',
                        })
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                }.width('100%')
            }
            .width('100%').padding(18).borderRadius(18).backgroundColor($r('app.color.v3_surface'))
            .border({ width: 1, color: $r('app.color.nd_card_border') })
            .scale({ x: this.displayCardPressed === 'total' ? 0.985 : 1,
                y: this.displayCardPressed === 'total' ? 0.985 : 1 })
            .animation({ duration: 130, curve: curves.springMotion(0.35, 0.9) })
            .visualEffect(pressVisualEffect(
                this.displayCardPressed === 'total', hdsEffect.PointLightIlluminatedType.BORDER))
            .compositingFilter(pressLightFieldFilter(this.displayCardPressed === 'total'))
            .onTouch((event: TouchEvent): void => {
                if (event.type === TouchType.Down) this.displayCardPressed = 'total';
                else if (event.type === TouchType.Up || event.type === TouchType.Cancel) this.displayCardPressed = '';
            })
            .accessibilityGroup(true)
            .accessibilityText(`应用总数${this.market.app_count.apps + this.market.app_count.atomic_services}，其中应用${this.market.app_count.apps}，元服务${this.market.app_count.atomic_services}`)
            .opacity(this.animStep >= 1 ? 1 : 0)
            .translate({ y: this.animStep >= 1 ? 0 : 20 })
        }
    }

    @Builder
    private statsGrid(): void {
        GridRow({
            columns: { xs: 4, sm: 8, md: 12 }, gutter: { x: 10, y: 10 },
            breakpoints: {
                value: [RESPONSIVE_BREAKPOINT_MEDIUM, RESPONSIVE_BREAKPOINT_LARGE],
                reference: BreakpointsReference.WindowSize,
            },
        }) {
            ForEach(this.stats(), (stat: HomeStat) => {
                GridCol({ span: { xs: 2, sm: 4, md: 6 } }) { HomeStatCard({ stat, onOpen: (): void => {
                    if (stat.label === '开发者') openMarketRanking(this.pageStack, { kind: 'developers' });
                    else openMarketTopic(this.pageStack);
                } }) }
                    .transition(contentEnterTransition(10))
            }, (stat: HomeStat) => stat.label)
        }
        .width('100%')
        .opacity(this.animStep >= 1 ? 1 : 0)
        .translate({ y: this.animStep >= 1 ? 0 : 20 })
        .accessibilityText('开发者和专题数据概览')
    }

    @Builder
    private dataAndStatus(): void {
        Column({ space: 14 }) {
            this.totalRelationCard()
            this.statsGrid()
            if (this.market) {
                SyncStatusCard({
                    active: this.active,
                    status: this.liveSyncStatus ?? this.market.sync_status,
                    lastUpdated: this.liveSyncUpdated || this.lastUpdated,
                    live: this.syncStreamLive && this.liveSyncStatus !== undefined,
                    backendVersion: this.market.crate_version,
                    compact: this.contentWidth >= 840,
                })
                .opacity(this.animStep >= 2 ? 1 : 0)
                .translate({ y: this.animStep >= 2 ? 0 : 20 })
            }
        }.width('100%')
    }

    @Builder
    private recentSection(showTitle: boolean = true): void {
        if (this.recentApps.length > 0) {
            Column({ space: 10 }) {
                if (showTitle) {
                    Text('最近收录').width('100%').fontSize(18).fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.v3_text_primary')).accessibilityText('最近收录应用')
                }
                GridRow({
                    columns: this.contentWidth >= 1100 ? 2 : 1,
                    gutter: { x: 10, y: 10 },
                }) {
                    ForEach(this.recentApps, (app: MarketApp) => {
                        GridCol({ span: 1 }) {
                            RecentAppCard({
                                app,
                                onOpen: (target: MarketApp) => this.openDetail(target),
                            })
                            .transition(contentEnterTransition(10))
                        }
                    }, (app: MarketApp) => `${app.app_id}-${app.updated_at}`)
                }.width('100%')
            }
            .width('100%')
            .opacity(this.animStep >= (this.contentWidth >= 840 ? 1 : 3) ? 1 : 0)
            .translate({ y: this.animStep >= (this.contentWidth >= 840 ? 1 : 3) ? 0 : 20 })
            .accessibilityGroup(false).accessibilityLevel('no')
            .accessibilityText('最近收录的应用')
        }
    }

    @Builder
    private greetingHeader(): void {
        Column({ space: 5 }) {
            Text(`${this.greeting()}，${this.username || getDeviceName()}`)
                .fontSize(26)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.v3_text_primary'))
                .accessibilityText(`${this.greeting()}，${this.username || getDeviceName()}`)
            Text('欢迎来到Dashboard应用看板')
                .fontSize(14)
                .fontColor($r('app.color.v3_text_secondary'))
                .accessibilityText('欢迎来到Dashboard应用看板')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 4, right: 4 })
        .accessibilityGroup(true)
    }

    @Builder
    private statusNotices(): void {
        if (this.stale) {
            Row({ space: 8 }) {
                Image($r('app.media.attention'))
                    .width(18)
                    .height(18)
                    .objectFit(ImageFit.Contain)
                    .accessibilityText('离线缓存图标')
                Text(`当前显示离线缓存 · ${formatDateTime(new Date(this.cachedAt).toISOString())}`)
                    .fontSize(13)
                    .fontColor($r('app.color.v3_text_primary'))
                    .layoutWeight(1)
                    .accessibilityText('当前显示离线缓存数据')
            }
            .width('100%')
            .padding(12)
            .borderRadius(12)
            .backgroundColor($r('app.color.v3_warning_bg'))
            .accessibilityGroup(true)
            .accessibilityText('离线缓存提示')
            .transition(contentEnterTransition(8))
        }

        if (this.loading && !this.market) {
            Row({ space: 10 }) {
                LoadingProgress()
                    .width(26)
                    .height(26)
                    .color($r('app.color.diff_content'))
                    .accessibilityText('首页数据加载中')
                Text('正在获取最新市场状态…')
                    .fontColor($r('app.color.v3_text_secondary'))
                    .accessibilityText('正在获取最新市场状态')
            }
            .padding(30)
            .accessibilityGroup(true)
        }

        if (this.errorMessage !== '') {
            Column({ space: 10 }) {
                Text(this.errorMessage)
                    .fontColor($r('app.color.v3_accent_red'))
                    .accessibilityText(this.errorMessage)
                Button('重试')
                    .backgroundColor($r('app.color.diff_content'))
                    .onClick(() => {
                        if (this.vibrationLevel > 0) vibration.dotVibration();
                        this.load(true);
                    })
                    .accessibilityText('重试加载首页')
            }
            .padding(18)
            .width('100%')
            .borderRadius(14)
            .backgroundColor($r('app.color.v3_surface'))
            .accessibilityGroup(false).accessibilityLevel('no')
            .accessibilityText(this.errorMessage)
            .transition(contentEnterTransition(8))
        }
    }

    private restoreScrollPosition(): void {
        if (this.restoredScroll) return;
        this.restoredScroll = true;
        const continuation = getContinuationState();
        if (continuation.mainTab !== MAIN_TAB_HOME || continuation.routeName !== CONTINUATION_ROUTE_MAIN ||
            continuation.scrollDistance <= 0) return;
        this.lastScrollOffset = continuation.scrollDistance;
        this.restoreScrollTimer = setTimeout((): void => {
            this.restoreScrollTimer = -1;
            try {
                this.scroller.scrollTo({
                    xOffset: 0,
                    yOffset: continuation.scrollDistance,
                    animation: { duration: 0 },
                });
            } catch (error) {
                console.warn('[Dashboard][pages/main/HomePage][WARN]',
                    `恢复滚动位置失败: ${JSON.stringify(error)}`);
            }
        }, 80);
    }

    private handleAppear(): void {
        if (this.active && this.loaded) this.startPageAnimationOnce();
        if (this.active && !this.loaded) this.load(false);
        this.restoreScrollPosition();
    }

    private saveScrollPosition(): void {
        if (!this.active) return;
        try {
            this.lastScrollOffset = this.scroller.currentOffset().yOffset;
            setContinuationScrollDistance(this.lastScrollOffset);
        } catch (error) {
            console.warn('[Dashboard][pages/main/HomePage][WARN]',
                `保存滚动位置失败: ${JSON.stringify(error)}`);
        }
    }

    build() {
        Stack() {
            if (this.contentWidth >= 840) {
                Column() {
                    Row({ space: 16 }) {
                        Scroll() {
                            Column({ space: 14 }) {
                                this.greetingHeader()
                                this.statusNotices()
                                this.dataAndStatus()
                            }
                            .width('100%')
                            .constraintSize({ minHeight: '100%' })
                            .justifyContent(FlexAlign.Center)
                            .padding({ top: 100, bottom: 96, left: 14, right: 14 })
                        }
                        .layoutWeight(4)
                        .height('100%')
                        .scrollBar(BarState.Off)
                        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
                        .accessibilityGroup(false).accessibilityLevel('no')
                        .accessibilityText('固定显示的市场数据和状态')

                        Divider()
                            .vertical(true)
                            .height('100%')
                            .color($r('app.color.border'))
                            .accessibilityText('市场概览与最近收录分隔线')

                        Scroll(this.scroller) {
                            Column({ space: 14 }) {
                                Blank().height(110).width('100%')
                                this.recentSection()
                                Blank().height(96).width('100%')
                            }
                            .width('100%')
                            .padding({ left: 14, right: 14 })
                        }
                        .layoutWeight(6)
                        .height('100%')
                        .scrollBar(BarState.Off)
                        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
                        .onDidScroll((): void => this.saveScrollPosition())
                        .onScrollStop((): void => flushContinuationScroll())
                        .accessibilityText('可上下滚动的最近收录应用')
                    }
                    .width('100%')
                    .height('100%')
                    .constraintSize({ maxWidth: CONTENT_MAX_WIDTH })
                    .padding({ left: 14, right: 14 })
                    .alignItems(VerticalAlign.Top)
                }
                .width('100%')
                .height('100%')
                .alignItems(HorizontalAlign.Center)
                .backgroundColor($r('app.color.background'))
            } else {
                Scroll(this.scroller) {
                    Column({ space: 14 }) {
                        Blank().height(100).width('100%')
                        this.greetingHeader()
                        this.statusNotices()
                        this.dataAndStatus()
                        this.recentSection()
                        Blank().height(96).width('100%')
                    }
                    .width('100%')
                    .constraintSize({ maxWidth: CONTENT_MAX_WIDTH })
                    .padding({ left: 14, right: 14 })
                }
                .width('100%')
                .height('100%')
                .scrollBar(BarState.Off)
                .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
                .onDidScroll((): void => this.saveScrollPosition())
                .onScrollStop((): void => flushContinuationScroll())
                .backgroundColor($r('app.color.background'))
                .accessibilityText('可滚动的首页')
            }
        }
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.background'))
        .onAxisEvent((event: AxisEvent): void => scrollByAxis(this.scroller, event))
        .onAreaChange((_oldValue: Area, newValue: Area): void => {
            this.contentWidth = Number(newValue.width);
        })
        .onAppear(() => this.handleAppear())
        .accessibilityText('首页')
    }
}
