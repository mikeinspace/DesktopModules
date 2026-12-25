"""Writes DesktopModules.xcodeproj. Run it from anywhere after adding, renaming or removing a file.

The app compiles the files in SHARED straight from macOS/Sources, so a card has one source for both apps.
"""
import hashlib
import json
import pathlib

HERE = pathlib.Path(__file__).resolve().parent
SHARED = """BackgroundSamples BeatBox Blockfall BoiledSweets CardArtwork CardSurface CardTypes DiceTray GameKit GlimmerBay
HoneyRoad IslandBitcoin IslandNews IslandUtilityCards IslandVisuals IslandWeather KitchenTimer LifeCard MempoolCard
Minefield ModuleAppearance MoonDial PaintChips Platform PocketGolf PocketRadio QRMaker Readability RetroThemes
RubberStamps SoundMixer StudioData StudioSettings ThemeCrafts ThemeTexture""".split()
RESOURCES = """CrushedVelvet.png DamascusSteel.png DesktopPixel-Bold.ttf DesktopPixel-Regular.ttf GoldLeaf.png
IslandWeatherCloud.png KitchenTimer.wav Leather.png Stems VerdeAlpi.png Walnut.png""".split()
TYPES = {".swift": "sourcecode.swift", ".png": "image.png", ".ttf": "file", ".wav": "audio.wav",
         ".xcassets": "folder.assetcatalog", ".plist": "text.plist.xml", "": "folder"}

objects = {}


def ident(name):
    return hashlib.sha256(name.encode()).hexdigest()[:24].upper()


def add(key, isa, /, **values):
    objects[ident(key)] = {"isa": isa, **values}
    return ident(key)


def reference(path):
    path = pathlib.PurePosixPath(path)
    return add(f"ref {path}", "PBXFileReference", lastKnownFileType=TYPES[path.suffix], name=path.name,
               path=str(path), sourceTree="SOURCE_ROOT")


def phase(target, kind, paths):
    files = [add(f"{target} {path}", "PBXBuildFile", fileRef=reference(path)) for path in paths]
    return add(f"{target} {kind}", f"PBX{kind}BuildPhase", buildActionMask="2147483647", files=files,
               runOnlyForDeploymentPostprocessing="0")


def configurations(owner, settings, **variants):
    configs = [add(f"{owner} {name}", "XCBuildConfiguration", name=name, buildSettings={**settings, **variants.get(name, {})})
               for name in ("Debug", "Release")]
    return add(f"{owner} configurations", "XCConfigurationList", buildConfigurations=configs,
               defaultConfigurationIsVisible="0", defaultConfigurationName="Release")


def target(name, kind, product, sources, resources, settings, dependency=None):
    dependencies = []
    if dependency:
        proxy = add(f"{name} proxy", "PBXContainerItemProxy", containerPortal=ident("project"), proxyType="1",
                    remoteGlobalIDString=ident(f"target {dependency}"), remoteInfo=dependency)
        dependencies = [add(f"{name} dependency", "PBXTargetDependency", target=ident(f"target {dependency}"), targetProxy=proxy)]
    wrapper = "wrapper.application" if kind == "application" else "wrapper.cfbundle"
    file = add(f"product {name}", "PBXFileReference", explicitFileType=wrapper, includeInIndex="0", path=product,
               sourceTree="BUILT_PRODUCTS_DIR")
    phases = [phase(name, "Sources", sources), phase(name, "Frameworks", []), phase(name, "Resources", resources)]
    return add(f"target {name}", "PBXNativeTarget", name=name, productName=name, productReference=file,
               productType=f"com.apple.product-type.{kind}", buildPhases=phases, buildRules=[], dependencies=dependencies,
               buildConfigurationList=configurations(name, settings))


def local(folder):
    return [f"{folder}/{file.name}" for file in sorted((HERE / folder).glob("*.swift"))]


def group(name, paths):
    return add(f"group {name}", "PBXGroup", name=name, sourceTree="<group>", children=[reference(path) for path in paths])


def text(value, depth=0):
    pad = "\t" * (depth + 1)
    if isinstance(value, dict):
        return "{\n" + "".join(f"{pad}{json.dumps(k)} = {text(v, depth + 1)};\n" for k, v in value.items()) + "\t" * depth + "}"
    if isinstance(value, list):
        return "(\n" + "".join(f"{pad}{text(v, depth + 1)},\n" for v in value) + "\t" * depth + ")"
    return json.dumps(value)


shared = [f"../macOS/Sources/{name}.swift" for name in SHARED]
resources = [f"../macOS/Resources/{name}" for name in RESOURCES]
app = target("DesktopModules", "application", "DesktopModules.app", shared + local("Sources"), ["Assets.xcassets"] + resources, {
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "INFOPLIST_FILE": "Info.plist",
    "PRODUCT_BUNDLE_IDENTIFIER": "local.desktopmodules.phone",
    "PRODUCT_NAME": "DesktopModules",
    "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @executable_path/Frameworks",
})
tests = {"GENERATE_INFOPLIST_FILE": "YES", "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @executable_path/Frameworks @loader_path/Frameworks"}
unit = target("Tests", "bundle.unit-test", "Tests.xctest", local("Tests"), [], {
    **tests, "PRODUCT_BUNDLE_IDENTIFIER": "local.desktopmodules.phone.tests", "PRODUCT_NAME": "Tests",
    "BUNDLE_LOADER": "$(TEST_HOST)", "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/DesktopModules.app/DesktopModules",
}, "DesktopModules")
ui = target("UITests", "bundle.ui-testing", "UITests.xctest", local("UITests"), [], {
    **tests, "PRODUCT_BUNDLE_IDENTIFIER": "local.desktopmodules.phone.uitests", "PRODUCT_NAME": "UITests",
    "TEST_TARGET_NAME": "DesktopModules",
}, "DesktopModules")

products = add("products", "PBXGroup", name="Products", sourceTree="<group>",
               children=[ident(f"product {name}") for name in ("DesktopModules", "Tests", "UITests")])
main = add("main", "PBXGroup", sourceTree="<group>", children=[
    group("App", local("Sources") + ["Info.plist", "Assets.xcassets"]), group("Cards shared with the Mac", shared),
    group("Resources shared with the Mac", resources), group("Tests", local("Tests")), group("UI Tests", local("UITests")), products])
common = {
    "SDKROOT": "iphoneos", "IPHONEOS_DEPLOYMENT_TARGET": "17.0", "TARGETED_DEVICE_FAMILY": "1", "SWIFT_VERSION": "5.0",
    "CLANG_ENABLE_MODULES": "YES", "ENABLE_USER_SCRIPT_SANDBOXING": "YES", "CODE_SIGN_STYLE": "Automatic", "ALWAYS_SEARCH_USER_PATHS": "NO",
}
add("project", "PBXProject", attributes={"BuildIndependentTargetsInParallel": "YES", "LastUpgradeCheck": "1600"},
    buildConfigurationList=configurations("project", common, Debug={
        "DEBUG_INFORMATION_FORMAT": "dwarf", "ENABLE_TESTABILITY": "YES", "ONLY_ACTIVE_ARCH": "YES",
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG", "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
    }, Release={"DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym", "SWIFT_COMPILATION_MODE": "wholemodule", "VALIDATE_PRODUCT": "YES"}),
    compatibilityVersion="Xcode 14.0", developmentRegion="en", hasScannedForEncodings="0", knownRegions=["en", "Base"],
    mainGroup=main, productRefGroup=products, projectDirPath="", projectRoot="", targets=[app, unit, ui])

project = HERE / "DesktopModules.xcodeproj"
schemes = project / "xcshareddata" / "xcschemes"
schemes.mkdir(parents=True, exist_ok=True)
(project / "project.pbxproj").write_text("// !$*UTF8*$!\n" + text({
    "archiveVersion": "1", "classes": {}, "objectVersion": "56", "objects": dict(sorted(objects.items())),
    "rootObject": ident("project")}) + "\n")


def buildable(name, product):
    return (f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{ident("target " + name)}" '
            f'BuildableName="{product}" BlueprintName="{name}" ReferencedContainer="container:DesktopModules.xcodeproj"/>')


app_ref = buildable("DesktopModules", "DesktopModules.app")
testables = "".join(f'<TestableReference skipped="NO">{buildable(name, name + ".xctest")}</TestableReference>' for name in ("Tests", "UITests"))
(schemes / "DesktopModules.xcscheme").write_text(f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>
<BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{app_ref}</BuildActionEntry>
</BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables>{testables}</Testables></TestAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{app_ref}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{app_ref}</BuildableProductRunnable></ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/>
<ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
""")
