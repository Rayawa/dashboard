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
import { ScreenshotCarousel } from '../../components/detail/ScreenshotCarousel';
import { pressLightFieldFilter, pressSurfaceShadow, pressVisualEffect } from '../../ui/theme/visualEffects';
import { showToastSafely } from '../../ui/feedback/safeUi';
import { loadSceneRecommendations } from '../../services/discovery/RecommendationService';
import { fetchWearableApp } from '../../services/api/MiaomiaoApi';
import { clearQueryHistory, getQueryHistory, setQueryHistory } from '../../services/storage/storage';
import { formatBytes, formatSdkVersion } from '../../utils/format/format';
import type { MarketApp, ScreenshotInfo } from '../../models/types';
import type { QueryToolTarget, WearableAppResult } from '../../models/miaomiaoTypes';

@Builder
export function WearableQueryPageBuilder() { WearableQueryPage() }

@Component
export struct WearableQueryPage {
    target: QueryToolTarget = {};
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @State private input: string = '';
    @State private loading: boolean = false;
    @State private error: string = '';
    @State private stale: boolean = false;
    @State private contentWidth: number = 0;
    @State private wearable: WearableAppResult | undefined = undefined;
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
            const items = await getQueryHistory('wearable');
            if (this.alive) this.history = items;
        } catch (_) { /* 历史读取失败不阻断查询 */ }
    }

    private async loadRecommendations(excludeIds: string[] = []): Promise<void> {
        try {
            const apps = await loadSceneRecommendations('wearable', this.recommendationScope, excludeIds);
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
        setQueryHistory('wearable', next).catch((): void => {});
    }

    private clearHistory(): void {
        this.history = [];
        clearQueryHistory('wearable').catch((): void => {});
    }

    private selectSuggestion(value: string): void {
        this.input = value;
        this.query(false);
    }

    private selectRecommendedApp(app: MarketApp): void {
        this.input = app.app_id;
        this.query(false);
    }

    private async query(force: boolean): Promise<void> {
        const raw = this.input.trim();
        if (!this.alive || !raw) {
            if (!raw) this.error = '请输入穿戴应用链接或 App ID';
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
            const res = await fetchWearableApp(raw, force, this.requestScope);
            if (token !== this.token) return;
            if (!res.data.success || !res.data.data) throw new Error('未能查询到该穿戴应用信息');
            this.wearable = res.data.data;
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

    private wearableScreenshots(): ScreenshotInfo[] {
        return (this.wearable?.screenshots ?? []).map((url: string): ScreenshotInfo => ({
            url,
            resolution: '',
            rotated: 0,
        }));
    }

    @Builder
    private metadataCard(): void {
        if (this.wearable) {
            Column({ space: 10 }) {
                Row({ space: 12 }) {
                    AppIcon({ iconUrl: this.wearable.icon_url, proxyViaMiaomiao: true, iconSize: 52 })
                    Column({ space: 3 }) {
                        Text(this.wearable.name || this.wearable.app_id)
                            .fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.v3_text_primary'))
                        Text(this.wearable.developer || this.wearable.package_name || '-')
                            .fontSize(12).fontColor($r('app.color.v3_text_secondary'))
                        Text(`版本 ${this.wearable.version || '-'} (${this.wearable.version_code || '-'})`)
                            .fontSize(12).fontColor($r('app.color.diff_content'))
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                }.width('100%')
                Text(`大小：${this.wearable.size_desc || formatBytes(this.wearable.size_bytes ?? undefined)} · 下载：${this.wearable.down_count_desc || '-'} · 评分：${this.wearable.score || '-'}`)
                    .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
                Text(`最低 HMOS API：${formatSdkVersion(this.wearable.min_hmos_api_version ?? undefined)} · 编译 SDK：${formatSdkVersion(this.wearable.compile_sdk_api_level ?? undefined)}`)
                    .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
                if (this.wearable.sha256) {
                    Row({ space: 8 }) {
                        Text(`SHA256：${this.wearable.sha256}`).fontSize(11).fontColor($r('app.color.v3_text_secondary'))
                            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
                        Button('复制', { stateEffect: false }).height(28).fontSize(11)
                            .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'wear-sha'))
                            .onTouch((event: TouchEvent): void => this.interaction.touch('wear-sha', event))
                            .onClick((): void => {
                                this.interaction.activate('wear-sha');
                                this.copyText(this.wearable!.sha256, 'SHA256');
                            })
                            .accessibilityText('复制穿戴应用 SHA256')
                    }.width('100%')
                }
                if (this.wearable.app_intro) {
                    Text(this.wearable.app_intro).fontSize(13).lineHeight(20)
                        .fontColor($r('app.color.v3_text_primary')).width('100%')
                }
                if (this.wearable.update_notes) {
                    Text(`更新说明：${this.wearable.update_notes}`).fontSize(12).lineHeight(19)
                        .fontColor($r('app.color.v3_text_secondary')).width('100%')
                }
                if (this.wearable.privacy_url) {
                    Button('打开隐私政策', { stateEffect: false }).height(36).fontSize(13)
                        .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'wear-privacy'))
                        .onTouch((event: TouchEvent): void => this.interaction.touch('wear-privacy', event))
                        .onClick((): void => {
                            this.interaction.activate('wear-privacy');
                            this.openExternal(this.wearable!.privacy_url);
                        })
                        .accessibilityText('打开穿戴应用隐私政策')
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
        if (this.wearable) {
            if (this.contentWidth >= 840 && (this.wearable.screenshots.length > 0 || this.wearable.permissions.length > 0)) {
                Row({ space: 14 }) {
                    Column() { this.metadataCard() }.layoutWeight(5)
                    Column({ space: 12 }) {
                        if (this.wearable.screenshots.length > 0) {
                            ScreenshotCarousel({ active: true, screenshots: this.wearableScreenshots(), compact: true })
                        }
                        PermissionsCard({ permissions: this.wearable.permissions })
                    }.layoutWeight(5)
                }.width('100%').alignItems(VerticalAlign.Top)
            } else if (this.contentWidth >= 840) {
                Column() { this.metadataCard() }.width('100%').constraintSize({ maxWidth: 760 })
            } else {
                this.metadataCard()
                if (this.wearable.screenshots.length > 0) {
                    ScreenshotCarousel({ active: true, screenshots: this.wearableScreenshots(), compact: true })
                }
                PermissionsCard({ permissions: this.wearable.permissions })
            }
        }
    }

    @Builder
    private content(): void {
        Column({ space: 12 }) {
            Row({ space: 8 }) {
                TextInput({ text: this.input, placeholder: '输入穿戴应用链接或 App ID' })
                    .layoutWeight(1).height(42).fontSize(14).borderRadius(12)
                    .backgroundColor($r('app.color.v3_surface'))
                    .border({ width: 1, color: $r('app.color.nd_card_border') })
                    .cancelButton({ style: CancelButtonStyle.INPUT })
                    .onChange((value: string): void => {
                        this.input = value;
                        this.error = '';
                        if (!value.trim()) this.wearable = undefined;
                    })
                    .onSubmit((): void => { this.query(false); })
                    .accessibilityText('输入穿戴应用链接或 App ID')
                Button(this.loading ? '查询中' : '查询', { stateEffect: false }).height(42).borderRadius(12)
                    .enabled(!this.loading).fontColor(Color.White).backgroundColor($r('app.color.diff_content'))
                    .shadow(pressSurfaceShadow(this.interaction.pressedKey === 'wear-query'))
                    .scale({ x: this.interaction.pressedKey === 'wear-query' ? 0.97 : 1,
                        y: this.interaction.pressedKey === 'wear-query' ? 0.97 : 1 })
                    .visualEffect(pressVisualEffect(this.interaction.pressedKey === 'wear-query',
                        hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
                    .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === 'wear-query'))

                    .onTouch((event: TouchEvent): void => this.interaction.touch('wear-query', event))
                    .onClick((): void => { this.interaction.activate('wear-query'); this.query(true); })
                    .accessibilityText('查询穿戴应用信息')
            }.width('100%')
            BrowserStatus({ enterSpeed: 2, loading: this.loading, error: this.error, stale: this.stale,
                empty: this.wearable === undefined && this.history.length === 0 && this.recommendedApps.length === 0,
                emptyText: '输入穿戴应用链接或 App ID 后点击查询',
                onRetry: (): void => { this.query(true); } })
            if (!this.loading && this.wearable === undefined &&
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
            resetKey: 'wearable-query',
            title: '穿戴应用查询',
            subtitle: '手表版本、SDK 与截图',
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
