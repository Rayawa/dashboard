import { common, Want } from '@kit.AbilityKit';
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
import { showToastSafely } from '../../ui/feedback/safeUi';
import { loadSceneRecommendations } from '../../services/discovery/RecommendationService';
import { fetchAppPrivacy } from '../../services/api/MiaomiaoApi';
import { clearQueryHistory, getQueryHistory, setQueryHistory } from '../../services/storage/storage';
import type { MarketApp } from '../../models/types';
import type {
    PrivacyIntroCategory,
    PrivacyQueryResult,
    PrivacySceneGroup,
    PrivacyTextItem,
    QueryToolTarget,
    SafeAccessItem,
} from '../../models/miaomiaoTypes';

@Builder
export function PrivacyQueryPageBuilder() { PrivacyQueryPage() }

@Component
export struct PrivacyQueryPage {
    target: QueryToolTarget = {};
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @State private input: string = '';
    @State private loading: boolean = false;
    @State private error: string = '';
    @State private stale: boolean = false;
    @State private contentWidth: number = 0;
    @State private privacy: PrivacyQueryResult | undefined = undefined;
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
            const items = await getQueryHistory('privacy');
            if (this.alive) this.history = items;
        } catch (_) { /* 历史读取失败不阻断查询 */ }
    }

    private async loadRecommendations(excludeIds: string[] = []): Promise<void> {
        try {
            const apps = await loadSceneRecommendations('privacy', this.recommendationScope, excludeIds);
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
        setQueryHistory('privacy', next).catch((): void => {});
    }

    private clearHistory(): void {
        this.history = [];
        clearQueryHistory('privacy').catch((): void => {});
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
            if (!raw) this.error = '请输入应用市场链接或 App ID';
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
            const res = await fetchAppPrivacy(raw, force, this.requestScope);
            if (token !== this.token) return;
            if (!res.data.success || !res.data.data) throw new Error('未能查询到该应用隐私信息');
            this.privacy = res.data.data;
            this.stale = res.stale;
        } catch (error) {
            if (token === this.token) this.error = (error as Error).message || '查询失败，请稍后重试';
        } finally {
            if (token === this.token) this.loading = false;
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

    private hasRightColumn(): boolean {
        if (!this.privacy) return false;
        return this.privacy.data_scenes.length > 0 ||
            this.privacy.permissions.length > 0 ||
            this.privacy.intro_categories.length > 0;
    }

    @Builder
    private summaryCard(): void {
        if (this.privacy) {
            Column({ space: 12 }) {
                Row({ space: 12 }) {
                    AppIcon({ iconUrl: this.privacy.icon_url || '', proxyViaMiaomiao: true, iconSize: 52 })
                    Column({ space: 3 }) {
                        Text(this.privacy.app_name || this.privacy.app_id)
                            .fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.v3_text_primary'))
                        Text(this.privacy.pkg_name || this.privacy.app_id)
                            .fontSize(12).fontColor($r('app.color.v3_text_secondary'))
                        if (this.privacy.summary_title) {
                            Text(this.privacy.summary_title).fontSize(12).fontColor($r('app.color.diff_content'))
                        }
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                }.width('100%')
                if (this.privacy.summary_subtitle) {
                    Text(this.privacy.summary_subtitle).fontSize(13).lineHeight(20)
                        .fontColor($r('app.color.v3_text_secondary')).width('100%')
                }
                if (this.privacy.privacy_policy_url) {
                    Button('打开隐私政策', { stateEffect: false }).height(38).fontSize(13)
                        .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'privacy-policy'))
                        .onTouch((event: TouchEvent): void => this.interaction.touch('privacy-policy', event))
                        .onClick((): void => {
                            this.interaction.activate('privacy-policy');
                            if (this.privacy?.privacy_policy_url) this.openExternal(this.privacy.privacy_policy_url);
                        })
                        .accessibilityText('在浏览器中打开隐私政策')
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
    private dataScenesCard(): void {
        if (this.privacy && this.privacy.data_scenes.length > 0) {
            Column({ space: 8 }) {
                Text('数据收集场景').fontSize(16).fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.v3_text_primary')).width('100%')
                ForEach(this.privacy.data_scenes, (scene: PrivacySceneGroup) => {
                    Column({ space: 4 }) {
                        Text(scene.scene_name).fontSize(13).fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.diff_content'))
                        ForEach(scene.items, (item: PrivacyTextItem, i: number) => {
                            Text(`· ${item.title}${item.sub_title ? '：' + item.sub_title : ''}`)
                                .fontSize(12).lineHeight(18).fontColor($r('app.color.v3_text_secondary'))
                        }, (item: PrivacyTextItem, i: number) => `${item.title}-${i}`)
                    }
                    .width('100%').padding(10).borderRadius(10).backgroundColor($r('app.color.v3_surface_alt'))
                    .alignItems(HorizontalAlign.Start)
                }, (scene: PrivacySceneGroup) => scene.scene_name)
            }
            .width('100%').padding(16).borderRadius(18)
            .backgroundColor($r('app.color.v3_surface'))
            .border({ width: 1, color: $r('app.color.nd_card_border') })
            .shadow({ radius: 8, color: $r('app.color.v3_shadow'), offsetY: 2 })
        }
    }

    @Builder
    private safeAccessCard(): void {
        if (this.privacy && this.privacy.safe_access && this.privacy.safe_access.items.length > 0) {
            Column({ space: 8 }) {
                Text(this.privacy.safe_access.title || '安全访问机制')
                    .fontSize(16).fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.v3_text_primary')).width('100%')
                ForEach(this.privacy.safe_access.items, (item: SafeAccessItem) => {
                    Column({ space: 3 }) {
                        Text(item.name || item.short_name).fontSize(13).fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.v3_text_primary'))
                        if (item.description) {
                            Text(item.description).fontSize(12).lineHeight(18)
                                .fontColor($r('app.color.v3_text_secondary'))
                        }
                    }
                    .width('100%').padding(10).borderRadius(10).backgroundColor($r('app.color.v3_surface_alt'))
                    .alignItems(HorizontalAlign.Start)
                }, (item: SafeAccessItem) => item.name || item.short_name)
            }
            .width('100%').padding(16).borderRadius(18)
            .backgroundColor($r('app.color.v3_surface'))
            .border({ width: 1, color: $r('app.color.nd_card_border') })
            .shadow({ radius: 8, color: $r('app.color.v3_shadow'), offsetY: 2 })
        }
    }

    @Builder
    private introCategoriesCard(): void {
        if (this.privacy && this.privacy.intro_categories.length > 0) {
            Column({ space: 8 }) {
                Text('隐私简介分类').fontSize(16).fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.v3_text_primary')).width('100%')
                ForEach(this.privacy.intro_categories, (category: PrivacyIntroCategory) => {
                    Column({ space: 4 }) {
                        Text(category.name).fontSize(13).fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.diff_content'))
                        ForEach(category.items, (item: PrivacyTextItem, i: number) => {
                            Text(`· ${item.title}${item.sub_title ? '：' + item.sub_title : ''}`)
                                .fontSize(12).lineHeight(18).fontColor($r('app.color.v3_text_secondary'))
                        }, (item: PrivacyTextItem, i: number) => `${item.title}-${i}`)
                    }
                    .width('100%').padding(10).borderRadius(10).backgroundColor($r('app.color.v3_surface_alt'))
                    .alignItems(HorizontalAlign.Start)
                }, (category: PrivacyIntroCategory) => category.name)
            }
            .width('100%').padding(16).borderRadius(18)
            .backgroundColor($r('app.color.v3_surface'))
            .border({ width: 1, color: $r('app.color.nd_card_border') })
            .shadow({ radius: 8, color: $r('app.color.v3_shadow'), offsetY: 2 })
        }
    }

    @Builder
    private resultView(): void {
        if (this.privacy) {
            if (this.contentWidth >= 840 && this.hasRightColumn()) {
                Row({ space: 14 }) {
                    Column({ space: 12 }) {
                        this.summaryCard()
                        this.safeAccessCard()
                        if (this.privacy.data_scenes.length > 0 || this.privacy.permissions.length > 0) {
                            this.introCategoriesCard()
                        }
                    }.layoutWeight(5)
                    Column({ space: 12 }) {
                        this.dataScenesCard()
                        PermissionsCard({ permissions: this.privacy.permissions })
                        if (this.privacy.data_scenes.length === 0 && this.privacy.permissions.length === 0) {
                            this.introCategoriesCard()
                        }
                    }.layoutWeight(5)
                }.width('100%').alignItems(VerticalAlign.Top)
            } else if (this.contentWidth >= 840) {
                Column({ space: 12 }) {
                    this.summaryCard()
                    this.safeAccessCard()
                }.width('100%').constraintSize({ maxWidth: 760 })
            } else {
                this.summaryCard()
                this.dataScenesCard()
                this.safeAccessCard()
                this.introCategoriesCard()
                PermissionsCard({ permissions: this.privacy.permissions })
            }
        }
    }

    @Builder
    private content(): void {
        Column({ space: 12 }) {
            Row({ space: 8 }) {
                TextInput({ text: this.input, placeholder: '输入应用链接或 App ID' })
                    .layoutWeight(1).height(42).fontSize(14).borderRadius(12)
                    .backgroundColor($r('app.color.v3_surface'))
                    .border({ width: 1, color: $r('app.color.nd_card_border') })
                    .cancelButton({ style: CancelButtonStyle.INPUT })
                    .onChange((value: string): void => {
                        this.input = value;
                        this.error = '';
                        if (!value.trim()) this.privacy = undefined;
                    })
                    .onSubmit((): void => { this.query(false); })
                    .accessibilityText('输入应用链接或 App ID')
                Button(this.loading ? '查询中' : '查询', { stateEffect: false }).height(42).borderRadius(12)
                    .enabled(!this.loading).fontColor(Color.White).backgroundColor($r('app.color.diff_content'))
                    .shadow(pressSurfaceShadow(this.interaction.pressedKey === 'privacy-query'))
                    .scale({ x: this.interaction.pressedKey === 'privacy-query' ? 0.97 : 1,
                        y: this.interaction.pressedKey === 'privacy-query' ? 0.97 : 1 })
                    .visualEffect(pressVisualEffect(this.interaction.pressedKey === 'privacy-query',
                        hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
                    .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === 'privacy-query'))

                    .onTouch((event: TouchEvent): void => this.interaction.touch('privacy-query', event))
                    .onClick((): void => { this.interaction.activate('privacy-query'); this.query(true); })
                    .accessibilityText('查询应用隐私信息')
            }.width('100%')
            BrowserStatus({ enterSpeed: 2, loading: this.loading, error: this.error, stale: this.stale,
                empty: this.privacy === undefined && this.history.length === 0 && this.recommendedApps.length === 0,
                emptyText: '输入应用链接或 App ID 后点击查询',
                onRetry: (): void => { this.query(true); } })
            if (!this.loading && this.privacy === undefined &&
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
            resetKey: 'privacy-query',
            title: '应用隐私查询',
            subtitle: '隐私简介、数据收集与权限',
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
