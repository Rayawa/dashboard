import { hdsEffect } from '@kit.UIDesignKit';
import { formatDateTime, formatDuration, formatExactCount } from '../../utils/format/format';
import type { SyncStatusInfo } from '../../models/types';
import { durationSeconds } from '../../domain/market/SyncStatus';
import { cancelStaggerEnterAnimation, startStaggerEnterAnimation } from '../../ui/animation/motion';
import { pressLightFieldFilter, pressSurfaceShadow, pressVisualEffect } from '../../ui/theme/visualEffects';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';

@Component
export struct SyncStatusCard {
    @Prop @Watch('resetCountdown') status: SyncStatusInfo = {
        is_syncing_all: false,
        total_failed: 0,
        total_inserted: 0,
        total_processed: 0,
        total_skipped: 0,
    };
    @Prop @Watch('startCountdown') active: boolean = true;
    private inViewport: boolean = false;
    private deadline: number = 0;
    @Prop lastUpdated: string = '';
    @Prop live: boolean = false;
    @Prop backendVersion: string = '';
    @Prop compact: boolean = false;
    @State private countdown: number = -1;
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @State private animStep: number = 0;
    private countdownTimer: number = -1;
    private enterAnimationTimers: number[] = [];

    private resetCountdown(): void {
        const value = durationSeconds(this.status.next_sync_countdown);
        this.countdown = value === undefined ? -1 : Math.ceil(value);
        this.deadline = value === undefined ? 0 : Date.now() + value * 1000;
        this.startCountdown();
    }

    private startCountdown(): void {
        if (this.countdownTimer >= 0) clearInterval(this.countdownTimer);
        this.countdownTimer = -1;
        if (!this.active) this.interaction.dispose();
        if (!this.active || !this.inViewport || this.countdown < 0 || this.status.is_syncing_all) return;
        this.countdown = Math.max(0, Math.ceil((this.deadline - Date.now()) / 1000));
        if (this.countdown === 0) return;
        this.countdownTimer = setInterval((): void => {
            this.countdown = Math.max(0, Math.ceil((this.deadline - Date.now()) / 1000));
            if (this.countdown === 0) { clearInterval(this.countdownTimer); this.countdownTimer = -1; }
        }, 1000);
    }

    aboutToAppear(): void {
        this.resetCountdown();
        cancelStaggerEnterAnimation(this.enterAnimationTimers);
        this.animStep = 0;
        this.enterAnimationTimers = startStaggerEnterAnimation(this.getUIContext(), 1, (step: number): void => {
            this.animStep = step;
        });
    }

    aboutToDisappear(): void {
        this.interaction.dispose();
        cancelStaggerEnterAnimation(this.enterAnimationTimers);
        this.enterAnimationTimers = [];
        if (this.countdownTimer >= 0) {
            clearInterval(this.countdownTimer);
            this.countdownTimer = -1;
        }
    }

    private progressTotal(): number {
        const total = Number(this.status.progress?.[1] ?? 0);
        return total > 0 ? total : Math.max(1, this.status.total_processed);
    }

    private progressValue(): number {
        return Math.min(this.progressTotal(), Number(this.status.progress?.[0] ?? this.status.total_processed));
    }

    private remainingSeconds(): number | undefined {
        const elapsed = durationSeconds(this.status.elapsed_time);
        const estimated = durationSeconds(this.status.estimated_total_time);
        if (elapsed === undefined || estimated === undefined) return undefined;
        return Math.max(0, estimated - elapsed);
    }

    private remainingText(): string {
        return this.status.is_syncing_all ? `预计剩余：${formatDuration(this.remainingSeconds())}` :
            `下次同步：${this.countdown >= 0 ? formatDuration(this.countdown) : '等待服务安排'}`;
    }

    private updateText(): string {
        return `最后更新：${formatDateTime(this.lastUpdated)} · ${this.live ? '实时' : '等待实时更新'}`;
    }

    private accessibilitySummary(): string {
        const progress = this.status.is_syncing_all ?
            `，进度 ${formatExactCount(this.progressValue())} / ${formatExactCount(this.progressTotal())}` : '';
        return `同步信息，${this.status.is_syncing_all ? '全量同步中' : '当前未同步'}${progress}，` +
            `已处理 ${formatExactCount(this.status.total_processed)}，新增 ${formatExactCount(this.status.total_inserted)}，` +
            `跳过 ${formatExactCount(this.status.total_skipped)}，失败 ${formatExactCount(this.status.total_failed)}，` +
            `已用时 ${formatDuration(durationSeconds(this.status.elapsed_time))}，预计总耗时 ${formatDuration(durationSeconds(this.status.estimated_total_time))}，` +
            `${this.remainingText()}，${this.updateText()}，后端版本 ${this.backendVersion || '-'}`;
    }

    build() {
        Column({ space: this.compact ? 8 : 11 }) {
            Row() {
                Text('同步信息').fontSize(this.compact ? 17 : 18).fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.v3_text_primary'))
                Blank()
                Text(this.status.is_syncing_all ? '全量同步中' : '等待同步')
                    .fontSize(this.compact ? 12 : 13)
                    .fontColor(this.status.is_syncing_all ?
                        $r('app.color.v3_accent_orange') : $r('app.color.v3_accent_green'))
            }.width('100%')
            if (this.status.is_syncing_all) {
                Progress({ value: this.progressValue(), total: this.progressTotal() })
                    .width('100%').height(6).color($r('app.color.diff_content'))
                    .accessibilityLevel('no')
                Text(`进度 ${formatExactCount(this.progressValue())} / ${formatExactCount(this.progressTotal())}`)
                    .fontSize(12).fontColor($r('app.color.v3_text_secondary')).width('100%')
            }
            GridRow({ columns: 2, gutter: { x: 10, y: this.compact ? 5 : 8 } }) {
                GridCol({ span: 1 }) {
                    Text(`已处理：${formatExactCount(this.status.total_processed)}`)
                        .fontSize(this.compact ? 12 : 13)
                        .fontColor($r('app.color.v3_text_secondary'))
                }
                GridCol({ span: 1 }) {
                    Text(`新增：${formatExactCount(this.status.total_inserted)}`)
                        .fontSize(this.compact ? 12 : 13)
                        .fontColor($r('app.color.v3_text_secondary'))
                }
                GridCol({ span: 1 }) {
                    Text(`跳过：${formatExactCount(this.status.total_skipped)}`)
                        .fontSize(this.compact ? 12 : 13)
                        .fontColor($r('app.color.v3_text_secondary'))
                }
                GridCol({ span: 1 }) {
                    Text(`失败：${formatExactCount(this.status.total_failed)}`)
                        .fontSize(this.compact ? 12 : 13)
                        .fontColor(this.status.total_failed > 0 ?
                            $r('app.color.v3_accent_red') : $r('app.color.v3_text_secondary'))
                }
                GridCol({ span: 1 }) {
                    Text(`已用时：${formatDuration(durationSeconds(this.status.elapsed_time))}`)
                        .fontSize(this.compact ? 12 : 13)
                        .fontColor($r('app.color.v3_text_secondary'))
                }
                GridCol({ span: 1 }) {
                    Text(`预计总耗时：${formatDuration(durationSeconds(this.status.estimated_total_time))}`)
                        .fontSize(this.compact ? 12 : 13)
                        .fontColor($r('app.color.v3_text_secondary'))
                }
            }.width('100%')
            Text(this.remainingText())
                .fontSize(this.compact ? 12 : 13).fontColor($r('app.color.v3_text_primary')).width('100%')
            Divider().color($r('app.color.v3_chart_grid'))
            Text(this.updateText()).fontSize(12)
                .fontColor($r('app.color.v3_text_secondary')).width('100%')
            Text(`后端版本：${this.backendVersion || '-'}`).fontSize(12)
                .fontColor($r('app.color.v3_text_secondary')).width('100%')
        }
        .width('100%').padding(this.compact ? 14 : 18).borderRadius(18)
        .backgroundColor($r('app.color.v3_surface'))
        .border({ width: 1, color: $r('app.color.nd_card_border') })
        .shadow(pressSurfaceShadow(this.interaction.pressedKey === 'sync-card'))
        .scale({ x: this.interaction.pressedKey === 'sync-card' ? 0.985 : 1,
            y: this.interaction.pressedKey === 'sync-card' ? 0.985 : 1 })
        .visualEffect(pressVisualEffect(this.interaction.pressedKey === 'sync-card', hdsEffect.PointLightIlluminatedType.BORDER))
        .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === 'sync-card'))

        .onTouch((event: TouchEvent): void => this.interaction.touch('sync-card', event))
        .opacity(this.animStep >= 1 ? 1 : 0)
        .translate({ y: this.animStep >= 1 ? 0 : 20 })
        .onVisibleAreaChange([0, 0.01], (visible: boolean, ratio: number): void => {
            this.inViewport = visible && ratio > 0;
            this.startCountdown();
        })
        .accessibilityGroup(true)
        .accessibilityText(this.accessibilitySummary())
    }
}
