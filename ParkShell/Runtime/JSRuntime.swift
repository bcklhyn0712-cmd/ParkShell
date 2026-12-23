import Foundation
import JavaScriptCore

struct ParkManifestInfo: Codable {
    var key: String
    var name: String
    var version: String
    var type: String
    var category: String
    var domains: [String]
    var mediaDomains: [String]
}

/// JavaScriptCore 沙箱：每次调用新建隔离上下文，唯一联网通道是 host.http（域名白名单校验）。
/// 同时注入 idj1 的 host.* 门面与 HentaiPark 的 Park.register 门面，适配逻辑在 JS 预置代码里完成，
/// Swift 侧只接收归一化后的 JSON。
enum JSRuntime {

    private static let jsQueue = DispatchQueue(label: "com.leo.kongke.js")

    // MARK: - 对外接口

    static func probeParkManifest(script: String) throws -> ParkManifestInfo {
        let json = try runSync(script: script, callExpression: "__parkManifestJSON()")
        guard let data = json.data(using: .utf8),
              let info = try? JSONDecoder().decode(ParkManifestInfo.self, from: data) else {
            throw ShellError.message("无法解析 Park 源 manifest")
        }
        return info
    }

    /// 调用源方法，返回归一化 JSON 字符串。method: feeds/list/search/detail/pages/streams
    static func call(source: InstalledSource, method: String, argJSON: String) async throws -> String {
        let expr = "__call(\(jsString(method)), \(jsString(argJSON)), \(jsString(source.proto.rawValue)), \(jsString(source.key)), \(jsString(source.kind.rawValue)))"
        return try await withCheckedThrowingContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let result = try runSync(script: source.script,
                                             callExpression: expr,
                                             allowedDomains: source.allDomains)
                    cont.resume(returning: result)
                } catch {
                    cont.resume(throwing: error)
                }
            }
        }
    }

    private static func jsString(_ s: String) -> String {
        let data = try! JSONSerialization.data(withJSONObject: [s])
        let text = String(data: data, encoding: .utf8) ?? "[\"\"]"
        return String(text.dropFirst().dropLast())
    }

    // MARK: - 同步执行（在后台线程等待 Promise 落定，超时 30 秒）

    private static func runSync(script: String,
                                callExpression: String,
                                allowedDomains: [String] = []) throws -> String {
        let semaphore = DispatchSemaphore(value: 0)
        var output: String?
        var failure: String?

        jsQueue.async {
            guard let context = JSContext() else {
                failure = "无法创建 JS 上下文"
                semaphore.signal()
                return
            }
            context.exceptionHandler = { _, exception in
                failure = exception?.toString() ?? "JS 异常"
            }

            // 原生 HTTP 桥：JS 侧 host.http.request 返回 Promise，完成后回调 __resolveHttp
            let nativeHttp: @convention(block) (Int, String) -> Void = { id, optsJSON in
                performHttp(optsJSON: optsJSON, allowedDomains: allowedDomains) { resultJSON in
                    jsQueue.async {
                        if let fn = context.objectForKeyedSubscript("__resolveHttp") {
                            fn.call(withArguments: [id, resultJSON])
                        }
                    }
                }
            }
            context.setObject(nativeHttp, forKeyedSubscript: "__nativeHttp" as NSString)

            let nativeLog: @convention(block) (String) -> Void = { msg in
                NSLog("[ParkShell source] %@", msg)
            }
            context.setObject(nativeLog, forKeyedSubscript: "__nativeLog" as NSString)

            context.evaluateScript(prelude)
            // idj1 插件用 export default，JavaScriptCore 脚本模式不支持，做文本替换
            let transformed = script.replacingOccurrences(of: "export default", with: "globalThis.__plugin =")
            context.evaluateScript(transformed)
            if let failureText = failure {
                failure = failureText
                semaphore.signal()
                return
            }

            // __call 返回 Promise<string>；探针表达式直接返回 string
            let wrapped = """
            (function(){
              var r = (\(callExpression));
              if (r && typeof r.then === 'function') {
                r.then(function(v){ __finish(String(v)); }, function(e){ __fail(String(e && e.message ? e.message : e)); });
              } else {
                __finish(String(r));
              }
            })();
            """
            let finish: @convention(block) (String) -> Void = { value in
                output = value
                semaphore.signal()
            }
            let fail: @convention(block) (String) -> Void = { value in
                failure = value
                semaphore.signal()
            }
            context.setObject(finish, forKeyedSubscript: "__finish" as NSString)
            context.setObject(fail, forKeyedSubscript: "__fail" as NSString)
            context.evaluateScript(wrapped)
        }

        if semaphore.wait(timeout: .now() + 30) == .timedOut {
            throw ShellError.message("源调用超时（30 秒）")
        }
        if let failure = failure {
            throw ShellError.message(failure)
        }
        return output ?? ""
    }

    // MARK: - HTTP

    private static func performHttp(optsJSON: String,
                                    allowedDomains: [String],
                                    completion: @escaping (String) -> Void) {
        func reply(status: Int, body: String) {
            let obj: [String: Any] = ["status": status, "body": body, "headers": [String: String]()]
            let data = (try? JSONSerialization.data(withJSONObject: obj)) ?? Data()
            completion(String(data: data, encoding: .utf8) ?? "{}")
        }

        guard let data = optsJSON.data(using: .utf8),
              let opts = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let urlString = opts["url"] as? String,
              let url = URL(string: urlString),
              let host = url.host else {
            reply(status: 0, body: "")
            return
        }
        if !allowedDomains.isEmpty && !isAllowed(host: host, port: url.port, domains: allowedDomains) {
            reply(status: 403, body: "域名不在白名单内: \(host)")
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = (opts["method"] as? String ?? "GET").uppercased()
        request.timeoutInterval = 20
        if let headers = opts["headers"] as? [String: Any] {
            for (k, v) in headers {
                request.setValue(String(describing: v), forHTTPHeaderField: k)
            }
        }
        if request.value(forHTTPHeaderField: "User-Agent") == nil {
            request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15",
                             forHTTPHeaderField: "User-Agent")
        }
        if let body = opts["body"] as? String, !body.isEmpty {
            request.httpBody = body.data(using: .utf8)
        }
        URLSession.shared.dataTask(with: request) { data, response, _ in
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let body = data.map { String(decoding: $0, as: UTF8.self) } ?? ""
            reply(status: status, body: body)
        }.resume()
    }

    private static func isAllowed(host: String, port: Int?, domains: [String]) -> Bool {
        for entry in domains {
            var d = entry.lowercased()
            if d.hasPrefix("*.") { d = String(d.dropFirst(2)) }
            if d.contains(":") {
                // IP:端口 形式媒体主机
                if let port = port, "\(host.lowercased()):\(port)" == d { return true }
                continue
            }
            let h = host.lowercased()
            if h == d || h.hasSuffix("." + d) { return true }
        }
        return false
    }
}
