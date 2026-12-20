import { peekDetailTarget, setDetailTarget } from '../../state/appState';
import {
    ROUTE_APP_DETAIL,
    ROUTE_APP_COLLECTION,
    ROUTE_RANKINGS,
    ROUTE_TOPICS,
    ROUTE_INVITE_RECORDS,
    ROUTE_INVITE_DETAIL,
    ROUTE_PRIVACY_QUERY,
    ROUTE_WEARABLE_QUERY,
    ROUTE_LIVE_APP_INFO,
} from '../../config/constants';
import { pushPathSafely } from './safeNavigation';
import type { AppRouteTarget, AppCollectionTarget, RankingTarget, TopicTarget } from '../../models/types';
import type { InviteDetailTarget, InviteRecordsTarget, QueryToolTarget } from '../../models/miaomiaoTypes';

export function openDiscoveryApp(stack: NavPathStack, target: AppRouteTarget): void {
    // 与首页、搜索沿用同一传参通道；目标页在首帧构建前也能取得标识。
    const previous = peekDetailTarget();
    setDetailTarget(target);
    if (!pushPathSafely(stack, ROUTE_APP_DETAIL, target)) setDetailTarget(previous);
}
export function openAppCollection(stack: NavPathStack, target: AppCollectionTarget): void {
    pushPathSafely(stack, ROUTE_APP_COLLECTION, target);
}
export function openMarketRanking(stack: NavPathStack, target: RankingTarget): void {
    pushPathSafely(stack, ROUTE_RANKINGS, target);
}
export function openMarketTopic(stack: NavPathStack, target: TopicTarget = {}): void {
    pushPathSafely(stack, ROUTE_TOPICS, target);
}
export function openInviteRecords(stack: NavPathStack, target: InviteRecordsTarget = {}): void {
    pushPathSafely(stack, ROUTE_INVITE_RECORDS, target);
}
export function openInviteDetail(stack: NavPathStack, target: InviteDetailTarget): void {
    pushPathSafely(stack, ROUTE_INVITE_DETAIL, target);
}
export function openPrivacyQuery(stack: NavPathStack, target: QueryToolTarget = {}): void {
    pushPathSafely(stack, ROUTE_PRIVACY_QUERY, target);
}
export function openWearableQuery(stack: NavPathStack, target: QueryToolTarget = {}): void {
    pushPathSafely(stack, ROUTE_WEARABLE_QUERY, target);
}
export function openLiveAppInfo(stack: NavPathStack, target: QueryToolTarget = {}): void {
    pushPathSafely(stack, ROUTE_LIVE_APP_INFO, target);
}
