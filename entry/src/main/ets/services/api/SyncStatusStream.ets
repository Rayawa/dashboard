import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { createApiRequestHeaders, DEFAULT_NETWORK_TIMEOUT_MS, SAPIBaseURL } from '../../config/constants';
import { SyncStatusParser } from '../../domain/market/SyncStatus';
import type { SyncStatusInfo } from '../../models/types';
import type { RequestScope } from '../cache/CachedRequest';

/** Reconnect while the owning page remains active. Cancelling the scope also stops retries. */
export function subscribeSyncStatus(scope: RequestScope, onStatus: (status: SyncStatusInfo) => void,
    onDisconnected?: () => void): void {
    if (scope.cancelled) return;
    let request: http.HttpRequest | undefined = undefined;
    let retryTimer: number = -1;
    let retryDelay: number = 1000;

    const connect = async (): Promise<void> => {
        if (scope.cancelled) return;
        let current: http.HttpRequest | undefined = undefined;
        try {
            current = http.createHttp();
            request = current;
            const parser = new SyncStatusParser();
            const decoder = util.TextDecoder.create('utf-8');
            current.on('dataReceive', (chunk: ArrayBuffer): void => {
                if (scope.cancelled || request !== current) return;
                parser.push(decoder.decodeToString(new Uint8Array(chunk), { stream: true }), (status): void => {
                    if (scope.cancelled || request !== current) return;
                    retryDelay = 1000;
                    onStatus(status);
                });
            });
            const headers = createApiRequestHeaders();
            headers['Accept'] = 'text/event-stream';
            await current.requestInStream(`${SAPIBaseURL.toString()}sync_status/stream`, {
                method: http.RequestMethod.GET,
                header: headers,
                usingCache: false,
                connectTimeout: DEFAULT_NETWORK_TIMEOUT_MS,
                readTimeout: 30000,
            });
        } catch (_) { /* 首页现有快照仍可显示，稍后重新连接。 */ }
        finally {
            if (current && request === current) {
                request = undefined;
                try { current.destroy(); } catch (_) { /* Continue reconnecting. */ }
            }
            if (!scope.cancelled) {
                onDisconnected?.();
                retryTimer = setTimeout((): void => { retryTimer = -1; connect(); }, retryDelay);
                retryDelay = Math.min(30000, retryDelay * 2);
            }
        }
    };

    scope.onCancel((): void => {
        if (retryTimer >= 0) clearTimeout(retryTimer);
        retryTimer = -1;
        const current = request;
        request = undefined;
        try { current?.destroy(); } catch (_) { /* Scope is already cancelled. */ }
    });
    connect();
}
