import type { AppCollectionTarget, MarketApp } from '../../models/types';
import { formatCount, formatDateTime } from '../../utils/format/format';

function versionLabel(app: MarketApp): string {
    return app.version ? `版本 ${app.version}` : '';
}
function releaseLabel(timestamp: number): string {
    if (!Number.isFinite(timestamp) || timestamp <= 0) return '发布时间未知';
    const milliseconds = timestamp < 1000000000000 ? timestamp * 1000 : timestamp;
    return `发布于 ${formatDateTime(new Date(milliseconds).toISOString())}`;
}
export function appCollectionSubtitle(app: MarketApp, target: AppCollectionTarget): string {
    if (target.preset === 'listed') return [app.developer_name, app.kind_name].filter(Boolean).join(' · ');
    if (target.preset === 'release') return [app.developer_name, releaseLabel(app.release_date)].filter(Boolean).join(' · ');
    if (target.preset === 'rated') return `${app.total_star_rating_count || 0} 条评分`;
    if (target.developerId || target.developerName) return [app.kind_name, versionLabel(app)].filter(Boolean).join(' · ');
    if (target.category) return [app.developer_name, versionLabel(app)].filter(Boolean).join(' · ');
    if (target.preset === 'tablet' || target.preset === 'pc') return [app.developer_name, app.kind_name].filter(Boolean).join(' · ');
    return [app.developer_name, app.kind_name, versionLabel(app)].filter(Boolean).join(' · ');
}

export function appCollectionValue(app: MarketApp, target: AppCollectionTarget): string {
    if (target.preset === 'rated') return app.average_rating ? `${app.average_rating} 分` : '暂无评分';
    if (target.preset === 'release') return versionLabel(app) || '版本未知';
    if (target.preset === 'listed') return app.listed_at ? formatDateTime(app.listed_at).split(' ')[0] : '日期未知';
    return `${formatCount(app.download_count)} 次`;
}
