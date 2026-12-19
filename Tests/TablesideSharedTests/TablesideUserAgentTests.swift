import Foundation
import TablesideShared
import Testing

struct TablesideUserAgentTests {
    @Test func anAppNameWithSpacesIsSentAsOneProductToken() {
        #expect(TablesideUserAgent.value(app: "Chronicle Keeper", version: "1.5.0")
                == "ChronicleKeeper/1.5.0 (Tableside Toolkit; +https://www.tablesidetoolkit.com)")
        #expect(TablesideUserAgent.value(app: "Pawn Shop", version: "2.1").hasPrefix("PawnShop/2.1 ("))
    }

    @Test func theRunningAppsNameLosesItsSpacesToo() {
        #expect(TablesideUserAgent.forRunningApp(named: "Field Guide", bundle: Bundle(for: BundleMarker.self))
                .hasPrefix("FieldGuide/0 ("))
    }
}

private final class BundleMarker {}
