import { hdsEffect } from '@kit.UIDesignKit';
import {
    DEFAULT_LIGHT_FIELD_LEVEL,
    STORAGE_KEY_LIGHT_FIELD_LEVEL,
} from '../../config/constants';

const LIGHT_FIELD_LEVEL_DIM = 0;
const LIGHT_FIELD_LEVEL_BRIGHT = 1;
const DIM_INTENSITY_RATIO = 0.55;
const DIM_HEIGHT_RATIO = 0.78;
const DIM_BLOOM = 0.25;
const BRIGHT_BLOOM = 1.0;
const inactiveEffects: Map<string, VisualEffect> = new Map();

function getLightFieldLevel(): number {
    const stored = AppStorage.get<number>(STORAGE_KEY_LIGHT_FIELD_LEVEL);
    return stored === LIGHT_FIELD_LEVEL_DIM || stored === LIGHT_FIELD_LEVEL_BRIGHT ?
        stored : DEFAULT_LIGHT_FIELD_LEVEL;
}

/** 使用全局卡片阴影，按下时减弱高度与扩散。 */
export function pressSurfaceShadow(pressed: boolean, visible: boolean = true): ShadowOptions {
    return {
        radius: visible ? (pressed ? 3 : 8) : 0,
        color: visible ? $r('app.color.v3_shadow') : Color.Transparent,
        offsetY: visible ? (pressed ? 1 : 2) : 0,
    };
}

/**
 * Dashboard 可按压组件统一使用的点光源。
 *
 * 一个 pressed 状态同时驱动光源和组件缩放，避免各组件分别维护多个枚举状态。
 */
export function pressVisualEffect(
    pressed: boolean,
    illuminatedType: hdsEffect.PointLightIlluminatedType,
    intensity: number = 6,
    height: number = 110,
): VisualEffect {
    const level = getLightFieldLevel();
    const cacheKey = `${level}:${illuminatedType}:${intensity}:${height}`;
    if (!pressed) {
        const cached = inactiveEffects.get(cacheKey);
        if (cached) return cached;
    }
    const resolvedIntensity = level === LIGHT_FIELD_LEVEL_DIM ? intensity * DIM_INTENSITY_RATIO : intensity;
    const resolvedHeight = level === LIGHT_FIELD_LEVEL_DIM ? height * DIM_HEIGHT_RATIO : height;
    const resolvedBloom = !pressed ? 0 :
        level === LIGHT_FIELD_LEVEL_DIM ? DIM_BLOOM : BRIGHT_BLOOM;

    const effect = new hdsEffect.HdsEffectBuilder()
        .pointLight({
            sourceType: !pressed ? hdsEffect.PointLightSourceType.NONE :
                level === LIGHT_FIELD_LEVEL_DIM ? hdsEffect.PointLightSourceType.SOFT :
                    hdsEffect.PointLightSourceType.BRIGHT,
            illuminatedType,
            options: {
                color: $r('app.color.diff_content'),
                intensity: resolvedIntensity,
                height: resolvedHeight,
                bloom: resolvedBloom,
            },
        })
        .buildEffect();
    if (!pressed) inactiveEffects.set(cacheKey, effect);
    return effect;
}
