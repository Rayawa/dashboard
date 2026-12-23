import { showAppEntryActions } from '../../ui/interaction/AppEntryActions';
import {
  hdsEffect,
  HdsListItemCard,
  HdsNavDestination,
  HdsNavDestinationTitleMode,
  IconSize,
  PrefixCustomBuilder,
  PrefixIcon,
  ScrollEffectType,
  SuffixCustomBuilder
} from '@kit.UIDesignKit';
import { vibration } from '../../utils/device/vibration';
import { curves, LengthMetrics, PromptAction, TextModifier } from '@kit.ArkUI';
import {
  AGstatisticsURL,
  CONTENT_MAX_WIDTH,
  dztapURL,
  EGUI_URL,
  FANGZHOU_URL,
  GETRACE_URL,
  HapStoreURL,
  LIST_ITEM_DIVIDER_HORIZONTAL_MARGIN,
  LIST_ITEM_PREFIX_MARGIN,
  LIST_ITEM_SUFFIX_MARGIN,
  LIST_PAGE_HORIZONTAL_PADDING,
  LIST_SECTION_CONTENT_GAP,
  LIST_SECTION_DIVIDER_VERTICAL_MARGIN,
  LIST_SECTION_SPACING,
  LIST_SECTION_TITLE_START_PADDING,
  NEXTStoreURL,
  OpenStoreURL,
  PAPER_TALK_URL,
  PROJECT_HOME_URL,
  ROUTE_APP_DETAIL,
  ROUTE_WEB_PAGE,
  SBaseURL,
  SUBSCRIPTION_ATOMIC_URL,
  SUBSCRIPTION_URL,
  T_DASHBOARD_URL,
  WEB_PAGE_FRIEND_LINK_TOP_INSET,
} from '../../config/constants';
import { common, Want } from '@kit.AbilityKit';
import { popPathSafely, pushPathSafely } from '../../ui/navigation/safeNavigation';
import { showToastSafely } from '../../ui/feedback/safeUi';
import { cancelStaggerEnterAnimation, pageTransition, startStaggerEnterAnimation } from '../../ui/animation/motion';
import { pressLightFieldFilter, pressVisualEffect } from '../../ui/theme/visualEffects';
import { WebPageParams } from '../web/WebPage';
import { AppRouteTarget } from '../../models/types';
import { scrollByAxis } from '../../ui/interaction/scroll';
import {
  HDS_MATERIAL_LEVEL_GENTLE,
  HDS_MATERIAL_TYPE_ADAPTIVE,
  HDS_TITLE_SIZE_SMALL,
  SUPPORTS_HARMONY_API_23,
} from '../../config/platformCompatibility';

interface LinkConfig {
  icon: Resource;
  url: string;
  title: string;
  opensExternal: boolean;
  detailPackageName?: string;
  roundedIcon?: boolean;
}

@Component
struct FriendLinksPage {
  @Consume('pageStack') pageStack: NavPathStack;
  private prompt: PromptAction = this.getUIContext().getPromptAction();
  @StorageLink('vibrationLevel') vibrationLevel: number = 1;
  @StorageLink('immersiveMaterialLevel') immersiveMaterialLevel: number = HDS_MATERIAL_LEVEL_GENTLE;
  private isExiting: boolean = false;
  @State private warningPressed: boolean = false;
  @State private animStep: number = 0;
  @State private contentWidth: number = 0;
  private scroller: Scroller = new Scroller();
  private enterAnimationTimers: number[] = [];

  private startPageAnimation(): void {
    cancelStaggerEnterAnimation(this.enterAnimationTimers);
    this.animStep = 0;
    this.enterAnimationTimers = startStaggerEnterAnimation(this.getUIContext(), 5, (step: number): void => {
      this.animStep = step;
    });
  }

  aboutToDisappear(): void {
    cancelStaggerEnterAnimation(this.enterAnimationTimers);
    this.enterAnimationTimers = [];
  }

  private async openExternal(site: LinkConfig): Promise<void> {
    if (this.vibrationLevel > 0) vibration.dotVibration();
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await context.startAbility({
        action: 'ohos.want.action.viewData',
        entities: ['entity.system.browsable'],
        uri: site.url,
      } as Want);
    } catch (error) {
      console.error('[Dashboard][pages/more/FriendLinksPage][ERROR]',
        `打开外部链接${site.title}失败: ${JSON.stringify(error)}`);
      showToastSafely(this.prompt, `无法打开${site.title}`, 1800, 'Friend');
    }
  }

  @State private projectSites: LinkConfig[] = [
    { icon: $r('app.media.app_icon'), url: PROJECT_HOME_URL.toString(), title: '项目网站首页', opensExternal: false,
      roundedIcon: true },
    { icon: $r('app.media.app_icon'), url: SBaseURL.toString(), title: 'S站', opensExternal: false,
      roundedIcon: true },
    { icon: $r('app.media.app_icon'), url: EGUI_URL.toString(), title: 'Egui', opensExternal: true,
      roundedIcon: true },
    { icon: $r('app.media.app_icon'), url: T_DASHBOARD_URL.toString(), title: 'T站', opensExternal: false,
      roundedIcon: true },
  ];
  @State private friendApps: LinkConfig[] = [
    { icon: $r('app.media.jide'), url: GETRACE_URL.toString(), title: '迹得', opensExternal: false,
      detailPackageName: 'cn.biandangroup.getrace' },
    { icon: $r('app.media.subscription'), url: SUBSCRIPTION_URL.toString(), title: '记得订阅', opensExternal: false,
      detailPackageName: 'com.xxtstudio.accountDL' },
    { icon: $r('app.media.subscriptionAtomic'), url: SUBSCRIPTION_ATOMIC_URL.toString(),
      title: '记得订阅（元服务）', opensExternal: false,
      detailPackageName: 'com.atomicservice.6917600885144283966' },
    { icon: $r('app.media.zhiyu'), url: PAPER_TALK_URL.toString(), title: '纸语', opensExternal: false,
      detailPackageName: 'com.my.papertalk' },
  ];
  @State private friendSites: LinkConfig[] = [
    { icon: $r('app.media.HapStore'), url: HapStoreURL.toString(), title: 'Hap资源站', opensExternal: false },
    { icon: $r('app.media.dztap'), url: dztapURL.toString(), title: '应用荟萃', opensExternal: false },
    { icon: $r('app.media.OpenStore'), url: OpenStoreURL.toString(), title: 'Open Store', opensExternal: false },
    { icon: $r('app.media.NEXTStore'), url: NEXTStoreURL.toString(), title: 'NEXT Store', opensExternal: false },
    { icon: $r('app.media.globe'), url: FANGZHOU_URL.toString(), title: '方舟网', opensExternal: false },
  ];
  @State private otherSites: LinkConfig[] = [
    { icon: $r('app.media.globe'), url: AGstatisticsURL.toString(), title: 'AppGallery统计数据',
      opensExternal: false },
  ];

  @Builder
  private roundedPrefixIcon(icon: Resource): void {
    Image(icon)
      .width(24)
      .height(24)
      .borderRadius(6)
      .objectFit(ImageFit.Cover)
  }

  @Builder
  private rightSuffix(): void {
    Image($r('app.media.right'))
      .width(20)
      .height(20)
      .objectFit(ImageFit.Contain)
      .accessibilityText('进入')
  }

  @Builder
  private externalSuffix(): void {
    Image($r('app.media.share'))
      .width(20)
      .height(20)
      .objectFit(ImageFit.Contain)
      .accessibilityText('直接打开外部链接')
  }

  @Builder linkListItem(site: LinkConfig) {
    Column() {
      HdsListItemCard({
        prefixItem: site.roundedIcon ? new PrefixCustomBuilder(() => {
          this.roundedPrefixIcon(site.icon)
        }) : new PrefixIcon({
          iconSize: IconSize.SYSTEM_ICON,
          iconValue: { image: site.icon },
        }),
        textItem: {
          primaryText: {
            text: site.title,
            modifier: new TextModifier()
              .fontSize(16)
              .fontColor($r('app.color.v3_text_primary')),
          },
        },
        suffixItem: site.opensExternal ? new SuffixCustomBuilder(() => {
          this.externalSuffix()
        }) : new SuffixCustomBuilder(() => {
          this.rightSuffix()
        }),
        onClick: () => {
          if (site.detailPackageName) {
            if (this.vibrationLevel > 0) vibration.dotVibration();
            const target: AppRouteTarget = { packageName: site.detailPackageName };
            pushPathSafely(this.pageStack, ROUTE_APP_DETAIL, target, 'pages/more/FriendLinksPage');
            return;
          }
          if (site.opensExternal) {
            this.openExternal(site);
            return;
          }
          if (this.vibrationLevel > 0) vibration.dotVibration();
          const params: WebPageParams = {
            url: site.url,
            title: site.title,
            contentInsetTop: WEB_PAGE_FRIEND_LINK_TOP_INSET,
          };
          pushPathSafely(this.pageStack, ROUTE_WEB_PAGE, params, 'pages/more/FriendLinksPage');
        },
        cardHeight: 54,
        cardBackgroundColor: $r('app.color.v3_surface'),
        cardBorderRadius: 0,
        hoverBorderRadius: 12,
        cardPrefixMargin: LIST_ITEM_PREFIX_MARGIN,
        cardSuffixMargin: LIST_ITEM_SUFFIX_MARGIN,
        accessibilityOptions: {
          accessibilityText: site.detailPackageName ? `查看${site.title}应用详情` :
            (site.opensExternal ? `直接打开外部链接${site.title}` : `预览${site.title}`),
        },
      })
    }
    .width('100%')
    .gesture(site.detailPackageName ? LongPressGesture().onAction((): void => {
      showAppEntryActions(this.getUIContext(), { appId: '', packageName: site.detailPackageName || '',
        name: site.title, iconUrl: '' });
    }) : undefined)
  }

  @Builder
  private linkList(sites: LinkConfig[], label: string): void {
    Column() {
      ForEach(sites, (site: LinkConfig, index: number) => {
        this.linkListItem(site)
        if (index < sites.length - 1) {
          Divider()
            .color($r('app.color.v3_chart_grid'))
            .margin({
              left: LIST_ITEM_DIVIDER_HORIZONTAL_MARGIN,
              right: LIST_ITEM_DIVIDER_HORIZONTAL_MARGIN,
            })
            .accessibilityText(`${label}分隔线`)
        }
      }, (item: LinkConfig) => item.title + item.url)
    }
    .width('100%')
    .borderRadius(16)
    .backgroundColor($r('app.color.v3_surface'))
    .shadow({ radius: 8, color: $r('app.color.v3_shadow'), offsetY: 2 })
    .clip(true)
    .accessibilityGroup(true)
    .accessibilityText(label)
  }

  @Builder
  private linkSection(title: string, sites: LinkConfig[], enterStep: number): void {
    Column({ space: LIST_SECTION_CONTENT_GAP }) {
      Text(title)
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.diff_content'))
        .width('100%')
        .padding({ left: LIST_SECTION_TITLE_START_PADDING })
        .accessibilityText(title)
      this.linkList(sites, title)
    }
    .width('100%')
    .opacity(this.animStep >= enterStep ? 1 : 0)
    .translate({ y: this.animStep >= enterStep ? 0 : 20 })
  }

  @Builder
  private warningCard(): void {
    Column(){
      Text("重要提示：\n您正在访问友情链接")
        .fontWeight(700)
        .fontSize(20)
        .fontColor($r('app.color.v3_accent_red'))
      Text("友情链接内网站展示的任何内容均与Dashboard应用看板无关；\n" +
        "Dashboard应用看板项目组不负责维护友情链接内容。")
        .fontWeight(600)
        .fontSize(15)
        .margin({ top: 15 })
        .textAlign(TextAlign.Start)
    }.borderWidth(0.5)
    .borderColor($r("app.color.border"))
    .backgroundColor($r("app.color.v3_surface"))
    .borderRadius(16)
    .shadow({ radius: 8, color: $r('app.color.v3_shadow'), offsetX: 0, offsetY: 2 })
    .width("100%")
    .alignItems(HorizontalAlign.Start).padding(15)
    .scale({ x: this.warningPressed ? 0.985 : 1, y: this.warningPressed ? 0.985 : 1 })
    .animation({ duration: 130, curve: curves.springMotion(0.35, 0.9) })
    .visualEffect(pressVisualEffect(
      this.warningPressed, hdsEffect.PointLightIlluminatedType.BORDER))
    .compositingFilter(pressLightFieldFilter(this.warningPressed))
    .onTouch((event: TouchEvent): void => {
      if (event.type === TouchType.Down) this.warningPressed = true;
      else if (event.type === TouchType.Up || event.type === TouchType.Cancel) this.warningPressed = false;
    })
    .opacity(this.animStep >= 1 ? 1 : 0)
    .translate({ y: this.animStep >= 1 ? 0 : 20 })
  }

  @Builder
  private allLinkSections(): void {
    this.linkSection('Dashboard应用看板项目组站点', this.projectSites, 2)

    Divider()
      .margin({
        top: LIST_SECTION_DIVIDER_VERTICAL_MARGIN,
        bottom: LIST_SECTION_DIVIDER_VERTICAL_MARGIN,
      })
      .color($r("app.color.border"))
      .accessibilityText('项目组站点与友链应用分隔线')

    this.linkSection('使用Dashboard应用看板信息的应用', this.friendApps, 3)

    Divider()
      .margin({
        top: LIST_SECTION_DIVIDER_VERTICAL_MARGIN,
        bottom: LIST_SECTION_DIVIDER_VERTICAL_MARGIN,
      })
      .color($r("app.color.border"))
      .accessibilityText('友链应用与友链站点分隔线')

    this.linkSection('使用Dashboard应用看板信息的站点', this.friendSites, 4)

    Divider()
      .margin({
        top: LIST_SECTION_DIVIDER_VERTICAL_MARGIN,
        bottom: LIST_SECTION_DIVIDER_VERTICAL_MARGIN,
      })
      .color($r("app.color.border"))
      .accessibilityText('友链站点与其他站点分隔线')

    this.linkSection('其他站点', this.otherSites, 5)
  }

  build() {
    HdsNavDestination() {
      Stack() {
        if (this.contentWidth >= 840) {
          Column() {
            Row({ space: 16 }) {
              Scroll() {
                Column() {
                  this.warningCard()
                }
                .width('100%')
                .constraintSize({ minHeight: '100%' })
                .justifyContent(FlexAlign.Center)
                .padding({ top: 100, bottom: 32 })
              }
              .layoutWeight(4)
              .height('100%')
              .scrollBar(BarState.Off)
              .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })

              Divider()
                .vertical(true)
                .height('100%')
                .color($r('app.color.border'))
                .accessibilityText('重要提示与友情链接列表分隔线')

              Scroll(this.scroller) {
                Column({ space: LIST_SECTION_SPACING }) {
                  Blank().height(100)
                  this.allLinkSections()
                  Blank().height(32).width('100%')
                }
                .width('100%')
                .padding({ bottom: 30 })
              }
              .layoutWeight(6)
              .height('100%')
              .scrollBar(BarState.Off)
              .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
            }
            .width('100%')
            .height('100%')
            .constraintSize({ maxWidth: CONTENT_MAX_WIDTH })
            .padding({ left: LIST_PAGE_HORIZONTAL_PADDING, right: LIST_PAGE_HORIZONTAL_PADDING })
            .alignItems(VerticalAlign.Top)
          }
          .width('100%')
          .height('100%')
          .alignItems(HorizontalAlign.Center)
          .backgroundColor($r('app.color.background'))
        } else {
          Scroll(this.scroller) {
            Column({ space: LIST_SECTION_SPACING }) {
              Blank().height(100)
              this.warningCard()

              Divider()
                .margin({
                  top: LIST_SECTION_DIVIDER_VERTICAL_MARGIN,
                  bottom: LIST_SECTION_DIVIDER_VERTICAL_MARGIN,
                })
                .color($r("app.color.border"))
                .accessibilityText('重要提示与项目组站点分隔线')

              this.allLinkSections()
              Blank().height(20).width('100%')
            }
            .width('100%')
            .constraintSize({ maxWidth: CONTENT_MAX_WIDTH })
            .padding({
              left: LIST_PAGE_HORIZONTAL_PADDING,
              right: LIST_PAGE_HORIZONTAL_PADDING,
              bottom: 30,
            })
          }
          .height("100%")
          .width("100%")
          .align(Alignment.Top)
          .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
          .backgroundColor($r("app.color.background"))
        }
      }
      .height("100%")
      .width("100%")
      .backgroundColor($r("app.color.background"))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .onAreaChange((_old: Area, area: Area): void => { this.contentWidth = Number(area.width); })
      .onAppear((): void => this.startPageAnimation())
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .onAxisEvent((event: AxisEvent): void => scrollByAxis(this.scroller, event))
    .transition(pageTransition())
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    .onBackPressed(() => {
      if (this.isExiting) {
        return true;
      }
      if(this.vibrationLevel > 0) vibration.backVibration()
      this.isExiting = true;
      popPathSafely(this.pageStack, 'pages/more/FriendLinksPage');
      return true;
    })
    .titleBar({
      style: {
        scrollEffectOpts: {
          enableScrollEffect: false,
          scrollEffectType: ScrollEffectType.GRADIENT_BLUR,
          blurEffectiveStartOffset: LengthMetrics.vp(0),
          blurEffectiveEndOffset: LengthMetrics.vp(20),
        },
        originalStyle: {
          backgroundStyle: { backgroundColor: Color.Transparent },
          contentStyle: {
            titleStyle: { mainTitleColor: $r("sys.color.font_primary"), subTitleColor: $r("sys.color.font_secondary") },
            menuStyle: { backgroundColor: $r("sys.color.comp_background_tertiary"), iconColor: $r("sys.color.icon_primary") },
            backIconStyle: { backgroundColor: $r("sys.color.comp_background_tertiary"), iconColor: $r("sys.color.icon_primary") },
          },
        },
        scrollEffectStyle: {
          backgroundStyle: { backgroundColor: Color.Transparent },
          contentStyle: {
            titleStyle: { mainTitleColor: $r("sys.color.font_primary"), subTitleColor: $r("sys.color.font_secondary") },
            menuStyle: { backgroundColor: $r("sys.color.comp_background_tertiary"), iconColor: $r("sys.color.icon_primary") },
            backIconStyle: { backgroundColor: $r("sys.color.comp_background_tertiary"), iconColor: $r("sys.color.icon_primary") },
          },
        },
        systemMaterialEffect: SUPPORTS_HARMONY_API_23 ? {
          materialType: HDS_MATERIAL_TYPE_ADAPTIVE,
          materialLevel: this.immersiveMaterialLevel
        } : undefined
      },
      content: {
        title: {
          mainTitle: "友情链接",
          mainTitleSize: SUPPORTS_HARMONY_API_23 ? HDS_TITLE_SIZE_SMALL : undefined,
        },
        backIcon: {
          action: () => {
            if (this.isExiting) return;
            if(this.vibrationLevel > 0) vibration.backVibration()
            this.isExiting = true;
            popPathSafely(this.pageStack, 'pages/more/FriendLinksPage');
          },
        },
      },
    })
    .accessibilityText('友情链接导航页');

  }
}

@Builder
export function FriendPageBuilder(){
  FriendLinksPage()
}
