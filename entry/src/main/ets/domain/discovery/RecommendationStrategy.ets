import type { AppsPageQuery } from '../apps/AppListQuery';
import type { AdvancedAppsQuery, CollectionSearchExpression, MarketApp } from '../../models/types';

export type RecommendationScene = 'search' | 'privacy' | 'wearable' | 'appinfo';

export interface RecommendationPlan {
    scene: RecommendationScene;
    mode: 'appsPage' | 'wearableQuery';
    pageQuery?: AppsPageQuery;
    advancedQuery?: AdvancedAppsQuery;
    expression?: CollectionSearchExpression;
}

const HUAWEI_DEVELOPERS: string[] = ['华为软件技术有限公司', '华为终端有限公司'];
const RECOMMENDATION_POOL_SIZE = 32;

function pickIndex(length: number, random: () => number): number {
    if (length <= 1) return 0;
    const raw = random();
    const clamped = Number.isFinite(raw) ? Math.min(0.999999, Math.max(0, raw)) : 0;
    return Math.floor(clamped * length);
}

function shuffle<T>(items: T[], random: () => number): T[] {
    const copy = items.slice();
    for (let i = copy.length - 1; i > 0; i--) {
        const j = pickIndex(i + 1, random);
        const temp = copy[i];
        copy[i] = copy[j];
        copy[j] = temp;
    }
    return copy;
}

function isHuaweiDeveloper(app: MarketApp): boolean {
    const dev = app.developer_name || '';
    return HUAWEI_DEVELOPERS.indexOf(dev) >= 0;
}

function isHarmonyWearable(app: MarketApp): boolean {
    return Array.isArray(app.main_device_codes) && app.main_device_codes.indexOf('7') >= 0;
}

export function buildRecommendationPlan(
    scene: RecommendationScene,
    random: () => number = Math.random,
): RecommendationPlan {
    if (scene === 'wearable') {
        const sorts: string[] = ['listed_at', 'updated_at', 'download_count'];
        return {
            scene,
            mode: 'wearableQuery',
            advancedQuery: {
                page: 1 + pickIndex(4, random),
                pageSize: RECOMMENDATION_POOL_SIZE,
                sort: sorts[pickIndex(sorts.length, random)],
                desc: true,
            },
            expression: {
                or: [
                    { key: 'main_device_codes', op: 'array_contains', value: '7' },
                    { key: 'main_device_codes', op: 'array_contains', value: '9' },
                ],
            },
        };
    }

    if (scene === 'privacy') {
        const sorts: string[] = ['download_count', 'total_star_rating_count'];
        return {
            scene,
            mode: 'appsPage',
            pageQuery: {
                page: 1 + pickIndex(5, random),
                pageSize: RECOMMENDATION_POOL_SIZE,
                sort: sorts[pickIndex(sorts.length, random)],
                desc: true,
                excludeHuawei: true,
                excludeAtomic: true,
            },
        };
    }

    if (scene === 'appinfo') {
        const sorts: string[] = ['release_date', 'updated_at', 'listed_at'];
        return {
            scene,
            mode: 'appsPage',
            pageQuery: {
                page: 1 + pickIndex(3, random),
                pageSize: RECOMMENDATION_POOL_SIZE,
                sort: sorts[pickIndex(sorts.length, random)],
                desc: true,
                excludeHuawei: true,
            },
        };
    }

    const sorts: string[] = ['download_count', 'average_rating', 'listed_at'];
    return {
        scene: 'search',
        mode: 'appsPage',
        pageQuery: {
            page: 1 + pickIndex(4, random),
            pageSize: RECOMMENDATION_POOL_SIZE,
            sort: sorts[pickIndex(sorts.length, random)],
            desc: true,
            excludeHuawei: true,
        },
    };
}

function appendUnique(target: MarketApp[], source: MarketApp[], seen: Set<string>, limit: number): void {
    for (const app of source) {
        if (target.length >= limit) return;
        if (!app.app_id || seen.has(app.app_id)) continue;
        seen.add(app.app_id);
        target.push(app);
    }
}

export function sampleRecommendations(
    pool: MarketApp[],
    count: number = 8,
    excludeIds: string[] = [],
    scene: RecommendationScene = 'search',
    random: () => number = Math.random,
): MarketApp[] {
    if (count <= 0 || pool.length === 0) return [];
    const deduped: MarketApp[] = [];
    const poolSeen: Set<string> = new Set();
    for (const app of pool) {
        if (!app.app_id || poolSeen.has(app.app_id)) continue;
        poolSeen.add(app.app_id);
        deduped.push(app);
    }

    const excluded: Set<string> = new Set(excludeIds);
    const result: MarketApp[] = [];
    const used: Set<string> = new Set();

    if (scene === 'wearable') {
        const wearableNonHuaweiFresh: MarketApp[] = [];
        const wearableHuaweiFresh: MarketApp[] = [];
        const otherFresh: MarketApp[] = [];
        const wearableNonHuaweiOld: MarketApp[] = [];
        const wearableHuaweiOld: MarketApp[] = [];
        const otherOld: MarketApp[] = [];
        for (const app of deduped) {
            const isWear = isHarmonyWearable(app);
            const isHuawei = isHuaweiDeveloper(app);
            const isOld = excluded.has(app.app_id);
            if (isWear && !isHuawei) {
                if (isOld) wearableNonHuaweiOld.push(app);
                else wearableNonHuaweiFresh.push(app);
            } else if (isWear) {
                if (isOld) wearableHuaweiOld.push(app);
                else wearableHuaweiFresh.push(app);
            } else {
                if (isOld) otherOld.push(app);
                else otherFresh.push(app);
            }
        }
        appendUnique(result, shuffle(wearableNonHuaweiFresh, random), used, count);
        appendUnique(result, shuffle(wearableHuaweiFresh, random), used, count);
        appendUnique(result, shuffle(otherFresh, random), used, count);
        appendUnique(result, shuffle(wearableNonHuaweiOld, random), used, count);
        appendUnique(result, shuffle(wearableHuaweiOld, random), used, count);
        appendUnique(result, shuffle(otherOld, random), used, count);
        return result;
    }

    const fresh: MarketApp[] = [];
    const previous: MarketApp[] = [];
    for (const app of deduped) {
        if (excluded.has(app.app_id)) previous.push(app);
        else fresh.push(app);
    }
    appendUnique(result, shuffle(fresh, random), used, count);
    appendUnique(result, shuffle(previous, random), used, count);
    return result;
}
