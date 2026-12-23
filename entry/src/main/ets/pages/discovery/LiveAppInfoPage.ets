import { common, Want } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { HdsNavigationMenuItemOptions, hdsEffect } from '@kit.UIDesignKit';
import { RequestScope } from '../../services/cache/CachedRequest';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';
import { DiscoveryButtonStyle } from '../../ui/theme/DiscoveryTheme';
import { MarketPageFrame } from '../../components/discovery/MarketPageFrame';
import { BrowserStatus } from '../../components/discovery/BrowserControls';
import { PermissionsCard } from '../../components/discovery/PermissionsCard';
import { QuerySuggestionsSection } from '../../components/discovery/QuerySuggestionsSection';
import { AppIcon } from '../../components/apps/AppIcon';
import { pressLightFieldFilter, pressSurfaceShadow, pressVisualEffect } from '../../ui/theme/visualEffects';
import { openDiscoveryApp } from '../../ui/navigation/discoveryNavigation';
import { showToastSafely } from '../../ui/feedback/safeUi';
import { loadSceneRecommendations } from '../../services/discovery/RecommendationService';
import { fetchLiveAppInfo } from '../../services/api/MiaomiaoApi';
import { clearQueryHistory, getQueryHistory, setQueryHistory } from '../../services/storage/storage';
import { formatBytes, formatSdkVersion } from '../../utils/format/format';
import type { MarketApp } from '../../models/types';
import type { HarmonyAppInfoResult, QueryToolTarget } from '../../models/miaomiaoTypes';

@Builder
export function LiveAppInfoPageBuilder() { LiveAppInfoPage() }

@Component
export struct LiveAppInfoPage {
    @Consume('pageStack') private pageStack: NavPathStack;
    target: QueryToolTarget = {};
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @State private input: string = '';
    @State private loading: boolean = false;
    @State private error: string = '';
    @State private stale: boolean = false;
    @State private contentWidth: number = 0;
    @State private appInfo: HarmonyAppInfoResult | undefined = undefined;
    @State private history: string[] = [];
    @State private recommendedApps: MarketApp[] = [];
    @State private refreshingRecommendations: boolean = false;
    private requestScope: RequestScope = new RequestScope();
    private recommendationScope: RequestScope = new RequestScope();
    private token: number = 0;
    private initialized: boolean = false;
    private alive: boolean = false;

    aboutToAppear(): void { this.alive = true; }

    aboutToDisappear(): void {
        this.alive = false;
        this.token++;
        this.requestScope.cancel();
        this.recommendationScope?.cancel();
        this.interaction.dispose();
    }

    private shown(): void {
        if (this.initialized) return;
        this.initialized = true;
        this.loadHistory();
        this.loadRecommendations();
        if (this.target.initialInput) this.input = this.target.initialInput;
        if (this.target.autoRun && this.input.trim()) this.query(false);
    }

    private async loadHistory(): Promise<void> {
        try {
            const items = await getQueryHistory('appinfo');
            if (this.alive) this.history = items;
        } catch (_) { /* 历史读取失败不阻断查询 */ }
    }

    private async loadRecommendations(excludeIds: string[] = []): Promise<void> {
        try {
            const apps = await loadSceneRecommendations('appinfo', this.recommendationScope, excludeIds);
            if (this.alive) {
                this.recommendedApps = apps;
            }
        } catch (_) { /* 推荐加载失败不影响手动查询 */ }
    }

    private async refreshRecommendations(): Promise<void> {
        if (this.refreshingRecommendations) return;
        this.refreshingRecommendations = true;
        this.recommendationScope.cancel();
        this.recommendationScope = new RequestScope();
        const excludeIds = this.recommendedApps.map((app: MarketApp): string => app.app_id);
        try {
            await this.loadRecommendations(excludeIds);
        } finally {
            if (this.alive) this.refreshingRecommendations = false;
        }
    }

    private recordHistory(value: string): void {
        const trimmed = value.trim();
        if (!trimmed) return;
        const next = [trimmed].concat(this.history.filter((item: string): boolean => item !== trimmed)).slice(0, 10);
        this.history = next;
        setQueryHistory('appinfo', next).catch((): void => {});
    }

    private clearHistory(): void {
        this.history = [];
        clearQueryHistory('appinfo').catch((): void => {});
    }

    private selectSuggestion(value: string): void {
        this.input = value;
        this.query(false);
    }

    private selectRecommendedApp(app: MarketApp): void {
        this.input = app.app_id || app.pkg_name;
        this.query(false);
    }

    private async query(force: boolean): Promise<void> {
        const raw = this.input.trim();
        if (!this.alive || !raw) {
            if (!raw) this.error = '请输入应用链接、App ID 或包名';
            return;
        }
        this.recordHistory?.(raw);
        this.requestScope.cancel();
        this.requestScope = new RequestScope();
        const token = ++this.token;
        this.loading = true;
        this.error = '';
        this.stale = false;
        try {
            const res = await fetchLiveAppInfo(raw, force, this.requestScope);
            if (token !== this.token) return;
            if (!res.data.success || !res.data.data) throw new Error('未能查询到实时应用元数据');
            this.appInfo = res.data.data;
            this.stale = res.stale;
        } catch (error) {
            if (token === this.token) this.error = (error as Error).message || '查询失败，请稍后重试';
        } finally {
            if (token === this.token) this.loading = false;
        }
    }

    private async copyText(value: string, label: string): Promise<void> {
        if (!value) return;
        try {
            const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, value);
            await pasteboard.getSystemPasteboard().setData(data);
            showToastSafely(this.getUIContext().getPromptAction(), `已复制${label}`);
        } catch (_) {
            showToastSafely(this.getUIContext().getPromptAction(), '复制失败');
        }
    }

    private async openExternal(uri: string): Promise<void> {
        if (!uri) return;
        try {
            const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
            await context.startAbility({
                action: 'ohos.want.action.viewData',
                entities: ['entity.system.browsable'],
                uri,
            } as Want);
        } catch (_) {
            showToastSafely(this.getUIContext().getPromptAction(), '无法打开该链接');
        }
    }

    @Builder
    private metadataCard(): void {
        if (this.appInfo) {
            Column({ space: 10 }) {
                Row({ space: 12 }) {
                    AppIcon({ iconUrl: this.appInfo.icon_url, proxyViaMiaomiao: true, iconSize: 52 })
                    Column({ space: 3 }) {
                        Text(this.appInfo.name || this.appInfo.app_id)
                            .fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.v3_text_primary'))
                        Text(`${this.appInfo.developer_name || '-'} · ${this.appInfo.pkg_name || '-'}`)
                            .fontSize(12).fontColor($r('app.color.v3_text_secondary'))
                        Text(`版本 ${this.appInfo.version || '-'} (${this.appInfo.version_code ?? '-'})`)
                            .fontSize(12).fontColor($r('app.color.diff_content'))
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                }.width('100%')
                Text(`大小：${formatBytes(this.appInfo.size_bytes ?? undefined)} · 下载：${this.appInfo.down_count_desc || this.appInfo.down_count || '-'} · 价格：${this.appInfo.price || '0'}`)
                    .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
                Text(`最低 SDK：${this.appInfo.min_sdk || '-'} · 目标 SDK：${this.appInfo.target_sdk || '-'} · 编译 SDK：${formatSdkVersion(this.appInfo.compile_sdk_version ?? undefined)}`)
                    .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
                if (this.appInfo.main_device_codes.length > 0) {
                    Text(`主设备代码：${this.appInfo.main_device_codes.join(', ')}`)
                        .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
                }
                if (this.appInfo.compatible_device_codes.length > 0) {
                    Text(`兼容设备代码：${this.appInfo.compatible_device_codes.join(', ')}`)
                        .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
                }
                if (this.appInfo.release_countries.length > 0) {
                    Text(`发行地区：${this.appInfo.release_countries.join(', ')}`)
                        .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
                }
                if (this.appInfo.sha256) {
                    Row({ space: 8 }) {
                        Text(`SHA256：${this.appInfo.sha256}`).fontSize(11).fontColor($r('app.color.v3_text_secondary'))
                            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
                        Button('复制', { stateEffect: false }).height(28).fontSize(11)
                            .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'info-sha'))
                            .onTouch((event: TouchEvent): void => this.interaction.touch('info-sha', event))
                            .onClick((): void => {
                                this.interaction.activate('info-sha');
                                this.copyText(this.appInfo!.sha256, 'SHA256');
                            })
                            .accessibilityText('复制实时元数据 SHA256')
                    }.width('100%')
                }
                Row({ space: 8 }) {
                    Button('查看已收录详情', { stateEffect: false }).height(38).fontSize(13)
                        .fontColor(Color.White).backgroundColor($r('app.color.diff_content'))
                        .shadow(pressSurfaceShadow(this.interaction.pressedKey === 'open-app-detail'))
                        .scale({ x: this.interaction.pressedKey === 'open-app-detail' ? 0.97 : 1,
                            y: this.interaction.pressedKey === 'open-app-detail' ? 0.97 : 1 })
                        .visualEffect(pressVisualEffect(this.interaction.pressedKey === 'open-app-detail',
                            hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
                        .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === 'open-app-detail'))

                        .onTouch((event: TouchEvent): void => this.interaction.touch('open-app-detail', event))
                        .onClick((): void => {
                            this.interaction.activate('open-app-detail');
                            openDiscoveryApp(this.pageStack, {
                                appId: this.appInfo!.app_id,
                                packageName: this.appInfo!.pkg_name,
                            });
                        })
                        .accessibilityText('打开应用看板中的已收录详情页')
                    if (this.appInfo.privacy_url) {
                        Button('隐私政策', { stateEffect: false }).height(38).fontSize(13)
                            .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'info-privacy'))
                            .onTouch((event: TouchEvent): void => this.interaction.touch('info-privacy', event))
                            .onClick((): void => {
                                this.interaction.activate('info-privacy');
                                this.openExternal(this.appInfo!.privacy_url);
                            })
                            .accessibilityText('打开应用隐私政策')
                    }
                }.width('100%')
                if (this.appInfo.new_features) {
                    Text(`新特性：${this.appInfo.new_features}`).fontSize(12).lineHeight(19)
                        .fontColor($r('app.color.v3_text_secondary')).width('100%')
                }
            }
            .width('100%').padding(16).borderRadius(18)
            .backgroundColor($r('app.color.v3_surface'))
            .border({ width: 1, color: $r('app.color.nd_card_border') })
            .shadow({ radius: 8, color: $r('app.color.v3_shadow'), offsetY: 2 })
            .alignItems(HorizontalAlign.Start)
        }
    }

    @Builder
    private resultView(): void {
        if (this.appInfo) {
            if (this.contentWidth >= 840 && this.appInfo.permissions.length > 0) {
                Row({ space: 14 }) {
                    Column() { this.metadataCard() }.layoutWeight(5)
                    Column() { PermissionsCard({ permissions: this.appInfo.permissions }) }.layoutWeight(5)
                }.width('100%').alignItems(VerticalAlign.Top)
            } else if (this.contentWidth >= 840) {
                Column() { this.metadataCard() }.width('100%').constraintSize({ maxWidth: 760 })
            } else {
                this.metadataCard()
                PermissionsCard({ permissions: this.appInfo.permissions })
            }
        }
    }

    @Builder
    private content(): void {
        Column({ space: 12 }) {
            Row({ space: 8 }) {
                TextInput({ text: this.input, placeholder: '输入应用链接、App ID 或包名' })
                    .layoutWeight(1).height(42).fontSize(14).borderRadius(12)
                    .backgroundColor($r('app.color.v3_surface'))
                    .border({ width: 1, color: $r('app.color.nd_card_border') })
                    .cancelButton({ style: CancelButtonStyle.INPUT })
                    .onChange((value: string): void => {
                        this.input = value;
                        this.error = '';
                        if (!value.trim()) this.appInfo = undefined;
                    })
                    .onSubmit((): void => { this.query(false); })
                    .accessibilityText('输入应用链接、App ID 或包名')
                Button(this.loading ? '查询中' : '查询', { stateEffect: false }).height(42).borderRadius(12)
                    .enabled(!this.loading).fontColor(Color.White).backgroundColor($r('app.color.diff_content'))
                    .shadow(pressSurfaceShadow(this.interaction.pressedKey === 'info-query'))
                    .scale({ x: this.interaction.pressedKey === 'info-query' ? 0.97 : 1,
                        y: this.interaction.pressedKey === 'info-query' ? 0.97 : 1 })
                    .visualEffect(pressVisualEffect(this.interaction.pressedKey === 'info-query',
                        hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
                    .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === 'info-query'))

                    .onTouch((event: TouchEvent): void => this.interaction.touch('info-query', event))
                    .onClick((): void => { this.interaction.activate('info-query'); this.query(true); })
                    .accessibilityText('查询实时应用元数据')
            }.width('100%')
            BrowserStatus({ enterSpeed: 2, loading: this.loading, error: this.error, stale: this.stale,
                empty: this.appInfo === undefined && this.history.length === 0 && this.recommendedApps.length === 0,
                emptyText: '输入应用链接、App ID 或包名后点击查询',
                onRetry: (): void => { this.query(true); } })
            if (!this.loading && this.appInfo === undefined &&
                (this.history.length > 0 || this.recommendedApps.length > 0)) {
                QuerySuggestionsSection({
                    history: this.history,
                    recommendedApps: this.recommendedApps,
                    refreshingRecommendations: this.refreshingRecommendations,
                    onSelectHistory: (value: string): void => this.selectSuggestion(value),
                    onClearHistory: (): void => this.clearHistory(),
                    onSelectApp: (app: MarketApp): void => this.selectRecommendedApp(app),
                    onRefreshRecommendations: (): void => { this.refreshRecommendations(); },
                })
            }
            this.resultView()
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .onAreaChange((_old: Area, area: Area): void => { this.contentWidth = Number(area.width); })
    }

    build() {
        MarketPageFrame({
            resetKey: 'live-app-info',
            title: '实时应用元数据',
            subtitle: '直连查询版本、设备与 SHA256',
            busy: this.loading,
            menuProvider: (_busy: boolean): HdsNavigationMenuItemOptions[] => [
                { content: { label: '刷新查询结果', icon: $r('sys.symbol.arrow_clockwise'), isEnabled: !this.loading && this.input.trim().length > 0,
                    action: (): void => { this.interaction.activate('refresh'); this.query(true); } } },
            ],
            content: (): void => { this.content(); },
            onShown: (): void => this.shown(),
        })
    }
}
