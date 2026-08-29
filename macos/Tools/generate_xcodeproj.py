#!/usr/bin/env python3
"""Generate ClipFast.xcodeproj from the sources on disk.

The checked-in project file is the one Xcode opens; this script exists so it
can be rebuilt deterministically after files are added or moved, without
hand-editing pbxproj. Run it from anywhere:

    python3 macos/Tools/generate_xcodeproj.py

Files added from inside Xcode are recorded in the project file as usual — you
only need this script if you want to re-derive the project from the folder
layout.
"""

from __future__ import annotations

import os
import shutil
import sys

APP_NAME = "ClipFast"
BUNDLE_ID = "com.clipfast.mac"
DEPLOYMENT_TARGET = "14.0"
MARKETING_VERSION = "1.0"
PROJECT_VERSION = "1"

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)              # .../macos
SOURCE_DIR = os.path.join(ROOT, APP_NAME)  # .../macos/ClipFast

# Folders inside the app source directory, in the order they should appear.
GROUP_ORDER = ["", "Models", "Store", "Hotkeys", "ServicesKit", "UI"]


class IDFactory:
    """Deterministic 24-character hex identifiers, the format pbxproj expects."""

    def __init__(self) -> None:
        self._counter = 0

    def next(self) -> str:
        self._counter += 1
        return "CF{:022X}".format(self._counter)


def collect_sources() -> dict[str, list[str]]:
    """Map each group folder to its Swift files, sorted for stable output."""
    groups: dict[str, list[str]] = {}
    for group in GROUP_ORDER:
        directory = os.path.join(SOURCE_DIR, group) if group else SOURCE_DIR
        if not os.path.isdir(directory):
            continue
        names = sorted(
            name for name in os.listdir(directory)
            if name.endswith(".swift") and os.path.isfile(os.path.join(directory, name))
        )
        if names:
            groups[group] = names
    return groups


def build_pbxproj() -> str:
    ids = IDFactory()
    groups = collect_sources()

    # --- identifiers ------------------------------------------------------
    project_id = ids.next()
    target_id = ids.next()
    product_id = ids.next()
    main_group_id = ids.next()
    products_group_id = ids.next()
    app_group_id = ids.next()
    sources_phase_id = ids.next()
    frameworks_phase_id = ids.next()
    resources_phase_id = ids.next()
    project_config_list_id = ids.next()
    target_config_list_id = ids.next()
    project_debug_id = ids.next()
    project_release_id = ids.next()
    target_debug_id = ids.next()
    target_release_id = ids.next()
    assets_file_id = ids.next()
    assets_build_id = ids.next()
    info_plist_id = ids.next()
    entitlements_id = ids.next()

    # Per-file ids, plus a group id for each subfolder.
    file_refs: dict[tuple[str, str], str] = {}
    build_files: dict[tuple[str, str], str] = {}
    group_ids: dict[str, str] = {}
    for group, names in groups.items():
        if group:
            group_ids[group] = ids.next()
        for name in names:
            file_refs[(group, name)] = ids.next()
            build_files[(group, name)] = ids.next()

    out: list[str] = []
    add = out.append

    add("// !$*UTF8*$!")
    add("{")
    add("\tarchiveVersion = 1;")
    add("\tclasses = {")
    add("\t};")
    add("\tobjectVersion = 56;")
    add("\tobjects = {")
    add("")

    # --- PBXBuildFile -----------------------------------------------------
    add("/* Begin PBXBuildFile section */")
    for (group, name), build_id in build_files.items():
        add(
            "\t\t{bid} /* {name} in Sources */ = {{isa = PBXBuildFile; "
            "fileRef = {fid} /* {name} */; }};".format(
                bid=build_id, name=name, fid=file_refs[(group, name)]
            )
        )
    add(
        "\t\t{bid} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; "
        "fileRef = {fid} /* Assets.xcassets */; }};".format(
            bid=assets_build_id, fid=assets_file_id
        )
    )
    add("/* End PBXBuildFile section */")
    add("")

    # --- PBXFileReference -------------------------------------------------
    add("/* Begin PBXFileReference section */")
    add(
        "\t\t{pid} /* {app}.app */ = {{isa = PBXFileReference; "
        "explicitFileType = wrapper.application; includeInIndex = 0; "
        "path = {app}.app; sourceTree = BUILT_PRODUCTS_DIR; }};".format(
            pid=product_id, app=APP_NAME
        )
    )
    for (group, name), file_id in file_refs.items():
        add(
            "\t\t{fid} /* {name} */ = {{isa = PBXFileReference; "
            "lastKnownFileType = sourcecode.swift; path = {name}; "
            "sourceTree = \"<group>\"; }};".format(fid=file_id, name=name)
        )
    add(
        "\t\t{fid} /* Assets.xcassets */ = {{isa = PBXFileReference; "
        "lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; "
        "sourceTree = \"<group>\"; }};".format(fid=assets_file_id)
    )
    add(
        "\t\t{fid} /* Info.plist */ = {{isa = PBXFileReference; "
        "lastKnownFileType = text.plist.xml; path = Info.plist; "
        "sourceTree = \"<group>\"; }};".format(fid=info_plist_id)
    )
    add(
        "\t\t{fid} /* {app}.entitlements */ = {{isa = PBXFileReference; "
        "lastKnownFileType = text.plist.entitlements; path = {app}.entitlements; "
        "sourceTree = \"<group>\"; }};".format(fid=entitlements_id, app=APP_NAME)
    )
    add("/* End PBXFileReference section */")
    add("")

    # --- PBXFrameworksBuildPhase -----------------------------------------
    add("/* Begin PBXFrameworksBuildPhase section */")
    add("\t\t{pid} /* Frameworks */ = {{".format(pid=frameworks_phase_id))
    add("\t\t\tisa = PBXFrameworksBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXFrameworksBuildPhase section */")
    add("")

    # --- PBXGroup ---------------------------------------------------------
    add("/* Begin PBXGroup section */")

    add("\t\t{gid} = {{".format(gid=main_group_id))
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add("\t\t\t\t{gid} /* {app} */,".format(gid=app_group_id, app=APP_NAME))
    add("\t\t\t\t{gid} /* Products */,".format(gid=products_group_id))
    add("\t\t\t);")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    add("\t\t{gid} /* Products */ = {{".format(gid=products_group_id))
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add("\t\t\t\t{pid} /* {app}.app */,".format(pid=product_id, app=APP_NAME))
    add("\t\t\t);")
    add("\t\t\tname = Products;")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    # App group: root-level files first, then subgroups, then resources.
    add("\t\t{gid} /* {app} */ = {{".format(gid=app_group_id, app=APP_NAME))
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    for name in groups.get("", []):
        add("\t\t\t\t{fid} /* {name} */,".format(fid=file_refs[("", name)], name=name))
    for group in GROUP_ORDER:
        if group and group in group_ids:
            add("\t\t\t\t{gid} /* {group} */,".format(gid=group_ids[group], group=group))
    add("\t\t\t\t{fid} /* Assets.xcassets */,".format(fid=assets_file_id))
    add("\t\t\t\t{fid} /* Info.plist */,".format(fid=info_plist_id))
    add("\t\t\t\t{fid} /* {app}.entitlements */,".format(fid=entitlements_id, app=APP_NAME))
    add("\t\t\t);")
    add("\t\t\tpath = {app};".format(app=APP_NAME))
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    for group in GROUP_ORDER:
        if not group or group not in group_ids:
            continue
        add("\t\t{gid} /* {group} */ = {{".format(gid=group_ids[group], group=group))
        add("\t\t\tisa = PBXGroup;")
        add("\t\t\tchildren = (")
        for name in groups[group]:
            add("\t\t\t\t{fid} /* {name} */,".format(fid=file_refs[(group, name)], name=name))
        add("\t\t\t);")
        add("\t\t\tpath = {group};".format(group=group))
        add("\t\t\tsourceTree = \"<group>\";")
        add("\t\t};")

    add("/* End PBXGroup section */")
    add("")

    # --- PBXNativeTarget --------------------------------------------------
    add("/* Begin PBXNativeTarget section */")
    add("\t\t{tid} /* {app} */ = {{".format(tid=target_id, app=APP_NAME))
    add("\t\t\tisa = PBXNativeTarget;")
    add(
        "\t\t\tbuildConfigurationList = {cid} /* Build configuration list for "
        "PBXNativeTarget \"{app}\" */;".format(cid=target_config_list_id, app=APP_NAME)
    )
    add("\t\t\tbuildPhases = (")
    add("\t\t\t\t{pid} /* Sources */,".format(pid=sources_phase_id))
    add("\t\t\t\t{pid} /* Frameworks */,".format(pid=frameworks_phase_id))
    add("\t\t\t\t{pid} /* Resources */,".format(pid=resources_phase_id))
    add("\t\t\t);")
    add("\t\t\tbuildRules = (")
    add("\t\t\t);")
    add("\t\t\tdependencies = (")
    add("\t\t\t);")
    add("\t\t\tname = {app};".format(app=APP_NAME))
    add("\t\t\tproductName = {app};".format(app=APP_NAME))
    add("\t\t\tproductReference = {pid} /* {app}.app */;".format(pid=product_id, app=APP_NAME))
    add("\t\t\tproductType = \"com.apple.product-type.application\";")
    add("\t\t};")
    add("/* End PBXNativeTarget section */")
    add("")

    # --- PBXProject -------------------------------------------------------
    add("/* Begin PBXProject section */")
    add("\t\t{pid} /* Project object */ = {{".format(pid=project_id))
    add("\t\t\tisa = PBXProject;")
    add("\t\t\tattributes = {")
    add("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
    add("\t\t\t\tLastSwiftUpdateCheck = 1540;")
    add("\t\t\t\tLastUpgradeCheck = 1540;")
    add("\t\t\t\tTargetAttributes = {")
    add("\t\t\t\t\t{tid} = {{".format(tid=target_id))
    add("\t\t\t\t\t\tCreatedOnToolsVersion = 15.4;")
    add("\t\t\t\t\t};")
    add("\t\t\t\t};")
    add("\t\t\t};")
    add(
        "\t\t\tbuildConfigurationList = {cid} /* Build configuration list for "
        "PBXProject \"{app}\" */;".format(cid=project_config_list_id, app=APP_NAME)
    )
    add("\t\t\tcompatibilityVersion = \"Xcode 14.0\";")
    add("\t\t\tdevelopmentRegion = en;")
    add("\t\t\thasScannedForEncodings = 0;")
    add("\t\t\tknownRegions = (")
    add("\t\t\t\ten,")
    add("\t\t\t\tBase,")
    add("\t\t\t);")
    add("\t\t\tmainGroup = {gid};".format(gid=main_group_id))
    add("\t\t\tproductRefGroup = {gid} /* Products */;".format(gid=products_group_id))
    add("\t\t\tprojectDirPath = \"\";")
    add("\t\t\tprojectRoot = \"\";")
    add("\t\t\ttargets = (")
    add("\t\t\t\t{tid} /* {app} */,".format(tid=target_id, app=APP_NAME))
    add("\t\t\t);")
    add("\t\t};")
    add("/* End PBXProject section */")
    add("")

    # --- PBXResourcesBuildPhase ------------------------------------------
    add("/* Begin PBXResourcesBuildPhase section */")
    add("\t\t{pid} /* Resources */ = {{".format(pid=resources_phase_id))
    add("\t\t\tisa = PBXResourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    add("\t\t\t\t{bid} /* Assets.xcassets in Resources */,".format(bid=assets_build_id))
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXResourcesBuildPhase section */")
    add("")

    # --- PBXSourcesBuildPhase --------------------------------------------
    add("/* Begin PBXSourcesBuildPhase section */")
    add("\t\t{pid} /* Sources */ = {{".format(pid=sources_phase_id))
    add("\t\t\tisa = PBXSourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    for (group, name), build_id in build_files.items():
        add("\t\t\t\t{bid} /* {name} in Sources */,".format(bid=build_id, name=name))
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXSourcesBuildPhase section */")
    add("")

    # --- XCBuildConfiguration --------------------------------------------
    add("/* Begin XCBuildConfiguration section */")
    add(project_config(project_debug_id, "Debug"))
    add(project_config(project_release_id, "Release"))
    add(target_config(target_debug_id, "Debug"))
    add(target_config(target_release_id, "Release"))
    add("/* End XCBuildConfiguration section */")
    add("")

    # --- XCConfigurationList ---------------------------------------------
    add("/* Begin XCConfigurationList section */")
    add(
        "\t\t{cid} /* Build configuration list for PBXProject \"{app}\" */ = {{".format(
            cid=project_config_list_id, app=APP_NAME
        )
    )
    add("\t\t\tisa = XCConfigurationList;")
    add("\t\t\tbuildConfigurations = (")
    add("\t\t\t\t{cid} /* Debug */,".format(cid=project_debug_id))
    add("\t\t\t\t{cid} /* Release */,".format(cid=project_release_id))
    add("\t\t\t);")
    add("\t\t\tdefaultConfigurationIsVisible = 0;")
    add("\t\t\tdefaultConfigurationName = Release;")
    add("\t\t};")
    add(
        "\t\t{cid} /* Build configuration list for PBXNativeTarget \"{app}\" */ = {{".format(
            cid=target_config_list_id, app=APP_NAME
        )
    )
    add("\t\t\tisa = XCConfigurationList;")
    add("\t\t\tbuildConfigurations = (")
    add("\t\t\t\t{cid} /* Debug */,".format(cid=target_debug_id))
    add("\t\t\t\t{cid} /* Release */,".format(cid=target_release_id))
    add("\t\t\t);")
    add("\t\t\tdefaultConfigurationIsVisible = 0;")
    add("\t\t\tdefaultConfigurationName = Release;")
    add("\t\t};")
    add("/* End XCConfigurationList section */")
    add("\t};")
    add("\trootObject = {pid} /* Project object */;".format(pid=project_id))
    add("}")
    add("")

    return "\n".join(out)


def project_config(config_id: str, name: str) -> str:
    debug = name == "Debug"
    settings = [
        ("ALWAYS_SEARCH_USER_PATHS", "NO"),
        ("CLANG_ENABLE_MODULES", "YES"),
        ("CLANG_ENABLE_OBJC_ARC", "YES"),
        ("COPY_PHASE_STRIP", "NO"),
        ("DEBUG_INFORMATION_FORMAT", "dwarf" if debug else "\"dwarf-with-dsym\""),
        ("ENABLE_STRICT_OBJC_MSGSEND", "YES"),
        ("ENABLE_TESTABILITY", "YES" if debug else "NO"),
        ("GCC_NO_COMMON_BLOCKS", "YES"),
        ("GCC_OPTIMIZATION_LEVEL", "0" if debug else "s"),
        ("MACOSX_DEPLOYMENT_TARGET", DEPLOYMENT_TARGET),
        ("MTL_ENABLE_DEBUG_INFO", "INCLUDE_SOURCE" if debug else "NO"),
        ("MTL_FAST_MATH", "YES"),
        ("ONLY_ACTIVE_ARCH", "YES" if debug else "NO"),
        ("SDKROOT", "macosx"),
        ("SWIFT_ACTIVE_COMPILATION_CONDITIONS", "DEBUG" if debug else "\"\""),
        ("SWIFT_COMPILATION_MODE", "singlefile" if debug else "wholemodule"),
        ("SWIFT_OPTIMIZATION_LEVEL", "\"-Onone\"" if debug else "\"-O\""),
        # Swift 5 language mode keeps the Carbon/AppKit bridging in this app
        # free of strict-concurrency errors.
        ("SWIFT_VERSION", "5.0"),
        ("SWIFT_STRICT_CONCURRENCY", "minimal"),
    ]
    if debug:
        settings.append(("GCC_PREPROCESSOR_DEFINITIONS", "(\n\t\t\t\t\t\"DEBUG=1\",\n\t\t\t\t\t\"$(inherited)\",\n\t\t\t\t)"))
    return render_config(config_id, name, settings)


def target_config(config_id: str, name: str) -> str:
    settings = [
        ("ASSETCATALOG_COMPILER_APPICON_NAME", "AppIcon"),
        ("ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME", "AccentColor"),
        ("CODE_SIGN_ENTITLEMENTS", "{app}/{app}.entitlements".format(app=APP_NAME)),
        ("CODE_SIGN_STYLE", "Automatic"),
        ("COMBINE_HIDPI_IMAGES", "YES"),
        ("CURRENT_PROJECT_VERSION", PROJECT_VERSION),
        ("ENABLE_HARDENED_RUNTIME", "YES"),
        ("GENERATE_INFOPLIST_FILE", "NO"),
        ("INFOPLIST_FILE", "{app}/Info.plist".format(app=APP_NAME)),
        ("LD_RUNPATH_SEARCH_PATHS", "(\n\t\t\t\t\t\"$(inherited)\",\n\t\t\t\t\t\"@executable_path/../Frameworks\",\n\t\t\t\t)"),
        ("MARKETING_VERSION", MARKETING_VERSION),
        ("PRODUCT_BUNDLE_IDENTIFIER", BUNDLE_ID),
        ("PRODUCT_NAME", "\"$(TARGET_NAME)\""),
        ("SWIFT_EMIT_LOC_STRINGS", "YES"),
        ("SWIFT_VERSION", "5.0"),
    ]
    return render_config(config_id, name, settings)


def render_config(config_id: str, name: str, settings: list[tuple[str, str]]) -> str:
    lines = ["\t\t{cid} /* {name} */ = {{".format(cid=config_id, name=name)]
    lines.append("\t\t\tisa = XCBuildConfiguration;")
    lines.append("\t\t\tbuildSettings = {")
    for key, value in sorted(settings):
        lines.append("\t\t\t\t{key} = {value};".format(key=key, value=value))
    lines.append("\t\t\t};")
    lines.append("\t\t\tname = {name};".format(name=name))
    lines.append("\t\t};")
    return "\n".join(lines)


SCHEME_TEMPLATE = """<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1540"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{target_id}"
               BuildableName = "{app}.app"
               BlueprintName = "{app}"
               ReferencedContainer = "container:{app}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "{app}.app"
            BlueprintName = "{app}"
            ReferencedContainer = "container:{app}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "{app}.app"
            BlueprintName = "{app}"
            ReferencedContainer = "container:{app}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


def main() -> int:
    if not os.path.isdir(SOURCE_DIR):
        print("error: {} not found".format(SOURCE_DIR), file=sys.stderr)
        return 1

    project_dir = os.path.join(ROOT, "{}.xcodeproj".format(APP_NAME))
    if os.path.isdir(project_dir):
        shutil.rmtree(project_dir)
    os.makedirs(os.path.join(project_dir, "xcshareddata", "xcschemes"))

    with open(os.path.join(project_dir, "project.pbxproj"), "w") as handle:
        handle.write(build_pbxproj())

    # The target id is the second id handed out by build_pbxproj; re-derive it.
    target_id = "CF{:022X}".format(2)
    scheme_path = os.path.join(
        project_dir, "xcshareddata", "xcschemes", "{}.xcscheme".format(APP_NAME)
    )
    with open(scheme_path, "w") as handle:
        handle.write(SCHEME_TEMPLATE.format(target_id=target_id, app=APP_NAME))

    print("Wrote {}".format(project_dir))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
