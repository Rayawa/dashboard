import type { InviteRecordsQuery } from '../../models/miaomiaoTypes';

const TASK_ID_EXACT_REGEX = /^[a-f0-9]{32}$/i;
const SHORT_CODE_EXACT_REGEX = /^[a-zA-Z0-9_-]{8,24}$/;
const INVITE_URL_PATTERNS: string[] = [
    'appgallery.huawei.com/apptest/',
    'appgallery.huawei.com/link/invite-test-wap',
    'apptest://appgallery.huawei.com/apptest',
    'store://appgallery.huawei.com/app/test',
];

export type InviteStatusTone = 'green' | 'orange' | 'red' | 'secondary';

/**
 * 判断输入是否可能为邀测链接、AppTest 短链、深链或 32 位任务 ID。
 */
export function isLikelyInviteInput(raw: string): boolean {
    const trimmed = raw.trim();
    if (!trimmed) return false;
    if (TASK_ID_EXACT_REGEX.test(trimmed)) return true;
    const lower = trimmed.toLowerCase();
    return INVITE_URL_PATTERNS.some((pattern: string): boolean => lower.includes(pattern));
}

/**
 * 区分 AppTest 公开短链/短码与 invite-test 任务链接/任务 ID。
 */
export function isLikelyAppTestShortInput(raw: string): boolean {
    const trimmed = raw.trim();
    if (!trimmed) return false;
    if (TASK_ID_EXACT_REGEX.test(trimmed)) return false;
    const lower = trimmed.toLowerCase();
    if (lower.includes('/apptest/join/') || lower.includes('invite-test-wap') || lower.includes('taskid=')) {
        return false;
    }
    if (lower.includes('appgallery.huawei.com/apptest/') || lower.includes('apptest://appgallery.huawei.com/apptest')) {
        return true;
    }
    return SHORT_CODE_EXACT_REGEX.test(trimmed) && /[a-zA-Z]/.test(trimmed);
}

export function inviteStatusLabel(status: number | null | undefined): string {
    if (status === 0) return '可加入测试';
    if (status === -1) return '未开始或已过期';
    if (status === -2) return '已失效';
    if (status === -3) return '设备不支持';
    return '状态未知';
}

export function inviteStatusTone(status: number | null | undefined): InviteStatusTone {
    if (status === 0) return 'green';
    if (status === -1) return 'orange';
    if (status === -2 || status === -3) return 'red';
    return 'secondary';
}

/**
 * 构造妙妙工具受信任图标代理的相对路径。
 */
export function miaomiaoIconPath(rawUrl: string | undefined): string {
    const trimmed = (rawUrl ?? '').trim();
    if (!trimmed) return '';
    const lower = trimmed.toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) return '';
    return `miaomiao/icon?url=${encodeURIComponent(trimmed)}`;
}

/**
 * 构造邀测记录列表的查询路径。
 */
export function buildInviteRecordsPath(query: InviteRecordsQuery = {}): string {
    const params: string[] = [];
    const q = query.q?.trim() ?? '';
    if (q) params.push(`q=${encodeURIComponent(q)}`);
    if (query.status !== undefined && Number.isFinite(query.status)) {
        params.push(`status=${Math.trunc(query.status)}`);
    }
    if (query.listed !== undefined) {
        params.push(`listed=${query.listed ? 'true' : 'false'}`);
    }
    const limit = Math.max(1, Math.min(200, Math.floor(query.limit ?? 20)));
    const offset = Math.max(0, Math.floor(query.offset ?? 0));
    params.push(`limit=${limit}`);
    params.push(`offset=${offset}`);
    return `miaomiao/invite-records?${params.join('&')}`;
}
