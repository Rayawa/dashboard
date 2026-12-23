import { DiscoveryGrid } from '../../components/discovery/DiscoveryGrid';
import { RequestScope } from '../../services/cache/CachedRequest';
import { HdsNavigationMenuItemOptions } from '@kit.UIDesignKit';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';
import { DiscoveryButtonStyle, DiscoverySelectStyle, DiscoveryToggleStyle } from '../../ui/theme/DiscoveryTheme';
import { AdvancedSearchPanel } from '../../components/apps/AdvancedSearchPanel';
import { DOWNLOAD_GROWTH_SEARCH_FIELDS, validateDownloadGrowthConditions } from '../../domain/search/SearchExpression';
import { pressLightFieldFilter, pressSurfaceShadow, pressVisualEffect } from '../../ui/theme/visualEffects';
import { hdsEffect } from '@kit.UIDesignKit';
import { reputationSubtitle, reputationValue } from '../../domain/rankings/ReputationPresentation';
import { latestDailyMaxRecords } from '../../domain/rankings/DailyRanking';
import { openDiscoveryApp, openAppCollection } from '../../ui/navigation/discoveryNavigation';
import { LengthMetrics } from '@kit.ArkUI';
import { MarketPageFrame } from '../../components/discovery/MarketPageFrame';
import { AppSummaryRow } from '../../components/discovery/AppSummaryRow';
import { BrowserPagination, BrowserStatus } from '../../components/discovery/BrowserControls';
import {
    fetchReputation,
    fetchAppsPage,
    fetchDownloadGrowth,
    fetchDailyMaxDownloads,
    fetchDeveloperRanking,
    fetchCategoryGrowth,
    fetchRatingRanking,
} from '../../services/api/MarketApi';
import { DISCOVERY_PAGE_SIZE } from '../../config/constants';
import { formatCount, formatDateTime, formatScore } from '../../utils/format/format';
import type {
    ReputationItem,
    ReputationCategory,
    ReputationPayload,
    RankingTarget,
    RankingKind,
    MarketApp,
    DownloadGrowthApp,
    DailyMaxDownloadApp,
    DeveloperRankingEntry,
    RatingRankingApp,
    SearchExpression,
    CategoryGrowth,
    AppCollectionTarget
} from '../../models/types';

interface RankedReputationApp {
    item: ReputationItem;
    rank: number;
}

@Builder
export function MarketRankingsPageBuilder() { RankingPage() }

@Component
export struct RankingPage {
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @Consume('pageStack') private pageStack: NavPathStack;
    target: RankingTarget = {};
    @State private index: number = 0;
    @State private period: number = 1;
    @State private page: number = 1;
    @State private total: number = 0;
    @State private loading: boolean = false;
    @State private error: string = '';
    @State private stale: boolean = false;
    @State private excludeHuawei: boolean = false;
    @State private excludeAtomic: boolean = false;
    @State private apps: MarketApp[] = [];
    @State private growth: DownloadGrowthApp[] = [];
    @State private daily: DailyMaxDownloadApp[] = [];
    @State private developers: DeveloperRankingEntry[] = [];
    @State private ratings: RatingRankingApp[] = [];
    @State private categories: CategoryGrowth[] = [];
    @State private growthFilterExpanded: boolean = false;
    @State private growthFilterInitialized: boolean = false;
    @State private growthExpression: SearchExpression | undefined = undefined;
    @State private growthFilterFailed: boolean = false;
    @State private reputation: RankedReputationApp[] = [];
    @State private searchOpen: boolean = false;
    @State private searchText: string = '';
    @State private reputationInfo: ReputationPayload | undefined = undefined;
    @State private reputationCategories: ReputationCategory[] = [];
    @State private categoryIndex: number = 0;
    @State private sampleIndex: number = 0;
    @State private sortIndex: number = 0;
    private readonly sampleOptions: SelectOption[] = [{ value: '至少 10 个净样本' }, { value: '至少 50 个净样本' }, { value: '至少 100 个净样本' }];
    private readonly samples: number[] = [10, 50, 100];
    private readonly sortOptions: SelectOption[] = [{ value: '按样本加权得分' }, { value: '按评分指标' }];
    private token: number = 0;
    private requestScope: RequestScope = new RequestScope();
    @State private initialized: boolean = false;
    @State private showFilters: boolean = false;
    private readonly kinds: RankingKind[] = ['downloads', 'growth', 'ratings', 'developers', 'daily', 'category', 'segment', 'early', 'reputation'];
    private readonly options: SelectOption[] = [
        { value: '累计下载榜' }, { value: '下载增长榜' }, { value: '累计评分榜' }, { value: '开发者应用数量榜' },
        { value: '每日累计下载最高记录' }, { value: '分类增长榜' }, { value: '细分赛道增长榜' },
        { value: '早期应用赛道增长' }, { value: '口碑榜（评分净变化）' },
    ];
    private readonly periodOptions: SelectOption[] = [{ value: '近 1 天' }, { value: '近 7 天' }, { value: '近 30 天' }];
    private readonly days: number[] = [1, 7, 30];
    private alive: boolean = false;
    aboutToAppear(): void {
        this.alive = true;
        this.index = Math.max(0, this.kinds.indexOf(this.target.kind || 'downloads'));
        if (this.target.days !== undefined) this.period = Math.max(0, this.days.indexOf(this.target.days));
    }
    aboutToDisappear(): void {
        this.alive = false;
        this.token++;
        this.requestScope.cancel();
        this.interaction.dispose();
    }
    private kind(): RankingKind { return this.kinds[this.index]; }
    private shown(): void {
        if (!this.initialized) {
            this.initialized = true;
            this.load(false);
        }
    }
    private reset(): void { this.page = 1; this.total = 0; this.load(false); }
    private async load(force: boolean): Promise<void> {
        if (!this.alive) return;
        this.requestScope.cancel();
        this.requestScope = new RequestScope();
        const token = ++this.token;
        this.loading = true;
        this.error = '';
        this.stale = false;
        this.reputation = []; this.reputationInfo = undefined;
        this.apps = []; this.growth = []; this.daily = []; this.developers = []; this.ratings = []; this.categories = [];
        try {
            const kind = this.kind();
            if (kind === 'reputation') {
                const category = this.reputationCategories[this.categoryIndex - 1];
                const result = await fetchReputation({ days: this.days[this.period],
                    minSamples: this.samples[this.sampleIndex], sort: this.sortIndex === 1 ? 'raw' : 'weighted',
                    kindName: category?.kind_name, tagName: category?.tag_name ?? undefined, force }, this.requestScope);
                if (token !== this.token) return;
                if (!result.data.success || !result.data.data) throw new Error('口碑榜暂不可用');
                const payload = result.data.data;
                this.reputation = payload.items.map((item: ReputationItem, index: number): RankedReputationApp =>
                    ({ item, rank: index + 1 }));
                this.reputationInfo = payload;
                this.total = payload.items.length; this.stale = result.stale;
                // 保留选中的分类；窗口改变时 controls 会显式重置分类。
                if (this.categoryIndex === 0) this.reputationCategories = payload.categories;
            } else if (kind === 'downloads') {
                const result = await fetchAppsPage({ page: this.page, pageSize: DISCOVERY_PAGE_SIZE,
                    sort: 'download_count', desc: true, excludeHuawei: this.excludeHuawei,
                    excludeAtomic: this.excludeAtomic, force }, this.requestScope);
                if (token !== this.token) return;
                if (!result.data.success || !result.data.data) throw new Error('下载榜暂不可用');
                this.apps = result.data.data.data; this.total = result.data.data.total_count; this.stale = result.stale;
            } else if (kind === 'growth') {
                this.growthFilterFailed = false;
                const result = await fetchDownloadGrowth({ days: this.days[this.period], page: this.page,
                    limit: DISCOVERY_PAGE_SIZE, excludeHuawei: this.excludeHuawei, excludeAtomic: this.excludeAtomic, force },
                    this.growthExpression, this.requestScope);
                if (token !== this.token) return;
                if (!result.data.success) {
                    if (this.growthExpression) this.growthFilterFailed = true;
                    throw new Error('增长榜暂不可用');
                }
                this.growth = result.data.data || []; this.total = result.data.total || 0; this.stale = result.stale;
            } else if (kind === 'ratings') {
                const result = await fetchRatingRanking(DISCOVERY_PAGE_SIZE, this.page, force, this.requestScope);
                if (token !== this.token) return;
                if (!result.data.success) throw new Error('累计评分榜暂不可用');
                this.ratings = result.data.data || []; this.total = result.data.total || 0; this.stale = result.stale;
            } else if (kind === 'developers') {
                const result = await fetchDeveloperRanking(DISCOVERY_PAGE_SIZE, this.page, force, this.requestScope);
                if (token !== this.token) return;
                if (!result.data.success) throw new Error('开发者榜暂不可用');
                this.developers = result.data.data || []; this.total = result.data.total || 0; this.stale = result.stale;
            } else if (kind === 'daily') {
                const result = await fetchDailyMaxDownloads(force, this.requestScope);
                if (token !== this.token) return;
                if (!result.data.success) throw new Error('每日记录暂不可用');
                const records = latestDailyMaxRecords(result.data.data || []);
                this.total = records.length;
                this.daily = records.slice((this.page - 1) * DISCOVERY_PAGE_SIZE, this.page * DISCOVERY_PAGE_SIZE);
                this.stale = result.stale;
            } else {
                const result = await fetchCategoryGrowth({ kind, days: this.days[this.period],
                    page: this.page, limit: DISCOVERY_PAGE_SIZE, force }, this.requestScope);
                if (token !== this.token) return;
                if (!result.data.success) throw new Error('赛道增长数据暂不可用');
                this.categories = result.data.data || []; this.total = result.data.total || 0; this.stale = result.stale;
            }
        } catch (error) {
            if (token === this.token) {
                if (this.kind() === 'growth' && this.growthExpression) this.growthFilterFailed = true;
                this.error = (error as Error).message;
            }
        } finally { if (token === this.token) this.loading = false; }
    }
    private empty(): boolean {
        return this.apps.length + this.growth.length + this.ratings.length + this.daily.length +
            this.developers.length + this.categories.length + this.filteredReputation().length === 0;
    }
    private applyGrowthFilter(expression: SearchExpression): void {
        this.growthExpression = expression;
        this.growthFilterFailed = false;
        this.growthFilterExpanded = false;
        this.reset();
    }
    private clearGrowthFilter(): void {
        this.growthExpression = undefined;
        this.growthFilterFailed = false;
        this.reset();
    }
    private filteredReputation(): RankedReputationApp[] {
        const keyword = this.searchText.trim().toLowerCase();
        if (!keyword) return this.reputation;
        return this.reputation.filter((entry: RankedReputationApp) => {
            const app = entry.item;
            return app.name?.toLowerCase().includes(keyword) || app.pkg_name?.toLowerCase().includes(keyword);
        });
    }
    private titleMenus(): HdsNavigationMenuItemOptions[] {
        const menus: HdsNavigationMenuItemOptions[] = [
            { content: { label: '筛选排行榜', icon: $r('sys.symbol.funnel'),
                action: (): void => { this.interaction.activate('filter'); this.showFilters = true; } } },
            { content: { label: '刷新排行榜', icon: $r('sys.symbol.arrow_clockwise'), isEnabled: !this.loading,
                action: (): void => { this.interaction.activate('refresh'); this.load(true); } } },
        ];
        if (this.kind() === 'reputation') {
            menus.unshift({ content: { label: '搜索口碑榜', icon: $r('sys.media.ohos_ic_public_search_filled'),
                action: (): void => {
                    this.interaction.activate('search');
                    this.searchOpen = !this.searchOpen;
                    if (!this.searchOpen) this.searchText = '';
                } } });
        }
        return menus;
    }
    private openApp(appId: string, packageName: string): void {
        openDiscoveryApp(this.pageStack, { appId, packageName });
    }
    private openCategory(item: CategoryGrowth): void {
        const target: AppCollectionTarget = {
            title: item.segment_name || item.kind_name, category: item.kind_name,
            segment: item.segment_name, early: this.kind() === 'early',
        };
        openAppCollection(this.pageStack, target);
    }
    private categoryOptions(): SelectOption[] {
        const options: SelectOption[] = [{ value: '全部分类' }];
        for (const category of this.reputationCategories) {
            options.push({ value: category.tag_name ? `${category.kind_name} / ${category.tag_name}` : `${category.kind_name}（全部）` });
        }
        return options;
    }
    private changePeriod(index: number): void {
        this.period = index;
        this.categoryIndex = 0;
        this.reputationCategories = [];
        this.reset();
    }
    @Builder
    private controls(): void {
        Column({ space: 12 }) {
            Select(this.options).attributeModifier(new DiscoverySelectStyle(this.interaction.pressedKey === 'discovery-0'))
                    .onTouch((event: TouchEvent): void => this.interaction.touch('discovery-0', event)).selected(this.index).value(this.options[this.index].value)
                .onSelect((index: number): void => { this.interaction.activate('discovery-0'); this.index = index; this.reset(); })
                .accessibilityText(`选择排行榜，当前${this.options[this.index].value}`)
            if (this.kind() === 'growth' || this.kind() === 'category' || this.kind() === 'segment' || this.kind() === 'early' || this.kind() === 'reputation') {
                Select(this.periodOptions).attributeModifier(new DiscoverySelectStyle(this.interaction.pressedKey === 'discovery-1'))
                    .onTouch((event: TouchEvent): void => this.interaction.touch('discovery-1', event)).selected(this.period).value(this.periodOptions[this.period].value)
                    .onSelect((index: number): void => { this.interaction.activate('discovery-1'); this.changePeriod(index); })
                    .accessibilityText(`统计窗口，当前${this.periodOptions[this.period].value}`)
            }
            if (this.kind() === 'reputation') {
                Select(this.sampleOptions).attributeModifier(new DiscoverySelectStyle(this.interaction.pressedKey === 'discovery-2'))
                    .onTouch((event: TouchEvent): void => this.interaction.touch('discovery-2', event))
                    .selected(this.sampleIndex).value(this.sampleOptions[this.sampleIndex].value)
                    .onSelect((index: number): void => { this.interaction.activate('discovery-2'); this.sampleIndex = index; this.reset(); })
                    .accessibilityText(`口碑榜净样本门槛，当前${this.sampleOptions[this.sampleIndex].value}`)
                Select(this.sortOptions).attributeModifier(new DiscoverySelectStyle(this.interaction.pressedKey === 'discovery-3'))
                    .onTouch((event: TouchEvent): void => this.interaction.touch('discovery-3', event))
                    .selected(this.sortIndex).value(this.sortOptions[this.sortIndex].value)
                    .onSelect((index: number): void => { this.interaction.activate('discovery-3'); this.sortIndex = index; this.reset(); })
                    .accessibilityText(`口碑榜排序方式，当前${this.sortOptions[this.sortIndex].value}`)
                Select(this.categoryOptions()).attributeModifier(new DiscoverySelectStyle(this.interaction.pressedKey === 'discovery-4'))
                    .onTouch((event: TouchEvent): void => this.interaction.touch('discovery-4', event))
                    .selected(this.categoryIndex).value(this.categoryOptions()[this.categoryIndex].value)
                    .onSelect((index: number): void => { this.interaction.activate('discovery-4'); this.categoryIndex = index; this.reset(); })
                    .accessibilityText(`口碑榜分类，当前${this.categoryOptions()[this.categoryIndex].value}`)
                Text('报告日固定为北京时间昨天，最多展示前 100 名，当日无数据时为空榜。1 天逐档截零；7／30 天保留带符号净变化，评分指标可能超出 1～5，不代表累计星级均分。')
                    .fontSize(13).fontColor($r('app.color.v3_text_secondary'))
                if (this.reputationInfo) {
                    Text(`报告日（北京时间）：${this.reputationInfo.report_date || '暂无'}\n数据生成时间（UTC）：${this.reputationInfo.generated_at}`)
                        .fontSize(12).fontColor($r('app.color.v3_text_secondary'))
                    if (this.reputationInfo.data_stale) {
                        Text('服务端暂不可用，当前为服务端旧数据，生成时间如上。')
                            .fontSize(13).fontColor($r('app.color.v3_accent_orange'))
                    }
                }
            }
            if (this.kind() === 'downloads' || this.kind() === 'growth') {
                Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(12), cross: LengthMetrics.vp(8) } }) {
                    Row({ space: 6 }) {
                        Text('排除华为').fontSize(13).fontColor($r('app.color.v3_text_primary'))
                        Toggle({ type: ToggleType.Switch, isOn: this.excludeHuawei }).selectedColor($r('app.color.diff_content'))
                            .attributeModifier(new DiscoveryToggleStyle(this.interaction.pressedKey === 'excludeHuawei'))
                            .onTouch((event: TouchEvent): void => this.interaction.touch('excludeHuawei', event))
                            .onChange((value: boolean): void => { this.interaction.activate('excludeHuawei'); this.excludeHuawei = value; this.reset(); })
                            .accessibilityText('排除华为应用')
                    }
                    Row({ space: 6 }) {
                        Text('排除元服务').fontSize(13).fontColor($r('app.color.v3_text_primary'))
                        Toggle({ type: ToggleType.Switch, isOn: this.excludeAtomic }).selectedColor($r('app.color.diff_content'))
                            .attributeModifier(new DiscoveryToggleStyle(this.interaction.pressedKey === 'excludeAtomic'))
                            .onTouch((event: TouchEvent): void => this.interaction.touch('excludeAtomic', event))
                            .onChange((value: boolean): void => { this.interaction.activate('excludeAtomic'); this.excludeAtomic = value; this.reset(); })
                            .accessibilityText('排除元服务')
                    }
                }
            }
            if (this.kind() === 'growth') {
                Row({ space: 8 }) {
                    Button(this.growthFilterExpanded ? '收起高级筛选' : '高级筛选', { stateEffect: false })
                        .height(38)
                        .fontSize(13)
                        .fontColor(this.growthExpression ? Color.White : $r('app.color.diff_content'))
                        .backgroundColor(this.growthExpression ? $r('app.color.diff_content') : $r('app.color.v3_surface'))
                        .shadow(pressSurfaceShadow(this.interaction.pressedKey === 'growth-adv'))
                        .scale({ x: this.interaction.pressedKey === 'growth-adv' ? 0.97 : 1,
                            y: this.interaction.pressedKey === 'growth-adv' ? 0.97 : 1 })
                        .visualEffect(pressVisualEffect(this.interaction.pressedKey === 'growth-adv',
                            hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
                        .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === 'growth-adv'))

                        .onTouch((event: TouchEvent): void => this.interaction.touch('growth-adv', event))
                        .onClick((): void => {
                            this.interaction.activate('growth-adv');
                            this.growthFilterInitialized = true;
                            this.growthFilterExpanded = !this.growthFilterExpanded;
                        })
                        .accessibilityText(`${this.growthFilterExpanded ? '收起' : '展开'}下载增长榜高级筛选${this.growthExpression ? '，当前启用' : ''}`)
                    if (this.growthExpression) {
                        Button('清除筛选', { stateEffect: false }).height(38).fontSize(13)
                            .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'growth-clear'))
                            .onTouch((event: TouchEvent): void => this.interaction.touch('growth-clear', event))
                            .onClick((): void => {
                                this.interaction.activate('growth-clear');
                                this.clearGrowthFilter();
                            })
                            .accessibilityText('清除下载增长榜高级筛选')
                    }
                }.width('100%')
                if (this.growthFilterInitialized) {
                    Column() {
                        AdvancedSearchPanel({
                            active: this.growthExpression !== undefined,
                            loading: this.loading,
                            failed: this.growthFilterFailed,
                            panelVisible: this.showFilters && this.growthFilterExpanded,
                            fields: DOWNLOAD_GROWTH_SEARCH_FIELDS,
                            customValidator: validateDownloadGrowthConditions,
                            onApply: (expression: SearchExpression): void => this.applyGrowthFilter(expression),
                            onClear: (): void => this.clearGrowthFilter(),
                        })
                    }.width('100%').visibility(this.growthFilterExpanded ? Visibility.Visible : Visibility.None)
                }
            }
            if (this.kind() === 'daily') {
                Text('每款应用仅保留最近一次累计下载最高记录，按记录日期排列；数值为该次采集的累计下载量。')
                    .fontSize(13).fontColor($r('app.color.v3_text_secondary'))
            } else if (this.kind() === 'growth') {
                Text('按快照周期比较累计下载量。期初缺少历史记录时以 0 为基线，可能产生较大增量。')
                    .fontSize(13).fontColor($r('app.color.v3_text_secondary'))
            } else if (this.kind() === 'ratings') {
                Text('按应用累计平均评分排序，并展示评分样本总数。')
                    .fontSize(13).fontColor($r('app.color.v3_text_secondary'))
            } else if (this.kind() === 'early') {
                Text('累计下载量 1000–99999 的应用，按细分赛道汇总增长；不代表最近上架。缺少基线时按 0 计算。')
                    .fontSize(13).fontColor($r('app.color.v3_text_secondary'))
            } else if (this.kind() === 'category' || this.kind() === 'segment') {
                Text('按统计快照窗口内新增下载量排序。缺少基线的应用按 0 计算；点击查看该分类当前收录应用。')
                    .fontSize(13).fontColor($r('app.color.v3_text_secondary'))
            }
        }.width('100%').alignItems(HorizontalAlign.Start)
    }
    @Builder
    private rows(): void {
        ForEach(this.filteredReputation(), (entry: RankedReputationApp, i: number) => {
            GridCol() {
                AppSummaryRow({ enterSpeed: 2, enterOrder: i, name: `${entry.rank}. ${entry.item.name}`,
                    appId: entry.item.app_id, packageName: entry.item.pkg_name, appName: entry.item.name,
                    developerName: entry.item.developer_name, category: entry.item.kind_name,
                    iconUrl: entry.item.icon_url, subtitle: reputationSubtitle(entry.item), subtitleMaxLines: 8,
                    value: reputationValue(entry.item),
                    onOpen: (): void => this.openApp(entry.item.app_id, entry.item.pkg_name) })
            }
        }, (entry: RankedReputationApp) => entry.item.app_id)
        ForEach(this.apps, (app: MarketApp, i: number) => {
            GridCol() {
                AppSummaryRow({ enterSpeed: 2, enterOrder: i, name: `${(this.page - 1) * DISCOVERY_PAGE_SIZE + i + 1}. ${app.name}`,
                    appId: app.app_id, packageName: app.pkg_name, iconUrl: app.icon_url, appName: app.name,
                    developerName: app.developer_name, category: app.kind_name, subtitle: app.developer_name, value: `${formatCount(app.download_count)} 次`,
                    onOpen: (): void => this.openApp(app.app_id, app.pkg_name) })
            }
        }, (app: MarketApp) => app.app_id)
        ForEach(this.growth, (app: DownloadGrowthApp, i: number) => {
            GridCol() {
                AppSummaryRow({ enterSpeed: 2, enterOrder: i, appId: app.app_id, packageName: app.pkg_name, name: `${(this.page - 1) * DISCOVERY_PAGE_SIZE + i + 1}. ${app.name}`,
                    appName: app.name, subtitle: `${app.prior_period_date} → ${app.current_period_date}\n累计 ${formatCount(app.current_download_count)} 次`,
                    value: `+${formatCount(app.download_increment)}`,
                    onOpen: (): void => this.openApp(app.app_id, app.pkg_name) })
            }
        }, (app: DownloadGrowthApp) => app.app_id)
        ForEach(this.ratings, (app: RatingRankingApp, i: number) => {
            GridCol() {
                AppSummaryRow({ enterSpeed: 2, enterOrder: i, appId: app.app_id, packageName: app.pkg_name, iconUrl: app.icon_url,
                    name: `${(this.page - 1) * DISCOVERY_PAGE_SIZE + i + 1}. ${app.name}`,
                    appName: app.name, developerName: app.developer_name,
                    subtitle: `${app.developer_name || '未知开发者'} · ${app.total_star_rating_count ?? 0} 条评分`,
                    value: app.average_rating !== null && app.average_rating.trim() !== '' ? `${formatScore(Number(app.average_rating))} 分` : '-',
                    onOpen: (): void => this.openApp(app.app_id, app.pkg_name) })
            }
        }, (app: RatingRankingApp) => app.app_id)
        ForEach(this.daily, (app: DailyMaxDownloadApp, i: number) => {
            GridCol() {
                AppSummaryRow({ enterSpeed: 2, enterOrder: i, appId: app.app_id, packageName: app.pkg_name, name: app.app_name, subtitle: `最近记录：${app.report_date}`,
                    value: `${formatCount(app.download_count)} 次`, onOpen: (): void => this.openApp(app.app_id, app.pkg_name) })
            }
        }, (app: DailyMaxDownloadApp) => `${app.report_date}-${app.app_id}`)
        ForEach(this.developers, (developer: DeveloperRankingEntry, i: number) => {
            GridCol() {
                AppSummaryRow({ enterSpeed: 2, enterOrder: i, showIcon: false, name: `${(this.page - 1) * DISCOVERY_PAGE_SIZE + i + 1}. ${developer.developerName}`,
                    value: `${developer.appCount} 款`, onOpen: (): void => {
                        openAppCollection(this.pageStack, { title: developer.developerName,
                            developerId: developer.developerId, developerName: developer.developerName });
                    } })
            }
        }, (developer: DeveloperRankingEntry) => `${developer.developerId}-${developer.developerName}`)
        ForEach(this.categories, (item: CategoryGrowth, i: number) => {
            GridCol() {
                AppSummaryRow({ enterSpeed: 2, enterOrder: i, showIcon: false, name: `${(this.page - 1) * DISCOVERY_PAGE_SIZE + i + 1}. ${item.segment_name || item.kind_name}`,
                    subtitle: `${item.kind_name} · ${item.app_count} 款 · ${item.growing_app_pct}% 应用增长\n${item.no_baseline_apps} 款无基线`,
                    value: `+${formatCount(item.downloads_increase)}`, onOpen: (): void => this.openCategory(item) })
            }
        }, (item: CategoryGrowth) => `${item.kind_id}-${item.segment_name || ''}`)
    }
    @Builder
    private content(): void {
        Column({ space: 12 }) {
            if (this.kind() === 'growth' && this.growthExpression) {
                Row({ space: 8 }) {
                    Text('已应用下载增长榜高级筛选条件')
                        .fontSize(12).fontColor($r('app.color.diff_content')).layoutWeight(1)
                    Button('清除', { stateEffect: false }).height(28).fontSize(12)
                        .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'growth-inline-clear'))
                        .onTouch((event: TouchEvent): void => this.interaction.touch('growth-inline-clear', event))
                        .onClick((): void => {
                            this.interaction.activate('growth-inline-clear');
                            this.clearGrowthFilter();
                        })
                        .accessibilityText('清除下载增长榜高级筛选')
                }
                .width('100%').padding({ left: 12, right: 12, top: 8, bottom: 8 })
                .borderRadius(12).backgroundColor($r('app.color.v3_surface_alt'))
            }
            if (this.kind() === 'reputation' && this.reputationInfo) {
                Text(`报告日 ${this.reputationInfo.report_date || '暂无'} · 更新 ${formatDateTime(this.reputationInfo.generated_at)}`)
                    .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
                if (this.reputationInfo.data_stale) {
                    Text('服务端旧数据').fontSize(12).fontColor($r('app.color.v3_accent_orange')).width('100%')
                }
            }
            if (this.kind() === 'reputation' && this.searchOpen) {
                Search({ value: this.searchText, placeholder: '搜索当前榜单的应用名称或包名' })
                    .width('100%').onChange((value: string): void => { this.searchText = value; })
            }
            BrowserStatus({ enterSpeed: 2, loading: this.loading || !this.initialized, error: this.error, stale: this.stale, empty: this.initialized && this.empty(),
                emptyText: this.kind() === 'reputation' && this.searchText.trim() ? '未找到匹配的应用' : '当前条件暂无可用数据', onRetry: (): void => { this.load(true); } })
            DiscoveryGrid({ content: (): void => { this.rows(); } })
            if (this.kind() !== 'reputation') {
                BrowserPagination({ enterSpeed: 2, page: this.page, total: this.total, pageSize: DISCOVERY_PAGE_SIZE,
                    loading: this.loading, onPage: (page: number): void => { this.page = page; this.load(false); } })
            }
        }.width('100%')
    }
    @Builder
    private filtersSheet(): void {
        Scroll() { this.controls() }
            .width('100%').height('100%').padding({ left: 20, right: 20, top: 12, bottom: 24 })
            .scrollBar(BarState.Auto)
    }
    private pageTitle(): string {
        const titles: string[] = ['累计下载', '下载增长', '累计评分', '开发者榜', '每日记录', '分类增长', '细分赛道', '早期应用', '口碑榜'];
        return titles[this.index];
    }
    private filterSummary(): string {
        if (this.kind() === 'reputation') return `${this.periodOptions[this.period].value} · ${this.samples[this.sampleIndex]} 个净样本起 · ${this.sortIndex === 1 ? '评分指标' : '样本加权'}`;
        if (this.kind() === 'growth') {
            return `${String(this.periodOptions[this.period].value)}${this.growthExpression ? ' · 已启用高级筛选' : ''}`;
        }
        if (this.kind() === 'category' || this.kind() === 'segment' || this.kind() === 'early') return String(this.periodOptions[this.period].value);
        return '';
    }
    build() {
        MarketPageFrame({ resetKey: `${this.index}-${this.period}-${this.excludeHuawei}-${this.excludeAtomic}-${this.sampleIndex}-${this.sortIndex}-${this.categoryIndex}-${this.page}`, title: this.pageTitle(), subtitle: this.filterSummary(),
            busy: this.loading, menuProvider: (_busy: boolean): HdsNavigationMenuItemOptions[] => this.titleMenus(), content: (): void => { this.content(); }, onShown: (): void => this.shown() })
            .bindSheet($$this.showFilters, this.filtersSheet(), {
                title: { title: '筛选排行榜' }, height: SheetSize.LARGE,
                detents: [SheetSize.MEDIUM, SheetSize.LARGE], showClose: true, dragBar: true,
                enableOutsideInteractive: false, backgroundColor: $r('app.color.background'),
            })
    }
}
