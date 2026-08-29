#!/usr/bin/env python3
"""Generate ClipFast.xcodeproj (app + share extension) from the sources on disk.

The checked-in project file is the one Xcode opens; this script exists so it
can be rebuilt deterministically after files are added or moved, without
hand-editing pbxproj:

    python3 iphone/Tools/generate_xcodeproj.py

Files added from inside Xcode are recorded in the project file as usual — you
only need this script if you want to re-derive the project from the folder
layout.
"""

from __future__ import annotations

import os
import shutil
import sys

APP_NAME = "ClipFast"
EXT_NAME = "ClipFastShare"
APP_BUNDLE_ID = "com.clipfast.ios"
EXT_BUNDLE_ID = "com.clipfast.ios.share"
APP_GROUP = "group.com.clipfast.shared"
DEPLOYMENT_TARGET = "17.0"
MARKETING_VERSION = "1.0"
PROJECT_VERSION = "1"

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)  # .../iphone

# Folders inside the app target, in the order they should appear in Xcode.
APP_GROUP_ORDER = ["", "Models", "Store", "Intents", "UI"]

# Sources compiled into BOTH targets. The share extension runs in its own
# process and needs the model plus the store to write into the shared container.
SHARED_SOURCES = {
    ("Models", "ClipItem.swift"),
    ("Store", "AppGroup.swift"),
    ("Store", "ClipboardStore.swift"),
    ("Store", "Persistence.swift"),
    ("Store", "Preferences.swift"),
}


class IDFactory:
    """Deterministic 24-character hex identifiers, the format pbxproj expects."""

    def __init__(self) -> None:
        self._counter = 0

    def next(self) -> str:
        self._counter += 1
        return "CF{:022X}".format(self._counter)


def collect(directory: str, order: list[str]) -> dict[str, list[str]]:
    groups: dict[str, list[str]] = {}
    for group in order:
        path = os.path.join(directory, group) if group else directory
        if not os.path.isdir(path):
            continue
        names = sorted(
            name for name in os.listdir(path)
            if name.endswith(".swift") and os.path.isfile(os.path.join(path, name))
        )
        if names:
            groups[group] = names
    return groups


def build_pbxproj() -> tuple[str, str]:
    """Returns (pbxproj text, app target id)."""
    ids = IDFactory()
    app_groups = collect(os.path.join(ROOT, APP_NAME), APP_GROUP_ORDER)
    ext_groups = collect(os.path.join(ROOT, EXT_NAME), [""])

    # --- fixed identifiers ------------------------------------------------
    project_id = ids.next()
    app_target_id = ids.next()
    ext_target_id = ids.next()
    app_product_id = ids.next()
    ext_product_id = ids.next()
    main_group_id = ids.next()
    products_group_id = ids.next()
    app_folder_group_id = ids.next()
    ext_folder_group_id = ids.next()
    app_sources_id = ids.next()
    app_frameworks_id = ids.next()
    app_resources_id = ids.next()
    app_embed_id = ids.next()
    ext_sources_id = ids.next()
    ext_frameworks_id = ids.next()
    ext_resources_id = ids.next()
    dependency_id = ids.next()
    container_proxy_id = ids.next()
    embed_build_file_id = ids.next()
    project_cfg_list_id = ids.next()
    app_cfg_list_id = ids.next()
    ext_cfg_list_id = ids.next()
    project_debug_id = ids.next()
    project_release_id = ids.next()
    app_debug_id = ids.next()
    app_release_id = ids.next()
    ext_debug_id = ids.next()
    ext_release_id = ids.next()
    assets_file_id = ids.next()
    assets_build_id = ids.next()
    app_plist_id = ids.next()
    app_entitlements_id = ids.next()
    ext_plist_id = ids.next()
    ext_entitlements_id = ids.next()

    # --- per-file identifiers --------------------------------------------
    # file_refs are keyed by (target folder, group, name); a shared source has
    # one file reference but a build file in each target's Sources phase.
    file_refs: dict[tuple[str, str, str], str] = {}
    app_build_files: list[tuple[str, str]] = []   # (build id, name)
    ext_build_files: list[tuple[str, str]] = []
    build_to_ref: dict[str, str] = {}             # build id -> file reference id
    app_subgroup_ids: dict[str, str] = {}

    for group in APP_GROUP_ORDER:
        if group not in app_groups:
            continue
        if group:
            app_subgroup_ids[group] = ids.next()
        for name in app_groups[group]:
            ref_id = ids.next()
            file_refs[(APP_NAME, group, name)] = ref_id

            app_build_id = ids.next()
            app_build_files.append((app_build_id, name))
            build_to_ref[app_build_id] = ref_id

            if (group, name) in SHARED_SOURCES:
                ext_build_id = ids.next()
                ext_build_files.append((ext_build_id, name))
                build_to_ref[ext_build_id] = ref_id

    for name in ext_groups.get("", []):
        ref_id = ids.next()
        file_refs[(EXT_NAME, "", name)] = ref_id
        build_id = ids.next()
        ext_build_files.append((build_id, name))
        build_to_ref[build_id] = ref_id

    missing = SHARED_SOURCES - {
        (group, name) for (folder, group, name) in file_refs if folder == APP_NAME
    }
    if missing:
        raise SystemExit("SHARED_SOURCES names files that do not exist: {}".format(sorted(missing)))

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
    for build_id, name in app_build_files + ext_build_files:
        add(
            "\t\t{bid} /* {name} in Sources */ = {{isa = PBXBuildFile; "
            "fileRef = {fid} /* {name} */; }};".format(
                bid=build_id, name=name, fid=build_to_ref[build_id]
            )
        )
    add(
        "\t\t{bid} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; "
        "fileRef = {fid} /* Assets.xcassets */; }};".format(
            bid=assets_build_id, fid=assets_file_id
        )
    )
    add(
        "\t\t{bid} /* {ext}.appex in Embed Foundation Extensions */ = "
        "{{isa = PBXBuildFile; fileRef = {fid} /* {ext}.appex */; "
        "settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};".format(
            bid=embed_build_file_id, fid=ext_product_id, ext=EXT_NAME
        )
    )
    add("/* End PBXBuildFile section */")
    add("")

    # --- PBXContainerItemProxy -------------------------------------------
    add("/* Begin PBXContainerItemProxy section */")
    add("\t\t{pid} /* PBXContainerItemProxy */ = {{".format(pid=container_proxy_id))
    add("\t\t\tisa = PBXContainerItemProxy;")
    add("\t\t\tcontainerPortal = {pid} /* Project object */;".format(pid=project_id))
    add("\t\t\tproxyType = 1;")
    add("\t\t\tremoteGlobalIDString = {tid};".format(tid=ext_target_id))
    add("\t\t\tremoteInfo = {ext};".format(ext=EXT_NAME))
    add("\t\t};")
    add("/* End PBXContainerItemProxy section */")
    add("")

    # --- PBXCopyFilesBuildPhase ------------------------------------------
    add("/* Begin PBXCopyFilesBuildPhase section */")
    add("\t\t{pid} /* Embed Foundation Extensions */ = {{".format(pid=app_embed_id))
    add("\t\t\tisa = PBXCopyFilesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tdstPath = \"\";")
    add("\t\t\tdstSubfolderSpec = 13;")
    add("\t\t\tfiles = (")
    add(
        "\t\t\t\t{bid} /* {ext}.appex in Embed Foundation Extensions */,".format(
            bid=embed_build_file_id, ext=EXT_NAME
        )
    )
    add("\t\t\t);")
    add("\t\t\tname = \"Embed Foundation Extensions\";")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXCopyFilesBuildPhase section */")
    add("")

    # --- PBXFileReference -------------------------------------------------
    add("/* Begin PBXFileReference section */")
    add(
        "\t\t{pid} /* {app}.app */ = {{isa = PBXFileReference; "
        "explicitFileType = wrapper.application; includeInIndex = 0; "
        "path = {app}.app; sourceTree = BUILT_PRODUCTS_DIR; }};".format(
            pid=app_product_id, app=APP_NAME
        )
    )
    add(
        "\t\t{pid} /* {ext}.appex */ = {{isa = PBXFileReference; "
        "explicitFileType = \"wrapper.app-extension\"; includeInIndex = 0; "
        "path = {ext}.appex; sourceTree = BUILT_PRODUCTS_DIR; }};".format(
            pid=ext_product_id, ext=EXT_NAME
        )
    )
    for (_folder, _group, name), fid in file_refs.items():
        add(
            "\t\t{fid} /* {name} */ = {{isa = PBXFileReference; "
            "lastKnownFileType = sourcecode.swift; path = {name}; "
            "sourceTree = \"<group>\"; }};".format(fid=fid, name=name)
        )
    add(
        "\t\t{fid} /* Assets.xcassets */ = {{isa = PBXFileReference; "
        "lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; "
        "sourceTree = \"<group>\"; }};".format(fid=assets_file_id)
    )
    for fid, path, kind in [
        (app_plist_id, "Info.plist", "text.plist.xml"),
        (app_entitlements_id, "{}.entitlements".format(APP_NAME), "text.plist.entitlements"),
        (ext_plist_id, "Info.plist", "text.plist.xml"),
        (ext_entitlements_id, "{}.entitlements".format(EXT_NAME), "text.plist.entitlements"),
    ]:
        add(
            "\t\t{fid} /* {path} */ = {{isa = PBXFileReference; "
            "lastKnownFileType = {kind}; path = {path}; "
            "sourceTree = \"<group>\"; }};".format(fid=fid, path=path, kind=kind)
        )
    add("/* End PBXFileReference section */")
    add("")

    # --- PBXFrameworksBuildPhase -----------------------------------------
    add("/* Begin PBXFrameworksBuildPhase section */")
    for phase_id, label in [(app_frameworks_id, APP_NAME), (ext_frameworks_id, EXT_NAME)]:
        add("\t\t{pid} /* Frameworks */ = {{".format(pid=phase_id))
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
    add("\t\t\t\t{gid} /* {app} */,".format(gid=app_folder_group_id, app=APP_NAME))
    add("\t\t\t\t{gid} /* {ext} */,".format(gid=ext_folder_group_id, ext=EXT_NAME))
    add("\t\t\t\t{gid} /* Products */,".format(gid=products_group_id))
    add("\t\t\t);")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    add("\t\t{gid} /* Products */ = {{".format(gid=products_group_id))
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add("\t\t\t\t{pid} /* {app}.app */,".format(pid=app_product_id, app=APP_NAME))
    add("\t\t\t\t{pid} /* {ext}.appex */,".format(pid=ext_product_id, ext=EXT_NAME))
    add("\t\t\t);")
    add("\t\t\tname = Products;")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    add("\t\t{gid} /* {app} */ = {{".format(gid=app_folder_group_id, app=APP_NAME))
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    for name in app_groups.get("", []):
        add("\t\t\t\t{fid} /* {name} */,".format(fid=file_refs[(APP_NAME, "", name)], name=name))
    for group in APP_GROUP_ORDER:
        if group and group in app_subgroup_ids:
            add("\t\t\t\t{gid} /* {group} */,".format(gid=app_subgroup_ids[group], group=group))
    add("\t\t\t\t{fid} /* Assets.xcassets */,".format(fid=assets_file_id))
    add("\t\t\t\t{fid} /* Info.plist */,".format(fid=app_plist_id))
    add("\t\t\t\t{fid} /* {app}.entitlements */,".format(fid=app_entitlements_id, app=APP_NAME))
    add("\t\t\t);")
    add("\t\t\tpath = {app};".format(app=APP_NAME))
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    for group in APP_GROUP_ORDER:
        if not group or group not in app_subgroup_ids:
            continue
        add("\t\t{gid} /* {group} */ = {{".format(gid=app_subgroup_ids[group], group=group))
        add("\t\t\tisa = PBXGroup;")
        add("\t\t\tchildren = (")
        for name in app_groups[group]:
            add(
                "\t\t\t\t{fid} /* {name} */,".format(
                    fid=file_refs[(APP_NAME, group, name)], name=name
                )
            )
        add("\t\t\t);")
        add("\t\t\tpath = {group};".format(group=group))
        add("\t\t\tsourceTree = \"<group>\";")
        add("\t\t};")

    add("\t\t{gid} /* {ext} */ = {{".format(gid=ext_folder_group_id, ext=EXT_NAME))
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    for name in ext_groups.get("", []):
        add("\t\t\t\t{fid} /* {name} */,".format(fid=file_refs[(EXT_NAME, "", name)], name=name))
    add("\t\t\t\t{fid} /* Info.plist */,".format(fid=ext_plist_id))
    add("\t\t\t\t{fid} /* {ext}.entitlements */,".format(fid=ext_entitlements_id, ext=EXT_NAME))
    add("\t\t\t);")
    add("\t\t\tpath = {ext};".format(ext=EXT_NAME))
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    add("/* End PBXGroup section */")
    add("")

    # --- PBXNativeTarget --------------------------------------------------
    add("/* Begin PBXNativeTarget section */")

    add("\t\t{tid} /* {app} */ = {{".format(tid=app_target_id, app=APP_NAME))
    add("\t\t\tisa = PBXNativeTarget;")
    add(
        "\t\t\tbuildConfigurationList = {cid} /* Build configuration list for "
        "PBXNativeTarget \"{app}\" */;".format(cid=app_cfg_list_id, app=APP_NAME)
    )
    add("\t\t\tbuildPhases = (")
    add("\t\t\t\t{pid} /* Sources */,".format(pid=app_sources_id))
    add("\t\t\t\t{pid} /* Frameworks */,".format(pid=app_frameworks_id))
    add("\t\t\t\t{pid} /* Resources */,".format(pid=app_resources_id))
    add("\t\t\t\t{pid} /* Embed Foundation Extensions */,".format(pid=app_embed_id))
    add("\t\t\t);")
    add("\t\t\tbuildRules = (")
    add("\t\t\t);")
    add("\t\t\tdependencies = (")
    add("\t\t\t\t{did} /* PBXTargetDependency */,".format(did=dependency_id))
    add("\t\t\t);")
    add("\t\t\tname = {app};".format(app=APP_NAME))
    add("\t\t\tproductName = {app};".format(app=APP_NAME))
    add("\t\t\tproductReference = {pid} /* {app}.app */;".format(pid=app_product_id, app=APP_NAME))
    add("\t\t\tproductType = \"com.apple.product-type.application\";")
    add("\t\t};")

    add("\t\t{tid} /* {ext} */ = {{".format(tid=ext_target_id, ext=EXT_NAME))
    add("\t\t\tisa = PBXNativeTarget;")
    add(
        "\t\t\tbuildConfigurationList = {cid} /* Build configuration list for "
        "PBXNativeTarget \"{ext}\" */;".format(cid=ext_cfg_list_id, ext=EXT_NAME)
    )
    add("\t\t\tbuildPhases = (")
    add("\t\t\t\t{pid} /* Sources */,".format(pid=ext_sources_id))
    add("\t\t\t\t{pid} /* Frameworks */,".format(pid=ext_frameworks_id))
    add("\t\t\t\t{pid} /* Resources */,".format(pid=ext_resources_id))
    add("\t\t\t);")
    add("\t\t\tbuildRules = (")
    add("\t\t\t);")
    add("\t\t\tdependencies = (")
    add("\t\t\t);")
    add("\t\t\tname = {ext};".format(ext=EXT_NAME))
    add("\t\t\tproductName = {ext};".format(ext=EXT_NAME))
    add("\t\t\tproductReference = {pid} /* {ext}.appex */;".format(pid=ext_product_id, ext=EXT_NAME))
    add("\t\t\tproductType = \"com.apple.product-type.app-extension\";")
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
    for tid in (app_target_id, ext_target_id):
        add("\t\t\t\t\t{tid} = {{".format(tid=tid))
        add("\t\t\t\t\t\tCreatedOnToolsVersion = 15.4;")
        add("\t\t\t\t\t};")
    add("\t\t\t\t};")
    add("\t\t\t};")
    add(
        "\t\t\tbuildConfigurationList = {cid} /* Build configuration list for "
        "PBXProject \"{app}\" */;".format(cid=project_cfg_list_id, app=APP_NAME)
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
    add("\t\t\t\t{tid} /* {app} */,".format(tid=app_target_id, app=APP_NAME))
    add("\t\t\t\t{tid} /* {ext} */,".format(tid=ext_target_id, ext=EXT_NAME))
    add("\t\t\t);")
    add("\t\t};")
    add("/* End PBXProject section */")
    add("")

    # --- PBXResourcesBuildPhase ------------------------------------------
    add("/* Begin PBXResourcesBuildPhase section */")
    add("\t\t{pid} /* Resources */ = {{".format(pid=app_resources_id))
    add("\t\t\tisa = PBXResourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    add("\t\t\t\t{bid} /* Assets.xcassets in Resources */,".format(bid=assets_build_id))
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("\t\t{pid} /* Resources */ = {{".format(pid=ext_resources_id))
    add("\t\t\tisa = PBXResourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXResourcesBuildPhase section */")
    add("")

    # --- PBXSourcesBuildPhase --------------------------------------------
    add("/* Begin PBXSourcesBuildPhase section */")
    for phase_id, entries in [(app_sources_id, app_build_files), (ext_sources_id, ext_build_files)]:
        add("\t\t{pid} /* Sources */ = {{".format(pid=phase_id))
        add("\t\t\tisa = PBXSourcesBuildPhase;")
        add("\t\t\tbuildActionMask = 2147483647;")
        add("\t\t\tfiles = (")
        for build_id, name in entries:
            add("\t\t\t\t{bid} /* {name} in Sources */,".format(bid=build_id, name=name))
        add("\t\t\t);")
        add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
        add("\t\t};")
    add("/* End PBXSourcesBuildPhase section */")
    add("")

    # --- PBXTargetDependency ---------------------------------------------
    add("/* Begin PBXTargetDependency section */")
    add("\t\t{did} /* PBXTargetDependency */ = {{".format(did=dependency_id))
    add("\t\t\tisa = PBXTargetDependency;")
    add("\t\t\ttarget = {tid} /* {ext} */;".format(tid=ext_target_id, ext=EXT_NAME))
    add("\t\t\ttargetProxy = {pid} /* PBXContainerItemProxy */;".format(pid=container_proxy_id))
    add("\t\t};")
    add("/* End PBXTargetDependency section */")
    add("")

    # --- XCBuildConfiguration --------------------------------------------
    add("/* Begin XCBuildConfiguration section */")
    add(project_config(project_debug_id, "Debug"))
    add(project_config(project_release_id, "Release"))
    add(app_config(app_debug_id, "Debug"))
    add(app_config(app_release_id, "Release"))
    add(ext_config(ext_debug_id, "Debug"))
    add(ext_config(ext_release_id, "Release"))
    add("/* End XCBuildConfiguration section */")
    add("")

    # --- XCConfigurationList ---------------------------------------------
    add("/* Begin XCConfigurationList section */")
    for cfg_list_id, kind, name, debug_id, release_id in [
        (project_cfg_list_id, "PBXProject", APP_NAME, project_debug_id, project_release_id),
        (app_cfg_list_id, "PBXNativeTarget", APP_NAME, app_debug_id, app_release_id),
        (ext_cfg_list_id, "PBXNativeTarget", EXT_NAME, ext_debug_id, ext_release_id),
    ]:
        add(
            "\t\t{cid} /* Build configuration list for {kind} \"{name}\" */ = {{".format(
                cid=cfg_list_id, kind=kind, name=name
            )
        )
        add("\t\t\tisa = XCConfigurationList;")
        add("\t\t\tbuildConfigurations = (")
        add("\t\t\t\t{cid} /* Debug */,".format(cid=debug_id))
        add("\t\t\t\t{cid} /* Release */,".format(cid=release_id))
        add("\t\t\t);")
        add("\t\t\tdefaultConfigurationIsVisible = 0;")
        add("\t\t\tdefaultConfigurationName = Release;")
        add("\t\t};")
    add("/* End XCConfigurationList section */")
    add("\t};")
    add("\trootObject = {pid} /* Project object */;".format(pid=project_id))
    add("}")
    add("")

    return "\n".join(out), app_target_id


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
        ("IPHONEOS_DEPLOYMENT_TARGET", DEPLOYMENT_TARGET),
        ("MTL_ENABLE_DEBUG_INFO", "INCLUDE_SOURCE" if debug else "NO"),
        ("MTL_FAST_MATH", "YES"),
        ("ONLY_ACTIVE_ARCH", "YES" if debug else "NO"),
        ("SDKROOT", "iphoneos"),
        ("SWIFT_ACTIVE_COMPILATION_CONDITIONS", "DEBUG" if debug else "\"\""),
        ("SWIFT_COMPILATION_MODE", "singlefile" if debug else "wholemodule"),
        ("SWIFT_OPTIMIZATION_LEVEL", "\"-Onone\"" if debug else "\"-O\""),
        # Swift 5 language mode: this app talks to UIKit and cross-process
        # files, and does not need strict-concurrency diagnostics.
        ("SWIFT_VERSION", "5.0"),
        ("SWIFT_STRICT_CONCURRENCY", "minimal"),
        ("VALIDATE_PRODUCT", "NO" if debug else "YES"),
    ]
    if debug:
        settings.append(
            ("GCC_PREPROCESSOR_DEFINITIONS",
             "(\n\t\t\t\t\t\"DEBUG=1\",\n\t\t\t\t\t\"$(inherited)\",\n\t\t\t\t)")
        )
    return render_config(config_id, name, settings)


def app_config(config_id: str, name: str) -> str:
    settings = [
        ("ASSETCATALOG_COMPILER_APPICON_NAME", "AppIcon"),
        ("ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME", "AccentColor"),
        ("CODE_SIGN_ENTITLEMENTS", "{app}/{app}.entitlements".format(app=APP_NAME)),
        ("CODE_SIGN_STYLE", "Automatic"),
        ("CURRENT_PROJECT_VERSION", PROJECT_VERSION),
        ("ENABLE_PREVIEWS", "YES"),
        ("GENERATE_INFOPLIST_FILE", "NO"),
        ("INFOPLIST_FILE", "{app}/Info.plist".format(app=APP_NAME)),
        ("LD_RUNPATH_SEARCH_PATHS",
         "(\n\t\t\t\t\t\"$(inherited)\",\n\t\t\t\t\t\"@executable_path/Frameworks\",\n\t\t\t\t)"),
        ("MARKETING_VERSION", MARKETING_VERSION),
        ("PRODUCT_BUNDLE_IDENTIFIER", APP_BUNDLE_ID),
        ("PRODUCT_NAME", "\"$(TARGET_NAME)\""),
        ("SWIFT_EMIT_LOC_STRINGS", "YES"),
        ("SWIFT_VERSION", "5.0"),
        ("TARGETED_DEVICE_FAMILY", "\"1,2\""),
    ]
    return render_config(config_id, name, settings)


def ext_config(config_id: str, name: str) -> str:
    settings = [
        ("CODE_SIGN_ENTITLEMENTS", "{ext}/{ext}.entitlements".format(ext=EXT_NAME)),
        ("CODE_SIGN_STYLE", "Automatic"),
        ("CURRENT_PROJECT_VERSION", PROJECT_VERSION),
        ("ENABLE_PREVIEWS", "YES"),
        ("GENERATE_INFOPLIST_FILE", "NO"),
        ("INFOPLIST_FILE", "{ext}/Info.plist".format(ext=EXT_NAME)),
        ("LD_RUNPATH_SEARCH_PATHS",
         "(\n\t\t\t\t\t\"$(inherited)\",\n\t\t\t\t\t\"@executable_path/Frameworks\","
         "\n\t\t\t\t\t\"@executable_path/../../Frameworks\",\n\t\t\t\t)"),
        ("MARKETING_VERSION", MARKETING_VERSION),
        ("PRODUCT_BUNDLE_IDENTIFIER", EXT_BUNDLE_ID),
        ("PRODUCT_NAME", "\"$(TARGET_NAME)\""),
        ("SKIP_INSTALL", "YES"),
        ("SWIFT_EMIT_LOC_STRINGS", "YES"),
        ("SWIFT_VERSION", "5.0"),
        ("TARGETED_DEVICE_FAMILY", "\"1,2\""),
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
    for folder in (APP_NAME, EXT_NAME):
        if not os.path.isdir(os.path.join(ROOT, folder)):
            print("error: {} not found".format(folder), file=sys.stderr)
            return 1

    text, app_target_id = build_pbxproj()

    project_dir = os.path.join(ROOT, "{}.xcodeproj".format(APP_NAME))
    if os.path.isdir(project_dir):
        shutil.rmtree(project_dir)
    os.makedirs(os.path.join(project_dir, "xcshareddata", "xcschemes"))

    with open(os.path.join(project_dir, "project.pbxproj"), "w") as handle:
        handle.write(text)

    scheme_path = os.path.join(
        project_dir, "xcshareddata", "xcschemes", "{}.xcscheme".format(APP_NAME)
    )
    with open(scheme_path, "w") as handle:
        handle.write(SCHEME_TEMPLATE.format(target_id=app_target_id, app=APP_NAME))

    print("Wrote {}".format(project_dir))
    print("App group: {}".format(APP_GROUP))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
