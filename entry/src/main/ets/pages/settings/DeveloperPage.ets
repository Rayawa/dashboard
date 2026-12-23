import { deviceInfo } from '@kit.BasicServicesKit';
import {
  hdsEffect,
  HdsNavDestination,
  HdsNavDestinationTitleMode,
  ScrollEffectType
} from '@kit.UIDesignKit';
import {
  APP_BUILD_NUMBER,
  APP_BUNDLE_NAME,
  APP_VERSION,
  CONTENT_MAX_WIDTH,
  CONTINUATION_MIN_VERSION,
  DEFAULT_SHOW_DISCOVERY_QUERY_TOOLS,
  DEFAULT_VIBRATION_LEVEL,
  customUserAgent,
} from '../../config/constants';
import { curves, LengthMetrics } from '@kit.ArkUI';
import { pageTransition } from '../../ui/animation/motion';
import { pressLightFieldFilter, pressVisualEffect } from '../../ui/theme/visualEffects';
import { scrollByAxis } from '../../ui/interaction/scroll';
import { setShowDiscoveryQueryTools } from '../../services/storage/storage';
import { vibration } from '../../utils/device/vibration';
import {
  DEVICE_CHIP_TYPE,
  HDS_MATERIAL_LEVEL_GENTLE,
  HDS_MATERIAL_TYPE_ADAPTIVE,
  HDS_TITLE_SIZE_SMALL,
  SUPPORTS_HARMONY_API_23,
} from '../../config/platformCompatibility';

interface DeveloperField {
  label: string;
  value: string;
}

@Component
export struct DeveloperPage {
  @StorageLink('immersiveMaterialLevel') private immersiveMaterialLevel: number = HDS_MATERIAL_LEVEL_GENTLE;
  @StorageLink('vibrationLevel') private vibrationLevel: number = DEFAULT_VIBRATION_LEVEL;
  @StorageLink('showDiscoveryQueryTools') private showDiscoveryQueryTools: boolean = DEFAULT_SHOW_DISCOVERY_QUERY_TOOLS;
  @State private pressedField: string = '';
  @State private contentWidth: number = 0;
  private scroller: Scroller = new Scroller();
  private appFields(): DeveloperField[] {
    return [
      { label: '应用版本', value: APP_VERSION },
      { label: '内部构建号', value: String(APP_BUILD_NUMBER) },
      { label: '最低接续版本', value: CONTINUATION_MIN_VERSION },
      { label: 'Bundle Name', value: APP_BUNDLE_NAME },
      { label: 'Custom User-Agent', value: customUserAgent },
    ];
  }

  private deviceFields(): DeveloperField[] {
    return [
      { label: '系统版本', value: deviceInfo.osFullName },
      { label: '增量版本', value: deviceInfo.incrementalVersion },
      { label: 'SDK API', value: String(deviceInfo.sdkApiVersion) },
      { label: '发行版 API', value: String(deviceInfo.distributionOSApiVersion) },
      { label: '产品型号', value: `${deviceInfo.productModel} / ${deviceInfo.productModelAlias}` },
      { label: '软硬件型号', value: `${deviceInfo.softwareModel} / ${deviceInfo.hardwareModel}` },
      { label: '设备类型', value: deviceInfo.deviceType },
      { label: '市场名称', value: deviceInfo.marketName },
      { label: '芯片型号', value: DEVICE_CHIP_TYPE },
    ];
  }

  private fields(): DeveloperField[] {
    return this.appFields().concat(this.deviceFields());
  }

  @Builder
  private fieldsCard(fields: DeveloperField[], title?: string): void {
    Column({ space: 8 }) {
      if (title) {
        Text(title)
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.diff_content'))
          .width('100%')
          .padding({ left: 4 })
      }
      Column() {
        ForEach(fields, (field: DeveloperField, index: number) => {
          Column({ space: 5 }) {
            Text(field.label)
              .fontSize(12)
              .fontColor($r('app.color.diff_content'))
              .width('100%')
            Text(field.value || '-')
              .fontSize(14)
              .fontColor($r('app.color.v3_text_primary'))
              .width('100%')
              .copyOption(CopyOptions.LocalDevice)
          }
          .width('100%')
          .padding(14)
          .scale({ x: this.pressedField === field.label ? 0.99 : 1,
            y: this.pressedField === field.label ? 0.99 : 1 })
          .animation({ duration: 130, curve: curves.springMotion(0.35, 0.9) })
          .visualEffect(pressVisualEffect(this.pressedField === field.label,
            hdsEffect.PointLightIlluminatedType.BORDER, 5, 96))
          .compositingFilter(pressLightFieldFilter(this.pressedField === field.label))
          .onTouch((event: TouchEvent): void => {
            if (event.type === TouchType.Down) this.pressedField = field.label;
            else if (event.type === TouchType.Up || event.type === TouchType.Cancel) this.pressedField = '';
          })
          .accessibilityGroup(true)
          .accessibilityText(`${field.label}，${field.value || '未知'}`)
          if (index < fields.length - 1) {
            Divider()
              .color($r('app.color.v3_chart_grid'))
              .margin({ left: 14, right: 14 })
              .accessibilityText('开发者信息分隔线')
          }
        }, (field: DeveloperField) => field.label)
      }
      .width('100%')
      .borderRadius(16)
      .backgroundColor($r('app.color.v3_surface'))
      .border({ width: 1, color: $r('app.color.nd_card_border') })
      .clip(true)
      .accessibilityText(title || '开发者信息列表')
    }.width('100%')
  }

  @Builder
  private optionsCard(): void {
    Column({ space: 8 }) {
      Text('功能开关')
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.diff_content'))
        .width('100%')
        .padding({ left: 4 })
      Column() {
        Row({ space: 12 }) {
          Column({ space: 4 }) {
            Text('显示发现页应用查询工具')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.v3_text_primary'))
              .width('100%')
            Text('开启后在发现页底部显示应用隐私查询、穿戴应用查询与实时应用元数据')
              .fontSize(12)
              .lineHeight(18)
              .fontColor($r('app.color.v3_text_secondary'))
              .width('100%')
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Toggle({ type: ToggleType.Switch, isOn: this.showDiscoveryQueryTools })
            .selectedColor($r('app.color.diff_content'))
            .onChange((isOn: boolean): void => {
              if (this.showDiscoveryQueryTools === isOn) return;
              this.showDiscoveryQueryTools = isOn;
              if (this.vibrationLevel > 0) vibration.dotVibration();
              setShowDiscoveryQueryTools(isOn).catch((error: Error): void => {
                console.error('[Dashboard][pages/settings/DeveloperPage][ERROR]',
                  `保存发现页查询工具开关失败: ${error.message}`);
              });
            })
            .accessibilityText(`显示发现页应用查询工具，当前${this.showDiscoveryQueryTools ? '已开启' : '已关闭'}`)
        }
        .width('100%')
        .padding(14)
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .borderRadius(16)
      .backgroundColor($r('app.color.v3_surface'))
      .border({ width: 1, color: $r('app.color.nd_card_border') })
      .clip(true)
      .accessibilityText('开发者功能开关列表')
    }.width('100%')
  }

  build() {
    HdsNavDestination() {
      Scroll(this.scroller) {
        Column({ space: 12 }) {
          Blank().height(100).width('100%')
          Text('用于控制实验性开关，并诊断设备适配、网络请求标识与版本信息。')
            .fontSize(13)
            .lineHeight(20)
            .fontColor($r('app.color.v3_text_secondary'))
            .width('100%')
            .accessibilityText('开发者选项说明')
          this.optionsCard()
          if (this.contentWidth >= 840) {
            Row({ space: 14 }) {
              Column() {
                this.fieldsCard(this.appFields(), '应用与构建信息')
              }.layoutWeight(5)
              Column() {
                this.fieldsCard(this.deviceFields(), '系统与设备信息')
              }.layoutWeight(5)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
          } else {
            this.fieldsCard(this.fields())
          }
          Blank().height(40)
        }
        .width('100%')
        .constraintSize({ maxWidth: this.contentWidth >= 840 ? CONTENT_MAX_WIDTH : Math.min(CONTENT_MAX_WIDTH, 900) })
        .padding({ left: 14, right: 14 })
      }
      .width('100%')
      .height('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .backgroundColor($r('app.color.background'))
      .onAreaChange((_old: Area, area: Area): void => { this.contentWidth = Number(area.width); })
      .accessibilityText('可滚动的开发者页面')
    }
    .onAxisEvent((event: AxisEvent): void => scrollByAxis(this.scroller, event))
    .titleBar({
      style: {
        scrollEffectOpts: {
          enableScrollEffect: false,
          scrollEffectType: ScrollEffectType.GRADIENT_BLUR,
          blurEffectiveStartOffset: LengthMetrics.vp(0),
          blurEffectiveEndOffset: LengthMetrics.vp(20),
        },
        originalStyle: {
          backgroundStyle: {
            backgroundColor: Color.Transparent,
          },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('sys.color.font_primary'),
            },
            menuStyle: {
              backgroundColor: $r('sys.color.comp_background_tertiary'),
              iconColor: $r('sys.color.icon_primary'),
            },
          },
        },
        scrollEffectStyle: {
          backgroundStyle: {
            backgroundColor: Color.Transparent,
          },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('sys.color.font_primary'),
            },
            menuStyle: {
              backgroundColor: $r('sys.color.comp_background_tertiary'),
              iconColor: $r('sys.color.icon_primary'),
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
          mainTitle: '开发者选项',
          mainTitleSize: SUPPORTS_HARMONY_API_23 ? HDS_TITLE_SIZE_SMALL : undefined,
        },
      },
    })
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .transition(pageTransition())
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    .accessibilityText('开发者选项导航页')
  }
}
