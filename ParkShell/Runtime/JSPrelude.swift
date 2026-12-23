import Foundation

extension JSRuntime {
    /// 注入沙箱的预置 JS：host/Park 门面 + 双协议适配 + 结果归一化。
    static let prelude = #"""
    'use strict';
    globalThis.__pendingHttp = {};
    globalThis.__httpSeq = 0;
    globalThis.__resolveHttp = function(id, json) {
      var p = globalThis.__pendingHttp[id];
      if (!p) return;
      delete globalThis.__pendingHttp[id];
      try { p.resolve(JSON.parse(json)); } catch (e) { p.reject(e); }
    };
    function __httpRequest(opts) {
      return new Promise(function(resolve, reject) {
        var id = ++globalThis.__httpSeq;
        globalThis.__pendingHttp[id] = { resolve: resolve, reject: reject };
        __nativeHttp(id, JSON.stringify(opts || {}));
      });
    }
    var __http = {
      request: __httpRequest,
      get: function(url, headers) { return __httpRequest({ url: url, method: 'GET', headers: headers || {} }); },
      post: function(url, body, headers) { return __httpRequest({ url: url, method: 'POST', body: body || '', headers: headers || {} }); }
    };
    globalThis.host = {
      http: __http,
      log: function(m) { __nativeLog(String(m)); },
      error: function(code, msg) { var e = new Error(msg || code); e.code = code; return e; },
      storage: { get: function() { return null; }, set: function() {}, remove: function() {} },
      settings: {},
      html: { parse: function(html) { return __htmlDoc(html); } },
      codec: {
        base64Encode: function(s) { return btoa(unescape(encodeURIComponent(s))); },
        base64Decode: function(s) { return decodeURIComponent(escape(atob(s))); }
      }
    };
    // 极简 HTML 辅助（正则提取，非完整 DOM；复杂源可能需要后续增强）
    function __htmlDoc(html) {
      var text = String(html || '');
      return {
        html: function() { return text; },
        text: function() { return text.replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim(); },
        select: function() { return []; },
        selectFirst: function() { return null; }
      };
    }
    globalThis.Park = {
      __registered: null,
      register: function(obj) { globalThis.Park.__registered = obj; },
      http: __http,
      html: { parse: function(html) { return __htmlDoc(html); },
              text: function(html) { return __htmlDoc(html).text(); } }
    };
    globalThis.__parkManifestJSON = function() {
      var p = globalThis.Park.__registered || {};
      var m = p.manifest || p;
      function domainsOf(v) {
        if (!v) return [];
        if (Array.isArray(v)) return v.map(String);
        if (typeof v === 'object' && Array.isArray(v.domains)) return v.domains.map(String);
        return [];
      }
      var media = m.media || {};
      return JSON.stringify({
        key: String(m.key || m.id || ''),
        name: String(m.name || ''),
        version: String(m.version || '0.0.0'),
        type: String(m.type || ''),
        category: String(m.category || ''),
        domains: domainsOf(m.domains),
        mediaDomains: domainsOf(media.domains || m.mediaDomains)
      });
    };

    // ---------- 归一化 ----------
    function __str(v) { return v == null ? '' : String(v); }
    function __pickArray(obj, keys) {
      if (Array.isArray(obj)) return obj;
      if (!obj || typeof obj !== 'object') return [];
      for (var i = 0; i < keys.length; i++) {
        if (Array.isArray(obj[keys[i]])) return obj[keys[i]];
      }
      return [];
    }
    function __normWork(item, sourceKey, kind) {
      if (!item || typeof item !== 'object') return null;
      var id = __str(item.id != null ? item.id : (item.key != null ? item.key : item.url));
      var title = __str(item.title || item.name);
      if (!id || !title) return null;
      var cover = item.cover || item.thumbnail || item.image || item.poster || null;
      if (cover && typeof cover === 'object') cover = cover.url || null;
      var tags = [];
      if (Array.isArray(item.tags)) {
        tags = item.tags.map(function(t) { return typeof t === 'string' ? t : __str(t && (t.name || t.title)); }).filter(Boolean);
      }
      return {
        sourceKey: sourceKey, id: id, kind: kind, title: title,
        cover: cover ? __str(cover) : null,
        author: item.author ? __str(item.author) : null,
        tags: tags,
        remarks: item.remarks ? __str(item.remarks) : (item.subtitle ? __str(item.subtitle) : null)
      };
    }
    function __normList(result, sourceKey, kind) {
      var arr = __pickArray(result, ['items', 'works', 'results', 'list', 'data']);
      var items = arr.map(function(it) { return __normWork(it, sourceKey, kind); }).filter(Boolean);
      var hasMore = !!(result && (result.hasMore || result.has_next || result.nextPage));
      return { items: items, hasMore: hasMore };
    }
    function __normChapters(detail) {
      var chapters = [];
      var raw = __pickArray(detail, ['chapters', 'episodes']);
      raw.forEach(function(c) {
        if (c && typeof c === 'object') chapters.push({ id: __str(c.id), title: __str(c.title || c.name || c.id) });
      });
      if (chapters.length === 0 && Array.isArray(detail && detail.lines)) {
        detail.lines.forEach(function(line) {
          __pickArray(line, ['episodes']).forEach(function(ep) {
            chapters.push({ id: __str(ep.id), title: __str(ep.name || ep.title || ep.id) });
          });
        });
      }
      if (chapters.length === 0 && detail && detail.mode === 'list') {
        __pickArray(detail, ['items']).forEach(function(it) {
          chapters.push({ id: __str(it.id), title: __str(it.title || it.name || it.id) });
        });
      }
      return chapters.filter(function(c) { return c.id; });
    }
    function __ctx() { return { http: __http, config: {}, settings: {} }; }
    function __pluginObj(proto) {
      return proto === 'park' ? (globalThis.Park.__registered || {}) : (globalThis.__plugin || {});
    }
    function __invoke(obj, name, args) {
      var fn = obj[name];
      if (typeof fn !== 'function') throw new Error('源未实现方法: ' + name);
      return Promise.resolve(fn.apply(__ctx(), args));
    }

    // ---------- 统一调用入口 ----------
    globalThis.__call = async function(method, argJSON, proto, sourceKey, kind) {
      var arg = {};
      try { arg = JSON.parse(argJSON || '{}'); } catch (e) {}
      var obj = __pluginObj(proto);
      var page = arg.page || 1;

      if (method === 'feeds') {
        if (proto === 'park') {
          var m = obj.manifest || obj;
          var feeds = __pickArray(m, ['feeds']).map(function(f) {
            return { id: __str(f.key || f.id), name: __str(f.name || f.title || f.key || f.id) };
          }).filter(function(f) { return f.id; });
          if (feeds.length === 0) feeds = [{ id: 'default', name: '推荐' }];
          return JSON.stringify(feeds);
        }
        var home = await __invoke(obj, 'home', [{}]);
        var cats = __pickArray(home, ['categories']).map(function(c) {
          return { id: __str(c.id), name: __str(c.name || c.title || c.id) };
        }).filter(function(c) { return c.id; });
        if (cats.length === 0) cats = [{ id: 'home', name: '推荐' }];
        return JSON.stringify(cats);
      }

      if (method === 'list') {
        var result;
        if (proto === 'park') {
          result = await __invoke(obj, 'feed', [arg.feedId || 'default', { page: page, options: {}, common: {} }]);
        } else if (!arg.feedId || arg.feedId === 'home') {
          var h = await __invoke(obj, 'home', [{}]);
          result = (h && Array.isArray(h.items)) ? h : await __invoke(obj, 'category', [{ id: arg.feedId || '', page: page, filters: {} }]);
        } else {
          result = await __invoke(obj, 'category', [{ id: arg.feedId, page: page, filters: {} }]);
        }
        return JSON.stringify(__normList(result, sourceKey, kind));
      }

      if (method === 'search') {
        var sr = proto === 'park'
          ? await __invoke(obj, 'search', [arg.keyword || '', { page: page, filters: {} }])
          : await __invoke(obj, 'search', [{ keyword: arg.keyword || '', page: page }]);
        return JSON.stringify(__normList(sr, sourceKey, kind));
      }

      if (method === 'detail') {
        var d = proto === 'park'
          ? await __invoke(obj, 'detail', [arg.id])
          : await __invoke(obj, 'detail', [{ id: arg.id }]);
        var work = __normWork(d, sourceKey, kind) || {
          sourceKey: sourceKey, id: __str(arg.id), kind: kind,
          title: __str(arg.title || arg.id), cover: null, author: null, tags: [], remarks: null
        };
        var related = __pickArray(d, ['related', 'recommendations'])
          .map(function(it) { return __normWork(it, sourceKey, kind); }).filter(Boolean);
        return JSON.stringify({
          work: work,
          summary: d && d.summary ? __str(d.summary) : (d && d.desc ? __str(d.desc) : null),
          chapters: __normChapters(d || {}),
          related: related
        });
      }

      if (method === 'pages') {
        var pr = proto === 'park'
          ? await __invoke(obj, 'chapter', [arg.id, arg.chapterId])
          : await __invoke(obj, 'pages', [{ chapterId: arg.chapterId, id: arg.id }]);
        var imgs = __pickArray(pr, ['images', 'pages', 'items']);
        var pages = imgs.map(function(im) {
          if (typeof im === 'string') return { url: im, headers: {} };
          return { url: __str(im.url || im.src), headers: im.headers || (pr && pr.headers) || {} };
        }).filter(function(p) { return p.url; });
        return JSON.stringify(pages);
      }

      if (method === 'streams') {
        var vr = proto === 'park'
          ? await __invoke(obj, 'videos', [arg.id, arg.chapterId])
          : await __invoke(obj, 'play', [{ episodeId: arg.chapterId, id: arg.id, line: '' }]);
        var streams = __pickArray(vr, ['streams', 'videos', 'items']);
        if (streams.length === 0 && vr && vr.url) streams = [vr];
        var out = streams.map(function(s) {
          if (typeof s === 'string') return { url: s, name: null, headers: {} };
          return { url: __str(s.url), name: s.name || s.quality ? __str(s.name || s.quality) : null, headers: s.headers || {} };
        }).filter(function(s) { return s.url; });
        return JSON.stringify(out);
      }

      throw new Error('未知方法: ' + method);
    };
    """#
}
