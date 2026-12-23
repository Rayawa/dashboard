import { common, Want } from '@kit.AbilityKit';
import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { curves, LengthMetrics, PromptAction } from '@kit.ArkUI';
import {
  hdsEffect,
  HdsNavDestination,
  HdsNavDestinationTitleMode,
  ScrollEffectType,
} from '@kit.UIDesignKit';
import { APP_VERSION, CONTENT_MAX_WIDTH, mainPage } from '../../config/constants';
import { popPathSafely } from '../../ui/navigation/safeNavigation';
import { showToastSafely } from '../../ui/feedback/safeUi';
import { vibration } from '../../utils/device/vibration';
import { cancelStaggerEnterAnimation, pageTransition, startStaggerEnterAnimation } from '../../ui/animation/motion';
import { pressLightFieldFilter, pressVisualEffect } from '../../ui/theme/visualEffects';
import KnockShareGuideCard, { CardRes } from '../../components/sharing/KnockShareGuideCard';
import { scrollByAxis } from '../../ui/interaction/scroll';
import {
  HDS_MATERIAL_LEVEL_GENTLE,
  HDS_MATERIAL_TYPE_ADAPTIVE,
  HDS_TITLE_SIZE_SMALL,
  SUPPORTS_HARMONY_API_23,
} from '../../config/platformCompatibility';

const TUTORIAL_COLUMN_BREAKPOINT = 840;
const SHARE_ROW_BREAKPOINT = 680;
const QUERY_IMAGE_RATIO = 1216 / 1893;

@Component
export struct TutorialPage {
  @Consume('pageStack') pageStack: NavPathStack;
  @StorageLink('vibrationLevel') vibrationLevel: number = 1;
  @StorageLink('immersiveMaterialLevel') immersiveMaterialLevel: number = HDS_MATERIAL_LEVEL_GENTLE;
  @StorageLink('applicationActive') private applicationActive: boolean = true;
  @State private pageVisible: boolean = true;
  private prompt: PromptAction = this.getUIContext().getPromptAction();
  private scroller: Scroller = new Scroller();
  @State private pressedCard: string = '';
  @State private contentWidth: number = 0;
  @State private shareContentWidth: number = 0;
  @State private animStep: number = 0;
  private enterAnimationPending: boolean = true;
  private enterAnimationTimers: number[] = [];
  private readonly cardSwiperResourcesPhone: CardRes[] = [{
    text: '打开碰一碰分享后，按系统提示将两台设备靠近即可发送。',
    rawfilePrefix: 'knock_share_guide/knock_share_guide_phone_',
    framesCount: 128,
    startDelay: 50,
    stopDelay: 500,
  }];

  private startPageAnimationForEntry(totalSteps: number): void {
    if (!this.enterAnimationPending) return;
    this.enterAnimationPending = false;
    cancelStaggerEnterAnimation(this.enterAnimationTimers);
    this.animStep = 0;
    this.enterAnimationTimers = startStaggerEnterAnimation(this.getUIContext(), totalSteps, (step: number): void => {
      this.animStep = step;
    });
  }

  aboutToAppear(): void {
    this.enterAnimationPending = true;
    this.animStep = 0;
  }

  private enterStep(narrowStep: number, wideStep: number): number {
    return this.contentWidth >= TUTORIAL_COLUMN_BREAKPOINT ? wideStep : narrowStep;
  }

  aboutToDisappear(): void {
    cancelStaggerEnterAnimation(this.enterAnimationTimers);
    this.enterAnimationTimers = [];
  }

  private updatePressed(key: string, pressed: boolean): void {
    this.pressedCard = pressed ? key : '';
  }

  private async openProjectSite(): Promise<void> {
    if (this.vibrationLevel > 0) vibration.dotVibration();
    try {
      showToastSafely(this.prompt, '正在跳转…', 500, 'Tutorial');
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await context.startAbility({
        action: 'ohos.want.action.viewData',
        entities: ['entity.system.browsable'],
        uri: mainPage.toString(),
      } as Want);
    } catch (error) {
      const businessError = error as BusinessError;
      console.error('[Dashboard][pages/more/TutorialPage][ERROR]', `打开项目网站失败: ${businessError.message}`);
      showToastSafely(this.prompt, '打开项目网站失败', 1000, 'Tutorial');
    }
  }

  private async copyContact(content: string, label: string): Promise<void> {
    if (this.vibrationLevel > 0) vibration.dotVibration();
    try {
      const pasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, content);
      await pasteboard.getSystemPasteboard().setData(pasteData);
      showToastSafely(this.prompt, `已复制${label}`, 1600, 'Tutorial');
    } catch (error) {
      console.error('[Dashboard][pages/more/TutorialPage][ERROR]', `复制${label}失败: ${JSON.stringify(error)}`);
      showToastSafely(this.prompt, '复制失败', 1600, 'Tutorial');
    }
  }

  @Builder
  private bullet(text: string): void {
    Row({ space: 8 }) {
      Text('•').fontSize(16).fontColor($r('app.color.diff_content'))
      Text(text)
        .fontSize(13)
        .lineHeight(20)
        .fontColor($r('app.color.v3_text_secondary'))
        .layoutWeight(1)
        .accessibilityText(text)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  private featureItem(title: string, detail: string): void {
    Row({ space: 12 }) {
      Text(title)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.diff_content'))
        .width(76)
      Text(detail)
        .fontSize(13)
        .lineHeight(20)
        .fontColor($r('app.color.v3_text_secondary'))
        .layoutWeight(1)
        .accessibilityText(`${title}，${detail}`)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .padding({ top: 9, bottom: 9 })
  }

  @Builder
  private shareMethod(number: string, title: string, detail: string): void {
    Row({ space: 10 }) {
      Text(number)
        .fontSize(12)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .textAlign(TextAlign.Center)
        .width(24)
        .height(24)
        .borderRadius(12)
        .backgroundColor($r('app.color.diff_content'))
      Column({ space: 2 }) {
        Text(title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.v3_text_primary'))
        Text(detail)
          .fontSize(12)
          .lineHeight(18)
          .fontColor($r('app.color.v3_text_secondary'))
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  private contactRow(title: string, name: string, detail: string, copyContent: string, label: string): void {
    Row({ space: 10 }) {
      Column({ space: 1 }) {
        Text(title)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.v3_text_primary'))
        Text(`${name} · ${detail}`)
          .fontSize(12)
          .lineHeight(17)
          .fontColor($r('app.color.v3_text_secondary'))
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      Text('复制').fontSize(12).fontColor($r('app.color.diff_content'))
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 7, bottom: 7 })
    .borderRadius(10)
    .backgroundColor($r('app.color.v3_surface_alt'))
    .scale({ x: this.pressedCard === `contact-${title}` ? 0.98 : 1,
      y: this.pressedCard === `contact-${title}` ? 0.98 : 1 })
    .animation({ duration: 120, curve: Curve.EaseOut })
    .onTouch((event: TouchEvent): void => {
      if (event.type === TouchType.Down) this.updatePressed(`contact-${title}`, true);
      else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.updatePressed(`contact-${title}`, false);
      }
    })
    .onClick((): void => {
      this.copyContact(copyContent, label);
    })
    .accessibilityGroup(true)
    .accessibilityText(`${title}，${name}，${detail}，点击复制${label}`)
  }

  @Builder
  private appIntroductionCard(): void {
    Column({ space: 9 }) {
      Text('应用介绍')
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.diff_content'))
      Text('欢迎来到Dashboard应用看板')
        .fontSize(17).fontWeight(FontWeight.Medium).fontColor($r('app.color.v3_text_primary'))
      Text('Dashboard应用看板用于查询应用的 SDK、版本、分类、评分等公开信息，帮助你快速了解单个应用及整体应用信息。')
        .fontSize(14).lineHeight(22).fontColor($r('app.color.v3_text_primary'))
      Text(`当前版本 ${APP_VERSION}`).fontSize(12).fontColor($r('app.color.v3_text_secondary'))
      Text('打开项目网站')
        .fontSize(13)
        .fontColor($r('app.color.diff_content'))
        .decoration({ type: TextDecorationType.Underline, color: $r('app.color.diff_content') })
        .padding({ top: 3, bottom: 3 })
        .onClick(() => this.openProjectSite())
        .accessibilityText('打开Dashboard项目网站')
      Text('应用信息来自公开网络，仅供参考，实际信息请以原始发布页面为准。')
        .fontSize(12)
        .lineHeight(18)
        .fontColor($r('app.color.v3_accent_red'))
        .width('100%')
        .padding(8)
        .borderRadius(10)
        .backgroundColor($r('app.color.v3_warning_bg'))
      Divider()
        .color($r('app.color.border'))
        .margin({ top: 2, bottom: 2 })
        .accessibilityText('应用介绍与联系方式分隔线')
      Text('联系我们')
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.diff_content'))
        .width('100%')
      Text('使用中遇到问题、发现信息异常，或对功能有任何建议，都可以通过邮件联系我们。点击下方条目即可复制邮箱。')
        .fontSize(13)
        .lineHeight(20)
        .fontColor($r('app.color.v3_text_primary'))
        .width('100%')
      this.contactRow('用户群聊', 'Harmony Dashboard 官方交流群', 'QQ群 757273833', '757273833', '群号')
      this.contactRow('主要负责人', '清霁·Rayawa', 'rayawa.work@outlook.com',
        'rayawa.work@outlook.com', '邮箱')
      this.contactRow('项目负责人', 'shenjack', '3695888@qq.com', '3695888@qq.com', '邮箱')
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(14)
    .borderRadius(16)
    .backgroundColor($r('app.color.v3_surface'))
    .border({ width: 1, color: $r('app.color.nd_card_border') })
    .scale({ x: this.pressedCard === 'intro' ? 0.985 : 1, y: this.pressedCard === 'intro' ? 0.985 : 1 })
    .animation({ duration: 130, curve: curves.springMotion(0.35, 0.9) })
    .visualEffect(pressVisualEffect(this.pressedCard === 'intro', hdsEffect.PointLightIlluminatedType.BORDER))
    .compositingFilter(pressLightFieldFilter(this.pressedCard === 'intro'))
    .onTouch((event: TouchEvent): void => {
      if (event.type === TouchType.Down) this.updatePressed('intro', true);
      else if (event.type === TouchType.Up || event.type === TouchType.Cancel) this.updatePressed('intro', false);
    })
    .opacity(this.animStep >= this.enterStep(1, 1) ? 1 : 0)
    .translate({ y: this.animStep >= this.enterStep(1, 1) ? 0 : 20 })
    .accessibilityGroup(false).accessibilityLevel('no')
    .accessibilityText('应用介绍')
  }

  @Builder
  private appFeaturesCard(): void {
    Column({ space: 4 }) {
      Text('应用功能')
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.diff_content')).width('100%')
      Text('SDK、版本、分类、评分等公开信息都集中在Dashboard应用看板中。')
        .fontSize(14).lineHeight(21).fontColor($r('app.color.v3_text_primary')).width('100%')
        .margin({ bottom: 5 })
      this.featureItem('首页', '查看应用数量、开发者与专题规模、实时同步状态，以及最近收录的应用。')
      Divider().color($r('app.color.v3_chart_grid'))
      this.featureItem('概况', '通过目标 SDK、最低 SDK、评分分布和 API 版本历史了解整体应用结构。')
      Divider().color($r('app.color.v3_chart_grid'))
      this.featureItem('榜单专题', '浏览口碑、下载、评分、每日记录和开发者排行，以及精选专题与分类增长数据。')
      Divider().color($r('app.color.v3_chart_grid'))
      this.featureItem('邀请测试', '浏览已收录的邀测应用与任务状态，支持解析、投稿邀测链接并实时刷新进度。')
      Divider().color($r('app.color.v3_chart_grid'))
      this.featureItem('应用详情', '查看应用的版本、开发者、下载量、评分、截图与介绍，并追踪下载与评分趋势。')
      Divider().color($r('app.color.v3_chart_grid'))
      this.featureItem('应用总表', '在底栏打开「详情」，切换到「总表」。可按应用类型、分类和开发者筛选，使用高级组合搜索查找应用，也可输入页码跳转。')
      Divider().color($r('app.color.v3_chart_grid'))
      this.featureItem('开发者', '从首页开发者排行或应用详情进入开发者应用页。用标题栏搜索本开发者的应用、切换排序或收藏开发者，下拉刷新列表，底部可输入页码跳转。')
      Divider().color($r('app.color.v3_chart_grid'))
      this.featureItem('收藏', '在应用详情点星标，或长按应用选择「添加到收藏」。收藏页可通过右上角「管理收藏」进入管理页面，并切换应用和开发者、全选或批量取消收藏。收藏列表支持横滑取消收藏、长按多选与拖动排序，双指缩放可切换 2、3 或 4 列。')
      Divider().color($r('app.color.v3_chart_grid'))
      this.featureItem('专题与榜单', '在专题中浏览收录的应用。在口碑榜切换统计周期和筛选条件，并在当前榜单中搜索应用。长按应用可直接分享或收藏。')
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%').padding(16).borderRadius(16)
    .backgroundColor($r('app.color.v3_surface'))
    .border({ width: 1, color: $r('app.color.nd_card_border') })
    .scale({ x: this.pressedCard === 'features' ? 0.985 : 1,
      y: this.pressedCard === 'features' ? 0.985 : 1 })
    .animation({ duration: 130, curve: curves.springMotion(0.35, 0.9) })
    .visualEffect(pressVisualEffect(this.pressedCard === 'features', hdsEffect.PointLightIlluminatedType.BORDER))
    .compositingFilter(pressLightFieldFilter(this.pressedCard === 'features'))
    .onTouch((event: TouchEvent): void => {
      if (event.type === TouchType.Down) this.updatePressed('features', true);
      else if (event.type === TouchType.Up || event.type === TouchType.Cancel) this.updatePressed('features', false);
    })
    .opacity(this.animStep >= this.enterStep(2, 1) ? 1 : 0)
    .translate({ y: this.animStep >= this.enterStep(2, 1) ? 0 : 20 })
    .accessibilityGroup(false).accessibilityLevel('no')
    .accessibilityText('应用功能')
  }

  @Builder
  private queryImage(title: string, imageResource: Resource, accessibility: string): void {
    Column({ space: 8 }) {
      Image(imageResource)
        .width('100%')
        .aspectRatio(QUERY_IMAGE_RATIO)
        .objectFit(ImageFit.Cover)
        .borderRadius(9)
        .border({ width: 1, color: $r('app.color.border') })
        .accessibilityText(accessibility)
      Text(title)
        .fontSize(12).lineHeight(18).fontColor($r('app.color.v3_text_secondary'))
        .textAlign(TextAlign.Center).width('100%')
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  private queryCard(): void {
    Column({ space: 10 }) {
      Text('查询功能')
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.diff_content')).width('100%')
      Text('Dashboard应用看板既支持浏览全量应用，也支持通过明确目标快速找到某一款应用。')
        .fontSize(14).lineHeight(21).fontColor($r('app.color.v3_text_primary')).width('100%')
      this.bullet('在“总表”中查看全部已收录应用，并按应用类型、名称、分类、标签、开发者或自定义高级条件组合筛选。')
      this.bullet('支持粘贴华为邀测链接、AppTest 短链、任务 ID 或专题链接，快速解析并投稿收录。')
      this.bullet('想定向检索时，可以使用应用内顶部搜索栏，也可以通过系统分享入口将应用或邀测链接发送至本应用。')
      Row({ space: 10 }) {
        this.queryImage('应用内顶部搜索栏', $r('app.media.submit_app'), '应用内顶部搜索栏查询示意图')
        this.queryImage('从应用图标或应用市场分享', $r('app.media.submit_store'), '从应用图标或应用市场分享查询示意图')
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%').padding(16).borderRadius(16)
    .backgroundColor($r('app.color.v3_surface'))
    .border({ width: 1, color: $r('app.color.nd_card_border') })
    .scale({ x: this.pressedCard === 'query' ? 0.985 : 1, y: this.pressedCard === 'query' ? 0.985 : 1 })
    .animation({ duration: 130, curve: curves.springMotion(0.35, 0.9) })
    .visualEffect(pressVisualEffect(this.pressedCard === 'query', hdsEffect.PointLightIlluminatedType.BORDER))
    .compositingFilter(pressLightFieldFilter(this.pressedCard === 'query'))
    .onTouch((event: TouchEvent): void => {
      if (event.type === TouchType.Down) this.updatePressed('query', true);
      else if (event.type === TouchType.Up || event.type === TouchType.Cancel) this.updatePressed('query', false);
    })
    .opacity(this.animStep >= this.enterStep(3, 2) ? 1 : 0)
    .translate({ y: this.animStep >= this.enterStep(3, 2) ? 0 : 20 })
    .accessibilityGroup(false).accessibilityLevel('no')
    .accessibilityText('查询功能')
  }

  @Builder
  private knockShareBlock(): void {
    Column({ space: 8 }) {
      Text('碰一碰分享')
        .fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.v3_text_primary')).width('100%')
      KnockShareGuideCard({ active: this.applicationActive && this.pageVisible, cardSwiperResources: this.cardSwiperResourcesPhone })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  @Builder
  private airShareBlock(): void {
    Column({ space: 8 }) {
      Text('隔空传送分享')
        .fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.v3_text_primary')).width('100%')
      Text('选择隔空传送并按画面提示完成手势，即可把当前网页或应用详情卡片发送到附近设备。')
        .fontSize(12).lineHeight(18).fontColor($r('app.color.v3_text_secondary')).width('100%')
      Image($r('app.media.grasp'))
        .width('100%')
        .aspectRatio(400 / 267)
        .constraintSize({ maxWidth: 400, maxHeight: 267 })
        .objectFit(ImageFit.Contain)
        .borderRadius(10)
        .border({ width: 1, color: $r('app.color.border') })
        .accessibilityText('隔空传送分享操作示意图')
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  @Builder
  private shareGuides(): void {
    if (this.shareContentWidth >= SHARE_ROW_BREAKPOINT) {
      Row({ space: 14 }) {
        Column() { this.knockShareBlock() }
          .layoutWeight(1)
          .constraintSize({ minWidth: 320 })
        Column() { this.airShareBlock() }.layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    } else {
      Column({ space: 14 }) {
        this.knockShareBlock()
        this.airShareBlock()
      }
      .width('100%')
    }
  }

  @Builder
  private shareCard(): void {
    Column({ space: 11 }) {
      Text('分享功能')
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.diff_content')).width('100%')
      Text('S站可从「我的 → 友情链接」打开。网页和应用详情页都支持分享。你可以根据接收方和设备选择下面三种方式。')
        .fontSize(14).lineHeight(21).fontColor($r('app.color.v3_text_primary')).width('100%')
      this.shareMethod('1', '点击分享按钮', '点击页面右上角的分享按钮，通过系统分享面板发送。')
      this.shareMethod('2', '碰一碰分享', '让支持该能力的两台设备靠近，按系统提示完成分享。')
      this.shareMethod('3', '隔空传送分享', '选择附近设备并完成手势，把当前内容直接发送给对方。')
      this.shareGuides()
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%').padding(16).borderRadius(16)
    .backgroundColor($r('app.color.v3_surface'))
    .border({ width: 1, color: $r('app.color.nd_card_border') })
    .scale({ x: this.pressedCard === 'share' ? 0.985 : 1, y: this.pressedCard === 'share' ? 0.985 : 1 })
    .animation({ duration: 130, curve: curves.springMotion(0.35, 0.9) })
    .visualEffect(pressVisualEffect(this.pressedCard === 'share', hdsEffect.PointLightIlluminatedType.BORDER))
    .compositingFilter(pressLightFieldFilter(this.pressedCard === 'share'))
    .onTouch((event: TouchEvent): void => {
      if (event.type === TouchType.Down) this.updatePressed('share', true);
      else if (event.type === TouchType.Up || event.type === TouchType.Cancel) this.updatePressed('share', false);
    })
    .onAreaChange((_oldValue: Area, newValue: Area): void => {
      this.shareContentWidth = Number(newValue.width) - 32;
    })
    .opacity(this.animStep >= this.enterStep(4, 3) ? 1 : 0)
    .translate({ y: this.animStep >= this.enterStep(4, 3) ? 0 : 20 })
    .accessibilityGroup(false).accessibilityLevel('no')
    .accessibilityText('分享功能')
  }

  @Builder
  private narrowTutorialContent(): void {
    Scroll(this.scroller) {
      Column({ space: 16 }) {
        Blank().height(100).width('100%')
        this.appIntroductionCard()
        this.appFeaturesCard()
        this.queryCard()
        this.shareCard()
        Blank().height(32).width('100%')
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
    .accessibilityText('可滚动的应用使用教程')
  }

  @Builder
  private wideTutorialContent(): void {
    Row({ space: 16 }) {
      Column() {
        Blank().height(80).width('100%')
        Column() {
          this.appIntroductionCard()
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }
      .layoutWeight(4)
      .height('100%')
      .accessibilityGroup(false).accessibilityLevel('no')
      .accessibilityText('固定显示的应用介绍与联系方式')

      Divider()
        .vertical(true)
        .height('100%')
        .color($r('app.color.border'))
        .accessibilityText('教程介绍与功能说明分隔线')

      Scroll(this.scroller) {
        Column({ space: 16 }) {
          Blank().height(100).width('100%')
          this.appFeaturesCard()
          this.queryCard()
          this.shareCard()
          Blank().height(32).width('100%')
        }
        .width('100%')
      }
      .layoutWeight(6)
      .height('100%')
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .accessibilityText('可独立滚动的教程右栏')
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16 })
    .constraintSize({ maxWidth: CONTENT_MAX_WIDTH })
    .alignItems(VerticalAlign.Top)
  }

  build() {
    HdsNavDestination() {
      Column() {
        if (this.contentWidth >= TUTORIAL_COLUMN_BREAKPOINT) {
          this.wideTutorialContent()
        } else {
          this.narrowTutorialContent()
        }
      }
      .backgroundColor($r('app.color.backcolor'))
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Center)
      .onAreaChange((_oldValue: Area, newValue: Area): void => {
        const nextWidth = Number(newValue.width);
        this.contentWidth = nextWidth;
        this.startPageAnimationForEntry(nextWidth >= TUTORIAL_COLUMN_BREAKPOINT ? 3 : 4);
      })
    }
    .onHidden((): void => { this.pageVisible = false; })
      .onShown((): void => { this.pageVisible = true; })
      .titleMode(HdsNavDestinationTitleMode.MINI)
    .onAxisEvent((event: AxisEvent): void => scrollByAxis(this.scroller, event))
    .transition(pageTransition())
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    .onBackPressed(() => {
      if (this.vibrationLevel > 0) vibration.backVibration();
      popPathSafely(this.pageStack, 'pages/more/TutorialPage');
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
            titleStyle: {
              mainTitleColor: $r('sys.color.font_primary'), subTitleColor: $r('sys.color.font_secondary'),
            },
            menuStyle: {
              backgroundColor: $r('sys.color.comp_background_tertiary'), iconColor: $r('sys.color.icon_primary'),
            },
            backIconStyle: {
              backgroundColor: $r('sys.color.comp_background_tertiary'), iconColor: $r('sys.color.icon_primary'),
            },
          },
        },
        scrollEffectStyle: {
          backgroundStyle: { backgroundColor: Color.Transparent },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('sys.color.font_primary'), subTitleColor: $r('sys.color.font_secondary'),
            },
            menuStyle: {
              backgroundColor: $r('sys.color.comp_background_tertiary'), iconColor: $r('sys.color.icon_primary'),
            },
            backIconStyle: {
              backgroundColor: $r('sys.color.comp_background_tertiary'), iconColor: $r('sys.color.icon_primary'),
            },
          },
        },
        systemMaterialEffect: SUPPORTS_HARMONY_API_23 ? {
          materialType: HDS_MATERIAL_TYPE_ADAPTIVE,
          materialLevel: this.immersiveMaterialLevel,
        } : undefined,
      },
      content: {
        title: {
          mainTitle: '教程',
          mainTitleSize: SUPPORTS_HARMONY_API_23 ? HDS_TITLE_SIZE_SMALL : undefined,
        },
        backIcon: {
          action: () => {
            if (this.vibrationLevel > 0) vibration.backVibration();
            popPathSafely(this.pageStack, 'pages/more/TutorialPage');
          },
        },
      },
    })
    .accessibilityText('教程导航页')
  }
}

@Builder
export function TutorialPageBuilder(): void {
  TutorialPage()
}
