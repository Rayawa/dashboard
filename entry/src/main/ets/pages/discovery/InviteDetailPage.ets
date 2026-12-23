import { common, Want } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { HdsNavigationMenuItemOptions, hdsEffect } from '@kit.UIDesignKit';
import { RequestScope } from '../../services/cache/CachedRequest';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';
import { DiscoveryButtonStyle } from '../../ui/theme/DiscoveryTheme';
import { pressLightFieldFilter, pressSurfaceShadow, pressVisualEffect } from '../../ui/theme/visualEffects';
import { MarketPageFrame } from '../../components/discovery/MarketPageFrame';
import { BrowserStatus } from '../../components/discovery/BrowserControls';
import { AppIcon } from '../../components/apps/AppIcon';
import { openDiscoveryApp, openInviteDetail } from '../../ui/navigation/discoveryNavigation';
import { showToastSafely } from '../../ui/feedback/safeUi';
import { fetchInviteRecordDetail, fetchInviteTest } from '../../services/api/MiaomiaoApi';
import { inviteStatusLabel, inviteStatusTone } from '../../domain/miaomiao/InviteInput';
import { formatDateTime } from '../../utils/format/format';
import type {
    InviteDetailTarget,
    OtherTestVersion,
    StoredInviteLink,
    StoredInviteSiblingTask,
    StoredInviteTaskDetail,
    StoredInviteTaskHistory,
} from '../../models/miaomiaoTypes';

@Builder
export function InviteDetailPageBuilder() { InviteDetailPage() }

@Component
export struct InviteDetailPage {
    @Consume('pageStack') private pageStack: NavPathStack;
    target: InviteDetailTarget = {};
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @State private detail: StoredInviteTaskDetail | undefined = undefined;
    @State private loading: boolean = false;
    @State private error: string = '';
    @State private stale: boolean = false;
    @State private contentWidth: number = 0;
    private requestScope: RequestScope = new RequestScope();
    private token: number = 0;
    private initialized: boolean = false;
    private alive: boolean = false;

    aboutToAppear(): void { this.alive = true; }
    aboutToDisappear(): void {
        this.alive = false;
        this.token++;
        this.requestScope.cancel();
        this.interaction.dispose();
    }

    private shown(): void {
        if (this.initialized) return;
        this.initialized = true;
        if (this.target.taskId) {
            this.loadDetail(false);
        }
    }

    private effectiveTaskId(): string {
        return this.target.taskId ||
            this.detail?.summary.task_id ||
            this.target.liveResult?.task_id ||
            this.target.appTestResult?.task_info?.task_id ||
            '';
    }

    private effectiveAppId(): string {
        return this.detail?.summary.app_id ||
            this.target.prefillSummary?.app_id ||
            this.target.liveResult?.app_info?.app_id ||
            this.target.appTestResult?.app_info?.app_id ||
            '';
    }

    private effectiveAppName(): string {
        return this.detail?.summary.app_name ||
            this.target.prefillSummary?.app_name ||
            this.target.liveResult?.app_info?.app_name ||
            this.target.appTestResult?.app_info?.app_name ||
            '邀测应用';
    }

    private effectiveIcon(): string {
        return this.detail?.summary.app_icon ||
            this.target.prefillSummary?.app_icon ||
            this.target.liveResult?.app_info?.app_icon ||
            this.target.appTestResult?.app_info?.app_icon ||
            '';
    }

    private effectiveStatus(): number | null | undefined {
        return this.target.liveResult?.task_info?.status ??
            this.target.appTestResult?.task_info?.status ??
            this.detail?.summary.status ??
            this.target.prefillSummary?.status;
    }

    private effectiveJoinUrl(): string {
        if (this.target.appTestResult?.links?.apptest_join) return this.target.appTestResult.links.apptest_join;
        if (this.target.liveResult?.links.apptest_join) return this.target.liveResult.links.apptest_join;
        if (this.target.liveResult?.links.invite_test_wap) return this.target.liveResult.links.invite_test_wap;
        const firstLink = this.detail?.links?.[0]?.normalized_url;
        if (firstLink) return firstLink;
        const tid = this.effectiveTaskId();
        return tid ? `https://appgallery.huawei.com/apptest/join/${tid}` : '';
    }

    private statusColor(status: number | null | undefined): Resource {
        const tone = inviteStatusTone(status);
        if (tone === 'green') return $r('app.color.v3_accent_green');
        if (tone === 'orange') return $r('app.color.v3_accent_orange');
        if (tone === 'red') return $r('app.color.v3_accent_red');
        return $r('app.color.v3_text_secondary');
    }

    private async loadDetail(force: boolean): Promise<void> {
        const tid = this.effectiveTaskId();
        if (!this.alive || !tid) return;
        this.requestScope.cancel();
        this.requestScope = new RequestScope();
        const token = ++this.token;
        this.loading = true;
        this.error = '';
        try {
            const result = await fetchInviteRecordDetail(tid, force, this.requestScope);
            if (token !== this.token) return;
            if (!result.data.success || !result.data.data) throw new Error('未查询到该邀测任务记录');
            this.detail = result.data.data;
            this.stale = result.stale;
        } catch (error) {
            if (token === this.token) this.error = (error as Error).message || '加载邀测详情失败';
        } finally {
            if (token === this.token) this.loading = false;
        }
    }

    private async refreshLive(): Promise<void> {
        const tid = this.effectiveTaskId();
        if (!this.alive || !tid) return;
        this.requestScope.cancel();
        this.requestScope = new RequestScope();
        const token = ++this.token;
        this.loading = true;
        this.error = '';
        try {
            const live = await fetchInviteTest(tid, undefined, undefined, true, this.requestScope);
            if (token !== this.token) return;
            if (!live.data.success || !live.data.data) throw new Error('实时查询失败');
            this.target.liveResult = live.data.data;
            if (live.stale) {
                this.stale = true;
                showToastSafely(this.getUIContext().getPromptAction(), '实时查询失败，当前显示缓存的邀测状态');
                return;
            }
            showToastSafely(this.getUIContext().getPromptAction(), '已获取最新邀测状态');
            await this.loadDetail(true);
        } catch (error) {
            if (token === this.token) this.error = (error as Error).message || '实时刷新失败';
        } finally {
            if (token === this.token) this.loading = false;
        }
    }

    private async copyText(text: string, label: string): Promise<void> {
        if (!text) return;
        try {
            const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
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
            showToastSafely(this.getUIContext().getPromptAction(), '无法打开该链接，已可点击复制');
        }
    }

    private hasSecondarySections(): boolean {
        return !!((this.detail && this.detail.links.length > 0) ||
            (this.detail && this.detail.sibling_tasks.length > 0) ||
            (this.target.liveResult && this.target.liveResult.other_versions.length > 0) ||
            (this.detail && this.detail.history.length > 0));
    }

    @Builder
    private summaryCard(): void {
        if (this.effectiveAppName() || this.effectiveTaskId()) {
            Column({ space: 12 }) {
                Row({ space: 12 }) {
                    AppIcon({ iconUrl: this.effectiveIcon(), proxyViaMiaomiao: true, iconSize: 56 })
                    Column({ space: 4 }) {
                        Text(this.effectiveAppName()).fontSize(18).fontWeight(FontWeight.Bold)
                            .fontColor($r('app.color.v3_text_primary')).maxLines(2)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        Text(inviteStatusLabel(this.effectiveStatus()))
                            .fontSize(12).fontWeight(FontWeight.Medium)
                            .fontColor(this.statusColor(this.effectiveStatus()))
                            .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                            .borderRadius(8).backgroundColor($r('app.color.v3_surface_alt'))
                        Text(`App ID：${this.effectiveAppId() || '-'}`)
                            .fontSize(12).fontColor($r('app.color.v3_text_secondary'))
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                }.width('100%')
                if (this.detail?.summary.version_name || this.target.liveResult?.app_info?.version_name || this.target.appTestResult?.app_info?.version_name) {
                    Text(`版本：${this.detail?.summary.version_name || this.target.liveResult?.app_info?.version_name || this.target.appTestResult?.app_info?.version_name}` +
                        `${(this.detail?.summary.build || this.target.liveResult?.app_info?.build) ? ' · Build ' + (this.detail?.summary.build || this.target.liveResult?.app_info?.build) : ''}`)
                        .fontSize(13).fontColor($r('app.color.v3_text_primary')).width('100%')
                }
                if (this.detail?.summary.start_time || this.detail?.summary.end_time) {
                    Text(`测试时间：${this.detail?.summary.start_time ? formatDateTime(this.detail.summary.start_time) : '-'} → ${this.detail?.summary.end_time ? formatDateTime(this.detail.summary.end_time) : '-'}`)
                        .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
                }
                if ((this.detail?.summary.device_types?.length ?? 0) > 0) {
                    Text(`支持设备：${this.detail!.summary.device_types.join(' / ')}`)
                        .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
                }
                if (this.detail?.summary.test_desc || this.target.liveResult?.app_info?.test_desc || this.target.appTestResult?.app_info?.test_desc) {
                    Text(this.detail?.summary.test_desc || this.target.liveResult?.app_info?.test_desc || this.target.appTestResult?.app_info?.test_desc || '')
                        .fontSize(13).lineHeight(20).fontColor($r('app.color.v3_text_secondary')).width('100%')
                }
                Row({ space: 8 }) {
                    if (this.effectiveJoinUrl()) {
                        Button('加入测试', { stateEffect: false }).layoutWeight(1).height(40).borderRadius(12)
                            .fontColor(Color.White).backgroundColor($r('app.color.diff_content'))
                            .shadow(pressSurfaceShadow(this.interaction.pressedKey === 'join-test'))
                            .scale({ x: this.interaction.pressedKey === 'join-test' ? 0.97 : 1,
                                y: this.interaction.pressedKey === 'join-test' ? 0.97 : 1 })
                            .visualEffect(pressVisualEffect(this.interaction.pressedKey === 'join-test',
                                hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
                            .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === 'join-test'))

                            .onTouch((event: TouchEvent): void => this.interaction.touch('join-test', event))
                            .onClick((): void => {
                                this.interaction.activate('join-test');
                                this.openExternal(this.effectiveJoinUrl());
                            })
                            .accessibilityText('打开应用市场加入测试')
                    }
                    if (this.effectiveAppId()) {
                        Button('正式详情', { stateEffect: false }).height(40).fontSize(13)
                            .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'formal-detail'))
                            .onTouch((event: TouchEvent): void => this.interaction.touch('formal-detail', event))
                            .onClick((): void => {
                                this.interaction.activate('formal-detail');
                                openDiscoveryApp(this.pageStack, {
                                    appId: this.effectiveAppId(),
                                    packageName: this.detail?.summary.listed_pkg_name || undefined,
                                });
                            })
                            .accessibilityText('打开正式应用市场详情页')
                    }
                    if (this.effectiveTaskId()) {
                        Button('复制ID', { stateEffect: false }).height(40).fontSize(13)
                            .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'copy-tid'))
                            .onTouch((event: TouchEvent): void => this.interaction.touch('copy-tid', event))
                            .onClick((): void => {
                                this.interaction.activate('copy-tid');
                                this.copyText(this.effectiveTaskId(), '任务 ID');
                            })
                            .accessibilityText('复制邀测任务 ID')
                    }
                }.width('100%')
            }
            .width('100%').padding(16).borderRadius(18)
            .backgroundColor($r('app.color.v3_surface'))
            .border({ width: 1, color: $r('app.color.nd_card_border') })
            .alignItems(HorizontalAlign.Start)
        }
    }

    @Builder
    private secondarySections(): void {
        if (this.detail && this.detail.links.length > 0) {
            Column({ space: 8 }) {
                Text('已收录入口链接').fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.v3_text_primary')).width('100%')
                ForEach(this.detail.links, (link: StoredInviteLink) => {
                    Row({ space: 8 }) {
                        Column({ space: 2 }) {
                            Text(link.link_type).fontSize(12).fontWeight(FontWeight.Medium).fontColor($r('app.color.diff_content'))
                            Text(link.normalized_url).fontSize(12).fontColor($r('app.color.v3_text_secondary'))
                                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                        Button('复制', { stateEffect: false }).height(30).fontSize(12)
                            .attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === `copy-link-${link.id}`))
                            .onTouch((event: TouchEvent): void => this.interaction.touch(`copy-link-${link.id}`, event))
                            .onClick((): void => {
                                this.interaction.activate(`copy-link-${link.id}`);
                                this.copyText(link.normalized_url, '链接');
                            })
                            .accessibilityText(`复制${link.link_type}链接`)
                    }
                    .width('100%').padding(10).borderRadius(10).backgroundColor($r('app.color.v3_surface_alt'))
                    .onClick((): void => { this.openExternal(link.normalized_url); })
                }, (link: StoredInviteLink) => `${link.id}`)
            }
            .width('100%').padding(16).borderRadius(18)
            .backgroundColor($r('app.color.v3_surface'))
            .border({ width: 1, color: $r('app.color.nd_card_border') })
        }
        if (this.detail && this.detail.sibling_tasks.length > 0) {
            Column({ space: 8 }) {
                Text('同应用关联任务').fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.v3_text_primary')).width('100%')
                ForEach(this.detail.sibling_tasks, (sibling: StoredInviteSiblingTask) => {
                    Row({ space: 8 }) {
                        Column({ space: 2 }) {
                            Text(`版本 ${sibling.version_name || sibling.task_id}`).fontSize(13).fontWeight(FontWeight.Medium)
                                .fontColor($r('app.color.v3_text_primary'))
                            Text(`同步 ${formatDateTime(sibling.last_synced_at)}`).fontSize(11).fontColor($r('app.color.v3_text_secondary'))
                        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                        Text(inviteStatusLabel(sibling.status)).fontSize(11).fontColor(this.statusColor(sibling.status))
                    }
                    .width('100%').padding(10).borderRadius(10).backgroundColor($r('app.color.v3_surface_alt'))
                    .onClick((): void => {
                        this.interaction.activate(`sibling-${sibling.task_id}`);
                        openInviteDetail(this.pageStack, { taskId: sibling.task_id });
                    })
                    .accessibilityText(`查看关联任务版本${sibling.version_name}`)
                }, (sibling: StoredInviteSiblingTask) => sibling.task_id)
            }
            .width('100%').padding(16).borderRadius(18)
            .backgroundColor($r('app.color.v3_surface'))
            .border({ width: 1, color: $r('app.color.nd_card_border') })
        }
        if (this.target.liveResult && this.target.liveResult.other_versions.length > 0) {
            Column({ space: 8 }) {
                Text('上游其他测试版本').fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.v3_text_primary')).width('100%')
                ForEach(this.target.liveResult.other_versions, (ver: OtherTestVersion) => {
                    Column({ space: 2 }) {
                        Text(`${ver.version_name || ver.app_name} (${ver.version_code || '-'})`)
                            .fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.v3_text_primary'))
                        if (ver.test_desc) {
                            Text(ver.test_desc).fontSize(12).fontColor($r('app.color.v3_text_secondary')).maxLines(3)
                                .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }
                    }
                    .width('100%').padding(10).borderRadius(10).backgroundColor($r('app.color.v3_surface_alt'))
                    .alignItems(HorizontalAlign.Start)
                }, (ver: OtherTestVersion) => `${ver.task_id}-${ver.version_code}`)
            }
            .width('100%').padding(16).borderRadius(18)
            .backgroundColor($r('app.color.v3_surface'))
            .border({ width: 1, color: $r('app.color.nd_card_border') })
        }
        if (this.detail && this.detail.history.length > 0) {
            Column({ space: 8 }) {
                Text('历史状态快照').fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.v3_text_primary')).width('100%')
                ForEach(this.detail.history, (hist: StoredInviteTaskHistory) => {
                    Row({ space: 8 }) {
                        Column({ space: 2 }) {
                            Text(`${hist.version_name || '-'}${hist.build ? ' · ' + hist.build : ''}`)
                                .fontSize(13).fontColor($r('app.color.v3_text_primary'))
                            Text(formatDateTime(hist.created_at)).fontSize(11).fontColor($r('app.color.v3_text_secondary'))
                        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                        Text(inviteStatusLabel(hist.status)).fontSize(11).fontColor(this.statusColor(hist.status))
                    }.width('100%').padding(10).borderRadius(10).backgroundColor($r('app.color.v3_surface_alt'))
                }, (hist: StoredInviteTaskHistory) => `${hist.id}`)
            }
            .width('100%').padding(16).borderRadius(18)
            .backgroundColor($r('app.color.v3_surface'))
            .border({ width: 1, color: $r('app.color.nd_card_border') })
        }
    }

    @Builder
    private content(): void {
        Column({ space: 14 }) {
            BrowserStatus({ enterSpeed: 2, loading: this.loading, error: this.error, stale: this.stale,
                empty: !this.detail && !this.target.liveResult && !this.target.appTestResult,
                emptyText: '暂无该邀测任务详情', onRetry: (): void => { this.loadDetail(true); } })
            if (this.contentWidth >= 840 && this.hasSecondarySections()) {
                Row({ space: 14 }) {
                    Column() { this.summaryCard() }.layoutWeight(4)
                    Column({ space: 12 }) { this.secondarySections() }.layoutWeight(6)
                }.width('100%').alignItems(VerticalAlign.Top)
            } else if (this.contentWidth >= 840) {
                Column() { this.summaryCard() }.width('100%').constraintSize({ maxWidth: 760 })
            } else {
                this.summaryCard()
                this.secondarySections()
            }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .onAreaChange((_old: Area, area: Area): void => { this.contentWidth = Number(area.width); })
    }

    build() {
        MarketPageFrame({
            resetKey: this.effectiveTaskId(),
            title: this.effectiveAppName(),
            subtitle: '邀测任务详情',
            busy: this.loading,
            menuProvider: (_busy: boolean): HdsNavigationMenuItemOptions[] => [
                { content: { label: '实时刷新状态', icon: $r('sys.symbol.arrow_clockwise'), isEnabled: !this.loading && this.effectiveTaskId().length > 0,
                    action: (): void => { this.interaction.activate('live-refresh'); this.refreshLive(); } } },
            ],
            content: (): void => { this.content(); },
            onShown: (): void => this.shown(),
        })
    }
}
