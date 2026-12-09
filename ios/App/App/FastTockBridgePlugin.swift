import Foundation
import UIKit
import WebKit
import Capacitor
import UserNotifications

/// FastTockBridgePlugin — iOS counterpart of the Android shell's native surface
/// for FastTock (app-src-vc4 MainActivity.java): `BillingBridge` (Play Billing
/// 8.3.0) + `AndroidBridge` (file export, fast alarms, ongoing notification,
/// notification permission). A document-start user script defines both objects
/// with the exact JS-facing names/signatures the shipped web core already
/// calls; StoreKit 2 (product pro_unlock, $0.99 non-consumable) backs billing
/// and state is pushed through `window.__onBilling` as a JSON string in the
/// Android shape: {"owned": <bool>, "status": ..., "price": "...", "debug": "..."}.
/// Alarms map to UNUserNotificationCenter one-shot requests (identifiers
/// fasttock-<id>, matching Android alarm IDs 5101/5102). The Android ongoing
/// fast-in-progress notification has no true iOS equivalent (iOS notifications
/// cannot persist or self-refresh), so startOngoing maps to a repeating
/// 15-minute passive local notification naming the plan and target time, and
/// stopOngoing removes it — it never duplicates the end-of-fast alert.
/// The core's promo-code entry is cut from the iOS copy (Jim's 2026-12-02
/// ruling: promo-code entry never ships on iOS), so the promo grant path has
/// no writer on this platform. Safe areas need no transport: the core already
/// falls back to CSS env(safe-area-inset-*) and the page ships
/// viewport-fit=cover.
@objc(FastTockBridgePlugin)
public class FastTockBridgePlugin: CAPPlugin, CAPBridgedPlugin,
    UNUserNotificationCenterDelegate {

    public let identifier = "FastTockBridgePlugin"
    public let jsName = "FastTockBridge"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "billingBuy", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRestore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRefresh", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveTextFile", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveBlob", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "scheduleAlarm", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "cancelAlarms", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "startOngoing", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "stopOngoing", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "syncNotifStatus", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "requestNotifs", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "setSheetOpen", returnType: CAPPluginReturnPromise)
    ]

    private static let shimJS = #"""
(function(){
  if (window.BillingBridge) return;
  function plugin(){ return window.Capacitor && window.Capacitor.Plugins && window.Capacitor.Plugins.FastTockBridge; }
  function callNative(name, opts){ var p = plugin(); if (p && p[name]) { try { var r = p[name](opts || {}); if (r && r.catch) r.catch(function(){}); } catch(e){} } }
  window.__ftBillingState = '';
  window.__ftNotifStatus = 'prompt';
  window.__ftSetNotifStatus = function(s){ if (s) window.__ftNotifStatus = s; };
  window.BillingBridge = {
    getState: function(){ callNative('billingRefresh', {}); return window.__ftBillingState || ''; },
    refresh: function(){ callNative('billingRefresh', {}); },
    buy: function(){ callNative('billingBuy', {}); },
    restore: function(){ callNative('billingRestore', {}); }
  };
  window.AndroidBridge = {
    setSheetOpen: function(open){ callNative('setSheetOpen', {open: !!open}); },
    saveTextFile: function(name, content){ callNative('saveTextFile', {name: name || 'fasttock-export.csv', content: content || ''}); },
    saveBlob: function(b64, name){ callNative('saveBlob', {b64: b64 || '', name: name || 'fasttock-export.csv'}); },
    scheduleAlarm: function(id, delayMs, title, body){ callNative('scheduleAlarm', {id: id, delayMs: delayMs, title: title || '', body: body || ''}); },
    cancelAlarms: function(){ callNative('cancelAlarms', {}); },
    startOngoing: function(startMs, targetMs, planName){ callNative('startOngoing', {startMs: startMs, targetMs: targetMs, planName: planName || ''}); },
    stopOngoing: function(){ callNative('stopOngoing', {}); },
    notifStatus: function(){ callNative('syncNotifStatus', {}); return window.__ftNotifStatus || 'prompt'; },
    requestNotifs: function(){ callNative('requestNotifs', {}); }
  };
  (function(){function blobToB64(blob,cb){var r=new FileReader();r.onload=function(){cb(r.result.split(',')[1]);};r.readAsDataURL(blob);}document.addEventListener('click',function(e){var a=e.target.closest?e.target.closest('a[download]'):null;if(!a)return;var href=a.getAttribute('href')||'';if(href.indexOf('blob:')===0){e.preventDefault();fetch(href).then(function(r){return r.blob();}).then(function(b){blobToB64(b,function(b64){try{AndroidBridge.saveBlob(b64,a.getAttribute('download')||'export.csv');}catch(x){}});}).catch(function(){});}},true);})();
})();
"""#

    private let store = StoreKitManager()

    override public func load() {
        if let webView = bridge?.webView {
            webView.configuration.userContentController.addUserScript(
                WKUserScript(source: FastTockBridgePlugin.shimJS, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        UNUserNotificationCenter.current().delegate = self
        store.onState = { [weak self] json in self?.pushBilling(json) }
        store.onToast = { [weak self] msg in self?.toast(msg) }
        store.refresh()
        refreshNotifCache()
        NotificationCenter.default.addObserver(self, selector: #selector(appDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
        for delay in [2.0, 5.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self else { return }
                self.pushBilling(self.store.stateJSON())
                self.refreshNotifCache()
            }
        }
    }

    @objc private func appDidBecomeActive() {
        store.refresh()
        refreshNotifCache()
        eval("window.__onNativeResume&&window.__onNativeResume()")
    }

    private func eval(_ js: String) {
        DispatchQueue.main.async { [weak self] in
            self?.bridge?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    private func jsStringLiteral(_ s: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [s]),
              let arr = String(data: data, encoding: .utf8),
              arr.count >= 2 else { return "\"\"" }
        return String(arr.dropFirst().dropLast())
    }

    private func pushBilling(_ json: String) {
        eval("window.__ftBillingState=\(jsStringLiteral(json));window.__onBilling&&window.__onBilling(\(jsStringLiteral(json)))")
    }

    private func toast(_ msg: String) {
        eval("window.toast&&window.toast(\(jsStringLiteral(msg)))")
    }

    // MARK: - Billing

    @objc func billingBuy(_ call: CAPPluginCall) { store.buy(); call.resolve() }
    @objc func billingRestore(_ call: CAPPluginCall) { store.restore(); call.resolve() }
    @objc func billingRefresh(_ call: CAPPluginCall) { store.refresh(); call.resolve() }

    // MARK: - File export (Android: write to app Downloads + toast)

    private func presentShare(items: [Any], _ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let vc = self?.bridge?.viewController else { call.resolve(); return }
            let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
            if let pop = activity.popoverPresentationController {
                pop.sourceView = vc.view
                pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 0, height: 0)
            }
            vc.present(activity, animated: true, completion: nil)
            call.resolve()
        }
    }

    @objc func saveTextFile(_ call: CAPPluginCall) {
        let name = call.getString("name") ?? "fasttock-export.csv"
        let content = call.getString("content") ?? ""
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            presentShare(items: [url], call)
        } catch {
            presentShare(items: [content], call)
        }
    }

    @objc func saveBlob(_ call: CAPPluginCall) {
        // Android signature: saveBlob(base64, name) — the blob-download shim's CSV path.
        let name = call.getString("name") ?? "fasttock-export.csv"
        let b64 = call.getString("b64") ?? ""
        guard let data = Data(base64Encoded: b64) else {
            presentShare(items: [b64], call)
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            presentShare(items: [url], call)
        } catch {
            call.resolve()
        }
    }

    // MARK: - Alarms (Android: AlarmManager one-shots, IDs 5101 end / 5102 next)

    @objc func scheduleAlarm(_ call: CAPPluginCall) {
        let id = call.getInt("id") ?? 5101
        let delayMs = call.getDouble("delayMs") ?? 0
        let content = UNMutableNotificationContent()
        content.title = call.getString("title") ?? "FastTock"
        content.body = call.getString("body") ?? ""
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(delayMs / 1000.0, 1.0), repeats: false)
        let request = UNNotificationRequest(identifier: "fasttock-\(id)", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
        call.resolve()
    }

    @objc func cancelAlarms(_ call: CAPPluginCall) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: ["fasttock-5101", "fasttock-5102"])
        call.resolve()
    }

    // MARK: - Ongoing fast notification (Android: persistent low-priority, 15-min ticker)

    @objc func startOngoing(_ call: CAPPluginCall) {
        let targetMs = call.getDouble("targetMs") ?? 0
        let planName = call.getString("planName") ?? ""
        let content = UNMutableNotificationContent()
        content.title = "FastTock"
        if targetMs > 0 {
            let target = Date(timeIntervalSince1970: targetMs / 1000.0)
            let fmt = DateFormatter()
            fmt.timeStyle = .short
            content.body = "Fasting — \(planName) · target \(fmt.string(from: target))"
        } else {
            content.body = "Fasting — \(planName)"
        }
        if #available(iOS 15.0, *) { content.interruptionLevel = .passive }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 900, repeats: true)
        let request = UNNotificationRequest(identifier: "fasttock-ongoing", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
        call.resolve()
    }

    @objc func stopOngoing(_ call: CAPPluginCall) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["fasttock-ongoing"])
        center.removeDeliveredNotifications(withIdentifiers: ["fasttock-ongoing"])
        call.resolve()
    }

    // MARK: - Notification permission (Android: "granted" | "prompt"; denied = off)

    private func pushNotifStatus(_ status: String) {
        eval("window.__ftSetNotifStatus&&window.__ftSetNotifStatus(\(jsStringLiteral(status)))")
    }

    private func refreshNotifCache() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let s: String
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral: s = "granted"
            case .denied: s = "denied"
            default: s = "prompt"
            }
            self?.pushNotifStatus(s)
        }
    }

    @objc func syncNotifStatus(_ call: CAPPluginCall) {
        refreshNotifCache()
        call.resolve()
    }

    @objc func requestNotifs(_ call: CAPPluginCall) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] _, _ in
            self?.refreshNotifCache()
        }
        call.resolve()
    }

    @objc func setSheetOpen(_ call: CAPPluginCall) {
        // Sheet state only routes Android system Back; iOS has no hardware
        // back, and the page's own "‹ <view>" control closes sheets.
        call.resolve()
    }

    // MARK: - UNUserNotificationCenterDelegate

    public func userNotificationCenter(_ center: UNUserNotificationCenter,
                                       willPresent notification: UNNotification,
                                       withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        if #available(iOS 14.0, *) { completionHandler([.banner, .list, .sound]) }
        else { completionHandler([.alert, .sound]) }
    }
}
