import { describe, beforeAll, beforeEach, afterEach, afterAll, it, expect } from "@ohos/hypium";
import { buildAppsPagePath } from '../main/ets/domain/apps/AppListQuery';
import { buildAdvancedAppsQueryPath, buildDeveloperRankingPath, buildDownloadGrowthPath } from '../main/ets/domain/rankings/RankingQuery';
import {
    ADVANCED_SEARCH_FIELDS,
    buildSearchExpression,
    defaultOperatorForField,
    normalizeSearchConditions,
    operatorNeedsValue,
    operatorsForField,
    validateDownloadGrowthConditions,
} from '../main/ets/domain/search/SearchExpression';
import { extractTopicId } from '../main/ets/domain/search/TopicInput';
import {
    buildInviteRecordsPath,
    inviteStatusLabel,
    isLikelyAppTestShortInput,
    isLikelyInviteInput,
    miaomiaoIconPath,
} from '../main/ets/domain/miaomiao/InviteInput';
import { durationSeconds, SyncStatusParser } from '../main/ets/domain/market/SyncStatus';
import { formatBytes, formatCount, formatDownloadCount, formatDuration, formatSdkVersion, formatSdkLabel, formatScore, formatStorageSize } from '../main/ets/utils/format/format';

export default function localUnitTest() {
    describe("localUnitTest", () => {
        // Defines a test suite. Two parameters are supported: test suite name and test suite function.
        beforeAll(() => {
            // Presets an action, which is performed only once before all test cases of the test suite start.
            // This API supports only one parameter: preset action function.
        });
        beforeEach(() => {
            // Presets an action, which is performed before each unit test case starts.
            // The number of execution times is the same as the number of test cases defined by **it**.
            // This API supports only one parameter: preset action function.
        });
        afterEach(() => {
            // Presets a clear action, which is performed after each unit test case ends.
            // The number of execution times is the same as the number of test cases defined by **it**.
            // This API supports only one parameter: clear action function.
        });
        afterAll(() => {
            // Presets a clear action, which is performed after all test cases of the test suite end.
            // This API supports only one parameter: clear action function.
        });
        it("assertContain", 0, () => {
            // Defines a test case. This API supports three parameters: test case name, filter parameter, and test case function.
            let a = "abc";
            let b = "b";
            // Defines a variety of assertion methods, which are used to declare expected boolean conditions.
            expect(a).assertContain(b);
            expect(a).assertEqual(a);
        });
        it('buildAppsPagePathIncludesHuaweiByDefault', 0, () => {
            const path = buildAppsPagePath({
                page: 1,
                pageSize: 20,
                sort: 'total_star_rating_count',
                desc: true,
                excludeHuawei: false,
            });
            expect(path.includes('exclude_huawei')).assertFalse();
            expect(path).assertContain('sort=total_star_rating_count');
            expect(path).assertContain('desc=true');
        });
        it('buildAppsPagePathEncodesFilters', 0, () => {
            const path = buildAppsPagePath({
                page: 0,
                pageSize: 50,
                sort: 'updated_at',
                desc: false,
                searchKey: 'developer_name',
                searchValue: '测试 开发者',
                exact: true,
                excludeHuawei: true,
                excludeAtomic: true,
            });
            expect(path).assertContain('apps/list/1?');
            expect(path).assertContain('search_value=%E6%B5%8B%E8%AF%95%20%E5%BC%80%E5%8F%91%E8%80%85');
            expect(path).assertContain('search_exact=true');
            expect(path).assertContain('exclude_huawei=true');
            expect(path).assertContain('exclude_atomic=true');
        });
        it('buildAdvancedSearchExpressionSupportsLogicAndSpecialOperators', 0, () => {
            const expression = buildSearchExpression('and', [
                { key: 'download_count', op: 'gte', value: '10000' },
                { key: 'developer_name', op: 'is_not_null', value: '' },
                { key: 'main_device_codes', op: 'array_contains', value: 'phone,tablet' },
            ]);
            expect(expression !== undefined).assertTrue();
            expect(expression?.and?.length).assertEqual(3);
            expect(expression?.and?.[1].value).assertNull();
            expect(operatorNeedsValue('is_null')).assertFalse();
            expect(operatorNeedsValue('array_overlaps')).assertTrue();
        });
        it('normalizeSearchConditionsDropsIncompleteValues', 0, () => {
            const normalized = normalizeSearchConditions([
                { key: 'name', op: 'i_like', value: '  地图  ' },
                { key: 'developer_name', op: 'eq', value: '   ' },
            ]);
            expect(normalized.length).assertEqual(1);
            expect(normalized[0].value).assertEqual('%地图%');
        });
        it('advancedSearchOperatorsFollowFieldTypes', 0, () => {
            expect(defaultOperatorForField('main_device_codes')).assertEqual('array_contains');
            expect(defaultOperatorForField('download_count')).assertEqual('gte');
            expect(operatorsForField('main_device_codes').some((item) => item.op === 'array_overlaps')).assertTrue();
            expect(operatorsForField('name').some((item) => item.op === 'array_overlaps')).assertFalse();
            expect(defaultOperatorForField('created_at')).assertEqual('gte');
            expect(operatorsForField('release_countries').some((item) => item.op === 'array_overlaps')).assertTrue();
            expect(ADVANCED_SEARCH_FIELDS.length).assertEqual(28);
        });
        it('containsSearchPreservesExplicitPatternsAndWrapsPlainValues', 0, () => {
            const conditions = normalizeSearchConditions([
                { key: 'name', op: 'not_i_like', value: '地图' },
                { key: 'pkg_name', op: 'like', value: 'com.example.%' },
                { key: 'name', op: 'eq', value: '地图' },
            ]);
            expect(conditions[0].value).assertEqual('%地图%');
            expect(conditions[1].value).assertEqual('com.example.%');
            expect(conditions[2].value).assertEqual('地图');
        });
        it('syncDurationAcceptsServerAndCachedValues', 0, () => {
            expect(durationSeconds({ secs: 65, nanos: 500000000 })).assertEqual(65.5);
            expect(durationSeconds(3)).assertEqual(3);
            expect(durationSeconds(null) === undefined).assertTrue();
            expect(durationSeconds({ secs: 0, nanos: 0 })).assertEqual(0);
        });
        it('syncStatusStreamHandlesSplitEventsAndKeepalive', 0, () => {
            const parser = new SyncStatusParser();
            const processed: number[] = [];
            parser.push(': keepalive\r\n\r\nevent: sync_sta', (status) => { processed.push(status.total_processed); });
            parser.push('tus\r\ndata: {"is_syncing_all":true,"total_processed":1,', (status) => { processed.push(status.total_processed); });
            expect(processed.length).assertEqual(0);
            parser.push('"total_inserted":0,"total_skipped":0,"total_failed":0}\r\n\r\n' +
                'event: sync_status\ndata: invalid json\n\n' +
                'event: sync_status\ndata: {"is_syncing_all":false,"total_processed":2,"total_inserted":0,"total_skipped":0,"total_failed":0}\n\n',
                (status) => { processed.push(status.total_processed); });
            expect(processed.length).assertEqual(2);
            expect(processed[0]).assertEqual(1);
            expect(processed[1]).assertEqual(2);
        });
        it('rankingPathsMatchApiContract', 0, () => {
            expect(buildAdvancedAppsQueryPath({ page: 2, pageSize: 50, sort: 'download_count', desc: true }))
                .assertContain('apps/query?page=2&page_size=50&detail=true&sort=download_count&desc=true');
            expect(buildDownloadGrowthPath({ days: 7, limit: 10, page: 1, excludeHuawei: false }))
                .assertContain('rankings/download_increase?days=7&limit=10&page=1');
            expect(buildDeveloperRankingPath(10, 2)).assertEqual('rankings/developers?limit=10&page=2');
        });
        it('formatDurationUsesReadableUnits', 0, () => {
            expect(formatDuration(65)).assertEqual('1分5秒');
            expect(formatDuration(7200)).assertEqual('2小时0分');
        });
        it('sdkVersionsDecodeApiLevelsAndPackedVersions', 0, () => {
            expect(formatSdkVersion(12)).assertEqual('5.0.0 (API 12)');
            expect(formatSdkVersion(26)).assertEqual('26.0.0 (API 26)');
            expect(formatSdkVersion(260000)).assertEqual('26.0.0');
            expect(formatSdkVersion(60101)).assertEqual('6.1.1');
            expect(formatSdkVersion(60000020)).assertEqual('6.0.0 (API 20)');
            expect(formatSdkVersion(260000026)).assertEqual('26.0.0 (API 26)');
            expect(formatSdkVersion(27)).assertEqual('API 27');
            expect(formatSdkVersion(undefined)).assertEqual('-');
            expect(formatSdkVersion(0)).assertEqual('-');
            expect(formatSdkVersion(-1)).assertEqual('-');
            expect(formatSdkVersion(Number.NaN)).assertEqual('-');
            expect(formatSdkLabel('API 20')).assertEqual('6.0.0 (API 20)');
            expect(formatSdkLabel('其他')).assertEqual('其他');
            expect(formatSdkLabel('API 0')).assertEqual('未知 SDK');
            expect(formatSdkLabel('API -1')).assertEqual('未知 SDK');
        });
        it('scoresUseTwoDecimalsAndKeepSignedMetrics', 0, () => {
            expect(formatScore(4.950819672131147)).assertEqual('4.95');
            expect(formatScore(7.5)).assertEqual('7.50');
            expect(formatScore(-5.668)).assertEqual('-5.67');
            expect(formatScore(-0.0001)).assertEqual('0.00');
            expect(formatScore(Number.POSITIVE_INFINITY)).assertEqual('-');
        });
        it('numericDataKeepsOriginalValues', 0, () => {
            expect(formatCount(123456789)).assertEqual('123456789');
            expect(formatDownloadCount(999)).assertEqual('999');
            expect(formatBytes(1048576)).assertEqual('1048576 B');
        });
        it('storageSizeUsesReadableUnits', 0, () => {
            expect(formatStorageSize(0)).assertEqual('0 B');
            expect(formatStorageSize(512)).assertEqual('512 B');
            expect(formatStorageSize(1536)).assertEqual('1.5 KB');
            expect(formatStorageSize(1048576)).assertEqual('1.0 MB');
            expect(formatStorageSize(1073741824)).assertEqual('1.00 GB');
            expect(formatStorageSize(undefined)).assertEqual('-');
            expect(formatStorageSize(-1)).assertEqual('-');
            expect(formatStorageSize(Number.NaN)).assertEqual('-');
        });
        it('downloadGrowthValidatorEnforcesAndAndIntegers', 0, () => {
            expect(operatorsForField('download_increment').some((item) => item.op === 'is_null')).assertFalse();
            expect(operatorsForField('download_increment').some((item) => item.op === 'gte')).assertTrue();
            expect(validateDownloadGrowthConditions('or', [{ key: 'download_increment', op: 'gte', value: '100' }]).length > 0).assertTrue();
            expect(validateDownloadGrowthConditions('and', [{ key: 'download_increment', op: 'gte', value: '12.5' }]).length > 0).assertTrue();
            expect(validateDownloadGrowthConditions('and', [{ key: 'download_increment', op: 'gte', value: '100' }])).assertEqual('');
        });
        it('extractTopicIdSupportsIdsAndUrls', 0, () => {
            const sample = '05998b06c4aa47469b2f26586bec699c';
            expect(extractTopicId(sample)).assertEqual(sample);
            expect(extractTopicId(`https://example.org/substance/${sample}?foo=1`)).assertEqual(sample);
            expect(extractTopicId(`https://example.org/?substance_id=${sample}`)).assertEqual(sample);
            expect(extractTopicId('invalid-topic')).assertEqual('');
        });
        it('inviteInputHelpersClassifyAndBuildPaths', 0, () => {
            expect(isLikelyInviteInput('https://appgallery.huawei.com/apptest/6jFjJQD5dZa')).assertTrue();
            expect(isLikelyInviteInput('b9f2ea0d1ca5192630113e0d2970c802')).assertTrue();
            expect(isLikelyInviteInput('com.example.app')).assertFalse();
            expect(isLikelyAppTestShortInput('https://appgallery.huawei.com/apptest/6jFjJQD5dZa')).assertTrue();
            expect(isLikelyAppTestShortInput('6jFjJQD5dZa')).assertTrue();
            expect(isLikelyAppTestShortInput('https://appgallery.huawei.com/apptest/join/b9f2ea0d1ca5192630113e0d2970c802')).assertFalse();
            expect(isLikelyAppTestShortInput('b9f2ea0d1ca5192630113e0d2970c802')).assertFalse();
            expect(inviteStatusLabel(0)).assertEqual('可加入测试');
            expect(inviteStatusLabel(-1)).assertEqual('未开始或已过期');
            expect(inviteStatusLabel(-2)).assertEqual('已失效');
            expect(inviteStatusLabel(-3)).assertEqual('设备不支持');
            expect(miaomiaoIconPath('https://img.example.com/a.png')).assertContain('miaomiao/icon?url=https%3A%2F%2F');
            expect(miaomiaoIconPath('ftp://bad/a.png')).assertEqual('');
            const queryPath = buildInviteRecordsPath({ q: '测试', status: 0, listed: false, limit: 20, offset: 40 });
            expect(queryPath).assertContain('miaomiao/invite-records?');
            expect(queryPath).assertContain('status=0');
            expect(queryPath).assertContain('listed=false');
            expect(queryPath).assertContain('offset=40');
        });
    });
}
