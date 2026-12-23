import { DiscoveryGrid } from '../../components/discovery/DiscoveryGrid';
import { RequestScope } from '../../services/cache/CachedRequest';
import { HdsNavigationMenuItemOptions, hdsEffect } from '@kit.UIDesignKit';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';
import { DiscoveryButtonStyle } from '../../ui/theme/DiscoveryTheme';
import { pressLightFieldFilter, pressSurfaceShadow, pressVisualEffect } from '../../ui/theme/visualEffects';
import { extractTopicId } from '../../domain/search/TopicInput';
import { openDiscoveryApp, openMarketTopic } from '../../ui/navigation/discoveryNavigation';
import { MarketPageFrame } from '../../components/discovery/MarketPageFrame';
import { AppSummaryRow } from '../../components/discovery/AppSummaryRow';
import { BrowserPagination, BrowserStatus } from '../../components/discovery/BrowserControls';
import { fetchTopics, fetchTopic, submitTopic } from '../../services/api/MarketApi';
import { DISCOVERY_PAGE_SIZE } from '../../config/constants';
import { formatDateTime } from '../../utils/format/format';
import type { TopicTarget, TopicSummary, TopicApp, SubmitTopicPayload } from '../../models/types';

@Builder
export function TopicsPageBuilder() { TopicsPage() }

@Component
export struct TopicsPage {
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @Consume('pageStack') private pageStack: NavPathStack;
    target: TopicTarget = {};
    @StorageLink('username') private username: string = '';
    @State private topics: TopicSummary[] = [];
    @State private apps: TopicApp[] = [];
    @State private subtitle: string = '';
    @State private page: number = 1;
    @State private total: number = 0;
    @State private loading: boolean = false;
    @State private error: string = '';
    @State private stale: boolean = false;
    @State private showSubmitSheet: boolean = false;
    @State private submitInput: string = '';
    @State private submitting: boolean = false;
    @State private submitError: string = '';
    @State private submitResult: SubmitTopicPayload | undefined = undefined;
    private token: number = 0;
    private requestScope: RequestScope = new RequestScope();
    private initialized: boolean = false;
    private alive: boolean = false;
    aboutToAppear(): void { this.alive = true; }
    aboutToDisappear(): void {
        this.alive = false;
        this.token++;
        this.requestScope.cancel();
        this.interaction.dispose();
    }
    private async load(force: boolean): Promise<void> {
        if (!this.alive) return;
        this.requestScope.cancel();
        this.requestScope = new RequestScope();
        const token = ++this.token;
        this.loading = true; this.error = ''; this.topics = []; this.apps = [];
        try {
            if (this.target.topicId) {
                const result = await fetchTopic(this.target.topicId, force, this.requestScope);
                if (token !== this.token) return;
                if (!result.data.success || !result.data.data) throw new Error('专题暂不可用');
                this.apps = result.data.data.apps || [];
                this.subtitle = result.data.data.subtitle || '';
                this.stale = result.stale;
            } else {
                const result = await fetchTopics(this.page, DISCOVERY_PAGE_SIZE, force, this.requestScope);
                if (token !== this.token) return;
                if (!result.data.success || !result.data.data) throw new Error('专题列表暂不可用');
                this.topics = result.data.data.data;
                this.total = result.data.data.total_count;
                this.stale = result.stale;
            }
        } catch (error) {
            if (token === this.token) this.error = (error as Error).message;
        } finally { if (token === this.token) this.loading = false; }
    }
    @Builder
    private content(): void {
        Column({ space: 12 }) {
            if (this.subtitle) {
                Text(this.subtitle).fontSize(14).fontColor($r('app.color.v3_text_secondary')).width('100%')
            }
            BrowserStatus({ enterSpeed: 2, loading: this.loading, error: this.error, stale: this.stale,
                empty: this.apps.length + this.topics.length === 0,
                emptyText: this.target.topicId ? '专题暂无已收录应用' : '暂无专题',
                onRetry: (): void => { this.load(true); } })
            DiscoveryGrid({ content: (): void => { this.rows(); } })
            BrowserPagination({ enterSpeed: 2, page: this.page, total: this.target.topicId ? this.apps.length : this.total,
                pageSize: DISCOVERY_PAGE_SIZE, loading: this.loading,
                onPage: (page: number): void => {
                    this.page = page;
                    if (!this.target.topicId) this.load(false);
                } })
        }.width('100%')
    }
    private async handleSubmitTopic(): Promise<void> {
        if (this.submitting) return;
        const topicId = extractTopicId(this.submitInput);
        if (!topicId) {
            this.submitError = '请输入有效的 32 位专题 ID 或包含专题 ID 的链接';
            return;
        }
        this.submitting = true;
        this.submitError = '';
        this.submitResult = undefined;
        try {
            const response = await submitTopic(topicId, { user: this.username || undefined });
            if (!this.alive) return;
            if (!response.success || !response.data) {
                throw new Error('专题投稿失败，请确认专题 ID 是否有效');
            }
            this.submitResult = response.data;
            this.page = 1;
            this.load(true);
        } catch (error) {
            if (this.alive) this.submitError = (error as Error).message || '专题投稿失败，请稍后重试';
        } finally {
            if (this.alive) this.submitting = false;
        }
    }
    private titleMenus(): HdsNavigationMenuItemOptions[] {
        const items: HdsNavigationMenuItemOptions[] = [];
        if (!this.target.topicId) {
            items.push({ content: { label: '投稿专题', icon: $r('sys.symbol.plus'), isEnabled: !this.submitting,
                action: (): void => {
                    this.interaction.activate('submit-topic');
                    this.submitError = '';
                    this.submitResult = undefined;
                    this.showSubmitSheet = true;
                } } });
        }
        items.push({ content: { label: '刷新专题', icon: $r('sys.symbol.arrow_clockwise'), isEnabled: !this.loading,
            action: (): void => { this.interaction.activate('refresh'); this.load(true); } } });
        return items;
    }
    @Builder
    private submitSheet(): void {
        Column({ space: 14 }) {
            Text('粘贴 32 位专题 ID 或专题链接，服务端将拉取专题并同步关联应用。')
                .fontSize(13).lineHeight(20).fontColor($r('app.color.v3_text_secondary')).width('100%')
            TextInput({ text: this.submitInput, placeholder: '输入专题 ID 或链接' })
                .height(44).width('100%').fontSize(14).borderRadius(12)
                .backgroundColor($r('app.color.v3_surface'))
                .border({ width: 1, color: $r('app.color.nd_card_border') })
                .onChange((value: string): void => {
                    this.submitInput = value;
                    this.submitError = '';
                })
                .onSubmit((): void => { this.handleSubmitTopic(); })
                .accessibilityText('输入专题 ID 或链接')
            if (this.submitError.length > 0) {
                Text(this.submitError).fontSize(13).fontColor($r('app.color.v3_accent_red')).width('100%')
                    .accessibilityText(this.submitError)
            }
            if (this.submitResult) {
                Column({ space: 8 }) {
                    Text(this.submitResult.is_new ? '投稿成功（新收录专题）' : '投稿成功（已更新专题）')
                        .fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.v3_accent_green'))
                        .width('100%')
                    Text(`${this.submitResult.data.title || this.submitResult.data.name || this.submitResult.data.id} · 关联 ${this.submitResult.data.data?.length ?? 0} 款应用`)
                        .fontSize(13).fontColor($r('app.color.v3_text_primary')).width('100%')
                    Button('查看专题详情', { stateEffect: false }).height(38)
                        .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'open-submitted-topic'))
                        .onTouch((event: TouchEvent): void => this.interaction.touch('open-submitted-topic', event))
                        .onClick((): void => {
                            this.interaction.activate('open-submitted-topic');
                            const created = this.submitResult?.data;
                            this.showSubmitSheet = false;
                            if (created?.id) {
                                openMarketTopic(this.pageStack, {
                                    topicId: created.id,
                                    title: created.title || created.name || '专题详情',
                                });
                            }
                        })
                        .accessibilityText('查看刚刚投稿的专题详情')
                }
                .width('100%').padding(12).borderRadius(12).backgroundColor($r('app.color.v3_success_bg'))
            }
            Button(this.submitting ? '正在提交…' : '提交专题', { stateEffect: false })
                .width('100%').height(44).borderRadius(12).enabled(!this.submitting)
                .fontColor(Color.White).backgroundColor($r('app.color.diff_content'))
                .shadow(pressSurfaceShadow(this.interaction.pressedKey === 'submit-topic-go'))
                .scale({ x: this.interaction.pressedKey === 'submit-topic-go' ? 0.98 : 1,
                    y: this.interaction.pressedKey === 'submit-topic-go' ? 0.98 : 1 })
                .visualEffect(pressVisualEffect(this.interaction.pressedKey === 'submit-topic-go',
                    hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
                .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === 'submit-topic-go'))

                .onTouch((event: TouchEvent): void => this.interaction.touch('submit-topic-go', event))
                .onClick((): void => {
                    this.interaction.activate('submit-topic-go');
                    this.handleSubmitTopic();
                })
                .accessibilityText(this.submitting ? '正在提交专题' : '提交专题')
        }
        .width('100%').padding({ left: 20, right: 20, top: 12, bottom: 28 })
    }
    @Builder
    private rows(): void {
        ForEach(this.topics, (topic: TopicSummary, index: number) => {
            GridCol() {
                AppSummaryRow({ enterSpeed: 2, enterOrder: index, showIcon: false, name: topic.title || '未命名专题',
                    subtitle: `${topic.subtitle || ''}\n收录于 ${formatDateTime(topic.created_at)}`.trim(),
                    onOpen: (): void => {
                        openMarketTopic(this.pageStack, { topicId: topic.substance_id, title: topic.title });
                    } })
            }
        }, (topic: TopicSummary) => topic.substance_id)
        ForEach(this.apps.slice((this.page - 1) * DISCOVERY_PAGE_SIZE, this.page * DISCOVERY_PAGE_SIZE), (app: TopicApp, index: number) => {
            GridCol() {
                AppSummaryRow({ enterSpeed: 2, enterOrder: index, appId: app.app_id, packageName: app.pkg_name, name: app.name, iconUrl: app.icon_url, subtitle: `专题：${this.target.title || '当前专题'}`,
                    onOpen: (): void => {
                        openDiscoveryApp(this.pageStack, { appId: app.app_id, packageName: app.pkg_name });
                    } })
            }
        }, (app: TopicApp) => app.app_id)
    }

    build() {
        MarketPageFrame({ resetKey: String(this.page), title: this.target.title || '专题浏览',
            busy: this.loading || this.submitting, menuProvider: (_busy: boolean): HdsNavigationMenuItemOptions[] => this.titleMenus(), content: (): void => { this.content(); },
            onShown: (): void => {
                if (!this.initialized) { this.initialized = true; this.load(false); }
            } })
            .bindSheet($$this.showSubmitSheet, this.submitSheet(), {
                title: { title: '投稿专题' }, height: SheetSize.FIT_CONTENT,
                detents: [SheetSize.FIT_CONTENT, SheetSize.MEDIUM], showClose: true, dragBar: true,
                backgroundColor: $r('app.color.background'),
            })
    }
}
