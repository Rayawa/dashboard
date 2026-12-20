import type { SyncDuration, SyncStatusInfo } from '../../models/types';

export function durationSeconds(duration: SyncDuration | number | null | undefined): number | undefined {
    if (duration === null || duration === undefined) return undefined;
    const seconds = typeof duration === 'number' ? duration : duration.secs + duration.nanos / 1000000000;
    return Number.isFinite(seconds) && seconds >= 0 ? seconds : undefined;
}

/** Parse complete SSE events regardless of HTTP chunk boundaries. */
export class SyncStatusParser {
    private buffer: string = '';
    private event: string = '';
    private data: string[] = [];

    push(chunk: string, onStatus: (status: SyncStatusInfo) => void): void {
        this.buffer += chunk;
        let newline = this.buffer.indexOf('\n');
        while (newline >= 0) {
            let line = this.buffer.substring(0, newline);
            this.buffer = this.buffer.substring(newline + 1);
            if (line.endsWith('\r')) line = line.substring(0, line.length - 1);
            if (line.length === 0) {
                const status = this.readStatus();
                this.event = '';
                this.data = [];
                if (status) onStatus(status);
            } else if (line.startsWith('event:')) {
                this.event = line.substring(6).trim();
            } else if (line.startsWith('data:')) {
                const value = line.substring(5);
                this.data.push(value.startsWith(' ') ? value.substring(1) : value);
            }
            newline = this.buffer.indexOf('\n');
        }
    }

    private readStatus(): SyncStatusInfo | undefined {
        if (this.event !== 'sync_status' || this.data.length === 0) return undefined;
        try {
            const status = JSON.parse(this.data.join('\n')) as SyncStatusInfo;
            if (status && typeof status.is_syncing_all === 'boolean' &&
                typeof status.total_processed === 'number' && typeof status.total_inserted === 'number' &&
                typeof status.total_skipped === 'number' && typeof status.total_failed === 'number') {
                return status;
            }
        } catch (_) { /* 后续事件仍然可以正常解析。 */ }
        return undefined;
    }
}
