import { showToastSafely } from '../../ui/feedback/safeUi';
import { DiscoveryEnter } from './DiscoveryEnter';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';
import { DiscoveryButtonStyle } from '../../ui/theme/DiscoveryTheme';
@Component
export struct BrowserStatus {
    @Prop enterSpeed: number = 1;
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @Prop loading: boolean = false;
    @Prop error: string = '';
    @Prop stale: boolean = false;
    @Prop empty: boolean = false;
    @Prop emptyText: string = '暂无数据';
    onRetry: () => void = (): void => {};
    aboutToDisappear(): void { this.interaction.dispose(); }
    @Builder
    private body(): void {
        Column({ space: 10 }) {
            if (this.loading) { LoadingProgress().width(32).height(32).color($r('app.color.diff_content')).accessibilityText('正在加载数据') }
            if (this.error) {
                Text(this.error).fontColor($r('app.color.v3_accent_red')).fontSize(14)
                Button('重试', { stateEffect: false }).attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'discovery-0'))
                    .onTouch((event: TouchEvent): void => this.interaction.touch('discovery-0', event)).onClick((): void => { this.interaction.activate('discovery-0'); this.onRetry(); })
            } else if (this.empty && !this.loading) {
                Text(this.emptyText).fontSize(14).fontColor($r('app.color.v3_text_secondary'))
            }
            if (this.stale) {
                Text('网络不可用，当前显示离线缓存').fontSize(12).fontColor($r('app.color.v3_text_secondary'))
            }
        }.width('100%')
    }
    build() {
        DiscoveryEnter({ order: 0, speed: this.enterSpeed, content: (): void => { this.body(); } })
    }
}
@Component
export struct BrowserPagination {
    @Prop enterSpeed: number = 1;
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @Prop page: number = 1;
    @Prop total: number = 0;
    @Prop pageSize: number = 20;
    @Prop loading: boolean = false;
    @Prop allowJump: boolean = false;
    @State private pageInput: string = '';
    onPage: (page: number) => void = (): void => {};
    aboutToDisappear(): void { this.interaction.dispose(); }
    private jump(): void {
        if (this.loading) return;
        const page = Number(this.pageInput);
        const last = Math.max(1, Math.ceil(this.total / this.pageSize));
        this.interaction.activate('jump');
        if (!Number.isInteger(page) || page < 1 || page > last) {
            showToastSafely(this.getUIContext().getPromptAction(), `请输入 1–${last} 之间的页码`);
            return;
        }
        this.pageInput = '';
        if (page !== this.page) this.onPage(page);
    }

    @Builder
    private buttons(): void {
        Row({ space: 12 }) {
            Button('上一页', { stateEffect: false }).attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'discovery-1'))
                    .onTouch((event: TouchEvent): void => this.interaction.touch('discovery-1', event)).enabled(!this.loading && this.page > 1)
                .onClick((): void => { this.interaction.activate('discovery-1'); this.onPage(this.page - 1); })
            Text(`${this.page} / ${Math.max(1, Math.ceil(this.total / this.pageSize))} 页 · 共 ${this.total} 条`)
                .fontSize(12).fontColor($r('app.color.v3_text_secondary')).layoutWeight(1).textAlign(TextAlign.Center)
            Button('下一页', { stateEffect: false }).attributeModifier(new DiscoveryButtonStyle(this.interaction.pressedKey === 'discovery-2'))
                    .onTouch((event: TouchEvent): void => this.interaction.touch('discovery-2', event)).enabled(!this.loading && this.page * this.pageSize < this.total)
                .onClick((): void => { this.interaction.activate('discovery-2'); this.onPage(this.page + 1); })
        }.width('100%')
    }
    @Builder
    private body(): void {
        Column({ space: 10 }) {
            this.buttons()
            if (this.allowJump && this.total > this.pageSize) {
                Row({ space: 8 }) {
                    TextInput({ placeholder: '输入页码', text: this.pageInput })
                        .type(InputType.Number).enterKeyType(EnterKeyType.Go).layoutWeight(1)
                        .onChange((value: string): void => { this.pageInput = value; })
                        .onSubmit((): void => this.jump()).accessibilityText('输入要跳转的页码')
                    Button('跳转').enabled(!this.loading).onClick((): void => this.jump())
                }.width('100%').constraintSize({ maxWidth: 320 })
            }
        }.width('100%')
    }

    build() {
        DiscoveryEnter({ order: 0, speed: this.enterSpeed, content: (): void => { this.body(); } })
    }
}
