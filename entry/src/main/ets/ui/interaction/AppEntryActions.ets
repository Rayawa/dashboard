import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { S_SITE_APP_DETAIL_QUERY, S_SITE_PUBLIC_BASE_URL } from '../../config/constants';
import type { MarketApp, SavedApp } from '../../models/types';
import { fetchAppByPackage } from '../../services/api/MarketApi';
import { getLocalCollection, saveCollectedApp } from '../../services/storage/storage';
import { WebShareManager } from '../../services/sharing/shareControl';
import { vibration } from '../../utils/device/vibration';
import { showToastSafely } from '../feedback/safeUi';

export function appEntry(app: MarketApp): SavedApp {
    return { appId: app.app_id, packageName: app.pkg_name, name: app.name, iconUrl: app.icon_url,
        developerName: app.developer_name, category: app.kind_name };
}

export async function showAppEntryActions(context: UIContext, app: SavedApp,
    onSelect?: () => void, onRemove?: () => void): Promise<void> {
    if (!app.appId && !app.packageName) return;
    vibration.dotVibration();
    const prompt = context.getPromptAction();
    let entry = app;
    let saved = false;
    try {
        const collection = await getLocalCollection();
        const existing = collection.apps.find((item: SavedApp) => app.appId ?
            item.appId === app.appId : item.packageName === app.packageName);
        if (existing) {
            entry = existing;
            saved = true;
        }
    } catch (_) { /* 分享不依赖本地收藏存储。 */ }

    const share: promptAction.Button = { text: '分享', color: $r('app.color.diff_content') };
    const collect: promptAction.Button = {
        text: saved || onRemove ? '取消收藏' : '添加到收藏', color: $r('app.color.diff_content'),
    };
    let index: number;
    try {
        const result = await prompt.showActionMenu({ title: entry.name,
            buttons: onSelect ? [{ text: '多选', color: $r('app.color.diff_content') }, share, collect] : [share, collect] });
        index = result.index;
    } catch (_) { return; }
    if (onSelect) {
        if (index === 0) { onSelect(); return; }
        index--;
    }
    if (index !== 0 && index !== 1) return;
    try {
        if (index === 1 && onRemove) { onRemove(); return; }
        if (!entry.appId) {
            const detail = await fetchAppByPackage(entry.packageName);
            if (!detail.data.success || !detail.data.data?.full_info.app_id) throw new Error('应用暂不可用');
            entry = appEntry(detail.data.data.full_info);
        }
        if (index === 0) {
            const url = `${S_SITE_PUBLIC_BASE_URL}${S_SITE_APP_DETAIL_QUERY}${encodeURIComponent(entry.appId)}`;
            const host = context.getHostContext() as common.UIAbilityContext;
            await WebShareManager.getInstance(host).showSystemShare(undefined, {
                url, title: `${entry.name}｜Dashboard应用看板`, description: entry.packageName,
            });
        } else {
            await saveCollectedApp(entry, !saved);
            showToastSafely(prompt, saved ? '取消收藏' : '收藏成功');
        }
    } catch (_) {
        showToastSafely(prompt, index === 0 ? '暂时无法分享，请重试' : '保存收藏失败，请重试');
    }
}
