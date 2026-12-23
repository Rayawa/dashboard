import { CollectionList } from '../../components/collection/CollectionList';
import { BrowserStatus } from '../../components/discovery/BrowserControls';
import { getLocalCollection, removeCollectedItems, reorderCollectedItems, updateFollowedDeveloperCount } from '../../services/storage/storage';
import { fetchAppsQuery } from '../../services/api/MarketApi';
import { RequestScope } from '../../services/cache/CachedRequest';
import { collectionExpression } from '../../domain/discovery/DiscoveryQuery';
import { EmptyState } from '../../components/common/EmptyState';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';
import { showToastSafely } from '../../ui/feedback/safeUi';
import { CONTENT_MAX_WIDTH } from '../../config/constants';
import type { SavedApp, FollowedDeveloper } from '../../models/types';

@Component
export struct CollectionPage {
    @Link @Watch('resetScroll') selectedIndexes: number[];
    @Link managing: boolean;
    @Prop @Watch('onActiveChanged') active: boolean = false;
    @Prop @Watch('scrollToTop') scrollToTopVersion: number = 0;
    @State private apps: SavedApp[] = [];
    @State private developers: FollowedDeveloper[] = [];
    @State private loading: boolean = false;
    @State private error: string = '';
    private scroller: Scroller = new Scroller();
    private token: number = 0;
    private alive: boolean = false;

    @State private saving: boolean = false;
    @State private confirming: boolean = false;
    @State private selectedApps: string[] = [];
    @State private selectedDevelopers: string[] = [];
    @State private contentWidth: number = 0;
    @State private columnOverride: number = 0;
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    private countsScope: RequestScope = new RequestScope();

    aboutToAppear(): void {
        this.alive = true;
        if (this.active) this.load();
    }
    aboutToDisappear(): void {
        this.alive = false;
        this.token++;
        this.countsScope.cancel();
        this.interaction.dispose();
    }
    private onActiveChanged(): void {
        if (this.active && this.alive) this.load();
        else {
            this.countsScope.cancel();
            this.managing = false;
        }
    }
    private resetScroll(): void {
        try { this.scroller.scrollTo({ xOffset: 0, yOffset: 0 }); }
        catch (_) { /* 首次布局前没有可滚动内容。 */ }
        if (this.active && this.selectedIndexes[0] === 1) this.fillDeveloperCounts(this.token);
        else this.countsScope.cancel();
    }
    private scrollToTop(): void {
        if (this.active) this.scroller.scrollTo({ xOffset: 0, yOffset: 0, animation: { duration: 300 } });
    }

    private busy(): boolean { return this.loading || this.saving || this.confirming; }
    private count(): number { return this.selectedApps.length + this.selectedDevelopers.length; }
    private currentIds(): string[] {
        return this.selectedIndexes[0] === 1 ? this.developers.map((item: FollowedDeveloper) => item.developerId) :
            this.apps.map((item: SavedApp) => item.appId);
    }
    private selectedIds(): string[] { return this.selectedIndexes[0] === 1 ? this.selectedDevelopers : this.selectedApps; }
    private select(id: string): void {
        if (this.busy()) return;
        this.interaction.activate('select');
        const selected = this.selectedIds();
        const next = selected.includes(id) ? selected.filter((value: string) => value !== id) : selected.concat(id);
        if (this.selectedIndexes[0] === 1) this.selectedDevelopers = next;
        else this.selectedApps = next;
    }
    private selectAll(): void {
        if (this.busy()) return;
        this.interaction.activate('all');
        const ids = this.currentIds();
        const next: string[] = this.selectedIds().length === ids.length ? [] : ids;
        if (this.selectedIndexes[0] === 1) this.selectedDevelopers = next;
        else this.selectedApps = next;
    }
    private async load(): Promise<void> {
        const token = ++this.token;
        this.loading = true; this.error = '';
        try {
            const saved = await getLocalCollection();
            if (!this.alive || token !== this.token) return;
            this.apps = saved.apps; this.developers = saved.developers;
            if (this.active && this.selectedIndexes[0] === 1) this.fillDeveloperCounts(token);
            this.selectedApps = this.selectedApps.filter((id: string) => this.apps.some((item: SavedApp) => item.appId === id));
            this.selectedDevelopers = this.selectedDevelopers.filter((id: string) =>
                this.developers.some((item: FollowedDeveloper) => item.developerId === id));
        } catch (_) {
            if (this.alive && token === this.token) this.error = '无法读取收藏，请重试';
        } finally { if (this.alive && token === this.token) this.loading = false; }
    }
    private async removeSelected(): Promise<void> {
        if (this.busy() || this.count() === 0) return;
        this.interaction.activate('remove');
        const apps = this.selectedApps.slice();
        const developers = this.selectedDevelopers.slice();
        this.confirming = true;
        try {
            const result = await this.getUIContext().getPromptAction().showDialog({
                title: '取消收藏', message: `确定取消收藏选中的 ${apps.length + developers.length} 项？`,
                buttons: [{ text: '保留', color: $r('app.color.v3_text_primary') },
                    { text: '取消收藏', color: $r('app.color.v3_accent_red') }],
            });
            if (!this.alive || result.index !== 1) return;
            this.saving = true;
            await removeCollectedItems(apps, developers);
            if (!this.alive) return;
            this.selectedApps = []; this.selectedDevelopers = [];
            showToastSafely(this.getUIContext().getPromptAction(), '取消收藏');
            await this.load();
        } catch (_) {
            if (this.alive && this.saving) showToastSafely(this.getUIContext().getPromptAction(), '取消收藏失败，请重试');
        } finally { if (this.alive) { this.confirming = false; this.saving = false; } }
    }

    private async fillDeveloperCounts(token: number): Promise<void> {
        if (!this.developers.some((item: FollowedDeveloper) => item.appCount === undefined)) return;
        this.countsScope.cancel();
        const scope = new RequestScope();
        this.countsScope = scope;
        for (const developer of this.developers) {
            if (scope.cancelled || token !== this.token) return;
            if (developer.appCount !== undefined) continue;
            try {
                const result = await fetchAppsQuery({ page: 1, pageSize: 1, sort: 'download_count', desc: true },
                    collectionExpression({ title: developer.developerName, developerId: developer.developerId }), scope);
                if (!this.alive || !this.active || token !== this.token || scope !== this.countsScope) return;
                const count = result.data.data?.total_count;
                if (!result.data.success || count === undefined) continue;
                this.developers = this.developers.map((item: FollowedDeveloper): FollowedDeveloper =>
                    item.developerId === developer.developerId ?
                        { developerId: item.developerId, developerName: item.developerName, appCount: count } : item);
                await updateFollowedDeveloperCount(developer.developerId, count);
            } catch (_) { /* 离线时保留已有收藏，在下次浏览时重试。 */ }
        }
    }

    private beginSelection(id: string): void {
        if (this.busy()) return;
        if (!this.managing) {
            this.selectedApps = [];
            this.selectedDevelopers = [];
            this.managing = true;
            this.select(id);
        }
    }

    private finishSelection(): void {
        if (this.busy()) return;
        this.interaction.activate('done');
        this.managing = false;
        this.selectedApps = [];
        this.selectedDevelopers = [];
    }

    private async removeItem(id: string): Promise<void> {
        if (this.busy()) return;
        this.interaction.activate('remove');
        this.saving = true;
        try {
            await removeCollectedItems(this.selectedIndexes[0] === 1 ? [] : [id],
                this.selectedIndexes[0] === 1 ? [id] : []);
            if (!this.alive) return;
            showToastSafely(this.getUIContext().getPromptAction(), '取消收藏');
            await this.load();
        } catch (_) {
            if (this.alive) showToastSafely(this.getUIContext().getPromptAction(), '取消收藏失败，请重试');
        } finally { if (this.alive) this.saving = false; }
    }

    private async moveItem(from: number, to: number): Promise<void> {
        const ids = this.currentIds();
        if (this.busy() || from === to || from < 0 || to < 0 || from >= ids.length || to >= ids.length) return;
        this.saving = true;
        const developers = this.selectedIndexes[0] === 1;
        const id = ids.splice(from, 1)[0];
        ids.splice(to, 0, id);
        if (developers) {
            const next = this.developers.slice();
            next.splice(to, 0, next.splice(from, 1)[0]);
            this.developers = next;
        } else {
            const next = this.apps.slice();
            next.splice(to, 0, next.splice(from, 1)[0]);
            this.apps = next;
        }
        try {
            await reorderCollectedItems(ids, developers);
        } catch (_) {
            if (this.alive) {
                showToastSafely(this.getUIContext().getPromptAction(), '排序保存失败，请重试');
                await this.load();
            }
        } finally { if (this.alive) this.saving = false; }
    }

    private columnsForWidth(width: number): number {
        return width >= 840 ? 4 : width >= 600 ? 3 : 2;
    }

    private columns(): number {
        return this.columnOverride || this.columnsForWidth(this.contentWidth);
    }

    private resize(width: number): void {
        if (this.columnsForWidth(width) !== this.columnsForWidth(this.contentWidth)) this.columnOverride = 0;
        this.contentWidth = width;
    }

    private zoom(scale: number): void {
        if (this.busy() || (scale > 0.85 && scale < 1.15)) return;
        const next = Math.min(4, Math.max(2, this.columns() + (scale < 1 ? 1 : -1)));
        if (next !== this.columns()) {
            this.interaction.activate('zoom');
            this.columnOverride = next;
        }
    }

    @Builder
    private selectionBar(): void {
        Row({ space: 6 }) {
            Button('完成').enabled(!this.busy()).onClick((): void => this.finishSelection())
            Text(`已选 ${this.count()}`).layoutWeight(1).textAlign(TextAlign.Center)
            Button(this.currentIds().length > 0 && this.selectedIds().length === this.currentIds().length ? '取消全选' : '全选')
                .enabled(!this.busy() && this.currentIds().length > 0).onClick((): void => this.selectAll())
            Button('取消收藏').enabled(!this.busy() && this.count() > 0).onClick((): void => { this.removeSelected(); })
        }
        .width('100%').padding({ top: 100, bottom: 6 })
    }

    build() {
        Column() {
            Column() {
                if (this.managing) this.selectionBar()
                if (this.currentIds().length > 0) {
                    CollectionList({ apps: this.apps, developers: this.developers,
                        selectedIndex: this.selectedIndexes[0] ?? 0, managing: this.managing,
                        interactive: !this.busy(), selectedIds: this.selectedIds(), columns: this.columns(),
                        showAppIcon: (Math.min(this.contentWidth, CONTENT_MAX_WIDTH) - 28) / this.columns() >= (this.managing ? 148 : 105),
                        scroller: this.scroller, onSelect: (id: string): void => this.select(id),
                        onManage: (id: string): void => this.beginSelection(id),
                        onRemove: (id: string): void => { this.removeItem(id); },
                        onMove: (from: number, to: number): void => { this.moveItem(from, to); },
                        onPinch: (scale: number): void => this.zoom(scale) })
                } else {
                    Scroll(this.scroller) {
                        Column() {
                            if (this.loading || this.error) {
                                BrowserStatus({ loading: this.loading, error: this.error, onRetry: (): void => { this.load(); } })
                            } else {
                                EmptyState({ message: this.selectedIndexes[0] === 1 ? '暂无收藏的开发者' : '暂无收藏的应用' })
                            }
                        }
                        .width('100%').padding({ top: this.managing ? 12 : 110, bottom: 110 })
                    }
                    .width('100%').layoutWeight(1).align(Alignment.Top).scrollBar(BarState.Auto)
                }
            }
            .width('100%').height('100%').constraintSize({ maxWidth: CONTENT_MAX_WIDTH })
            .padding({ left: 14, right: 14 })
        }
        .width('100%').height('100%').backgroundColor($r('app.color.background'))
        .onAreaChange((_old: Area, area: Area): void => { this.resize(Number(area.width)); })
        .accessibilityText(this.selectedIndexes[0] === 1 ? '收藏的开发者页面' : '收藏的应用页面')
    }
}
