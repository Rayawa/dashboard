import type { SearchCondition, SearchExpression, SearchOperator } from '../../models/types';

export interface SearchFieldOption {
    label: string;
    key: string;
    kind: 'text' | 'number' | 'array' | 'time';
}

export interface SearchOperatorOption {
    label: string;
    op: SearchOperator;
}

export const ADVANCED_SEARCH_FIELDS: SearchFieldOption[] = [
    { label: '应用名称', key: 'name', kind: 'text' },
    { label: '包名', key: 'pkg_name', kind: 'text' },
    { label: '开发者', key: 'developer_name', kind: 'text' },
    { label: '分类', key: 'kind_name', kind: 'text' },
    { label: '分类类型', key: 'kind_type_name', kind: 'text' },
    { label: '下载量', key: 'download_count', kind: 'number' },
    { label: '平均评分', key: 'average_rating', kind: 'number' },
    { label: '评分数量', key: 'total_star_rating_count', kind: 'number' },
    { label: '最低 SDK', key: 'minsdk', kind: 'number' },
    { label: '目标 SDK', key: 'target_sdk', kind: 'number' },
    { label: '支持设备', key: 'main_device_codes', kind: 'array' },
    { label: '应用 ID', key: 'app_id', kind: 'text' },
    { label: '开发者 ID', key: 'dev_id', kind: 'text' },
    { label: '开发者英文名', key: 'dev_en_name', kind: 'text' },
    { label: '应用描述', key: 'description', kind: 'text' },
    { label: '供应商', key: 'supplier', kind: 'text' },
    { label: '标签', key: 'tag_name', kind: 'text' },
    { label: '上架时间', key: 'listed_at', kind: 'time' },
    { label: '大小（字节）', key: 'size_bytes', kind: 'number' },
    { label: '价格', key: 'price', kind: 'number' },
    { label: '收录时间', key: 'created_at', kind: 'time' },
    { label: '数据更新时间', key: 'updated_at', kind: 'time' },
    { label: '指标采集时间', key: 'metrics_created_at', kind: 'time' },
    { label: '评分采集时间', key: 'rating_created_at', kind: 'time' },
    { label: '版本发布时间（毫秒）', key: 'release_date', kind: 'number' },
    { label: '版本名称', key: 'version', kind: 'text' },
    { label: '版本号', key: 'version_code', kind: 'number' },
    { label: '发行国家/地区', key: 'release_countries', kind: 'array' },
];

export const DOWNLOAD_INCREMENT_FIELD: SearchFieldOption = {
    label: '下载增量',
    key: 'download_increment',
    kind: 'number',
};

export const DOWNLOAD_GROWTH_SEARCH_FIELDS: SearchFieldOption[] = [
    DOWNLOAD_INCREMENT_FIELD,
    ...ADVANCED_SEARCH_FIELDS,
];

export const ADVANCED_SEARCH_OPERATORS: SearchOperatorOption[] = [
    { label: '等于', op: 'eq' },
    { label: '不等于', op: 'ne' },
    { label: '包含（区分大小写）', op: 'like' },
    { label: '不包含（区分大小写）', op: 'not_like' },
    { label: '包含（忽略大小写）', op: 'i_like' },
    { label: '不包含（忽略大小写）', op: 'not_i_like' },
    { label: '大于', op: 'gt' },
    { label: '大于或等于', op: 'gte' },
    { label: '小于', op: 'lt' },
    { label: '小于或等于', op: 'lte' },
    { label: '为空', op: 'is_null' },
    { label: '不为空', op: 'is_not_null' },
    { label: '数组包含全部', op: 'array_contains' },
    { label: '数组存在交集', op: 'array_overlaps' },
    { label: '数组被包含', op: 'array_contained_by' },
];

export function operatorNeedsValue(operator: SearchOperator): boolean {
    return operator !== 'is_null' && operator !== 'is_not_null';
}

export function operatorsForField(
    key: string,
    fields: SearchFieldOption[] = ADVANCED_SEARCH_FIELDS,
): SearchOperatorOption[] {
    if (key === DOWNLOAD_INCREMENT_FIELD.key) {
        const incrementAllowed: SearchOperator[] = ['eq', 'ne', 'gt', 'gte', 'lt', 'lte'];
        return ADVANCED_SEARCH_OPERATORS.filter((item: SearchOperatorOption): boolean =>
            incrementAllowed.indexOf(item.op) >= 0);
    }
    const field = fields.find((item: SearchFieldOption): boolean => item.key === key);
    const allowed: SearchOperator[] = field?.kind === 'array' ?
        ['array_contains', 'array_overlaps', 'array_contained_by', 'is_null', 'is_not_null'] :
        field?.kind === 'number' || field?.kind === 'time' ?
            ['eq', 'ne', 'gt', 'gte', 'lt', 'lte', 'is_null', 'is_not_null'] :
            ['eq', 'ne', 'like', 'not_like', 'i_like', 'not_i_like', 'is_null', 'is_not_null'];
    return ADVANCED_SEARCH_OPERATORS.filter((item: SearchOperatorOption): boolean =>
        allowed.indexOf(item.op) >= 0);
}

export function defaultOperatorForField(
    key: string,
    fields: SearchFieldOption[] = ADVANCED_SEARCH_FIELDS,
): SearchOperator {
    if (key === DOWNLOAD_INCREMENT_FIELD.key) return 'gte';
    const field = fields.find((item: SearchFieldOption): boolean => item.key === key);
    if (field?.kind === 'array') return 'array_contains';
    if (field?.kind === 'number' || field?.kind === 'time') return 'gte';
    return 'i_like';
}

export function validateDownloadGrowthConditions(
    logic: 'and' | 'or',
    conditions: SearchCondition[],
): string {
    const hasIncrement = conditions.some((item: SearchCondition): boolean =>
        item.key === DOWNLOAD_INCREMENT_FIELD.key);
    if (hasIncrement && logic === 'or') {
        return '下载增量条件仅支持“满足全部条件（AND）”组合';
    }
    for (const condition of conditions) {
        if (condition.key !== DOWNLOAD_INCREMENT_FIELD.key) continue;
        const value = (condition.value ?? '').trim();
        if (!/^-?\d+$/.test(value)) {
            return '下载增量必须填写整数';
        }
    }
    return '';
}

export function normalizeSearchConditions(conditions: SearchCondition[]): SearchCondition[] {
    const normalized: SearchCondition[] = [];
    for (const condition of conditions) {
        const key = condition.key.trim();
        let value = condition.value?.trim() ?? '';
        if (!key) continue;
        if (operatorNeedsValue(condition.op) && !value) continue;
        // SQL LIKE 需要显式通配符；保留用户自行输入的模式。
        if (['like', 'not_like', 'i_like', 'not_i_like'].includes(condition.op) && !value.includes('%')) {
            value = `%${value}%`;
        }
        normalized.push({
            key,
            op: condition.op,
            value: operatorNeedsValue(condition.op) ? value : null,
        });
    }
    return normalized;
}

export function buildSearchExpression(
    logic: 'and' | 'or',
    conditions: SearchCondition[],
): SearchExpression | undefined {
    const normalized = normalizeSearchConditions(conditions);
    if (normalized.length === 0) return undefined;
    return logic === 'and' ? { and: normalized } : { or: normalized };
}
