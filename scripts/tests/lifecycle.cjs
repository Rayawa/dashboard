// Focused regression cases for ownership, late completion and native resource cleanup.
module.exports = ({ test, assert, load, compile, methodsFrom, etsRoot, fs, path }) => {
  const sourcePath = relative => path.join(etsRoot, relative);
  const source = relative => fs.readFileSync(sourcePath(relative), 'utf8');
  const { RequestScope } = load(sourcePath('services/cache/CachedRequest.ets'));
  const tick = () => new Promise(resolve => setImmediate(resolve));
  const deferred = () => {
    let resolve, reject;
    const promise = new Promise((yes, no) => { resolve = yes; reject = no; });
    return { promise, resolve, reject };
  };

  test('cancelled native frame callbacks release captured actions before the next frame', () => {
    const { FrameScheduler } = compile(source('utils/runtime/FrameScheduler.ets'), {
      require: () => ({ FrameCallback: class {} }),
    });
    const callbacks = [], context = { postFrameCallback: callback => callbacks.push(callback) };
    const scheduler = new FrameScheduler(); let runs = 0;
    scheduler.request(context, () => runs++); scheduler.cancel();
    assert.equal(callbacks[0].action, undefined);
    callbacks[0].onFrame(0); assert.equal(runs, 0);
    scheduler.request(context, () => runs++);
    callbacks[1].onFrame(0); callbacks[1].onFrame(0);
    assert.equal(runs, 1); assert.equal(callbacks[1].action, undefined);
  });

  test('failed native frame registration releases its action and allows retry', () => {
    const { FrameScheduler } = compile(source('utils/runtime/FrameScheduler.ets'), {
      require: () => ({ FrameCallback: class {} }),
    });
    const scheduler = new FrameScheduler(); let callback, runs = 0;
    assert.throws(() => scheduler.request({ postFrameCallback: frame => { callback = frame; throw Error('detached'); } },
      () => runs++), /detached/);
    assert.equal(callback.action, undefined);
    scheduler.request({ postFrameCallback: frame => { callback = frame; } }, () => runs++);
    callback.onFrame(0); assert.equal(runs, 1);
  });

  test('replaced and cancelled deferred callbacks cannot run even if already queued', () => {
    const callbacks = new Map(), cleared = [];
    let next = 0, runs = 0;
    const { DeferredTask } = compile(source('utils/runtime/DeferredTask.ets'), {
      setTimeout: action => { callbacks.set(++next, action); return next; },
      clearTimeout: id => cleared.push(id),
    });
    const task = new DeferredTask();
    task.schedule(() => runs++); task.schedule(() => runs += 10);
    callbacks.get(1)(); assert.equal(runs, 0);
    callbacks.get(2)(); assert.equal(runs, 10);
    task.schedule(() => runs += 100); task.cancel(); callbacks.get(3)();
    assert.equal(runs, 10); assert.deepEqual(cleared, [1, 3]);
  });

  test('search input preserves routing precedence and normalizes lowercase app IDs', () => {
    const { searchTargetFromInput } = load(sourcePath('domain/search/SearchInput.ets'));
    const target = input => JSON.parse(JSON.stringify(searchTargetFromInput(input)));
    assert.deepEqual(target('c123456'), { appId: 'C123456' });
    assert.deepEqual(target('com.example.app'), { packageName: 'com.example.app' });
    assert.deepEqual(target('https://example.org/?app_id=C12&pkg=com.other'), { appId: 'C12' });
    assert.deepEqual(target('https://example.org/#/detail?pkg=com.example%2Eapp'), { packageName: 'com.example.app' });
    assert.deepEqual(target('https://example.org/?app_id=%broken'), { appId: '%broken' });
    assert.deepEqual(target('备忘录'), {});
  });

  test('query values retain literal equals signs and plus decoding', () => {
    const { URLSearchParams } = load(sourcePath('utils/url/URLSearchParams.ets'));
    const params = new URLSearchParams('token=a=b=c&label=a+b&encoded=%3D');
    assert.equal(params.get('token'), 'a=b=c');
    assert.equal(params.get('label'), 'a b'); assert.equal(params.get('encoded'), '=');
    assert.equal(new URLSearchParams(params.toString()).get('token'), 'a=b=c');
    const { URL } = load(sourcePath('utils/url/url.ets'));
    assert.equal(new URL('/api/v0/', 'https://example.org:10003/').toString(), 'https://example.org:10003/api/v0/');
    assert.equal(new URL('dashboard', new URL('https://example.org/')).toString(), 'https://example.org/dashboard');
  });

  test('search relevance is stable and leaves the API result array unchanged', () => {
    const { sortSearchResults } = load(sourcePath('domain/search/SearchInput.ets'));
    const apps = [{ name: 'My Notes', pkg_name: 'com.a' }, { name: 'Notes Plus' },
      { name: 'Other', pkg_name: 'notes.widget' }, { name: 'NOTES' }, { name: 'Notes Two' }];
    const sorted = sortSearchResults(apps, ' notes ');
    assert.deepEqual(Array.from(sorted, app => app.name), ['NOTES', 'Notes Plus', 'Notes Two', 'Other', 'My Notes']);
    assert.equal(apps[0].name, 'My Notes');
  });

  test('leaving search cancels all delayed work and both request scopes', () => {
    const Search = methodsFrom(sourcePath('pages/search/SearchPage.ets'), ['aboutToDisappear'], {
      cancelStaggerEnterAnimation() {},
    });
    let cancelledTasks = 0;
    const task = () => ({ cancel: () => cancelledTasks++ });
    const search = Object.assign(new Search(), { requestScope: new RequestScope(), recommendationScope: new RequestScope(),
      pendingSearch: task(), backgroundRefresh: task(), pendingDetail: task(), pendingFocus: task(), visible: true,
      lifecycleToken: 1, searchRequestToken: 2, backgroundUpdateToken: 3, loading: true, openDetailAfterSearch: true });
    search.aboutToDisappear();
    assert.equal(search.requestScope.cancelled, true); assert.equal(search.recommendationScope.cancelled, true);
    assert.equal(cancelledTasks, 4); assert.equal(search.visible, false); assert.equal(search.loading, false);
    assert.equal(search.searchRequestToken, 3); assert.equal(search.openDetailAfterSearch, false);
  });

  test('incoming search replaces an in-flight command before scheduling its successor', () => {
    let command = { rawText: 'com.first', autoRun: true }, scheduled;
    const Search = methodsFrom(sourcePath('pages/search/SearchPage.ets'), ['consumePendingTarget'], {
      RequestScope, consumeSearchTarget: () => command,
    });
    const search = Object.assign(new Search(), { visible: true, requestScope: new RequestScope(), loading: true,
      searchRequestToken: 1, backgroundUpdateToken: 1, backgroundRefresh: { cancel() {} }, pendingDetail: { cancel() {} },
      pendingSearch: { cancel: () => { scheduled = undefined; }, schedule: action => { scheduled = action; } },
      search: history => { search.ran = [search.input, history]; } });
    const oldScope = search.requestScope;
    search.consumePendingTarget(); assert.equal(oldScope.cancelled, true); assert.equal(search.loading, false);
    command = { appId: 'C222', autoRun: true, recordHistory: true };
    search.consumePendingTarget(); scheduled(); assert.deepEqual(search.ran, ['C222', true]);
    command = { rawText: 'draft', autoRun: false };
    search.consumePendingTarget(); assert.equal(scheduled, undefined);
  });

  test('search orchestrates name and identifier lookups without navigating after a late completion', async () => {
    const { searchTargetFromInput } = load(sourcePath('domain/search/SearchInput.ets'));
    const { isLikelyInviteInput } = load(sourcePath('domain/miaomiao/InviteInput.ets'));
    const Search = methodsFrom(sourcePath('pages/search/SearchPage.ets'), ['search', 'isSearchCurrent', 'isVisible'], {
      RequestScope, searchTargetFromInput, isLikelyInviteInput, showToastSafely() { throw Error('unexpected toast'); },
    });
    for (const input of ['备忘录', 'c123']) {
      const pending = deferred(), calls = [];
      const search = Object.assign(new Search(), { input, visible: true, lifecycleToken: 1, searchRequestToken: 1,
        backgroundUpdateToken: 1, requestScope: new RequestScope(), backgroundRefresh: { cancel() {} },
        pendingDetail: { cancel() {} }, setResults() {}, remember: async () => calls.push('history'),
        searchByName: () => { calls.push('name'); return pending.promise; },
        searchByTarget: target => { calls.push(target.appId); return pending.promise; },
        openDetailIfRequested: () => calls.push('navigate') });
      const operation = search.search(); await tick();
      assert.deepEqual(calls, ['history', input === '备忘录' ? 'name' : 'C123']);
      search.searchRequestToken++; search.loading = true;
      pending.resolve(); await operation;
      assert.equal(calls.includes('navigate'), false); assert.equal(search.loading, true);
    }
  });

  test('detail history keeps valid ratings ordered and bounds long series while preserving endpoints', () => {
    const { detailRatingPoints, detailDownloadPoints } = load(sourcePath('domain/detail/DetailHistory.ets'));
    const history = [
      { report_date: '2026-10-22', cumulative_avg_rating_high_prec: 4.2, cumulative_total_count: 10 },
      { report_date: 'bad', cumulative_avg_rating_high_prec: 4 },
      { report_date: '2026-10-21', cumulative_avg_rating_high_prec: 6 },
      { report_date: '2026-10-20', cumulative_avg_rating_origin: 3.9, cumulative_total_count: 5 },
    ];
    const ratings = detailRatingPoints(history);
    assert.deepEqual(Array.from(ratings, point => point.value), [3.9, 4.2]);
    assert.match(ratings[1].detail, /累计 10 条评分/);
    assert.equal(history[0].report_date, '2026-10-22');
    const metrics = Array.from({ length: 1000 }, (_, i) => ({
      download_count: i * 100, created_at: new Date(Date.UTC(2024, 0, i + 1)).toISOString(), version: '1.0',
    }));
    const points = detailDownloadPoints(metrics);
    assert.ok(points.length <= 360); assert.equal(points[0].value, 0); assert.equal(points.at(-1).value, 99900);
  });

  test('every discovery API forwards the caller scope without changing query or body contracts', async () => {
    const calls = [];
    const submissions = [];
    const api = compile(source('services/api/MarketApi.ets'), { require: name => {
      if (name === '@kit.NetworkKit') return { http: { RequestMethod: { GET: 'GET', POST: 'POST' } } };
      if (name.endsWith('/constants')) return { SUBMIT_PLATFORM: 'ray_dashboard/test' };
      if (name.endsWith('/MarketRequest')) return {
        requestJson: (...args) => { calls.push(args); return Promise.resolve({}); },
        postNoCache: (...args) => { submissions.push(args); return Promise.resolve({}); },
      };
      if (name.endsWith('/AppListQuery')) return load(sourcePath('domain/apps/AppListQuery.ets'));
      if (name.endsWith('/RankingQuery')) return load(sourcePath('domain/rankings/RankingQuery.ets'));
      throw Error(`Unexpected API import ${name}`);
    } });
    const scope = new RequestScope(), expression = { and: [] };
    await api.fetchAppsQuery({ page: 2, pageSize: 20, sort: 'download_count', desc: true }, expression, scope);
    await api.fetchDownloadGrowth({}, undefined, scope);
    await api.fetchCategoryGrowth({ kind: 'category' }, scope);
    await api.fetchTopics(2, 20, false, scope);
    await api.fetchTopic('topic/1', false, scope);
    await api.fetchDownloadGrowth({}, expression, scope);
    await api.fetchRatingRanking(20, 2, false, scope);
    await api.fetchRatingDistribution(false, scope);
    await api.fetchRatingDistribution(false, scope, expression);
    await api.fetchSdkDistribution('min_sdk', false, scope, expression);
    await api.fetchSdkDistribution('target_sdk', false, scope, expression);
    await api.submitTopic('topic/1', { user: 'tester' });
    for (const call of calls) assert.equal(call[6], scope);
    assert.equal(calls[0][3], 'POST'); assert.equal(calls[0][4], expression);
    assert.equal(calls[4][0], 'substance/topic%2F1');
    assert.equal(calls[5][3], 'POST'); assert.equal(calls[5][4], expression);
    assert.equal(calls[6][0], 'rankings/ratings?limit=20&page=2');
    assert.equal(calls[7][3], 'GET'); assert.equal(calls[7][4], undefined);
    for (const [index, endpoint] of [[8, 'rating'], [9, 'min_sdk'], [10, 'target_sdk']]) {
      assert.equal(calls[index][0], `charts/${endpoint}`);
      assert.equal(calls[index][3], 'POST'); assert.equal(calls[index][4], expression);
    }
    assert.equal(submissions[0][0], 'submit_substance/topic%2F1');
    assert.equal(submissions[0][1].comment.user, 'tester');
    assert.equal(submissions[0][1].comment.platform, 'ray_dashboard/test');
  });

  test('advanced search editing preserves the latest field, operator and value', () => {
    const search = load(sourcePath('domain/search/SearchExpression.ets'));
    const Panel = methodsFrom(sourcePath('components/apps/AdvancedSearchPanel.ets'),
      ['fieldIndex', 'conditionTitle', 'statusText', 'updateCondition', 'changeOperator', 'changeValue', 'toggleCondition',
        'setLogic', 'addCondition', 'removeCondition', 'apply'], search);
    let expression;
    const panel = Object.assign(new Panel(), { fields: search.ADVANCED_SEARCH_FIELDS,
      conditions: [{ key: 'name', op: 'i_like', value: '' }],
      logicIndex: 0, vibrate() {}, onApply: value => { expression = value; } });
    panel.updateCondition(0, 'dev_id', 'i_like', '');
    const equals = search.operatorsForField('dev_id').findIndex(option => option.op === 'eq');
    panel.changeOperator(0, equals);
    panel.changeValue(0, '123');
    assert.equal(panel.draftChanged, true);
    panel.apply();
    assert.equal(expression.and[0].key, 'dev_id');
    assert.equal(expression.and[0].op, 'eq');
    assert.equal(expression.and[0].value, '123');
    assert.equal(panel.draftChanged, false);
    assert.equal(panel.expandedIndex, -1);
    const notNull = search.operatorsForField('dev_id').findIndex(option => option.op === 'is_not_null');
    panel.changeOperator(0, notNull);
    panel.changeValue(0, 'late input');
    panel.apply();
    assert.equal(expression.and[0].key, 'dev_id');
    assert.equal(expression.and[0].op, 'is_not_null');
    assert.equal(expression.and[0].value, null);
    panel.addCondition();
    assert.equal(panel.expandedIndex, 1);
    const previous = expression;
    panel.apply();
    assert.equal(expression, previous);
    assert.ok(panel.validationMessage.includes('第2个条件'));
    assert.equal(panel.statusText(), '待应用');
    panel.changeValue(1, 'Harmony');
    panel.toggleCondition(1);
    panel.setLogic(1);
    panel.apply();
    assert.equal(expression.or.length, 2);
    assert.equal(expression.or[0].key, 'dev_id');
    assert.equal(expression.or[1].value, '%Harmony%');
    panel.removeCondition(0);
    assert.equal(panel.conditions[0].value, 'Harmony');
    assert.equal(panel.draftChanged, true);
    panel.apply();
    panel.loading = true; assert.equal(panel.statusText(), '筛选中');
    panel.loading = false; panel.failed = true; assert.equal(panel.statusText(), '筛选失败');
  });

  test('sync stream reconnects after completion and cancels active connections or scheduled retries', async () => {
    const connections = [], timers = new Map(), updates = [];
    let nextTimer = 0;
    const { subscribeSyncStatus } = compile(source('services/api/SyncStatusStream.ets'), {
      setTimeout: (fn, wait) => { const id = ++nextTimer; timers.set(id, { fn, wait }); return id; },
      clearTimeout: id => timers.delete(id),
      require: name => {
        if (name.endsWith('/constants')) return { SAPIBaseURL: { toString: () => 'https://api.test/' },
          DEFAULT_NETWORK_TIMEOUT_MS: 10000, createApiRequestHeaders: () => ({ 'User-Agent': 'test' }) };
        if (name.endsWith('/SyncStatus')) return load(sourcePath('domain/market/SyncStatus.ets'));
        if (name === '@kit.ArkTS') return { util: { TextDecoder: { create: () => {
          const decoder = new TextDecoder(); return { decodeToString: (bytes, options) => decoder.decode(bytes, options) };
        } } } };
        if (name === '@kit.NetworkKit') return { http: { RequestMethod: { GET: 'GET' }, createHttp: () => {
          const pending = deferred(), connection = { pending, destroyed: 0 };
          connections.push(connection);
          return { on: (_name, callback) => { connection.receive = callback; },
            requestInStream: (url, options) => {
              assert.equal(url, 'https://api.test/sync_status/stream');
              assert.equal(options.header.Accept, 'text/event-stream');
              assert.equal(options.header['User-Agent'], 'test');
              return pending.promise;
            }, destroy: () => { connection.destroyed++; } };
        } } };
        throw Error(`Unexpected sync stream import ${name}`);
      },
    });
    let disconnects = 0;
    const scope = new RequestScope(); subscribeSyncStatus(scope, value => updates.push(value.total_processed), () => disconnects++);
    const event = 'event: sync_status\ndata: {"is_syncing_all":true,"total_processed":3,"total_inserted":0,"total_skipped":0,"total_failed":0}\n\n';
    connections[0].receive(new TextEncoder().encode(event).buffer); assert.deepEqual(updates, [3]);
    connections[0].pending.resolve(200); await tick();
    assert.equal(connections[0].destroyed, 1); assert.equal(timers.size, 1); assert.equal(disconnects, 1);
    const [id, retry] = [...timers][0]; timers.delete(id); retry.fn();
    assert.equal(connections.length, 2);
    scope.cancel(); assert.equal(connections[1].destroyed, 1);
    connections[1].receive(new TextEncoder().encode(event).buffer);
    connections[1].pending.resolve(200); await tick();
    assert.deepEqual(updates, [3]); assert.equal(timers.size, 0); assert.equal(disconnects, 1);
    const second = new RequestScope(); subscribeSyncStatus(second, () => {});
    connections[2].pending.reject(Error('offline')); await tick();
    assert.equal(timers.size, 1); second.cancel(); assert.equal(timers.size, 0);
  });

  test('discovery pages release requests when leaving and ignore their late responses', async () => {
    for (const name of ['TopicsPage', 'AppCollectionPage', 'RankingPage', 'InviteRecordsPage']) {
      const pending = deferred(); let scope;
      const fetch = (...args) => { scope = args.at(-1); return scope.waitFor(pending.promise); };
      const Page = methodsFrom(sourcePath(`pages/discovery/${name}.ets`), ['load', 'aboutToDisappear'], {
        RequestScope, fetchTopics: fetch, fetchAppsQuery: fetch, fetchAppsPage: fetch, fetchInviteRecords: fetch,
        collectionExpression: () => ({}), DISCOVERY_PAGE_SIZE: 20,
      });
      const page = Object.assign(new Page(), { alive: true, token: 0, requestScope: new RequestScope(),
        actionScope: new RequestScope(), statusValues: [undefined], listedValues: [undefined], statusIndex: 0, listedIndex: 0,
        appliedQuery: '', items: [], apps: [],
        target: {}, page: 1, sortIndex: 0, sorts: ['download_count'], interaction: { dispose() {} }, kind: () => 'downloads' });
      const operation = page.load(false); page.aboutToDisappear(); await operation;
      assert.equal(scope.cancelled, true); assert.equal(page.error, ''); assert.equal(page.alive, false);
      pending.resolve({ data: { success: true, data: { data: [{ app_id: 'late' }], items: [{ app_id: 'late' }], total_count: 1 } } });
      await tick(); assert.equal(page.apps.length, 0); assert.equal(page.items.length, 0);
    }
    const detailPending = deferred(); let detailScope;
    const detailFetch = (...args) => { detailScope = args.at(-1); return detailScope.waitFor(detailPending.promise); };
    const InviteDetail = methodsFrom(sourcePath('pages/discovery/InviteDetailPage.ets'), ['loadDetail', 'aboutToDisappear'], {
      RequestScope, fetchInviteRecordDetail: detailFetch,
    });
    const detailPage = Object.assign(new InviteDetail(), { alive: true, token: 0, requestScope: new RequestScope(),
      interaction: { dispose() {} }, effectiveTaskId: () => 'b9f2ea0d1ca5192630113e0d2970c802', error: '' });
    const detailOp = detailPage.loadDetail(false); detailPage.aboutToDisappear(); await detailOp;
    assert.equal(detailScope.cancelled, true); assert.equal(detailPage.alive, false);
    const toolCases = [
      ['PrivacyQueryPage', 'fetchAppPrivacy'],
      ['WearableQueryPage', 'fetchWearableApp'],
      ['LiveAppInfoPage', 'fetchLiveAppInfo'],
    ];
    for (const [pageName, fetchName] of toolCases) {
      const toolPending = deferred(); let toolScope;
      const toolFetch = (...args) => { toolScope = args.at(-1); return toolScope.waitFor(toolPending.promise); };
      const globals = { RequestScope };
      globals[fetchName] = toolFetch;
      const ToolPage = methodsFrom(sourcePath(`pages/discovery/${pageName}.ets`), ['query', 'aboutToDisappear'], globals);
      const toolPage = Object.assign(new ToolPage(), { alive: true, token: 0, requestScope: new RequestScope(),
        recommendationScope: new RequestScope(), interaction: { dispose() {} }, input: 'C123', error: '' });
      const toolOp = toolPage.query(false); toolPage.aboutToDisappear(); await toolOp;
      assert.equal(toolScope.cancelled, true); assert.equal(toolPage.recommendationScope.cancelled, true);
      assert.equal(toolPage.alive, false);
    }
    let clearedTimer = -1; let disposed = 0;
    const Discovery = methodsFrom(sourcePath('pages/main/DiscoveryPage.ets'), ['aboutToDisappear'], {
      flushContinuationScroll() {}, clearTimeout: id => { clearedTimer = id; },
    });
    const discoveryPage = Object.assign(new Discovery(), { alive: true,
      interaction: { dispose() { disposed++; } }, restoreScrollTimer: 42 });
    discoveryPage.aboutToDisappear();
    assert.equal(discoveryPage.alive, false); assert.equal(disposed, 1);
    assert.equal(clearedTimer, 42); assert.equal(discoveryPage.restoreScrollTimer, -1);
  });

  test('latest list request cancels the old subscriber without clearing the new loading state', async () => {
    const requests = [];
    const fetch = (_query, scope) => {
      const pending = deferred(); requests.push({ ...pending, scope });
      return scope.waitFor(pending.promise);
    };
    const Apps = methodsFrom(sourcePath('pages/main/AppsPage.ets'), ['load', 'aboutToDisappear'], {
      RequestScope, fetchAppsPage: fetch, fetchAppsQuery: () => { throw Error('unexpected advanced search'); },
      showToastSafely() { throw Error('obsolete errors must not reach UI'); }, flushContinuationScroll() {},
      cancelStaggerEnterAnimation() {},
    });
    const page = Object.assign(new Apps(), { alive: true, requestScope: new RequestScope(), listLoadToken: 0,
      advancedToggleInteraction: { dispose() {} },
      page: 1, sortIndex: 0, descending: true, typeIndex: 0, appliedFilterText: '', loading: false,
      sortChoices: () => [{ field: 'download_count' }], pageSize: () => 20, restoreScrollTimer: -1 });
    const first = page.load(false); const second = page.load(true);
    await first; assert.equal(requests[0].scope.cancelled, true); assert.equal(page.loading, true);
    requests[1].resolve({ data: { success: true, data: { data: [{ app_id: 'new' }], total_count: 1 } }, stale: false });
    await second; assert.equal(page.apps[0].app_id, 'new'); assert.equal(page.loading, false);
    const third = page.load(false); page.aboutToDisappear(); await third;
    assert.equal(requests[2].scope.cancelled, true); assert.equal(page.apps[0].app_id, 'new');
  });

  test('collection title menu opens the dedicated manager for the selected category', () => {
    const opened = [];
    const Dashboard = methodsFrom(sourcePath('pages/Dashboard.ets'), ['titleMenuItems'], {
      MAIN_TAB_HOME: 0, MAIN_TAB_COLLECTION: 1, MAIN_TAB_APPS: 3,
      ROUTE_COLLECTION_MANAGEMENT: 'CollectionManagementPage',
      pushPathSafely: (_stack, name, index) => opened.push([name, index]),
    });
    const page = Object.assign(new Dashboard(), { selectedIndex: 1, collectionViewIndexes: [0], vibrate() {} });
    for (const index of [0, 1]) {
      page.collectionViewIndexes = [index];
      const menu = page.titleMenuItems().find(item => item.content.label === '管理收藏');
      assert.equal(menu.content.isEnabled, true); menu.content.action();
    }
    assert.deepEqual(opened, [['CollectionManagementPage', 0], ['CollectionManagementPage', 1]]);
    const routes = JSON.parse(fs.readFileSync(path.join(etsRoot, '../resources/base/profile/route_map.json'), 'utf8'));
    assert.match(JSON.stringify(routes), /CollectionManagementPageBuilder/);
  });

  test('distribution filter changes replace in-flight chart requests and ignore obsolete failures', async () => {
    const requests = [];
    const request = (kind, force, scope, expression) => {
      const pending = deferred(); requests.push({ ...pending, kind, force, scope, expression });
      return scope.waitFor(pending.promise);
    };
    const Overview = methodsFrom(sourcePath('components/charts/OverviewSection.ets'),
      ['load', 'finish', 'failed', 'applyDistributionFilter', 'clearDistributionFilter'], {
      RequestScope,
      fetchRatingDistribution: (force, scope, expression) => request('rating', force, scope, expression),
      fetchSdkDistribution: (kind, force, scope, expression) => request(kind, force, scope, expression),
      fetchApiHistory: (force, scope) => request('history', force, scope),
      sdkHistoryValues: values => values, compareSdkLabels: () => 0,
      console: { error() { throw Error('obsolete chart errors must be ignored'); } },
    });
    const page = Object.assign(new Overview(), { alive: true, active: true, loading: false, loaded: true,
      requestScope: new RequestScope(), loadToken: 0, reloadTimer: -1, reloadAfterCurrent: false,
      distribution: (title, values) => ({ title, values }) });
    page.load(false);
    const expression = { key: 'name', value: 'example', op: 'eq' };
    page.applyDistributionFilter(expression);
    await tick();
    assert.equal(requests.length, 8);
    assert.equal(requests[0].scope.cancelled, true);
    assert.equal(page.loading, true); assert.equal(page.filterFailed, false);
    for (const request of requests.slice(4, 7)) assert.equal(request.expression, expression);
    requests[4].resolve({ data: { success: true, data: { star_5: 42, star_4: 0, star_3: 0, star_2: 0, star_1: 0 } } });
    for (const request of requests.slice(5)) request.resolve({ data: { success: true, data: [] } });
    await tick();
    assert.equal(page.ratingChart.total, 42); assert.equal(page.loaded, true); assert.equal(page.loading, false);
  });

  test('home activation refreshes expired sections and reuses fresh page data', () => {
    const { validCacheTimestamp } = load(sourcePath('services/cache/CachePolicy.ets'));
    const idle = [], loads = []; let generation = 0;
    const Home = methodsFrom(sourcePath('pages/main/HomePage.ets'), ['onActiveChanged', 'recentAppsFresh'], {
      RequestScope, validCacheTimestamp, CACHE_TTL_HOME_MS: 300000, CACHE_TTL_LIST_MS: 120000,
      getCacheGeneration: () => generation,
      MAIN_TAB_HOME: 0, setContinuationView() {},
      IdleTask: class { constructor(_context, run) { idle.push(run); } },
    });
    const page = Object.assign(new Home(), { alive: true, active: true, loaded: true, auxiliaryStarted: false,
      requestScope: new RequestScope(), loadToken: 1, cachedAt: Date.now(), recentAppsCachedAt: Date.now(),
      marketCacheGeneration: generation, recentAppsCacheGeneration: generation,
      startSyncStatus() {}, startPageAnimationOnce() {}, getUIContext() {},
      load: force => loads.push(['market', force]), loadRecentApps: force => loads.push(['recent', force]) });
    page.onActiveChanged(); assert.equal(idle.length, 0); assert.equal(loads.length, 0);
    page.recentAppsCachedAt -= 120001; page.onActiveChanged();
    assert.equal(idle.length, 1); idle[0](); assert.deepEqual(loads, [['recent', false]]);
    page.cachedAt -= 300001; page.onActiveChanged();
    assert.deepEqual(loads, [['recent', false], ['market', false]]);
    page.cachedAt = Date.now(); page.recentAppsCachedAt = Date.now(); generation++;
    assert.equal(page.recentAppsFresh(), false); page.onActiveChanged();
    assert.deepEqual(loads, [['recent', false], ['market', false], ['market', false]]);
  });

  test('real-time invite refresh reports cache fallback and avoids a second forced request', async () => {
    const messages = [], loads = []; let stale = true;
    const Invite = methodsFrom(sourcePath('pages/discovery/InviteDetailPage.ets'), ['refreshLive'], {
      RequestScope, fetchInviteTest: async () => ({ data: { success: true, data: { status: 'open' } }, stale }),
      showToastSafely: (_prompt, message) => messages.push(message),
    });
    const page = Object.assign(new Invite(), { alive: true, token: 0, target: {}, requestScope: new RequestScope(),
      effectiveTaskId: () => 'task', getUIContext: () => ({ getPromptAction() {} }),
      loadDetail: async force => loads.push(force) });
    await page.refreshLive();
    assert.equal(page.stale, true); assert.equal(page.loading, false);
    assert.match(messages[0], /缓存/); assert.equal(loads.length, 0);
    stale = false; await page.refreshLive(); assert.deepEqual(loads, [true]); assert.match(messages[1], /最新/);
  });

  test('raw image decoding waits for cleanup and attempts both releases after failures', async () => {
    for (const failure of ['none', 'decode', 'source', 'close', 'create', 'open']) {
      const calls = [], pixel = {};
      const resources = {
        getRawFd: async () => { calls.push('open'); if (failure === 'open') throw Error('open'); return {}; },
        closeRawFd: async () => { calls.push('close'); if (failure === 'close') throw Error('close'); },
      };
      const { loadRawPixelMap } = compile(source('services/media/RawImageLoader.ets'), {
        console: { warn() {} }, require: () => ({ image: { createImageSource: () => {
          calls.push('create'); if (failure === 'create') throw Error('create');
          return { createPixelMap: async () => { calls.push('decode'); if (failure === 'decode') throw Error('decode'); return pixel; },
            release: async () => { calls.push('release'); if (failure === 'source') throw Error('source'); } };
        } } }),
      });
      const operation = loadRawPixelMap(resources, 'guide.webp', 150, 100);
      if (['decode', 'create', 'open'].includes(failure)) await assert.rejects(operation, new RegExp(failure));
      else assert.equal(await operation, pixel);
      assert.equal(calls.includes('close'), failure !== 'open');
      assert.equal(calls.includes('release'), !['create', 'open'].includes(failure));
    }
  });

  test('abandoned or failed animation batches release every frame not handed to the component', async () => {
    const Guide = methodsFrom(sourcePath('components/sharing/KnockShareGuideCard.ets'), ['loadPixels']);
    for (const failure of ['decode', 'leave']) {
      const released = [], pending = deferred(), first = { src: {} }, second = { src: {} };
      let loads = 0;
      const guide = Object.assign(new Guide(), { alive: true, res: { framesCount: 4 }, loadToken: 1,
        loadByRawfile: async () => ++loads === 1 ? first : pending.promise,
        releaseFrames: frames => released.push(...frames), releaseAnimationFrames() {} });
      const operation = guide.loadPixels(1); await tick();
      if (failure === 'decode') { pending.reject(Error('decode')); await assert.rejects(operation, /decode/); }
      else { guide.alive = false; guide.loadToken++; pending.resolve(second); await operation; }
      assert.equal(released[0], first); assert.equal(guide.animReady, undefined);
      assert.equal(released.length, failure === 'decode' ? 1 : 2);
    }
  });

  test('destroyed or replaced window stages never attach late listeners or load content', async () => {
    const Entry = methodsFrom(sourcePath('abilities/EntryAbility.ets'), [
      'initializeWindowStage', 'bindWindowStorage', 'onWindowStageDestroy',
    ], { LOCAL_STORAGE_KEY_WINDOW_WIDTH: 'width', LOCAL_STORAGE_KEY_WINDOW_HEIGHT: 'height',
      DEFAULT_WINDOW_WIDTH: 1, DEFAULT_WINDOW_HEIGHT: 1 });
    const calls = [], pending = deferred();
    const entry = Object.assign(new Entry(), { windowStageVersion: 0, startupTask: Promise.resolve(),
      storage: { setOrCreate() {} }, detachWindowSizeListener: () => calls.push('detach'),
      loadCurrentPage: stage => calls.push(stage.name) });
    const nativeWindow = { getWindowProperties: () => ({ windowRect: { width: 100, height: 200 } }),
      on: () => calls.push('on') };
    entry.initializeWindowStage({ name: 'old', getMainWindow: () => pending.promise });
    entry.onWindowStageDestroy(); pending.resolve(nativeWindow); await tick();
    assert.deepEqual(calls, ['detach']);
    entry.initializeWindowStage({ name: 'current', getMainWindow: async () => nativeWindow }); await tick();
    assert.deepEqual(calls, ['detach', 'detach', 'on', 'current']);
  });

  test('scene recommendations tailor queries per tool, prioritize wearable apps, and avoid repeats', () => {
    const { buildRecommendationPlan, sampleRecommendations } = load(sourcePath('domain/discovery/RecommendationStrategy.ets'));
    const wearable = buildRecommendationPlan('wearable', () => 0.5);
    assert.equal(wearable.mode, 'wearableQuery');
    assert.deepEqual(Array.from(wearable.expression.or, item => item.value), ['7', '9']);
    assert.ok(wearable.advancedQuery.page >= 1 && wearable.advancedQuery.page <= 4);

    const privacy = buildRecommendationPlan('privacy', () => 0.9);
    assert.equal(privacy.mode, 'appsPage');
    assert.equal(privacy.pageQuery.excludeHuawei, true);
    assert.equal(privacy.pageQuery.excludeAtomic, true);
    assert.ok(['download_count', 'total_star_rating_count'].includes(privacy.pageQuery.sort));

    const appinfo = buildRecommendationPlan('appinfo', () => 0.4);
    assert.equal(appinfo.mode, 'appsPage');
    assert.equal(appinfo.pageQuery.excludeHuawei, true);
    assert.ok(['release_date', 'updated_at', 'listed_at'].includes(appinfo.pageQuery.sort));

    const search = buildRecommendationPlan('search', () => 0.1);
    assert.equal(search.mode, 'appsPage');
    assert.equal(search.pageQuery.excludeHuawei, true);
    assert.ok(['download_count', 'average_rating', 'listed_at'].includes(search.pageQuery.sort));

    const pool = [
      { app_id: 'w-hw', developer_name: '华为软件技术有限公司', main_device_codes: ['7'] },
      { app_id: 'w-1', developer_name: '开发者A', main_device_codes: ['7'] },
      { app_id: 'w-1', developer_name: '开发者A', main_device_codes: ['7'] },
      { app_id: 'w-2', developer_name: '开发者B', main_device_codes: ['0', '7'] },
      { app_id: 'w-3', developer_name: '开发者C', main_device_codes: ['7'] },
      { app_id: 'lite', developer_name: '开发者D', main_device_codes: ['9'] },
    ];
    const picked = sampleRecommendations(pool, 3, ['w-1'], 'wearable', () => 0.25);
    assert.equal(picked.length, 3);
    assert.deepEqual(Array.from(picked, a => a.app_id).sort(), ['w-2', 'w-3', 'w-hw']);

    let seq = 0;
    const rngA = () => ((seq++ * 0.17) % 1);
    seq = 3;
    const rngB = () => ((seq++ * 0.43) % 1);
    const generalPool = ['a', 'b', 'c', 'd', 'e', 'f'].map(id => ({ app_id: id, developer_name: '第三方' }));
    const orderA = sampleRecommendations(generalPool, 4, [], 'privacy', rngA).map(a => a.app_id);
    const orderB = sampleRecommendations(generalPool, 4, [], 'privacy', rngB).map(a => a.app_id);
    assert.equal(new Set(orderA).size, 4);
    assert.notDeepEqual(orderA, orderB);
  });
};
