const TOPIC_ID_EXACT_REGEX = /^[a-f0-9]{32}$/i;
const TOPIC_ID_PARAM_REGEX = /[?&#](?:substance_id|substanceId|topic_id|topicId|id)=([a-f0-9]{32})(?:[&#]|$)/i;
const TOPIC_ID_PATH_REGEX = /(?:^|\/)(?:substance|topic)\/([a-f0-9]{32})(?:[/?#]|$)/i;
const TOPIC_ID_ANY_REGEX = /\b([a-f0-9]{32})\b/i;

/**
 * 从专题 ID 或包含专题 ID 的链接中提取 32 位十六进制 substance_id。
 */
export function extractTopicId(raw: string): string {
    const trimmed = raw.trim();
    if (!trimmed) return '';
    if (TOPIC_ID_EXACT_REGEX.test(trimmed)) return trimmed.toLowerCase();
    const paramMatch = trimmed.match(TOPIC_ID_PARAM_REGEX);
    if (paramMatch && paramMatch[1]) return paramMatch[1].toLowerCase();
    const pathMatch = trimmed.match(TOPIC_ID_PATH_REGEX);
    if (pathMatch && pathMatch[1]) return pathMatch[1].toLowerCase();
    const anyMatch = trimmed.match(TOPIC_ID_ANY_REGEX);
    return anyMatch && anyMatch[1] ? anyMatch[1].toLowerCase() : '';
}
