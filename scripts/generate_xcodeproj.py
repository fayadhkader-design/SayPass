#!/usr/bin/env python3
"""
Deterministic generator for SayPass.xcodeproj (Xcode 26 / iOS 26.0+ SwiftUI).
Creates all 6 native targets:
  - SayPass (Main iOS App target)
  - SayPassWidgets (WidgetKit + ActivityKit Live Activity extension)
  - SayPassMonitor (DeviceActivityMonitor Screen Time extension)
  - SayPassShieldConfig (ManagedSettingsUI ShieldConfiguration extension)
  - SayPassShieldAction (ManagedSettings ShieldAction extension)
  - SayPassTests (XCTest unit test target)
"""

from __future__ import annotations

import argparse
import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJ_DIR = ROOT / "SayPass.xcodeproj"


def uid(seed: str) -> str:
    return hashlib.sha1(seed.encode("utf-8")).hexdigest()[:24].upper()


def q(value: str) -> str:
    if value == "" or any(c in value for c in ' +-$/@().,;:=[]{}"\'\n'):
        escaped = value.replace("\\", "\\\\").replace('"', '\\"')
        return f'"{escaped}"'
    return value


def file_type_for(path: str) -> str:
    if path.endswith(".swift"):
        return "sourcecode.swift"
    if path.endswith(".xcconfig"):
        return "text.xcconfig"
    if path.endswith(".plist"):
        return "text.plist.xml"
    if path.endswith(".entitlements"):
        return "text.plist.entitlements"
    if path.endswith(".xcassets"):
        return "folder.assetcatalog"
    if path.endswith(".xcprivacy"):
        return "text.xml"
    if path.endswith(".sql"):
        return "sourcecode.sql"
    return "text"


def collect_files(rel_dir: str, pattern: str) -> list[str]:
    base = ROOT / rel_dir
    if not base.exists():
        return []
    return [p.relative_to(ROOT).as_posix() for p in sorted(base.rglob(pattern))]


def generate(testflight_preview: bool = False) -> None:
    shared_swift = collect_files("Shared", "*.swift")
    shared_shield_swift = collect_files("SharedShield", "*.swift")
    app_swift = collect_files("SayPass", "*.swift")
    test_swift = collect_files("SayPassTests", "*.swift")

    shield_base_shared = [
        "Shared/AppConstants.swift",
        "Shared/SayPassModels.swift",
    ] + shared_shield_swift

    all_extensions = [
        {
            "name": "SayPassWidgets",
            "bundle_suffix": ".widgets",
            "sources": shared_swift + collect_files("SayPassWidgets", "*.swift"),
            "resources": ["SayPassWidgets/PrivacyInfo.xcprivacy"],
            "info_plist": "SayPassWidgets/Info.plist",
            "entitlements": (
                "SayPassWidgets/SayPassWidgetsTestFlight.entitlements"
                if testflight_preview
                else "SayPassWidgets/SayPassWidgets.entitlements"
            ),
            "profile_specifier": "SayPass Widgets AppStore Distribution",
        },
        {
            "name": "SayPassMonitor",
            "bundle_suffix": ".monitor",
            "sources": shield_base_shared + collect_files("SayPassMonitor", "*.swift"),
            "resources": ["SayPassMonitor/PrivacyInfo.xcprivacy"],
            "info_plist": "SayPassMonitor/Info.plist",
            "entitlements": "SayPassMonitor/SayPassMonitor.entitlements",
            "profile_specifier": "",
        },
        {
            "name": "SayPassShieldConfig",
            "bundle_suffix": ".shield-config",
            "sources": shield_base_shared + collect_files("SayPassShieldConfig", "*.swift"),
            "resources": ["SayPassShieldConfig/PrivacyInfo.xcprivacy"],
            "info_plist": "SayPassShieldConfig/Info.plist",
            "entitlements": "SayPassShieldConfig/SayPassShieldConfig.entitlements",
            "profile_specifier": "",
        },
        {
            "name": "SayPassShieldAction",
            "bundle_suffix": ".shield-action",
            "sources": shield_base_shared + collect_files("SayPassShieldAction", "*.swift"),
            "resources": ["SayPassShieldAction/PrivacyInfo.xcprivacy"],
            "info_plist": "SayPassShieldAction/Info.plist",
            "entitlements": "SayPassShieldAction/SayPassShieldAction.entitlements",
            "profile_specifier": "",
        },
    ]

    extensions = [all_extensions[0]] if testflight_preview else all_extensions

    config_files = [
        "Config/Base.xcconfig",
        "Config/Secrets.xcconfig.example",
    ]
    app_resources = [
        "SayPass/Resources/Assets.xcassets",
        "SayPass/Resources/PrivacyInfo.xcprivacy",
    ]
    app_entitlements = (
        "SayPass/Resources/SayPassTestFlight.entitlements"
        if testflight_preview
        else "SayPass/Resources/SayPass.entitlements"
    )
    app_support_files = [
        "SayPass/Resources/Info.plist",
        app_entitlements,
    ]
    extra_files = [
        "supabase/schema.sql",
        "project.yml",
        "PRODUCT.md",
        "DESIGN.md",
    ]

    all_file_paths_set = set(
        shared_swift
        + shared_shield_swift
        + app_swift
        + test_swift
        + config_files
        + app_resources
        + app_support_files
        + extra_files
    )
    for ext in extensions:
        all_file_paths_set.update(ext["sources"])
        all_file_paths_set.update(ext["resources"])
        all_file_paths_set.add(ext["info_plist"])
        all_file_paths_set.add(ext["entitlements"])
    all_file_paths = sorted(all_file_paths_set)

    project_id = uid("project:SayPass")
    main_group_id = uid("group:ROOT")
    products_group_id = uid("group:Products")

    app_product_id = uid("product:SayPass.app")
    test_product_id = uid("product:SayPassTests.xctest")

    app_target_id = uid("target:SayPass")
    test_target_id = uid("target:SayPassTests")

    project_cfg_list_id = uid("cfglist:project")
    app_cfg_list_id = uid("cfglist:SayPass")
    test_cfg_list_id = uid("cfglist:SayPassTests")

    project_debug_id = uid("cfg:project:Debug")
    project_release_id = uid("cfg:project:Release")
    app_debug_id = uid("cfg:SayPass:Debug")
    app_release_id = uid("cfg:SayPass:Release")
    test_debug_id = uid("cfg:SayPassTests:Debug")
    test_release_id = uid("cfg:SayPassTests:Release")

    base_xcconfig_ref = uid("fileref:Config/Base.xcconfig")

    app_sources_phase = uid("phase:SayPass:Sources")
    app_frameworks_phase = uid("phase:SayPass:Frameworks")
    app_resources_phase = uid("phase:SayPass:Resources")
    app_embed_ext_phase = uid("phase:SayPass:EmbedExtensions")

    test_sources_phase = uid("phase:SayPassTests:Sources")
    test_frameworks_phase = uid("phase:SayPassTests:Frameworks")
    test_resources_phase = uid("phase:SayPassTests:Resources")

    app_proxy_id = uid("proxy:SayPass")
    test_dep_app_id = uid("dep:SayPassTests->SayPass")

    for ext in extensions:
        name = ext["name"]
        ext["product_id"] = uid(f"product:{name}.appex")
        ext["target_id"] = uid(f"target:{name}")
        ext["cfg_list_id"] = uid(f"cfglist:{name}")
        ext["debug_id"] = uid(f"cfg:{name}:Debug")
        ext["release_id"] = uid(f"cfg:{name}:Release")
        ext["sources_phase"] = uid(f"phase:{name}:Sources")
        ext["frameworks_phase"] = uid(f"phase:{name}:Frameworks")
        ext["resources_phase"] = uid(f"phase:{name}:Resources")
        ext["proxy_id"] = uid(f"proxy:{name}")
        ext["dep_id"] = uid(f"dep:SayPass->{name}")
        ext["embed_bf_id"] = uid(f"bf:SayPass:Embed:{name}.appex")

    build_files: list[tuple[str, str, str, str | None]] = []

    def add_build_file(target_name: str, rel_path: str, extra_settings: str | None = None) -> str:
        bf_id = uid(f"bf:{target_name}:{rel_path}")
        ref_id = uid(f"fileref:{rel_path}")
        build_files.append((bf_id, ref_id, Path(rel_path).name, extra_settings))
        return bf_id

    app_source_bfs = [add_build_file("SayPass", p) for p in (shared_swift + shared_shield_swift + app_swift)]
    app_resource_bfs = [add_build_file("SayPass", p) for p in app_resources]

    for ext in extensions:
        name = ext["name"]
        build_files.append((
            ext["embed_bf_id"],
            ext["product_id"],
            f"{name}.appex",
            "settings = {ATTRIBUTES = (RemoveHeadersOnCopy, ); }; ",
        ))
        ext["source_bfs"] = [add_build_file(name, p) for p in ext["sources"]]
        ext["resource_bfs"] = [add_build_file(name, p) for p in ext["resources"]]

    test_source_bfs = [add_build_file("SayPassTests", p) for p in test_swift]

    groups: dict[str, dict] = {"": {"id": main_group_id, "name": None, "subdirs": set(), "files": []}}
    for rel_path in all_file_paths:
        parts = Path(rel_path).parts
        cur = ""
        for folder in parts[:-1]:
            nxt = f"{cur}/{folder}" if cur else folder
            groups[cur]["subdirs"].add(nxt)
            if nxt not in groups:
                groups[nxt] = {"id": uid(f"group:{nxt}"), "name": folder, "subdirs": set(), "files": []}
            cur = nxt
        groups[cur]["files"].append(rel_path)

    lines: list[str] = []
    lines.append("// !$*UTF8*$!")
    lines.append("{")
    lines.append("\tarchiveVersion = 1;")
    lines.append("\tclasses = {")
    lines.append("\t};")
    lines.append("\tobjectVersion = 56;")
    lines.append("\tobjects = {")
    lines.append("")

    # PBXBuildFile
    lines.append("/* Begin PBXBuildFile section */")
    for bf_id, ref_id, name, extra in build_files:
        extra_str = extra or ""
        lines.append(f"\t\t{bf_id} /* {name} */ = {{isa = PBXBuildFile; fileRef = {ref_id} /* {name} */; {extra_str}}};")
    lines.append("/* End PBXBuildFile section */")
    lines.append("")

    # PBXContainerItemProxy
    lines.append("/* Begin PBXContainerItemProxy section */")
    for ext in extensions:
        lines.append(
            f"\t\t{ext['proxy_id']} /* PBXContainerItemProxy */ = {{\n"
            f"\t\t\tisa = PBXContainerItemProxy;\n"
            f"\t\t\tcontainerPortal = {project_id} /* Project object */;\n"
            f"\t\t\tproxyType = 1;\n"
            f"\t\t\tremoteGlobalIDString = {ext['target_id']};\n"
            f"\t\t\tremoteInfo = {ext['name']};\n"
            f"\t\t}};"
        )
    lines.append(
        f"\t\t{app_proxy_id} /* PBXContainerItemProxy */ = {{\n"
        f"\t\t\tisa = PBXContainerItemProxy;\n"
        f"\t\t\tcontainerPortal = {project_id} /* Project object */;\n"
        f"\t\t\tproxyType = 1;\n"
        f"\t\t\tremoteGlobalIDString = {app_target_id};\n"
        f"\t\t\tremoteInfo = SayPass;\n"
        f"\t\t}};"
    )
    lines.append("/* End PBXContainerItemProxy section */")
    lines.append("")

    # PBXCopyFilesBuildPhase
    embed_lines = "\n".join(
        f"\t\t\t\t{ext['embed_bf_id']} /* {ext['name']}.appex in Embed Foundation Extensions */,"
        for ext in extensions
    )
    lines.append("/* Begin PBXCopyFilesBuildPhase section */")
    lines.append(
        f"\t\t{app_embed_ext_phase} /* Embed Foundation Extensions */ = {{\n"
        f"\t\t\tisa = PBXCopyFilesBuildPhase;\n"
        f"\t\t\tbuildActionMask = 2147483647;\n"
        f"\t\t\tdstPath = \"\";\n"
        f"\t\t\tdstSubfolderSpec = 13;\n"
        f"\t\t\tfiles = (\n"
        f"{embed_lines}\n"
        f"\t\t\t);\n"
        f"\t\t\tname = \"Embed Foundation Extensions\";\n"
        f"\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
        f"\t\t}};"
    )
    lines.append("/* End PBXCopyFilesBuildPhase section */")
    lines.append("")

    # PBXFileReference
    lines.append("/* Begin PBXFileReference section */")
    for rel_path in all_file_paths:
        ref_id = uid(f"fileref:{rel_path}")
        name = Path(rel_path).name
        ftype = file_type_for(rel_path)
        lines.append(
            f"\t\t{ref_id} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = {ftype}; "
            f"name = {q(name)}; path = {q(rel_path)}; sourceTree = SOURCE_ROOT; }};"
        )
    lines.append(
        f"\t\t{app_product_id} /* SayPass.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; "
        f"includeInIndex = 0; path = SayPass.app; sourceTree = BUILT_PRODUCTS_DIR; }};"
    )
    for ext in extensions:
        name = ext["name"]
        lines.append(
            f"\t\t{ext['product_id']} /* {name}.appex */ = {{isa = PBXFileReference; explicitFileType = \"wrapper.app-extension\"; "
            f"includeInIndex = 0; path = {name}.appex; sourceTree = BUILT_PRODUCTS_DIR; }};"
        )
    lines.append(
        f"\t\t{test_product_id} /* SayPassTests.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; "
        f"includeInIndex = 0; path = SayPassTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};"
    )
    lines.append("/* End PBXFileReference section */")
    lines.append("")

    # PBXFrameworksBuildPhase
    lines.append("/* Begin PBXFrameworksBuildPhase section */")
    fw_phases = [(app_frameworks_phase, "SayPass")] + [
        (ext["frameworks_phase"], ext["name"]) for ext in extensions
    ] + [(test_frameworks_phase, "SayPassTests")]
    for pid, label in fw_phases:
        lines.append(
            f"\t\t{pid} /* Frameworks ({label}) */ = {{\n"
            f"\t\t\tisa = PBXFrameworksBuildPhase;\n"
            f"\t\t\tbuildActionMask = 2147483647;\n"
            f"\t\t\tfiles = (\n"
            f"\t\t\t);\n"
            f"\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
            f"\t\t}};"
        )
    lines.append("/* End PBXFrameworksBuildPhase section */")
    lines.append("")

    # PBXGroup
    lines.append("/* Begin PBXGroup section */")
    for gpath in sorted(groups.keys()):
        g = groups[gpath]
        children = []
        for sub in sorted(g["subdirs"]):
            children.append(f"\t\t\t\t{groups[sub]['id']} /* {groups[sub]['name']} */,")
        for fp in sorted(g["files"]):
            children.append(f"\t\t\t\t{uid('fileref:' + fp)} /* {Path(fp).name} */,")
        if gpath == "":
            children.append(f"\t\t\t\t{products_group_id} /* Products */,")
        name_line = f"\t\t\tname = {q(g['name'])};\n" if g["name"] else ""
        lines.append(
            f"\t\t{g['id']} /* {g['name'] or 'ROOT'} */ = {{\n"
            f"\t\t\tisa = PBXGroup;\n"
            f"\t\t\tchildren = (\n"
            + "\n".join(children) + "\n"
            f"\t\t\t);\n"
            f"{name_line}"
            f"\t\t\tsourceTree = \"<group>\";\n"
            f"\t\t}};"
        )
    prod_children = [f"\t\t\t\t{app_product_id} /* SayPass.app */,"] + [
        f"\t\t\t\t{ext['product_id']} /* {ext['name']}.appex */," for ext in extensions
    ] + [f"\t\t\t\t{test_product_id} /* SayPassTests.xctest */,"]
    lines.append(
        f"\t\t{products_group_id} /* Products */ = {{\n"
        f"\t\t\tisa = PBXGroup;\n"
        f"\t\t\tchildren = (\n"
        + "\n".join(prod_children) + "\n"
        f"\t\t\t);\n"
        f"\t\t\tname = Products;\n"
        f"\t\t\tsourceTree = \"<group>\";\n"
        f"\t\t}};"
    )
    lines.append("/* End PBXGroup section */")
    lines.append("")

    # PBXNativeTarget
    app_dep_lines = "\n".join(
        f"\t\t\t\t{ext['dep_id']} /* PBXTargetDependency */," for ext in extensions
    )
    lines.append("/* Begin PBXNativeTarget section */")
    lines.append(
        f"\t\t{app_target_id} /* SayPass */ = {{\n"
        f"\t\t\tisa = PBXNativeTarget;\n"
        f"\t\t\tbuildConfigurationList = {app_cfg_list_id} /* Build configuration list for PBXNativeTarget \"SayPass\" */;\n"
        f"\t\t\tbuildPhases = (\n"
        f"\t\t\t\t{app_sources_phase} /* Sources */,\n"
        f"\t\t\t\t{app_frameworks_phase} /* Frameworks */,\n"
        f"\t\t\t\t{app_resources_phase} /* Resources */,\n"
        f"\t\t\t\t{app_embed_ext_phase} /* Embed Foundation Extensions */,\n"
        f"\t\t\t);\n"
        f"\t\t\tbuildRules = (\n"
        f"\t\t\t);\n"
        f"\t\t\tdependencies = (\n"
        f"{app_dep_lines}\n"
        f"\t\t\t);\n"
        f"\t\t\tname = SayPass;\n"
        f"\t\t\tproductName = SayPass;\n"
        f"\t\t\tproductReference = {app_product_id} /* SayPass.app */;\n"
        f"\t\t\tproductType = \"com.apple.product-type.application\";\n"
        f"\t\t}};"
    )
    for ext in extensions:
        name = ext["name"]
        lines.append(
            f"\t\t{ext['target_id']} /* {name} */ = {{\n"
            f"\t\t\tisa = PBXNativeTarget;\n"
            f"\t\t\tbuildConfigurationList = {ext['cfg_list_id']} /* Build configuration list for PBXNativeTarget \"{name}\" */;\n"
            f"\t\t\tbuildPhases = (\n"
            f"\t\t\t\t{ext['sources_phase']} /* Sources */,\n"
            f"\t\t\t\t{ext['frameworks_phase']} /* Frameworks */,\n"
            f"\t\t\t\t{ext['resources_phase']} /* Resources */,\n"
            f"\t\t\t);\n"
            f"\t\t\tbuildRules = (\n"
            f"\t\t\t);\n"
            f"\t\t\tdependencies = (\n"
            f"\t\t\t);\n"
            f"\t\t\tname = {name};\n"
            f"\t\t\tproductName = {name};\n"
            f"\t\t\tproductReference = {ext['product_id']} /* {name}.appex */;\n"
            f"\t\t\tproductType = \"com.apple.product-type.app-extension\";\n"
            f"\t\t}};"
        )
    lines.append(
        f"\t\t{test_target_id} /* SayPassTests */ = {{\n"
        f"\t\t\tisa = PBXNativeTarget;\n"
        f"\t\t\tbuildConfigurationList = {test_cfg_list_id} /* Build configuration list for PBXNativeTarget \"SayPassTests\" */;\n"
        f"\t\t\tbuildPhases = (\n"
        f"\t\t\t\t{test_sources_phase} /* Sources */,\n"
        f"\t\t\t\t{test_frameworks_phase} /* Frameworks */,\n"
        f"\t\t\t\t{test_resources_phase} /* Resources */,\n"
        f"\t\t\t);\n"
        f"\t\t\tbuildRules = (\n"
        f"\t\t\t);\n"
        f"\t\t\tdependencies = (\n"
        f"\t\t\t\t{test_dep_app_id} /* PBXTargetDependency */,\n"
        f"\t\t\t);\n"
        f"\t\t\tname = SayPassTests;\n"
        f"\t\t\tproductName = SayPassTests;\n"
        f"\t\t\tproductReference = {test_product_id} /* SayPassTests.xctest */;\n"
        f"\t\t\tproductType = \"com.apple.product-type.bundle.unit-test\";\n"
        f"\t\t}};"
    )
    lines.append("/* End PBXNativeTarget section */")
    lines.append("")

    # PBXProject
    target_list_lines = [f"\t\t\t\t{app_target_id} /* SayPass */,"] + [
        f"\t\t\t\t{ext['target_id']} /* {ext['name']} */," for ext in extensions
    ] + [f"\t\t\t\t{test_target_id} /* SayPassTests */,"]
    lines.append("/* Begin PBXProject section */")
    lines.append(
        f"\t\t{project_id} /* Project object */ = {{\n"
        f"\t\t\tisa = PBXProject;\n"
        f"\t\t\tattributes = {{\n"
        f"\t\t\t\tBuildIndependentTargetsInParallel = 1;\n"
        f"\t\t\t\tLastSwiftUpdateCheck = 2660;\n"
        f"\t\t\t\tLastUpgradeCheck = 2660;\n"
        f"\t\t\t\tTargetAttributes = {{\n"
        f"\t\t\t\t\t{test_target_id} = {{\n"
        f"\t\t\t\t\t\tTestTargetID = {app_target_id};\n"
        f"\t\t\t\t\t}};\n"
        f"\t\t\t\t}};\n"
        f"\t\t\t}};\n"
        f"\t\t\tbuildConfigurationList = {project_cfg_list_id} /* Build configuration list for PBXProject \"SayPass\" */;\n"
        f"\t\t\tcompatibilityVersion = \"Xcode 15.0\";\n"
        f"\t\t\tdevelopmentRegion = en;\n"
        f"\t\t\thasScannedForEncodings = 0;\n"
        f"\t\t\tknownRegions = (\n"
        f"\t\t\t\ten,\n"
        f"\t\t\t\tBase,\n"
        f"\t\t\t);\n"
        f"\t\t\tmainGroup = {main_group_id};\n"
        f"\t\t\tproductRefGroup = {products_group_id} /* Products */;\n"
        f"\t\t\tprojectDirPath = \"\";\n"
        f"\t\t\tprojectRoot = \"\";\n"
        f"\t\t\ttargets = (\n"
        + "\n".join(target_list_lines) + "\n"
        f"\t\t\t);\n"
        f"\t\t}};"
    )
    lines.append("/* End PBXProject section */")
    lines.append("")

    # PBXResourcesBuildPhase
    lines.append("/* Begin PBXResourcesBuildPhase section */")
    res_phases = [(app_resources_phase, app_resource_bfs, "SayPass")] + [
        (ext["resources_phase"], ext["resource_bfs"], ext["name"]) for ext in extensions
    ] + [(test_resources_phase, [], "SayPassTests")]
    for pid, bfs, label in res_phases:
        entries = "\n".join(f"\t\t\t\t{b}," for b in bfs)
        files_block = f"\n{entries}\n" if entries else "\n"
        lines.append(
            f"\t\t{pid} /* Resources ({label}) */ = {{\n"
            f"\t\t\tisa = PBXResourcesBuildPhase;\n"
            f"\t\t\tbuildActionMask = 2147483647;\n"
            f"\t\t\tfiles = ({files_block}\t\t\t);\n"
            f"\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
            f"\t\t}};"
        )
    lines.append("/* End PBXResourcesBuildPhase section */")
    lines.append("")

    # PBXSourcesBuildPhase
    lines.append("/* Begin PBXSourcesBuildPhase section */")
    src_phases = [(app_sources_phase, app_source_bfs, "SayPass")] + [
        (ext["sources_phase"], ext["source_bfs"], ext["name"]) for ext in extensions
    ] + [(test_sources_phase, test_source_bfs, "SayPassTests")]
    for pid, bfs, label in src_phases:
        entries = "\n".join(f"\t\t\t\t{b}," for b in bfs)
        lines.append(
            f"\t\t{pid} /* Sources ({label}) */ = {{\n"
            f"\t\t\tisa = PBXSourcesBuildPhase;\n"
            f"\t\t\tbuildActionMask = 2147483647;\n"
            f"\t\t\tfiles = (\n{entries}\n\t\t\t);\n"
            f"\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
            f"\t\t}};"
        )
    lines.append("/* End PBXSourcesBuildPhase section */")
    lines.append("")

    # PBXTargetDependency
    lines.append("/* Begin PBXTargetDependency section */")
    for ext in extensions:
        lines.append(
            f"\t\t{ext['dep_id']} /* PBXTargetDependency */ = {{\n"
            f"\t\t\tisa = PBXTargetDependency;\n"
            f"\t\t\ttarget = {ext['target_id']} /* {ext['name']} */;\n"
            f"\t\t\ttargetProxy = {ext['proxy_id']} /* PBXContainerItemProxy */;\n"
            f"\t\t}};"
        )
    lines.append(
        f"\t\t{test_dep_app_id} /* PBXTargetDependency */ = {{\n"
        f"\t\t\tisa = PBXTargetDependency;\n"
        f"\t\t\ttarget = {app_target_id} /* SayPass */;\n"
        f"\t\t\ttargetProxy = {app_proxy_id} /* PBXContainerItemProxy */;\n"
        f"\t\t}};"
    )
    lines.append("/* End PBXTargetDependency section */")
    lines.append("")

    # XCBuildConfiguration
    def format_settings(settings: dict[str, object]) -> str:
        out = []
        for k in sorted(settings.keys()):
            v = settings[k]
            if isinstance(v, list):
                items = "\n".join(f"\t\t\t\t\t{q(str(i))}," for i in v)
                out.append(f"\t\t\t\t{k} = (\n{items}\n\t\t\t\t);")
            else:
                out.append(f"\t\t\t\t{k} = {q(str(v))};")
        return "\n".join(out)

    common_project_settings = {
        "ALWAYS_SEARCH_USER_PATHS": "NO",
        "CLANG_ENABLE_MODULES": "YES",
        "CLANG_ENABLE_OBJC_ARC": "YES",
        "CODE_SIGN_STYLE": "Automatic",
        "ENABLE_STRICT_OBJC_MSGSEND": "YES",
        "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
        "IPHONEOS_DEPLOYMENT_TARGET": "26.0",
        "SDKROOT": "iphoneos",
        "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator",
        "SWIFT_EMIT_LOC_STRINGS": "YES",
        "SWIFT_VERSION": "6.0",
        "TARGETED_DEVICE_FAMILY": "1",
    }

    project_debug_settings = {
        **common_project_settings,
        "DEBUG_INFORMATION_FORMAT": "dwarf",
        "ENABLE_TESTABILITY": "YES",
        "GCC_OPTIMIZATION_LEVEL": "0",
        "ONLY_ACTIVE_ARCH": "YES",
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS": (
            "DEBUG TESTFLIGHT_PREVIEW $(inherited)" if testflight_preview else "DEBUG $(inherited)"
        ),
        "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
    }
    project_release_settings = {
        **common_project_settings,
        "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
        "ENABLE_NS_ASSERTIONS": "NO",
        "SWIFT_COMPILATION_MODE": "wholemodule",
        "VALIDATE_PRODUCT": "YES",
        **(
            {"SWIFT_ACTIVE_COMPILATION_CONDITIONS": "TESTFLIGHT_PREVIEW $(inherited)"}
            if testflight_preview
            else {}
        ),
    }

    app_common = {
        "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
        "CODE_SIGN_ENTITLEMENTS": app_entitlements,
        "INFOPLIST_FILE": "SayPass/Resources/Info.plist",
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
        "PRODUCT_BUNDLE_IDENTIFIER": "$(APP_BUNDLE_ID)",
        "PRODUCT_NAME": "$(TARGET_NAME)",
    }
    app_release = {
        **app_common,
        **(
            {
                "CODE_SIGN_STYLE": "Manual",
                "CODE_SIGN_IDENTITY": "Apple Distribution",
                "PROVISIONING_PROFILE_SPECIFIER": "SayPass AppStore Distribution",
            }
            if testflight_preview
            else {}
        ),
    }

    test_common = {
        "BUNDLE_LOADER": "$(TEST_HOST)",
        "GENERATE_INFOPLIST_FILE": "YES",
        "PRODUCT_BUNDLE_IDENTIFIER": "$(APP_BUNDLE_ID).tests",
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/SayPass.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/SayPass",
    }

    build_configs = [
        (project_debug_id, "Debug", project_debug_settings),
        (project_release_id, "Release", project_release_settings),
        (app_debug_id, "Debug", app_common),
        (app_release_id, "Release", app_release),
    ]
    for ext in extensions:
        ext_settings = {
            "APPLICATION_EXTENSION_API_ONLY": "YES",
            "CODE_SIGN_ENTITLEMENTS": ext["entitlements"],
            "INFOPLIST_FILE": ext["info_plist"],
            "LD_RUNPATH_SEARCH_PATHS": [
                "$(inherited)",
                "@executable_path/Frameworks",
                "@executable_path/../../Frameworks",
            ],
            "PRODUCT_BUNDLE_IDENTIFIER": f"$(APP_BUNDLE_ID){ext['bundle_suffix']}",
            "PRODUCT_NAME": "$(TARGET_NAME)",
            "SKIP_INSTALL": "YES",
        }
        ext_release = {
            **ext_settings,
            **(
                {
                    "CODE_SIGN_STYLE": "Manual",
                    "CODE_SIGN_IDENTITY": "Apple Distribution",
                    "PROVISIONING_PROFILE_SPECIFIER": ext["profile_specifier"],
                }
                if testflight_preview and ext["profile_specifier"]
                else {}
            ),
        }
        build_configs.append((ext["debug_id"], "Debug", ext_settings))
        build_configs.append((ext["release_id"], "Release", ext_release))
    build_configs.extend([
        (test_debug_id, "Debug", test_common),
        (test_release_id, "Release", test_common),
    ])

    lines.append("/* Begin XCBuildConfiguration section */")
    for cid, name, settings in build_configs:
        lines.append(
            f"\t\t{cid} /* {name} */ = {{\n"
            f"\t\t\tisa = XCBuildConfiguration;\n"
            f"\t\t\tbaseConfigurationReference = {base_xcconfig_ref} /* Base.xcconfig */;\n"
            f"\t\t\tbuildSettings = {{\n"
            f"{format_settings(settings)}\n"
            f"\t\t\t}};\n"
            f"\t\t\tname = {name};\n"
            f"\t\t}};"
        )
    lines.append("/* End XCBuildConfiguration section */")
    lines.append("")

    # XCConfigurationList
    cfg_lists = [
        (project_cfg_list_id, project_debug_id, project_release_id, 'PBXProject "SayPass"'),
        (app_cfg_list_id, app_debug_id, app_release_id, 'PBXNativeTarget "SayPass"'),
    ] + [
        (ext["cfg_list_id"], ext["debug_id"], ext["release_id"], f'PBXNativeTarget "{ext["name"]}"')
        for ext in extensions
    ] + [
        (test_cfg_list_id, test_debug_id, test_release_id, 'PBXNativeTarget "SayPassTests"'),
    ]

    lines.append("/* Begin XCConfigurationList section */")
    for list_id, dbg, rel, desc in cfg_lists:
        lines.append(
            f"\t\t{list_id} /* Build configuration list for {desc} */ = {{\n"
            f"\t\t\tisa = XCConfigurationList;\n"
            f"\t\t\tbuildConfigurations = (\n"
            f"\t\t\t\t{dbg} /* Debug */,\n"
            f"\t\t\t\t{rel} /* Release */,\n"
            f"\t\t\t);\n"
            f"\t\t\tdefaultConfigurationIsVisible = 0;\n"
            f"\t\t\tdefaultConfigurationName = Release;\n"
            f"\t\t}};"
        )
    lines.append("/* End XCConfigurationList section */")
    lines.append("\t};")
    lines.append(f"\trootObject = {project_id} /* Project object */;")
    lines.append("}")

    PROJ_DIR.mkdir(parents=True, exist_ok=True)
    (PROJ_DIR / "project.pbxproj").write_text("\n".join(lines) + "\n", encoding="utf-8")

    ws_dir = PROJ_DIR / "project.xcworkspace"
    ws_dir.mkdir(parents=True, exist_ok=True)
    (ws_dir / "contents.xcworkspacedata").write_text(
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<Workspace\n'
        '   version = "1.0">\n'
        '   <FileRef\n'
        '      location = "self:">\n'
        '   </FileRef>\n'
        '</Workspace>\n',
        encoding="utf-8",
    )

    ext_scheme_entries = ""
    for ext in extensions:
        name = ext["name"]
        ext_scheme_entries += f'''         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{ext['target_id']}"
               BuildableName = "{name}.appex"
               BlueprintName = "{name}"
               ReferencedContainer = "container:SayPass.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
'''

    schemes_dir = PROJ_DIR / "xcshareddata" / "xcschemes"
    schemes_dir.mkdir(parents=True, exist_ok=True)
    scheme_xml = f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "2660"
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
               BlueprintIdentifier = "{app_target_id}"
               BuildableName = "SayPass.app"
               BlueprintName = "SayPass"
               ReferencedContainer = "container:SayPass.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
{ext_scheme_entries}         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "NO"
            buildForProfiling = "NO"
            buildForArchiving = "NO"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{test_target_id}"
               BuildableName = "SayPassTests.xctest"
               BlueprintName = "SayPassTests"
               ReferencedContainer = "container:SayPass.xcodeproj">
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
         <TestableReference
            skipped = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{test_target_id}"
               BuildableName = "SayPassTests.xctest"
               BlueprintName = "SayPassTests"
               ReferencedContainer = "container:SayPass.xcodeproj">
            </BuildableReference>
         </TestableReference>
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
            BlueprintIdentifier = "{app_target_id}"
            BuildableName = "SayPass.app"
            BlueprintName = "SayPass"
            ReferencedContainer = "container:SayPass.xcodeproj">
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
            BlueprintIdentifier = "{app_target_id}"
            BuildableName = "SayPass.app"
            BlueprintName = "SayPass"
            ReferencedContainer = "container:SayPass.xcodeproj">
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
'''
    (schemes_dir / "SayPass.xcscheme").write_text(scheme_xml, encoding="utf-8")

    mode = "TestFlight Preview (3 targets)" if testflight_preview else "Full (6 targets)"
    print(
        f"Generated SayPass.xcodeproj [{mode}]: "
        f"{len(shared_swift)} Shared, {len(shared_shield_swift)} SharedShield, "
        f"{len(app_swift)} App, {len(extensions)} Extensions, {len(test_swift)} Test files."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--testflight-preview",
        action="store_true",
        help="Generate Build 1 TestFlight Preview project (without pending FamilyControls extensions).",
    )
    args = parser.parse_args()
    generate(testflight_preview=args.testflight_preview)
