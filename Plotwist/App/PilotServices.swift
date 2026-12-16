import RevenueCat
import Sentry

@MainActor
enum PilotServices {
    static func start() {
        if let dsn = BuildSettings.value("SENTRY_DSN") {
            SentrySDK.start { options in
                options.dsn = dsn
                options.sendDefaultPii = false
                options.enableAutoBreadcrumbTracking = false
                options.enableNetworkTracking = false
                options.enableCaptureFailedRequests = false
                options.attachScreenshot = false
                options.attachViewHierarchy = false
            }
        }
        if let key = BuildSettings.value("REVENUECAT_IOS_API_KEY"), key.hasPrefix("appl_") {
            Purchases.configure(withAPIKey: key)
        }
    }

    static func syncFailure() {
        if SentrySDK.isEnabled { SentrySDK.capture(message: "Outing sync failed") }
    }
}
