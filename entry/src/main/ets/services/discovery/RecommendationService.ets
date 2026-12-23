import { fetchAppsPage, fetchAppsQuery } from '../api/MarketApi';
import type { RequestScope } from '../cache/CachedRequest';
import {
    buildRecommendationPlan,
    sampleRecommendations,
} from '../../domain/discovery/RecommendationStrategy';
import type { RecommendationScene } from '../../domain/discovery/RecommendationStrategy';
import type { BaseAPIResponse, MarketApp, PageInfo } from '../../models/types';

export async function loadSceneRecommendations(
    scene: RecommendationScene,
    scope?: RequestScope,
    excludeIds: string[] = [],
    count: number = 8,
): Promise<MarketApp[]> {
    const plan = buildRecommendationPlan(scene);
    let pool: MarketApp[] = [];

    if (plan.mode === 'wearableQuery' && plan.advancedQuery && plan.expression) {
        const result = await fetchAppsQuery(plan.advancedQuery, plan.expression, scope);
        const response = result.data as BaseAPIResponse<PageInfo<MarketApp>>;
        if (response.success && response.data) {
            pool = response.data.data ?? [];
        }
        if (pool.length < count && plan.advancedQuery.page > 1) {
            const fallback = await fetchAppsQuery({
                page: 1,
                pageSize: plan.advancedQuery.pageSize,
                sort: 'download_count',
                desc: true,
            }, plan.expression, scope);
            const fallbackResponse = fallback.data as BaseAPIResponse<PageInfo<MarketApp>>;
            if (fallbackResponse.success && fallbackResponse.data) {
                pool = pool.concat(fallbackResponse.data.data ?? []);
            }
        }
    } else if (plan.pageQuery) {
        const result = await fetchAppsPage(plan.pageQuery, scope);
        const response = result.data as BaseAPIResponse<PageInfo<MarketApp>>;
        if (response.success && response.data) {
            pool = response.data.data ?? [];
        }
        if (pool.length < count && plan.pageQuery.page > 1) {
            const fallback = await fetchAppsPage({
                page: 1,
                pageSize: plan.pageQuery.pageSize,
                sort: 'download_count',
                desc: true,
                excludeHuawei: plan.pageQuery.excludeHuawei,
                excludeAtomic: plan.pageQuery.excludeAtomic,
            }, scope);
            const fallbackResponse = fallback.data as BaseAPIResponse<PageInfo<MarketApp>>;
            if (fallbackResponse.success && fallbackResponse.data) {
                pool = pool.concat(fallbackResponse.data.data ?? []);
            }
        }
    }

    return sampleRecommendations(pool, count, excludeIds, scene);
}
