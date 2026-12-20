export interface TestTaskInfo {
    task_id: string;
    task_type: number | null;
    status: number | null;
    start_time: string;
    end_time: string;
    site: string;
}

export interface TestAppInfo {
    app_id: string;
    app_oid: string;
    app_name: string;
    app_icon: string;
    version_name: string;
    version_code: string;
    build: string;
    test_desc: string;
    app_desc: string;
    ctype: number | null;
    device_types: string[];
}

export interface AppTestLinks {
    invite_test_wap: string;
    invite_test_wap_with_appoid: string | null;
    apptest_join: string;
    apptest_deeplink: string;
    store_deeplink: string;
}

export interface AppTestResolveResult {
    invite_code: string;
    rtn_code: number;
    rtn_desc: string;
    business_code: number | null;
    task_info: TestTaskInfo | null;
    app_info: TestAppInfo | null;
    links: AppTestLinks | null;
}

export interface InviteTestLinks {
    invite_test_wap: string;
    apptest_join: string;
    store_deeplink: string;
}

export interface OtherTestVersion {
    task_id: string;
    app_id: string;
    app_oid: string;
    app_name: string;
    version_name: string;
    version_code: string;
    start_time: string;
    end_time: string;
    test_desc: string;
    raw_summary: string;
}

export interface InviteTestResult {
    task_id: string;
    invitation_code: string | null;
    rtn_code: number;
    rtn_desc: string;
    task_info: TestTaskInfo | null;
    app_info: TestAppInfo | null;
    other_versions: OtherTestVersion[];
    links: InviteTestLinks;
}

export interface StoredInviteSiblingTask {
    task_id: string;
    status: number | null;
    version_name: string;
    version_code: string;
    start_time: string | null;
    end_time: string | null;
    last_synced_at: string;
}

export interface StoredInviteTaskSummary {
    task_id: string;
    app_id: string;
    app_oid: string | null;
    app_name: string;
    app_icon: string;
    app_desc: string;
    ctype: number | null;
    task_type: number | null;
    status: number | null;
    site: string;
    start_time: string | null;
    end_time: string | null;
    version_name: string;
    version_code: string;
    build: string;
    test_desc: string;
    device_types: string[];
    link_count: number;
    latest_invite_code: string | null;
    latest_invitation_code: string | null;
    is_listed_on_market: boolean;
    listed_pkg_name: string | null;
    first_seen_at: string;
    last_synced_at: string;
    task_count: number;
    tasks?: StoredInviteSiblingTask[];
}

export interface StoredInviteLink {
    id: number;
    link_type: string;
    normalized_url: string;
    invite_code: string | null;
    invitation_code: string | null;
    app_oid: string | null;
    business_code: number | null;
    rtn_code: number | null;
    rtn_desc: string;
    first_seen_at: string;
    last_seen_at: string;
    last_checked_at: string | null;
}

export interface StoredInviteTaskHistory {
    id: number;
    status: number | null;
    start_time: string | null;
    end_time: string | null;
    version_name: string;
    version_code: string;
    build: string;
    test_desc: string;
    device_types: string[];
    created_at: string;
}

export interface StoredInviteTaskDetail {
    summary: StoredInviteTaskSummary;
    links: StoredInviteLink[];
    history: StoredInviteTaskHistory[];
    sibling_tasks: StoredInviteSiblingTask[];
}

export interface InviteRecordsPage {
    items: StoredInviteTaskSummary[];
    total: number;
    total_tasks: number;
    limit: number;
    offset: number;
}

export interface InviteRecordsQuery {
    q?: string;
    status?: number;
    listed?: boolean;
    limit?: number;
    offset?: number;
}

export interface InviteSubmitComment {
    user?: string;
    platform?: string;
    note?: string;
}

export interface InviteSubmitRequest {
    input: string;
    comment?: InviteSubmitComment;
}

export interface InviteSubmitResult {
    kind: string;
    task_id: string | null;
    app_id: string | null;
    app_name: string | null;
    app_icon: string | null;
    version_name: string | null;
    version_code: string | null;
    status: number | null;
    business_code: number | null;
    invite_test_wap: string | null;
    apptest: AppTestResolveResult | null;
    invite_test: InviteTestResult | null;
}

export interface PrivacyTextItem {
    title: string;
    sub_title: string;
}

export interface PrivacySceneGroup {
    scene_name: string;
    items: PrivacyTextItem[];
}

export interface SafeAccessItem {
    short_name: string;
    name: string;
    description: string;
    details: PrivacyTextItem[];
}

export interface SafeAccessSection {
    title: string;
    hint_title: string;
    hint_text: string;
    items: SafeAccessItem[];
}

export interface PrivacyIntroCategory {
    name: string;
    items: PrivacyTextItem[];
}

export interface AppPermissionItem {
    group_desc: string;
    label: string;
    permission_str: string;
    description: string;
}

export interface PrivacyQueryResult {
    app_id: string;
    app_name: string | null;
    pkg_name: string | null;
    icon_url: string | null;
    intro_rtn_code: number | null;
    collect_rtn_code: number | null;
    summary_title: string;
    summary_subtitle: string;
    privacy_policy_url: string | null;
    data_scenes: PrivacySceneGroup[];
    safe_access: SafeAccessSection | null;
    intro_categories: PrivacyIntroCategory[];
    permissions: AppPermissionItem[];
}

export interface WearableAppResult {
    app_id: string;
    rtn_code: number;
    rtn_desc: string;
    name: string;
    package_name: string;
    app_oid: string;
    icon_url: string;
    memo: string;
    tag_name: string;
    developer: string;
    privacy_url: string;
    version: string;
    version_code: string;
    size_bytes: number | null;
    size_desc: string;
    sha256: string;
    down_count_desc: string;
    min_hmos_api_version: number | null;
    min_ohos_api_version: number | null;
    compile_sdk_api_level: number | null;
    ctype: number | null;
    score: string;
    total_rating_count: number | null;
    pay_app: number | null;
    app_intro: string;
    update_title: string;
    update_notes: string;
    permission_guideline: string;
    permissions: AppPermissionItem[];
    screenshots: string[];
}

export interface HarmonyAppInfoResult {
    app_id: string;
    alliance_app_id: string;
    name: string;
    pkg_name: string;
    icon_url: string;
    developer_name: string;
    dev_en_name: string;
    supplier: string;
    kind_type_name: string;
    kind_name: string;
    tag_name: string;
    brief_desc: string;
    description: string;
    privacy_url: string;
    ctype: number | null;
    price: string;
    is_shelves: number | null;
    iap: number | null;
    version: string;
    version_code: number | null;
    size_bytes: number | null;
    sha256: string;
    down_count: string;
    down_count_desc: string;
    release_date: number | null;
    min_sdk: string;
    target_sdk: string;
    min_hmos_api_level: number | null;
    compile_sdk_version: number | null;
    api_release_type: string;
    main_device_codes: string[];
    compatible_device_codes: string[];
    release_countries: string[];
    new_features: string;
    upgrade_msg: string;
    permissions: AppPermissionItem[];
}

export interface InviteRecordsTarget {
    openSubmit?: boolean;
    initialInput?: string;
}

export interface InviteDetailTarget {
    taskId?: string;
    prefillSummary?: StoredInviteTaskSummary;
    liveResult?: InviteTestResult;
    appTestResult?: AppTestResolveResult;
}

export interface QueryToolTarget {
    initialInput?: string;
    autoRun?: boolean;
}
