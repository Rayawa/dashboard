import { hdsEffect, HdsListItemCard, SuffixCustomBuilder } from '@kit.UIDesignKit';
import { TextModifier } from '@kit.ArkUI';
import {
    ADVANCED_SEARCH_FIELDS,
    buildSearchExpression,
    defaultOperatorForField,
    operatorNeedsValue,
    operatorsForField,
} from '../../domain/search/SearchExpression';
import type { SearchFieldOption, SearchOperatorOption } from '../../domain/search/SearchExpression';
import type { SearchCondition, SearchExpression, SearchOperator } from '../../models/types';
import { cancelStaggerEnterAnimation, contentEnterTransition, startStaggerEnterAnimation } from '../../ui/animation/motion';
import { DiscoveryInteraction } from '../../ui/interaction/DiscoveryInteraction';
import { DiscoverySelectStyle } from '../../ui/theme/DiscoveryTheme';
import { pressLightFieldFilter, pressSurfaceShadow, pressVisualEffect } from '../../ui/theme/visualEffects';

/**
 * API 高级查询的可视化编辑器。这里只负责表达式编辑，分页、排序和网络请求由 AppsPage 统一管理。
 */
@Component
export struct AdvancedSearchPanel {
    @Prop active: boolean = false;
    @Prop loading: boolean = false;
    @Prop failed: boolean = false;
    @Prop @Watch('onPanelVisibilityChanged') panelVisible: boolean = true;
    fields: SearchFieldOption[] = ADVANCED_SEARCH_FIELDS;
    customValidator?: (logic: 'and' | 'or', conditions: SearchCondition[]) => string;
    onApply: (expression: SearchExpression) => void = (): void => {};
    onClear: () => void = (): void => {};
    @State private logicIndex: number = 0;
    @State private conditions: SearchCondition[] = [{ key: 'name', op: 'i_like', value: '' }];
    @State private validationMessage: string = '';
    @State private expandedIndex: number = -1;
    @State private draftChanged: boolean = false;
    @State private interaction: DiscoveryInteraction = new DiscoveryInteraction(this.getUIContext());
    @State private animStep: number = 0;
    private enterAnimationTimers: number[] = [];

    private fieldOptions(): SelectOption[] {
        return this.fields.map((item: SearchFieldOption) => ({ value: item.label } as SelectOption));
    }

    private fieldIndex(condition: SearchCondition): number {
        const index = this.fields.findIndex((item: SearchFieldOption) => item.key === condition.key);
        return Math.max(0, index);
    }

    private operatorIndex(condition: SearchCondition): number {
        const index = operatorsForField(condition.key, this.fields).findIndex((item: SearchOperatorOption): boolean =>
            item.op === condition.op);
        return Math.max(0, index);
    }

    private operatorOptions(condition: SearchCondition): SelectOption[] {
        return operatorsForField(condition.key, this.fields).map((item: SearchOperatorOption) =>
            ({ value: item.label } as SelectOption));
    }

    private conditionTitle(index: number): string {
        return this.fields[this.fieldIndex(this.conditions[index])].label;
    }

    private conditionSummary(index: number): string {
        const condition = this.conditions[index];
        const label = operatorsForField(condition.key, this.fields)[this.operatorIndex(condition)].label;
        if (!operatorNeedsValue(condition.op)) return label;
        return `${label} · ${condition.value?.trim() || '未填写'}`;
    }

    private statusText(): string {
        if (this.draftChanged) return '待应用';
        if (this.loading) return '筛选中';
        return this.failed ? '筛选失败' : '已应用';
    }

    private valuePlaceholder(index: number): string {
        const field = this.fields[this.fieldIndex(this.conditions[index])];
        if (field.key === 'download_increment') return '输入整数，例如 10000';
        if (field.kind === 'number') return '输入数值';
        if (field.kind === 'time') return '输入日期或时间';
        return field.kind === 'array' ? '输入一个或多个值' : '输入条件值';
    }

    private toggleCondition(index: number): void {
        this.expandedIndex = this.expandedIndex === index ? -1 : index;
    }

    private setLogic(index: number): void {
        if (this.logicIndex !== index) this.draftChanged = true;
        this.logicIndex = index;
        this.validationMessage = '';
    }

    private startEnterAnimation(): void {
        cancelStaggerEnterAnimation(this.enterAnimationTimers);
        this.animStep = 0;
        this.enterAnimationTimers = startStaggerEnterAnimation(this.getUIContext(), 1, (step: number): void => {
            this.animStep = step;
        });
    }

    aboutToDisappear(): void {
        cancelStaggerEnterAnimation(this.enterAnimationTimers);
        this.enterAnimationTimers = [];
        this.interaction.dispose();
    }

    private onPanelVisibilityChanged(): void {
        if (!this.panelVisible) this.interaction.dispose();
    }

    private updateCondition(index: number, key: string, op: SearchOperator, value: string | null): void {
        const condition = this.conditions[index];
        if (!condition || (condition.key === key && condition.op === op && condition.value === value)) return;
        const updated = this.conditions.slice();
        updated[index] = { key, op, value };
        this.conditions = updated;
        this.draftChanged = true;
        this.validationMessage = '';
    }

    private changeOperator(index: number, operatorIndex: number): void {
        const condition = this.conditions[index];
        if (!condition) return;
        const operator = operatorsForField(condition.key, this.fields)[operatorIndex]?.op;
        if (!operator) return;
        this.updateCondition(index, condition.key, operator, operatorNeedsValue(operator) ? (condition.value ?? '') : null);
    }

    private changeValue(index: number, value: string): void {
        const condition = this.conditions[index];
        if (!condition || !operatorNeedsValue(condition.op) || condition.value === value) return;
        this.updateCondition(index, condition.key, condition.op, value);
    }

    private addCondition(): void {
        this.conditions = this.conditions.concat([{ key: 'name', op: 'i_like', value: '' }]);
        this.draftChanged = true;
        this.expandedIndex = this.conditions.length - 1;
        this.validationMessage = '';
    }

    private removeCondition(index: number): void {
        if (this.conditions.length <= 1 || !this.conditions[index]) return;
        this.conditions = this.conditions.filter((_item: SearchCondition, itemIndex: number): boolean =>
            itemIndex !== index);
        this.draftChanged = true;
        this.expandedIndex = -1;
        this.validationMessage = '';
    }

    private apply(): void {
        const incomplete = this.conditions.findIndex((condition: SearchCondition): boolean =>
            operatorNeedsValue(condition.op) && !(condition.value ?? '').trim());
        if (incomplete >= 0) {
            this.expandedIndex = incomplete;
            this.validationMessage = `请填写第${incomplete + 1}个条件（${this.conditionTitle(incomplete)}）的值，或删除该条件`;
            return;
        }
        const logic: 'and' | 'or' = this.logicIndex === 0 ? 'and' : 'or';
        if (this.customValidator) {
            const customError = this.customValidator(logic, this.conditions);
            if (customError) {
                this.validationMessage = customError;
                return;
            }
        }
        const expression = buildSearchExpression(logic, this.conditions);
        if (!expression) {
            this.validationMessage = '请至少完整填写一个查询条件';
            this.expandedIndex = 0;
            return;
        }
        this.validationMessage = '';
        this.expandedIndex = -1;
        this.draftChanged = false;
        this.onApply(expression);
    }

    private clear(): void {
        this.logicIndex = 0;
        this.conditions = [{ key: 'name', op: 'i_like', value: '' }];
        this.expandedIndex = -1;
        this.draftChanged = false;
        this.validationMessage = '';
        this.onClear();
    }

    @Builder
    private logicButton(label: string, index: number): void {
        Button(label, { type: ButtonType.Normal, stateEffect: false })
            .fontSize(12).fontWeight(this.logicIndex === index ? FontWeight.Medium : FontWeight.Normal)
            .height(30).padding({ left: 10, right: 10 }).borderRadius(9)
            .fontColor(this.logicIndex === index ? $r('app.color.diff_content') : $r('app.color.v3_text_secondary'))
            .backgroundColor(this.logicIndex === index ? $r('app.color.v3_surface') : Color.Transparent)
            .shadow(pressSurfaceShadow(this.interaction.pressedKey === `logic-${index}`, this.logicIndex === index))
            .scale({ x: this.interaction.pressedKey === `logic-${index}` ? 0.97 : 1,
                y: this.interaction.pressedKey === `logic-${index}` ? 0.97 : 1 })
            .visualEffect(pressVisualEffect(this.interaction.pressedKey === `logic-${index}`,
                hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
            .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === `logic-${index}`))

            .onTouch((event: TouchEvent): void => this.interaction.touch(`logic-${index}`, event))
            .onClick((): void => { this.interaction.activate(`logic-${index}`); this.setLogic(index); })
            .accessibilityText(`${label}（${index === 0 ? 'AND' : 'OR'}）${this.logicIndex === index ? '，已选择' : ''}`)
    }

    @Builder
    private actionButton(label: string, key: string, primary: boolean, action: () => void,
        destructive: boolean = false, accessibilityLabel: string = ''): void {
        Button(label, { type: ButtonType.Normal, stateEffect: false })
            .height(36).padding({ left: 12, right: 12 }).borderRadius(10)
            .fontSize(13).fontWeight(primary ? FontWeight.Medium : FontWeight.Normal)
            .fontColor(primary ? Color.White : destructive ? $r('app.color.v3_accent_red') : $r('app.color.diff_content'))
            .backgroundColor(primary ? $r('app.color.diff_content') : Color.Transparent)
            .shadow(pressSurfaceShadow(this.interaction.pressedKey === key, primary))
            .scale({ x: this.interaction.pressedKey === key ? 0.97 : 1,
                y: this.interaction.pressedKey === key ? 0.97 : 1 })
            .visualEffect(pressVisualEffect(this.interaction.pressedKey === key,
                hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
            .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === key))

            .onTouch((event: TouchEvent): void => this.interaction.touch(key, event))
            .onClick((): void => { this.interaction.activate(key); action(); })
            .accessibilityText(accessibilityLabel || label)
    }

    @Builder
    private chevron(index: number): void {
        SymbolGlyph($r('sys.symbol.chevron_down'))
            .fontSize(18).fontColor([$r('app.color.v3_text_secondary')])
            .rotate({ angle: this.expandedIndex === index ? 180 : 0 })
            .accessibilityLevel('no')
    }

    @Builder
    private conditionRow(index: number): void {
        HdsListItemCard({
            textItem: {
                primaryText: { text: this.conditionTitle(index), modifier: new TextModifier()
                    .fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.v3_text_primary')) },
                secondaryText: { text: this.conditionSummary(index), modifier: new TextModifier()
                    .fontSize(12).fontColor($r('app.color.v3_text_secondary')).maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis }) },
            },
            suffixItem: new SuffixCustomBuilder(() => { this.chevron(index); }),
            cardHeight: 58, cardBackgroundColor: $r('app.color.v3_surface'),
            cardBorderRadius: 12, hoverBorderRadius: 12, cardPrefixMargin: 12, cardSuffixMargin: 12,
            onClick: (): void => {
                this.interaction.activate(`condition-${index}`);
                this.toggleCondition(index);
            },
            accessibilityOptions: {
                accessibilityText: `第${index + 1}个条件，${this.conditionTitle(index)}，${this.conditionSummary(index)}，${this.expandedIndex === index ? '点击收起编辑' : '点击展开编辑'}`,
            },
        })
            .width('100%')
            .scale({ x: this.interaction.pressedKey === `condition-${index}` ? 0.985 : 1,
                y: this.interaction.pressedKey === `condition-${index}` ? 0.985 : 1 })
            .visualEffect(pressVisualEffect(this.interaction.pressedKey === `condition-${index}`,
                hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 5, 84))
            .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === `condition-${index}`))

            .onTouch((event: TouchEvent): void => this.interaction.touch(`condition-${index}`, event))
    }

    @Builder
    private conditionEditor(index: number): void {
        Column({ space: 8 }) {
            Row({ space: 10 }) {
                Text('字段').fontSize(13).fontColor($r('app.color.v3_text_secondary')).width(48).accessibilityLevel('no')
                Select(this.fieldOptions()).selected(this.fieldIndex(this.conditions[index]))
                    .value(this.conditionTitle(index)).height(36).layoutWeight(1).font({ size: 14 })
                    .attributeModifier(new DiscoverySelectStyle(this.interaction.pressedKey === `field-${index}`))
                    .shadow(pressSurfaceShadow(this.interaction.pressedKey === `field-${index}`))
                    .onTouch((event: TouchEvent): void => this.interaction.touch(`field-${index}`, event))
                    .onSelect((fieldIndex: number): void => {
                        this.interaction.activate(`field-${index}`);
                        const field = this.fields[fieldIndex];
                        if (field && field.key !== this.conditions[index]?.key) {
                            this.updateCondition(index, field.key, defaultOperatorForField(field.key, this.fields), '');
                        }
                    })
                    .accessibilityText(`选择第${index + 1}个条件的字段，当前${this.conditionTitle(index)}`)
            }.width('100%')
            Row({ space: 10 }) {
                Text('条件').fontSize(13).fontColor($r('app.color.v3_text_secondary')).width(48).accessibilityLevel('no')
                Select(this.operatorOptions(this.conditions[index])).selected(this.operatorIndex(this.conditions[index]))
                    .value(operatorsForField(this.conditions[index].key, this.fields)[this.operatorIndex(this.conditions[index])].label)
                    .height(36).layoutWeight(1).font({ size: 14 })
                    .attributeModifier(new DiscoverySelectStyle(this.interaction.pressedKey === `operator-${index}`))
                    .shadow(pressSurfaceShadow(this.interaction.pressedKey === `operator-${index}`))
                    .onTouch((event: TouchEvent): void => this.interaction.touch(`operator-${index}`, event))
                    .onSelect((operatorIndex: number): void => {
                        this.interaction.activate(`operator-${index}`);
                        this.changeOperator(index, operatorIndex);
                    })
                    .accessibilityText(`选择第${index + 1}个条件的操作符，当前${operatorsForField(this.conditions[index].key, this.fields)[this.operatorIndex(this.conditions[index])].label}`)
            }.width('100%')
            if (operatorNeedsValue(this.conditions[index].op)) {
                Row({ space: 10 }) {
                    Text('值').fontSize(13).fontColor($r('app.color.v3_text_secondary')).width(48).accessibilityLevel('no')
                    TextInput({ text: this.conditions[index].value ?? '', placeholder: this.valuePlaceholder(index) })
                        .height(38).layoutWeight(1).fontSize(14).borderRadius(10)
                        .backgroundColor($r('app.color.v3_surface_alt'))
                        .border({ width: 1, color: $r('app.color.nd_card_border') })
                        .shadow(pressSurfaceShadow(this.interaction.pressedKey === `value-${index}`))
                        .scale({ x: this.interaction.pressedKey === `value-${index}` ? 0.985 : 1,
                            y: this.interaction.pressedKey === `value-${index}` ? 0.985 : 1 })
                        .visualEffect(pressVisualEffect(this.interaction.pressedKey === `value-${index}`,
                            hdsEffect.PointLightIlluminatedType.BORDER_CONTENT, 4, 72))
                        .compositingFilter(pressLightFieldFilter(this.interaction.pressedKey === `value-${index}`))

                        .onTouch((event: TouchEvent): void => this.interaction.touch(`value-${index}`, event))
                        .onClick((): void => this.interaction.activate(`value-${index}`))
                        .onChange((value: string): void => this.changeValue(index, value))
                        .onSubmit((): void => { this.interaction.activate(`done-${index}`); this.expandedIndex = -1; })
                        .accessibilityText(`第${index + 1}个条件，${this.conditionTitle(index)}，${this.valuePlaceholder(index)}`)
                }.width('100%')
            }
            if (this.fields[this.fieldIndex(this.conditions[index])].kind === 'array' &&
                operatorNeedsValue(this.conditions[index].op)) {
                Text(this.conditions[index].key === 'release_countries' ? '多个值用英文逗号分隔，例如 CN,US' :
                    '多个值用英文逗号分隔，例如 4,15').fontSize(11).fontColor($r('app.color.v3_text_secondary'))
                    .width('100%').padding({ left: 58 })
            }
            if (this.fields[this.fieldIndex(this.conditions[index])].kind === 'time' &&
                operatorNeedsValue(this.conditions[index].op)) {
                Text('日期格式 YYYY-MM-DD，也可输入完整时间').fontSize(11).fontColor($r('app.color.v3_text_secondary'))
                    .width('100%').padding({ left: 58 })
            }
            Row() {
                if (this.conditions.length > 1) {
                    this.actionButton('删除', `remove-${index}`, false, () => this.removeCondition(index), true,
                        `删除第${index + 1}个条件，${this.conditionTitle(index)}`)
                }
                Blank()
                this.actionButton('完成', `done-${index}`, false, () => { this.expandedIndex = -1; }, false,
                    `完成第${index + 1}个条件的编辑`)
            }.width('100%')
        }
        .width('100%').padding({ left: 12, right: 12, bottom: 8 })
        .transition(contentEnterTransition(4))
    }

    build() {
        Column({ space: 8 }) {
            Row({ space: 8 }) {
                Text('高级筛选').fontSize(16).fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.v3_text_primary'))
                if (this.active || this.draftChanged) {
                    Text(this.statusText()).fontSize(11)
                        .fontColor(this.failed && !this.draftChanged && !this.loading ? $r('app.color.v3_accent_red') :
                            this.draftChanged || this.loading ? $r('app.color.v3_text_secondary') : $r('app.color.diff_content'))
                }
                Blank()
                Row({ space: 2 }) {
                    this.logicButton('全部满足', 0)
                    this.logicButton('任一满足', 1)
                }.padding(3).borderRadius(12).backgroundColor($r('app.color.v3_surface_alt'))
            }.width('100%')
            ForEach(this.conditions, (_condition: SearchCondition, index: number) => {
                Column({ space: 0 }) {
                    this.conditionRow(index)
                    if (this.expandedIndex === index) this.conditionEditor(index)
                }.width('100%').borderRadius(12).backgroundColor($r('app.color.v3_surface'))
                    .shadow(pressSurfaceShadow(this.interaction.pressedKey === `condition-${index}`))
            }, (_condition: SearchCondition, index: number) => `advanced-condition-${index}`)
            if (this.validationMessage.length > 0) {
                Text(this.validationMessage).fontSize(12).fontColor($r('app.color.v3_accent_red')).width('100%')
                    .accessibilityText(`筛选条件未填写完整，${this.validationMessage}`)
            }
            Row({ space: 4 }) {
                this.actionButton('+ 添加条件', 'add', false, () => this.addCondition(), false, '添加一个高级筛选条件')
                Blank()
                this.actionButton('清除', 'clear', false, () => this.clear(), false, '清除全部高级筛选条件')
                this.actionButton('应用筛选', 'apply', true, () => this.apply(), false, '按当前组合逻辑应用高级筛选条件')
            }.width('100%')
        }
        .width('100%').padding(10).borderRadius(16)
        .backgroundColor($r('app.color.v3_surface_alt'))
        .border({ width: 1, color: $r('app.color.nd_card_border') })
        .opacity(this.animStep >= 1 ? 1 : 0)
        .translate({ y: this.animStep >= 1 ? 0 : 18 })
        .onAppear((): void => this.startEnterAnimation())
        .accessibilityText('高级组合搜索编辑器')
    }
}
