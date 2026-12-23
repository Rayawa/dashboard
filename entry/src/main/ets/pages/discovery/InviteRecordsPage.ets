import { common, Want } from '@kit.AbilityKit';
import { HdsNavigationMenuItemOptions, hdsEffect } from '@kit.UIDesignKit';
import { RequestScope } from '../../services/cache/CachedRequest';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';
import { DiscoveryButtonStyle, DiscoverySelectStyle } from '../../ui/theme/DiscoveryTheme';
import { pressLightFieldFilter, pressSurfaceShadow, pressVisualEffect } from '../../ui/theme/visualEffects';
import { MarketPageFrame } from '../../components/discovery/MarketPageFrame';
import { DiscoveryGrid } from '../../components/discovery/DiscoveryGrid';
import { BrowserPagination, BrowserStatus } from '../../components/discovery/BrowserControls';
import { AppIcon } from '../../components/apps/AppIcon';
import { openInviteDetail } from '../../ui/navigation/discoveryNavigation';
import { showToastSafely } from '../../ui/feedback/safeUi';
import {
    fetchInviteRecords,
    fetchInviteTest,
    resolveAppTest,
    submitInvite,
} from '../../services/api/MiaomiaoApi';
import {
    inviteStatusLabel,
    inviteStatusTone,
    isLikelyAppTestShortInput,
} from '../../domain/miaomiao/InviteInput';
import { DISCOVERY_PAGE_SIZE } from '../../config/constants';
import { formatDateTime } from '../../utils/format/format';
import type {
    AppTestResolveResult,
    InviteRecordsTarget,
    InviteSubmitResult,
    InviteTestResult,
    StoredInviteTaskSummary,
} from '../../models/miaomiaoTypes';

@Builder
export function InviteRecordsPageBuilder() { InviteRecordsPage() }

@Component
export struct InviteRecordsPage {
    @Consume('pageStack') private pageStack: NavPathStack;
    @StorageLink('username') private username: string = '';
    target: InviteRecordsTarget = {};
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @State private items: StoredInviteTaskSummary[] = [];
    @State private total: number = 0;
    @State private totalTasks: number = 0;
    @State private page: number = 1;
    @State private loading: boolean = false;
    @State private error: string = '';
    @State private stale: boolean = false;
    @State private contentWidth: number = 0;
    @State private queryText: string = '';
    @State private appliedQuery: string = '';
    @State private statusIndex: number = 0;
    @State private listedIndex: number = 0;
    @State private showSubmitSheet: boolean = false;
    @State private submitInput: string = '';
    @State private submitNote: string = '';
    @State private submitting: boolean = false;
    @State private submitError: string = '';
    @State private submitResult: InviteSubmitResult | undefined = undefined;
    @State private previewAppTest: AppTestResolveResult | undefined = undefined;
    @State private previewInvite: InviteTestResult | undefined = undefined;
    private readonly statusOptions: SelectOption[] = [
        { value: '全部状态' },
        { value: '可加入测试' },
        { value: '未开始/已过期' },
        { value: '已失效' },
        { value: '设备不支持' },
    ];
    private readonly statusValues: Array<number | undefined> = [undefined, 0, -1, -2, -3];
    private readonly listedOptions: SelectOption[] = [
        { value: '全部上架状态' },
        { value: '已上架正式市场' },
        { value: '尚未正式上架' },
    ];
    private readonly listedValues: Array<boolean | undefined> = [undefined, true, false];
    private requestScope: RequestScope = new RequestScope();
    private actionScope: RequestScope = new RequestScope();
    private token: number = 0;
    private initialized: boolean = false;
    private alive: boolean = false;

    aboutToAppear(): void { this.alive = true; }
    aboutToDisappear(): void {
        this.alive = false;
        this.token++;
        this.requestScope.cancel();
        this.actionScope.cancel();
        this.interaction.dispose();
    }

    private shown(): void {
        if (this.initialized) return;
        this.initialized = true;
        if (this.target.initialInput) this.submitInput = this.target.initialInput;
        if (this.target.openSubmit) this.showSubmitSheet = true;
        this.load(false);
    }

    private statusColor(status: number | null | undefined): Resource {
        const tone = inviteStatusTone(status);
        if (tone === 'green') return $r('app.color.v3_accent_green');
        if (tone === 'orange') return $r('app.color.v3_accent_orange');
        if (tone === 'red') return $r('app.color.v3_accent_red');
        return $r('app.color.v3_text_secondary');
    }

    private async load(force: boolean): Promise<void> {
        if (!this.alive) return;
        this.requestScope.cancel();
        this.requestScope = new RequestScope();
        const token = ++this.token;
        this.loading = true;
        this.error = '';
        this.stale = false;
        this.items = [];
        try {
            const result = await fetchInviteRecords({
                q: this.appliedQuery || undefined,
                status: this.statusValues[this.statusIndex],
                listed: this.listedValues[this.listedIndex],
                limit: DISCOVERY_PAGE_SIZE,
                offset: (this.page - 1) * DISCOVERY_PAGE_SIZE,
            }, force, this.requestScope);
            if (token !== this.token) return;
            if (!result.data.success || !result.data.data) throw new Error('邀测列表暂不可用');
            this.items = result.data.data.items || [];
            this.total = result.data.data.total || 0;
            this.totalTasks = result.data.data.total_tasks || 0;
            this.stale = result.stale;
        } catch (error) {
            if (token === this.token) this.error = (error as Error).message || '加载邀测列表失败';
        } finally {
            if (token === this.token) this.loading = false;
        }
    }

    private applySearch(): void {
        this.appliedQuery = this.queryText.trim();
        this.page = 1;
        this.load(false);
    }

    private clearPreview(): void {
        this.submitError = '';
        this.submitResult = undefined;
        this.previewAppTest = undefined;
        this.previewInvite = undefined;
    }

    private async handlePreview(): Promise<void> {
        const raw = this.submitInput.trim();
        if (!raw || this.submitting) {
            if (!raw) this.submitError = '请输入邀测链接、AppTest 短链、短码或 32 位任务 ID';
            return;
        }
        this.actionScope.cancel();
        this.actionScope = new RequestScope();
        this.submitting = true;
        this.clearPreview();
        try {
            if (isLikelyAppTestShortInput(raw)) {
                const res = await resolveAppTest(raw, true, this.actionScope);
                if (!this.alive) return;
                if (!res.data.success || !res.data.data) throw new Error('未能解析该 AppTest 短链');
                this.previewAppTest = res.data.data;
            } else {
                const res = await fetchInviteTest(raw, undefined, undefined, true, this.actionScope);
                if (!this.alive) return;
                if (!res.data.success || !res.data.data) throw new Error('未能解析该邀测任务');
                this.previewInvite = res.data.data;
            }
        } catch (error) {
            if (this.alive) this.submitError = (error as Error).message || '解析失败，请检查输入内容';
        } finally {
            if (this.alive) this.submitting = false;
        }
    }

    private async handleSubmit(): Promise<void> {
        const raw = this.submitInput.trim();
        if (!raw || this.submitting) {
            if (!raw) this.submitError = '请输入邀测链接、AppTest 短链、短码或 32 位任务 ID';
            return;
        }
        this.submitting = true;
        this.clearPreview();
        try {
            const response = await submitInvite(raw, this.username || undefined, this.submitNote || undefined);
            if (!this.alive) return;
            if (!response.success || !response.data) throw new Error('邀测投稿未成功');
            this.submitResult = response.data;
            this.page = 1;
            this.load(true);
        } catch (error) {
            if (this.alive) this.submitError = (error as Error).message || '投稿失败，请稍后重试';
        } finally {
            if (this.alive) this.submitting = false;
        }
    }

    private async openExternal(uri: string): Promise<void> {
        try {
            const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
            await context.startAbility({
                action: 'ohos.want.action.viewData',
                entities: ['entity.system.browsable'],
                uri,
            } as Want);
        } catch (_) {
            showToastSafely(this.getUIContext().getPromptAction(), '无法打开测试链接');
        }
    }

    private menus(): HdsNavigationMenuItemOptions[] {
        return [
            { content: { label: '解析或投稿邀测', icon: $r('sys.symbol.plus'), isEnabled: !this.submitting,
                action: (): void => {
                    this.interaction.activate('open-submit');
                    this.clearPreview();
                    this.showSubmitSheet = true;
                } } },
            { content: { label: '刷新邀测列表', icon: $r('sys.symbol.arrow_clockwise'), isEnabled: !this.loading,
                action: (): void => { this.interaction.activate('refresh'); this.load(true); } } },
        ];
    }

    @Builder
    private inviteCard(item: StoredInviteTaskSummary): void {
        Column({ space: 8 }) {
            Row({ space: 12 }) {
                AppIcon({ iconUrl: item.app_icon, proxyViaMiaomiao: true, iconSize: 46 })
                Column({ space: 3 }) {
                    Row({ space: 6 }) {
                        Text(item.app_name || item.app_id || '未知邀测应用')
                            .fontSize(15).fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.v3_text_primary'))
                            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                            .layoutWeight(1)
                        Text(inviteStatusLabel(item.status))
                            .fontSize(11).fontWeight(FontWeight.Medium)
                            .fontColor(this.statusColor(item.status))
                            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                            .borderRadius(6).backgroundColor($r('app.color.v3_surface_alt'))
                    }.width('100%')
                    Text(`版本 ${item.version_name || '-'}${item.build ? ' · ' + item.build : ''}${item.task_count > 1 ? ` · ${item.task_count} 个任务` : ''}`)
                        .fontSize(12).fontColor($r('app.color.v3_text_secondary'))
                        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(`${item.is_listed_on_market ? '已上架正式市场 · ' : '尚未正式上架 · '}更新 ${formatDateTime(item.last_synced_at)}`)
                        .fontSize(11).fontColor(item.is_listed_on_market ? $r('app.color.diff_content') : $r('app.color.v3_text_secondary'))
                        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            }.width('100%')
        }
        .width('100%').padding(14).borderRadius(16)
        .backgroundColor($r('app.color.v3_surface'))
        .border({ width: 1, color: $r('app.color.nd_card_border') })
        .shadow(pressSurfaceShadow(this.interaction.pressedKey === `invite-${item.task_id}`))
        .scale({ x: this.interaction.pressedKey === `invite-${item.task_id}` ? 0.985 : 1,
            y: this.interaction.pressedKey === `invite-${item.task_id}` ? 0.985 : 1 })
        .visualEffect(pressVisualEffect(this.interaction.pressedKey === `invite-${item.task_id}`,
            hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
        .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === `invite-${item.task_id}`))

        .onTouch((event: TouchEvent): void => this.interaction.touch(`invite-${item.task_id}`, event))
        .onClick((): void => {
            this.interaction.activate(`invite-${item.task_id}`);
            openInviteDetail(this.pageStack, { taskId: item.task_id, prefillSummary: item });
        })
        .accessibilityGroup(true)
        .accessibilityText(`${item.app_name || '未知应用'}，${inviteStatusLabel(item.status)}，版本${item.version_name || '未知'}，${item.is_listed_on_market ? '已上架正式市场' : '尚未正式上架'}，点击查看邀测详情`)
    }

    @Builder
    private submitPreviewBox(): void {
        if (this.submitResult) {
            Column({ space: 8 }) {
                Text('投稿成功，已写入邀测库')
                    .fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.v3_accent_green'))
                Text(`${this.submitResult.app_name || this.submitResult.app_id || '未知应用'} · ${inviteStatusLabel(this.submitResult.status)}`)
                    .fontSize(13).fontColor($r('app.color.v3_text_primary'))
                if (this.submitResult.version_name) {
                    Text(`版本：${this.submitResult.version_name}`).fontSize(12).fontColor($r('app.color.v3_text_secondary'))
                }
                Row({ space: 8 }) {
                    if (this.submitResult.task_id || this.submitResult.apptest || this.submitResult.invite_test) {
                        Button('查看详情', { stateEffect: false }).height(36).fontSize(13)
                            .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'sheet-open-detail'))
                            .onTouch((event: TouchEvent): void => this.interaction.touch('sheet-open-detail', event))
                            .onClick((): void => {
                                this.interaction.activate('sheet-open-detail');
                                const res = this.submitResult;
                                this.showSubmitSheet = false;
                                if (res) {
                                    openInviteDetail(this.pageStack, {
                                        taskId: res.task_id || undefined,
                                        liveResult: res.invite_test || undefined,
                                        appTestResult: res.apptest || undefined,
                                    });
                                }
                            })
                            .accessibilityText('查看刚投稿的邀测详情')
                    }
                    if (this.submitResult.invite_test_wap) {
                        Button('加入测试', { stateEffect: false }).height(36).fontSize(13)
                            .fontColor(Color.White).backgroundColor($r('app.color.diff_content'))
                            .onClick((): void => {
                                this.interaction.activate('sheet-join');
                                if (this.submitResult?.invite_test_wap) {
                                    this.openExternal(this.submitResult.invite_test_wap);
                                }
                            })
                            .accessibilityText('打开加入测试链接')
                    }
                }.width('100%')
            }.width('100%').padding(12).borderRadius(12).backgroundColor($r('app.color.v3_success_bg'))
                .alignItems(HorizontalAlign.Start)
        } else if (this.previewAppTest || this.previewInvite) {
            Column({ space: 8 }) {
                Text('解析成功（预览）').fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.diff_content'))
                Text(`${this.previewAppTest?.app_info?.app_name || this.previewInvite?.app_info?.app_name || '未知应用'} · ${inviteStatusLabel(this.previewAppTest?.task_info?.status ?? this.previewInvite?.task_info?.status)}`)
                    .fontSize(13).fontColor($r('app.color.v3_text_primary'))
                Button('查看详情', { stateEffect: false }).height(36).fontSize(13)
                    .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'sheet-preview-detail'))
                    .onTouch((event: TouchEvent): void => this.interaction.touch('sheet-preview-detail', event))
                    .onClick((): void => {
                        this.interaction.activate('sheet-preview-detail');
                        const appTest = this.previewAppTest;
                        const invite = this.previewInvite;
                        this.showSubmitSheet = false;
                        openInviteDetail(this.pageStack, {
                            taskId: appTest?.task_info?.task_id || invite?.task_id || undefined,
                            appTestResult: appTest,
                            liveResult: invite,
                        });
                    })
                    .accessibilityText('查看解析到的邀测详情')
            }.width('100%').padding(12).borderRadius(12).backgroundColor($r('app.color.v3_surface_alt'))
                .alignItems(HorizontalAlign.Start)
        }
    }

    @Builder
    private submitSheet(): void {
        Scroll() {
            Column({ space: 12 }) {
                Text('粘贴邀测链接、AppTest 短链、分享文案、短码或 32 位任务 ID。')
                    .fontSize(13).lineHeight(20).fontColor($r('app.color.v3_text_secondary')).width('100%')
                TextInput({ text: this.submitInput, placeholder: '输入链接、短码或任务 ID' })
                    .height(44).width('100%').fontSize(14).borderRadius(12)
                    .backgroundColor($r('app.color.v3_surface'))
                    .border({ width: 1, color: $r('app.color.nd_card_border') })
                    .onChange((value: string): void => { this.submitInput = value; this.submitError = ''; })
                    .accessibilityText('输入邀测链接、短码或任务 ID')
                TextInput({ text: this.submitNote, placeholder: '可选备注（来源说明等）' })
                    .height(42).width('100%').fontSize(14).borderRadius(12)
                    .backgroundColor($r('app.color.v3_surface'))
                    .border({ width: 1, color: $r('app.color.nd_card_border') })
                    .onChange((value: string): void => { this.submitNote = value; })
                    .accessibilityText('输入可选备注')
                if (this.submitError.length > 0) {
                    Text(this.submitError).fontSize(13).fontColor($r('app.color.v3_accent_red')).width('100%')
                }
                Row({ space: 10 }) {
                    Button('解析预览', { stateEffect: false }).layoutWeight(1).height(42).enabled(!this.submitting)
                        .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'preview-go'))
                        .onTouch((event: TouchEvent): void => this.interaction.touch('preview-go', event))
                        .onClick((): void => { this.interaction.activate('preview-go'); this.handlePreview(); })
                        .accessibilityText('仅解析预览邀测任务')
                    Button(this.submitting ? '处理中…' : '投稿收录', { stateEffect: false }).layoutWeight(1).height(42)
                        .enabled(!this.submitting).borderRadius(12)
                        .fontColor(Color.White).backgroundColor($r('app.color.diff_content'))
                        .shadow(pressSurfaceShadow(this.interaction.pressedKey === 'submit-go'))
                        .scale({ x: this.interaction.pressedKey === 'submit-go' ? 0.97 : 1,
                            y: this.interaction.pressedKey === 'submit-go' ? 0.97 : 1 })
                        .visualEffect(pressVisualEffect(this.interaction.pressedKey === 'submit-go',
                            hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
                        .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === 'submit-go'))

                        .onTouch((event: TouchEvent): void => this.interaction.touch('submit-go', event))
                        .onClick((): void => { this.interaction.activate('submit-go'); this.handleSubmit(); })
                        .accessibilityText('解析并投稿收录邀测任务')
                }.width('100%')
                this.submitPreviewBox()
            }
            .width('100%').padding({ left: 20, right: 20, top: 12, bottom: 28 })
        }.width('100%').height('100%').scrollBar(BarState.Off)
    }

    @Builder
    private inviteRows(): void {
        ForEach(this.items, (item: StoredInviteTaskSummary) => {
            GridCol() {
                this.inviteCard(item)
            }
        }, (item: StoredInviteTaskSummary) => `${item.app_id}-${item.task_id}`)
    }

    @Builder
    private content(): void {
        Column({ space: 12 }) {
            if (this.contentWidth >= 840) {
                Row({ space: 8 }) {
                    TextInput({ text: this.queryText, placeholder: '搜索应用名、App ID 或 Task ID' })
                        .layoutWeight(1).height(40).fontSize(14).borderRadius(12)
                        .backgroundColor($r('app.color.v3_surface'))
                        .border({ width: 1, color: $r('app.color.nd_card_border') })
                        .onChange((value: string): void => { this.queryText = value; })
                        .onSubmit((): void => { this.applySearch(); })
                        .accessibilityText('搜索邀测应用关键字')
                    Button('搜索', { stateEffect: false }).height(40).fontSize(13)
                        .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'invite-search'))
                        .onTouch((event: TouchEvent): void => this.interaction.touch('invite-search', event))
                        .onClick((): void => { this.interaction.activate('invite-search'); this.applySearch(); })
                        .accessibilityText('执行邀测搜索')
                    Select(this.statusOptions).selected(this.statusIndex).value(this.statusOptions[this.statusIndex].value)
                        .height(40).constraintSize({ minWidth: 120 })
                        .attributeModifier(new DiscoverySelectStyle(this.interaction.pressedKey === 'invite-status'))
                        .onTouch((event: TouchEvent): void => this.interaction.touch('invite-status', event))
                        .onSelect((index: number): void => {
                            this.interaction.activate('invite-status');
                            this.statusIndex = index; this.page = 1; this.load(false);
                        })
                        .accessibilityText(`筛选任务状态，当前${this.statusOptions[this.statusIndex].value}`)
                    Select(this.listedOptions).selected(this.listedIndex).value(this.listedOptions[this.listedIndex].value)
                        .height(40).constraintSize({ minWidth: 120 })
                        .attributeModifier(new DiscoverySelectStyle(this.interaction.pressedKey === 'invite-listed'))
                        .onTouch((event: TouchEvent): void => this.interaction.touch('invite-listed', event))
                        .onSelect((index: number): void => {
                            this.interaction.activate('invite-listed');
                            this.listedIndex = index; this.page = 1; this.load(false);
                        })
                        .accessibilityText(`筛选上架状态，当前${this.listedOptions[this.listedIndex].value}`)
                }.width('100%')
            } else {
                Row({ space: 8 }) {
                    TextInput({ text: this.queryText, placeholder: '搜索应用名、App ID 或 Task ID' })
                        .layoutWeight(1).height(40).fontSize(14).borderRadius(12)
                        .backgroundColor($r('app.color.v3_surface'))
                        .border({ width: 1, color: $r('app.color.nd_card_border') })
                        .onChange((value: string): void => { this.queryText = value; })
                        .onSubmit((): void => { this.applySearch(); })
                        .accessibilityText('搜索邀测应用关键字')
                    Button('搜索', { stateEffect: false }).height(40).fontSize(13)
                        .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'invite-search'))
                        .onTouch((event: TouchEvent): void => this.interaction.touch('invite-search', event))
                        .onClick((): void => { this.interaction.activate('invite-search'); this.applySearch(); })
                        .accessibilityText('执行邀测搜索')
                }.width('100%')
                Row({ space: 8 }) {
                    Select(this.statusOptions).selected(this.statusIndex).value(this.statusOptions[this.statusIndex].value)
                        .layoutWeight(1).height(38)
                        .attributeModifier(new DiscoverySelectStyle(this.interaction.pressedKey === 'invite-status'))
                        .onTouch((event: TouchEvent): void => this.interaction.touch('invite-status', event))
                        .onSelect((index: number): void => {
                            this.interaction.activate('invite-status');
                            this.statusIndex = index; this.page = 1; this.load(false);
                        })
                        .accessibilityText(`筛选任务状态，当前${this.statusOptions[this.statusIndex].value}`)
                    Select(this.listedOptions).selected(this.listedIndex).value(this.listedOptions[this.listedIndex].value)
                        .layoutWeight(1).height(38)
                        .attributeModifier(new DiscoverySelectStyle(this.interaction.pressedKey === 'invite-listed'))
                        .onTouch((event: TouchEvent): void => this.interaction.touch('invite-listed', event))
                        .onSelect((index: number): void => {
                            this.interaction.activate('invite-listed');
                            this.listedIndex = index; this.page = 1; this.load(false);
                        })
                        .accessibilityText(`筛选上架状态，当前${this.listedOptions[this.listedIndex].value}`)
                }.width('100%')
            }
            if (this.total > 0) {
                Text(`共收录 ${this.total} 款应用（${this.totalTasks} 个测试任务），按应用聚合展示。`)
                    .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
            }
            BrowserStatus({ enterSpeed: 2, loading: this.loading, error: this.error, stale: this.stale,
                empty: this.items.length === 0, emptyText: '暂无匹配的邀请测试记录',
                onRetry: (): void => { this.load(true); } })
            DiscoveryGrid({ content: (): void => { this.inviteRows(); } })
            BrowserPagination({ enterSpeed: 2, page: this.page, total: this.total, pageSize: DISCOVERY_PAGE_SIZE,
                loading: this.loading, onPage: (page: number): void => { this.page = page; this.load(false); } })
        }
        .width('100%')
        .onAreaChange((_old: Area, area: Area): void => { this.contentWidth = Number(area.width); })
    }

    build() {
        MarketPageFrame({
            resetKey: `${this.page}-${this.statusIndex}-${this.listedIndex}-${this.appliedQuery}`,
            title: '邀请测试',
            subtitle: this.total > 0 ? `${this.total} 款应用` : '独立收录库',
            busy: this.loading || this.submitting,
            menuProvider: (_busy: boolean): HdsNavigationMenuItemOptions[] => this.menus(),
            content: (): void => { this.content(); },
            onShown: (): void => this.shown(),
        })
            .bindSheet($$this.showSubmitSheet, this.submitSheet(), {
                title: { title: '解析与投稿邀测' }, height: SheetSize.LARGE,
                detents: [SheetSize.MEDIUM, SheetSize.LARGE], showClose: true, dragBar: true,
                backgroundColor: $r('app.color.background'),
            })
    }
}
