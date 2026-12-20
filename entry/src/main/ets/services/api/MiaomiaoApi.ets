import { http } from '@kit.NetworkKit';
import {
    CACHE_TTL_MIAOMIAO_MS,
    MIAOMIAO_NETWORK_TIMEOUT_MS,
    SAPIBaseURL,
    SUBMIT_PLATFORM,
} from '../../config/constants';
import { buildInviteRecordsPath, miaomiaoIconPath } from '../../domain/miaomiao/InviteInput';
import type { RequestScope } from '../cache/CachedRequest';
import { postNoCache, requestJson } from './MarketRequest';
import type { ApiDataResult, BaseAPIResponse } from '../../models/types';
import type {
    AppTestResolveResult,
    HarmonyAppInfoResult,
    InviteRecordsPage,
    InviteRecordsQuery,
    InviteSubmitComment,
    InviteSubmitRequest,
    InviteSubmitResult,
    InviteTestResult,
    PrivacyQueryResult,
    StoredInviteTaskDetail,
    WearableAppResult,
} from '../../models/miaomiaoTypes';

export function miaomiaoIconUrl(rawUrl: string | undefined): string {
    const path = miaomiaoIconPath(rawUrl);
    return path ? `${SAPIBaseURL.toString()}${path}` : '';
}

export function resolveAppTest(
    input: string,
    force: boolean = false,
    scope?: RequestScope,
): Promise<ApiDataResult<BaseAPIResponse<AppTestResolveResult>>> {
    const path = `miaomiao/apptest?input=${encodeURIComponent(input.trim())}`;
    return requestJson<BaseAPIResponse<AppTestResolveResult>>(
        path, CACHE_TTL_MIAOMIAO_MS, force, http.RequestMethod.GET, undefined, undefined, scope, MIAOMIAO_NETWORK_TIMEOUT_MS,
    );
}

export function fetchInviteTest(
    input: string,
    appoid?: string,
    invitationCode?: string,
    force: boolean = false,
    scope?: RequestScope,
): Promise<ApiDataResult<BaseAPIResponse<InviteTestResult>>> {
    const params: string[] = [`input=${encodeURIComponent(input.trim())}`];
    if (appoid?.trim()) params.push(`appoid=${encodeURIComponent(appoid.trim())}`);
    if (invitationCode?.trim()) params.push(`invitation_code=${encodeURIComponent(invitationCode.trim())}`);
    const path = `miaomiao/invite-test?${params.join('&')}`;
    return requestJson<BaseAPIResponse<InviteTestResult>>(
        path, CACHE_TTL_MIAOMIAO_MS, force, http.RequestMethod.GET, undefined, undefined, scope, MIAOMIAO_NETWORK_TIMEOUT_MS,
    );
}

export function fetchInviteRecords(
    query: InviteRecordsQuery = {},
    force: boolean = false,
    scope?: RequestScope,
): Promise<ApiDataResult<BaseAPIResponse<InviteRecordsPage>>> {
    const path = buildInviteRecordsPath(query);
    return requestJson<BaseAPIResponse<InviteRecordsPage>>(
        path, CACHE_TTL_MIAOMIAO_MS, force, http.RequestMethod.GET, undefined, undefined, scope, MIAOMIAO_NETWORK_TIMEOUT_MS,
    );
}

export function fetchInviteRecordDetail(
    taskId: string,
    force: boolean = false,
    scope?: RequestScope,
): Promise<ApiDataResult<BaseAPIResponse<StoredInviteTaskDetail>>> {
    const path = `miaomiao/invite-records/${encodeURIComponent(taskId.trim())}`;
    return requestJson<BaseAPIResponse<StoredInviteTaskDetail>>(
        path, CACHE_TTL_MIAOMIAO_MS, force, http.RequestMethod.GET, undefined, undefined, scope, MIAOMIAO_NETWORK_TIMEOUT_MS,
    );
}

export function submitInvite(
    input: string,
    user?: string,
    note?: string,
): Promise<BaseAPIResponse<InviteSubmitResult>> {
    const comment: InviteSubmitComment = {
        user: user?.trim() || undefined,
        platform: SUBMIT_PLATFORM,
        note: note?.trim() || undefined,
    };
    const body: InviteSubmitRequest = {
        input: input.trim(),
        comment,
    };
    return postNoCache<BaseAPIResponse<InviteSubmitResult>>(
        'miaomiao/invite-submit',
        body,
        MIAOMIAO_NETWORK_TIMEOUT_MS,
    );
}

export function fetchAppPrivacy(
    input: string,
    force: boolean = false,
    scope?: RequestScope,
): Promise<ApiDataResult<BaseAPIResponse<PrivacyQueryResult>>> {
    const path = `miaomiao/privacy?input=${encodeURIComponent(input.trim())}`;
    return requestJson<BaseAPIResponse<PrivacyQueryResult>>(
        path, CACHE_TTL_MIAOMIAO_MS, force, http.RequestMethod.GET, undefined, undefined, scope, MIAOMIAO_NETWORK_TIMEOUT_MS,
    );
}

export function fetchWearableApp(
    input: string,
    force: boolean = false,
    scope?: RequestScope,
): Promise<ApiDataResult<BaseAPIResponse<WearableAppResult>>> {
    const path = `miaomiao/wearable?input=${encodeURIComponent(input.trim())}`;
    return requestJson<BaseAPIResponse<WearableAppResult>>(
        path, CACHE_TTL_MIAOMIAO_MS, force, http.RequestMethod.GET, undefined, undefined, scope, MIAOMIAO_NETWORK_TIMEOUT_MS,
    );
}

export function fetchLiveAppInfo(
    input: string,
    force: boolean = false,
    scope?: RequestScope,
): Promise<ApiDataResult<BaseAPIResponse<HarmonyAppInfoResult>>> {
    const path = `miaomiao/appinfo?input=${encodeURIComponent(input.trim())}`;
    return requestJson<BaseAPIResponse<HarmonyAppInfoResult>>(
        path, CACHE_TTL_MIAOMIAO_MS, force, http.RequestMethod.GET, undefined, undefined, scope, MIAOMIAO_NETWORK_TIMEOUT_MS,
    );
}
