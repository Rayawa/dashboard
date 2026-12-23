import { HdsListItem, HdsSwipeActionOptions } from '@kit.UIDesignKit';
import { AppSummaryRow } from '../discovery/AppSummaryRow';
import { DiscoveryGrid } from '../discovery/DiscoveryGrid';
import { openDiscoveryApp, openAppCollection } from '../../ui/navigation/discoveryNavigation';
import { showAppEntryActions } from '../../ui/interaction/AppEntryActions';
import { scrollByAxis } from '../../ui/interaction/scroll';
import { vibration } from '../../utils/device/vibration';
import type { SavedApp, FollowedDeveloper } from '../../models/types';

@Component
export struct CollectionList {
    @Consume('pageStack') private pageStack: NavPathStack;
    @Prop apps: SavedApp[] = [];
    @Prop developers: FollowedDeveloper[] = [];
    @Prop selectedIndex: number = 0;
    @Prop managing: boolean = false;
    @Prop parentScroll: boolean = false;
    @Prop interactive: boolean = true;
    @Prop selectedIds: string[] = [];
    @Prop columns: number = 2;
    @Prop showAppIcon: boolean = true;
    scroller: Scroller = new Scroller();
    onSelect: (id: string) => void = (): void => {};
    onManage: (id: string) => void = (): void => {};
    onRemove: (id: string) => void = (): void => {};
    onMove: (from: number, to: number) => void = (): void => {};
    onPinch: (scale: number) => void = (): void => {};

    private swipeOptions(id: string): HdsSwipeActionOptions {
        return {
            deleteIconOptions: {
                iconOptions: { enable: this.interactive, accessibilityText: '取消收藏' },
                onAction: (): void => this.onRemove(id),
            },
            fullDeleteOptions: { isFullDelete: true, enableVibration: false,
                onFullDeleteAction: (): void => this.onRemove(id) },
        };
    }

    private async developerMenu(developer: FollowedDeveloper): Promise<void> {
        if (!this.interactive) return;
        vibration.dotVibration();
        try {
            const result = await this.getUIContext().getPromptAction().showActionMenu({
                title: developer.developerName,
                buttons: [{ text: '多选', color: $r('app.color.diff_content') },
                    { text: '取消收藏', color: $r('app.color.v3_accent_red') }],
            });
            if (result.index === 0) this.onManage(developer.developerId);
            if (result.index === 1) this.onRemove(developer.developerId);
        } catch (_) { /* 关闭菜单时保留收藏。 */ }
    }

    @Builder
    private selection(id: string, name: string): void {
        Checkbox()
            .select(this.selectedIds.includes(id)).enabled(this.interactive)
            .selectedColor($r('app.color.diff_content'))
            .onChange((selected: boolean): void => {
                if (selected !== this.selectedIds.includes(id)) this.onSelect(id);
            })
            .accessibilityText(`${this.selectedIds.includes(id) ? '取消选择' : '选择'}${name}`)
    }

    @Builder
    private developerRow(developer: FollowedDeveloper): void {
        Row({ space: 4 }) {
            if (this.managing) this.selection(developer.developerId, developer.developerName)
            AppSummaryRow({ compact: true, showIcon: false, showArrow: false, appActions: false,
                name: developer.developerName,
                subtitle: developer.appCount === undefined ? '应用数量暂不可用' : `${developer.appCount} 款应用`,
                actionLabel: this.managing ? '点击切换选择' : '点击查看',
                onLongPress: this.managing ? undefined : (): void => { this.developerMenu(developer); },
                onOpen: (): void => {
                    if (this.managing) this.onSelect(developer.developerId);
                    else openAppCollection(this.pageStack, { title: developer.developerName,
                        developerId: developer.developerId, developerName: developer.developerName });
                } }).layoutWeight(1)
        }.width('100%').enabled(this.interactive)
    }

    @Builder
    private appRow(app: SavedApp): void {
        Row({ space: 4 }) {
            if (this.managing) this.selection(app.appId, app.name)
            AppSummaryRow({ compact: true, appId: app.appId, packageName: app.packageName,
                name: app.name, iconUrl: app.iconUrl, showIcon: this.showAppIcon,
                subtitle: [app.developerName, app.category].filter(Boolean).join(' · ') || app.packageName || app.appId,
                showArrow: false, appActions: false, actionLabel: this.managing ? '点击切换选择' : '点击查看',
                onLongPress: this.managing ? undefined : (): void => {
                    showAppEntryActions(this.getUIContext(), app, (): void => this.onManage(app.appId),
                        (): void => this.onRemove(app.appId));
                },
                onOpen: (): void => {
                    if (this.managing) this.onSelect(app.appId);
                    else openDiscoveryApp(this.pageStack, { appId: app.appId, packageName: app.packageName });
                } }).layoutWeight(1)
        }.width('100%').enabled(this.interactive)
    }

    @Builder
    private pageGridItems(): void {
        if (this.selectedIndex === 1) {
            ForEach(this.developers, (developer: FollowedDeveloper) => {
                GridCol() {
                    this.developerRow(developer)
                }
            }, (developer: FollowedDeveloper) => developer.developerId)
        } else {
            ForEach(this.apps, (app: SavedApp) => {
                GridCol() {
                    this.appRow(app)
                }
            }, (app: SavedApp) => app.appId)
        }
    }

    @Builder
    private pageRows(): void {
        DiscoveryGrid({ content: (): void => { this.pageGridItems(); } })
    }

    @Builder
    private tabList(): void {
        List({ space: 10, scroller: this.scroller }) {
            if (this.selectedIndex === 1) {
                if (this.managing) {
                    ForEach(this.developers, (developer: FollowedDeveloper) => {
                        ListItem() { this.developerRow(developer) }
                    }, (developer: FollowedDeveloper) => developer.developerId)
                        .onMove(this.interactive ? this.onMove : undefined)
                } else {
                    ForEach(this.developers, (developer: FollowedDeveloper) => {
                        HdsListItem({ customItemBuilder: (): void => { this.developerRow(developer); },
                            swipeActionOptions: this.swipeOptions(developer.developerId) })
                    }, (developer: FollowedDeveloper) => developer.developerId)
                }
            } else {
                if (this.managing) {
                    ForEach(this.apps, (app: SavedApp) => {
                        ListItem() { this.appRow(app) }
                    }, (app: SavedApp) => app.appId)
                        .onMove(this.interactive ? this.onMove : undefined)
                } else {
                    ForEach(this.apps, (app: SavedApp) => {
                        HdsListItem({ customItemBuilder: (): void => { this.appRow(app); },
                            swipeActionOptions: this.swipeOptions(app.appId) })
                    }, (app: SavedApp) => app.appId)
                }
            }
        }
        .lanes(this.columns, 10).width('100%').layoutWeight(1)
        .contentStartOffset(this.managing ? 6 : 100).contentEndOffset(112)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true }).scrollBar(BarState.Auto)
        .onAxisEvent((event: AxisEvent): void => scrollByAxis(this.scroller, event))
        .parallelGesture(PinchGesture({ fingers: 2 }).onActionEnd((event: GestureEvent): void => this.onPinch(event.scale)))
    }

    build() {
        if (this.parentScroll) {
            this.pageRows()
        } else {
            this.tabList()
        }
    }
}
