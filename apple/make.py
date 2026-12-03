#!/usr/bin/env python3
"""Assemble an Xcode project from the templates, your config and your render. Standard library only.

  python3 apple/make.py --config example/apple.json --render out      # -> out/apple/Floorplan.xcodeproj

Everything personal (picture, names, entities, your signing team) stays in the gitignored out/ folder.
"""
import argparse, json, pathlib, plistlib, re, shutil, struct, sys
p = argparse.ArgumentParser()
p.add_argument("--config", required=True); p.add_argument("--render", default="out"); p.add_argument("--wall", help="optional wallpaper cut-out PNG for the medium iPhone widget")
p.add_argument("--team", default="", help="Apple team ID (or choose it in Xcode)")
a = p.parse_args()
HERE, R = pathlib.Path(__file__).resolve().parent, pathlib.Path(a.render)
c = json.loads(pathlib.Path(a.config).read_text()); pins = json.loads((R / "pins.json").read_text())["pins"]
bid, host = c["bundle_id"], c["ha_host"]
if not re.fullmatch(r"[A-Za-z0-9.-]+", bid) or not re.fullmatch(r"[A-Za-z0-9.-]+", host) or not re.fullmatch(r"[A-Z0-9]*", a.team): sys.exit("bundle_id, ha_host or team has unexpected characters")
missing = set(c["pins"]) - pins.keys()
if missing: sys.exit(f"pins not in pins.json: {sorted(missing)}")
H = R / "apple"
for d in ("App", "Shared", "Widget", "Config"): shutil.rmtree(H / d, ignore_errors=True)
shutil.copytree(HERE / "Sources", H, dirs_exist_ok=True); shutil.copytree(HERE / "AppIcon.icon", H / "App/AppIcon.icon"); (H / "Config").mkdir()
png = (R / "home.png").read_bytes(); w, h = struct.unpack(">II", png[16:24]); (H / "Shared/house.png").write_bytes(png)
if a.wall: shutil.copy(a.wall, H / "Shared/wall_medium.png")
out = {k: c[k] for k in ("name", "room", "temperature", "humidity", "home", "weather", "dashboard", "chips", "events", "pins")}
if "panel" in c:
    q = c["panel"]; SPOTS = [v + h for v in ("top", "", "bottom") for h in ("-left", "", "-right")]
    SPOTS = [s.lstrip("-") or "center" for s in SPOTS]
    num = lambda v: isinstance(v, (int, float)) and not isinstance(v, bool)
    if q.get("size", "large") not in ("medium", "large"): sys.exit("panel size: medium or large")
    if q.get("position", "right") not in SPOTS: sys.exit(f"panel position: one of {', '.join(SPOTS)}")
    if ("x" in q) != ("y" in q) or not all(num(q[k]) for k in ("x", "y", "margin") if k in q): sys.exit("panel: give both x and y, as numbers; margin is a number too")
    out["panel"] = {k: q[k] for k in ("size", "position", "margin", "x", "y") if k in q}
out["positions"] = {k: [pins[k]["left"] / 100, pins[k]["top"] / 100] for k in c["pins"]}; out["aspect"] = w / h
(H / "Shared/config.json").write_text(json.dumps(out, indent=1))
G = f"$(AppIdentifierPrefix){bid}"
info = {"CFBundleDisplayName": c["name"], "KeychainGroup": G, "KeychainService": bid,
        # plain http is allowed to this one host only; use https or a VPN if you leave your own network
        "NSAppTransportSecurity": {"NSExceptionDomains": {host: {"NSExceptionAllowsInsecureHTTPLoads": True}}}}
P = lambda n, d: (H / "Config" / n).write_bytes(plistlib.dumps(d))
P("App-Info.plist", {**info, "CFBundleURLTypes": [{"CFBundleURLName": bid, "CFBundleURLSchemes": ["hafloorplan"]}]})
P("Widget-Info.plist", {**info, "NSExtension": {"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"}})
P("mac.entitlements", {"com.apple.security.app-sandbox": True, "com.apple.security.network.client": True, "keychain-access-groups": [G]})
P("ios.entitlements", {"keychain-access-groups": [G]})
ID = lambda n: f"F100{n:020X}"
base = '''ALWAYS_SEARCH_USER_PATHS = NO; CLANG_ENABLE_MODULES = YES; CODE_SIGN_STYLE = Automatic; CURRENT_PROJECT_VERSION = 1; MARKETING_VERSION = 1.0; SWIFT_VERSION = 5.0; SDKROOT = auto; SUPPORTED_PLATFORMS = "iphoneos iphonesimulator macosx"; SUPPORTS_MACCATALYST = NO; TARGETED_DEVICE_FAMILY = "1,2"; IPHONEOS_DEPLOYMENT_TARGET = 18.0; MACOSX_DEPLOYMENT_TARGET = 15.0; GENERATE_INFOPLIST_FILE = YES; ENABLE_HARDENED_RUNTIME = YES; ENABLE_USER_SCRIPT_SANDBOXING = YES; "CODE_SIGN_ENTITLEMENTS[sdk=macosx*]" = Config/mac.entitlements; "CODE_SIGN_ENTITLEMENTS[sdk=iphone*]" = Config/ios.entitlements; PRODUCT_NAME = "$(TARGET_NAME)"; INFOPLIST_KEY_UILaunchScreen_Generation = YES;'''
app = 'INFOPLIST_FILE = "Config/App-Info.plist"; ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon; "INFOPLIST_KEY_LSUIElement[sdk=macosx*]" = YES; PRODUCT_BUNDLE_IDENTIFIER = @BID@; "LD_RUNPATH_SEARCH_PATHS" = "$(inherited) @executable_path/Frameworks @executable_path/../Frameworks";'
wid = 'INFOPLIST_FILE = "Config/Widget-Info.plist"; PRODUCT_BUNDLE_IDENTIFIER = @BID@.widget; APPLICATION_EXTENSION_API_ONLY = YES; SKIP_INSTALL = YES; "LD_RUNPATH_SEARCH_PATHS" = "$(inherited) @executable_path/Frameworks @executable_path/../../../../Frameworks";'
o = []
def add(n, body): o.append(f"{ID(n)} = {{ {body} }};")
L = lambda *x: "(" + ", ".join(x) + ("," if x else "") + ")"
for n, p in ((1, "App"), (2, "Shared"), (3, "Widget")): add(n, f'isa = PBXFileSystemSynchronizedRootGroup; path = {p}; sourceTree = "<group>";')
add(4, f'isa = PBXGroup; children = {L(ID(1), ID(2), ID(3), ID(5))}; sourceTree = "<group>";')
add(5, f'isa = PBXGroup; children = {L(ID(6), ID(7))}; name = Products; sourceTree = "<group>";')
add(6, 'isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Floorplan.app; sourceTree = BUILT_PRODUCTS_DIR;')
add(7, 'isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = FloorplanWidget.appex; sourceTree = BUILT_PRODUCTS_DIR;')
for k in (10, 20):
    for d, i in enumerate(("PBXSourcesBuildPhase", "PBXFrameworksBuildPhase", "PBXResourcesBuildPhase")): add(k + d, f"isa = {i}; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;")
add(30, f'isa = PBXBuildFile; fileRef = {ID(7)}; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }};')
add(31, f'isa = PBXCopyFilesBuildPhase; buildActionMask = 2147483647; dstPath = ""; dstSubfolderSpec = 13; files = {L(ID(30))}; name = "Embed Foundation Extensions"; runOnlyForDeploymentPostprocessing = 0;')
add(32, f'isa = PBXContainerItemProxy; containerPortal = {ID(90)}; proxyType = 1; remoteGlobalIDString = {ID(51)}; remoteInfo = FloorplanWidget;')
add(33, f'isa = PBXTargetDependency; target = {ID(51)}; targetProxy = {ID(32)};')
def conf(n, s):
    for j, c in enumerate(("Debug", "Release")):
        x = "SWIFT_OPTIMIZATION_LEVEL = \"-Onone\"; ONLY_ACTIVE_ARCH = YES;" if c == "Debug" and n == 80 else ""
        add(n + j, f"isa = XCBuildConfiguration; buildSettings = {{ {s} {x} }}; name = {c};")
    add(n + 2, f"isa = XCConfigurationList; buildConfigurations = {L(ID(n), ID(n + 1))}; defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;")
conf(60, app.replace('@BID@', bid)); conf(70, wid.replace('@BID@', bid)); conf(80, base + f' DEVELOPMENT_TEAM = "{a.team}"; "EXCLUDED_SOURCE_FILE_NAMES[sdk=macosx*]" = wall_medium.png;')
add(50, f'isa = PBXNativeTarget; buildConfigurationList = {ID(62)}; buildPhases = {L(ID(10), ID(11), ID(12), ID(31))}; buildRules = (); dependencies = {L(ID(33))}; fileSystemSynchronizedGroups = {L(ID(1), ID(2))}; name = Floorplan; productName = Floorplan; productReference = {ID(6)}; productType = "com.apple.product-type.application";')
add(51, f'isa = PBXNativeTarget; buildConfigurationList = {ID(72)}; buildPhases = {L(ID(20), ID(21), ID(22))}; buildRules = (); dependencies = (); fileSystemSynchronizedGroups = {L(ID(3), ID(2))}; name = FloorplanWidget; productName = FloorplanWidget; productReference = {ID(7)}; productType = "com.apple.product-type.app-extension";')
add(90, f'isa = PBXProject; attributes = {{ BuildIndependentTargetsInParallel = 1; LastUpgradeCheck = 2700; }}; buildConfigurationList = {ID(82)}; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base, ); mainGroup = {ID(4)}; minimizedProjectReferenceProxies = 1; preferredProjectObjectVersion = 77; productRefGroup = {ID(5)}; projectDirPath = ""; projectRoot = ""; targets = {L(ID(50), ID(51))};')
(H / "Floorplan.xcodeproj").mkdir(exist_ok=True)
(H / "Floorplan.xcodeproj/project.pbxproj").write_text("// !$*UTF8*$!\n{ archiveVersion = 1; classes = {}; objectVersion = 77; objects = {\n" + "\n".join(o) + f"\n}}; rootObject = {ID(90)}; }}\n")
print(H / "Floorplan.xcodeproj")
