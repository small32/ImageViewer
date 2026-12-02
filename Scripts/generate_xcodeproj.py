#!/usr/bin/env python3
"""根据 Sources 目录生成 ImageViewer.xcodeproj（无需 xcodegen）。"""
from pathlib import Path
import hashlib

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ROOT / "Sources"
OUT = ROOT / "ImageViewer.xcodeproj" / "project.pbxproj"
PRODUCT = "ImageViewer"


def oid(prefix, text):
    digest = hashlib.sha1(f"{prefix}:{text}".encode()).hexdigest()[:24].upper()
    return digest


files = sorted(p for p in SOURCES.rglob("*.swift"))
rel_files = [p.relative_to(ROOT).as_posix() for p in files]

build_files = []
file_refs = []
for path in rel_files:
    fid = oid("ref", path)
    bid = oid("build", path)
    file_refs.append((fid, path))
    build_files.append((bid, fid, path))

product_ref = oid("ref", "__PRODUCT__")
sources_phase = oid("phase", "sources")
frameworks_phase = oid("phase", "frameworks")
resources_phase = oid("phase", "resources")
native_target = oid("target", PRODUCT)
project_obj = oid("project", PRODUCT)
main_group = oid("group", "main")
sources_group = oid("group", "sources")
products_group = oid("group", "products")
target_cfg_list = oid("cfglist", "target")
project_cfg_list = oid("cfglist", "project")
debug_target = oid("cfg", "target-debug")
release_target = oid("cfg", "target-release")
debug_project = oid("cfg", "project-debug")
release_project = oid("cfg", "project-release")

lines = []
w = lines.append
w("// !$*UTF8*$!")
w("{")
w("\tarchiveVersion = 1;")
w("\tclasses = {")
w("\t};")
w("\tobjectVersion = 56;")
w("\tobjects = {")

w("")
w("/* Begin PBXBuildFile section */")
for bid, fid, path in build_files:
    w(f"\t\t{bid} /* {Path(path).name} in Sources */ = {{isa = PBXBuildFile; fileRef = {fid} /* {Path(path).name} */; }};")
w("/* End PBXBuildFile section */")

w("")
w("/* Begin PBXFileReference section */")
for fid, path in file_refs:
    w(f'\t\t{fid} /* {Path(path).name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "{path}"; sourceTree = "<group>"; }};')
w(f'\t\t{product_ref} /* {PRODUCT}.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = {PRODUCT}.app; sourceTree = BUILT_PRODUCTS_DIR; }};')
w("/* End PBXFileReference section */")

w("")
w("/* Begin PBXFrameworksBuildPhase section */")
w(f"\t\t{frameworks_phase} /* Frameworks */ = {{")
w("\t\t\tisa = PBXFrameworksBuildPhase;")
w("\t\t\tbuildActionMask = 2147483647;")
w("\t\t\tfiles = (")
w("\t\t\t);")
w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
w("\t\t};")
w("/* End PBXFrameworksBuildPhase section */")

w("")
w("/* Begin PBXGroup section */")
w(f"\t\t{main_group} = {{")
w("\t\t\tisa = PBXGroup;")
w("\t\t\tchildren = (")
w(f"\t\t\t\t{sources_group} /* Sources */,")
w(f"\t\t\t\t{products_group} /* Products */,")
w("\t\t\t);")
w('\t\t\tsourceTree = "<group>";')
w("\t\t};")
w(f'\t\t{sources_group} /* Sources */ = {{')
w("\t\t\tisa = PBXGroup;")
w("\t\t\tchildren = (")
for fid, path in file_refs:
    w(f"\t\t\t\t{fid} /* {Path(path).name} */,")
w("\t\t\t);")
w('\t\t\tpath = Sources;')
w('\t\t\tsourceTree = "<group>";')
w("\t\t};")
w(f"\t\t{products_group} /* Products */ = {{")
w("\t\t\tisa = PBXGroup;")
w("\t\t\tchildren = (")
w(f"\t\t\t\t{product_ref} /* {PRODUCT}.app */,")
w("\t\t\t);")
w("\t\t\tname = Products;")
w('\t\t\tsourceTree = "<group>";')
w("\t\t};")
w("/* End PBXGroup section */")

w("")
w("/* Begin PBXNativeTarget section */")
w(f"\t\t{native_target} /* {PRODUCT} */ = {{")
w("\t\t\tisa = PBXNativeTarget;")
w(f"\t\t\tbuildConfigurationList = {target_cfg_list} /* Build configuration list for PBXNativeTarget \"{PRODUCT}\" */;")
w("\t\t\tbuildPhases = (")
w(f"\t\t\t\t{sources_phase} /* Sources */,")
w(f"\t\t\t\t{frameworks_phase} /* Frameworks */,")
w(f"\t\t\t\t{resources_phase} /* Resources */,")
w("\t\t\t);")
w("\t\t\tbuildRules = (")
w("\t\t\t);")
w("\t\t\tdependencies = (")
w("\t\t\t);")
w(f"\t\t\tname = {PRODUCT};")
w(f"\t\t\tproductName = {PRODUCT};")
w(f"\t\t\tproductReference = {product_ref} /* {PRODUCT}.app */;")
w('\t\t\tproductType = "com.apple.product-type.application";')
w("\t\t};")
w("/* End PBXNativeTarget section */")

w("")
w("/* Begin PBXProject section */")
w(f"\t\t{project_obj} /* Project object */ = {{")
w("\t\t\tisa = PBXProject;")
w("\t\t\tattributes = {")
w("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
w("\t\t\t\tLastSwiftUpdateCheck = 1500;")
w("\t\t\t\tLastUpgradeCheck = 1500;")
w("\t\t\t\tTargetAttributes = {")
w(f"\t\t\t\t\t{native_target} = {{")
w('\t\t\t\t\t\tCreatedOnToolsVersion = "15.0";')
w("\t\t\t\t\t};")
w("\t\t\t\t};")
w("\t\t\t};")
w(f"\t\t\tbuildConfigurationList = {project_cfg_list} /* Build configuration list for PBXProject \"{PRODUCT}\" */;")
w('\t\t\tcompatibilityVersion = "Xcode 14.0";')
w("\t\t\tdevelopmentRegion = en;")
w("\t\t\thasScannedForEncodings = 0;")
w("\t\t\tknownRegions = (")
w("\t\t\t\ten,")
w("\t\t\t\tBase,")
w("\t\t\t);")
w(f"\t\t\tmainGroup = {main_group};")
w(f"\t\t\tproductRefGroup = {products_group} /* Products */;")
w('\t\t\tprojectDirPath = "";')
w("\t\t\tprojectRoot = \"\";")
w("\t\t\ttargets = (")
w(f"\t\t\t\t{native_target} /* {PRODUCT} */,")
w("\t\t\t);")
w("\t\t};")
w("/* End PBXProject section */")

w("")
w("/* Begin PBXResourcesBuildPhase section */")
w(f"\t\t{resources_phase} /* Resources */ = {{")
w("\t\t\tisa = PBXResourcesBuildPhase;")
w("\t\t\tbuildActionMask = 2147483647;")
w("\t\t\tfiles = (")
w("\t\t\t);")
w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
w("\t\t};")
w("/* End PBXResourcesBuildPhase section */")

w("")
w("/* Begin PBXSourcesBuildPhase section */")
w(f"\t\t{sources_phase} /* Sources */ = {{")
w("\t\t\tisa = PBXSourcesBuildPhase;")
w("\t\t\tbuildActionMask = 2147483647;")
w("\t\t\tfiles = (")
for bid, fid, path in build_files:
    w(f"\t\t\t\t{bid} /* {Path(path).name} in Sources */,")
w("\t\t\t);")
w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
w("\t\t};")
w("/* End PBXSourcesBuildPhase section */")

common = [
    ("ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS", "YES"),
    ("CLANG_ENABLE_MODULES", "YES"),
    ("CODE_SIGN_STYLE", "Automatic"),
    ("CURRENT_PROJECT_VERSION", "1"),
    ("ENABLE_USER_SCRIPT_SANDBOXING", "YES"),
    ("GENERATE_INFOPLIST_FILE", "YES"),
    ("INFOPLIST_KEY_CFBundleDisplayName", PRODUCT),
    ("INFOPLIST_KEY_NSHumanReadableCopyright", ""),
    ("LD_RUNPATH_SEARCH_PATHS", "$(inherited) @executable_path/../Frameworks"),
    ("MACOSX_DEPLOYMENT_TARGET", "12.0"),
    ("MARKETING_VERSION", "0.1.0"),
    ("PRODUCT_BUNDLE_IDENTIFIER", "com.small32.ImageViewer"),
    ("PRODUCT_NAME", "$(TARGET_NAME)"),
    ("SDKROOT", "macosx"),
    ("SWIFT_EMIT_LOC_STRINGS", "YES"),
    ("SWIFT_STRICT_CONCURRENCY", "minimal"),
    ("SWIFT_VERSION", "5.0"),
]

w("")
w("/* Begin XCBuildConfiguration section */")
for cid, name, extra in [(debug_target, "Debug", [("GCC_OPTIMIZATION_LEVEL", "0"), ("SWIFT_ACTIVE_COMPILATION_CONDITIONS", "DEBUG")]),
                         (release_target, "Release", [("SWIFT_COMPILATION_MODE", "wholemodule")])]:
    w(f"\t\t{cid} /* {name} */ = {{")
    w("\t\t\tisa = XCBuildConfiguration;")
    w("\t\t\tbuildSettings = {")
    for k, v in common + extra:
        w(f'\t\t\t\t{k} = "{v}";')
    w("\t\t\t};")
    w(f"\t\t\tname = {name};")
    w("\t\t};")

for cid, name in [(debug_project, "Debug"), (release_project, "Release")]:
    w(f"\t\t{cid} /* {name} */ = {{")
    w("\t\t\tisa = XCBuildConfiguration;")
    w("\t\t\tbuildSettings = {")
    w('\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;')
    w('\t\t\t\tCLANG_ANALYZER_NONNULL = YES;')
    w('\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;')
    w('\t\t\t\tCOPY_PHASE_STRIP = NO;')
    w('\t\t\t\tDEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";')
    w('\t\t\t\tENABLE_NS_ASSERTIONS = YES;' if name == "Debug" else '\t\t\t\tENABLE_NS_ASSERTIONS = NO;')
    w('\t\t\t\tGCC_C_LANGUAGE_STANDARD = gnu17;')
    w('\t\t\t\tGCC_WARN_ABOUT_RETURN_TYPE = YES_ERROR;')
    w('\t\t\t\tGCC_WARN_UNDECLARED_SELECTOR = YES;')
    w('\t\t\t\tGCC_WARN_UNINITIALIZED_AUTOS = YES_AGGRESSIVE;')
    w('\t\t\t\tGCC_WARN_UNUSED_FUNCTION = YES;')
    w('\t\t\t\tGCC_WARN_UNUSED_VARIABLE = YES;')
    w('\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 12.0;')
    w('\t\t\t\tMTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;' if name == "Debug" else '\t\t\t\tMTL_ENABLE_DEBUG_INFO = NO;')
    w('\t\t\t\tONLY_ACTIVE_ARCH = YES;' if name == "Debug" else '\t\t\t\tONLY_ACTIVE_ARCH = NO;')
    w('\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-Onone";' if name == "Debug" else '\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-O";')
    w('\t\t\t\tSWIFT_VERSION = 5.0;')
    w("\t\t\t};")
    w(f"\t\t\tname = {name};")
    w("\t\t};")
w("/* End XCBuildConfiguration section */")

w("")
w("/* Begin XCConfigurationList section */")
w(f"\t\t{target_cfg_list} /* Build configuration list for PBXNativeTarget \"{PRODUCT}\" */ = {{")
w("\t\t\tisa = XCConfigurationList;")
w("\t\t\tbuildConfigurations = (")
w(f"\t\t\t\t{debug_target} /* Debug */,")
w(f"\t\t\t\t{release_target} /* Release */,")
w("\t\t\t);")
w("\t\t\tdefaultConfigurationIsVisible = 0;")
w("\t\t\tdefaultConfigurationName = Release;")
w("\t\t};")
w(f"\t\t{project_cfg_list} /* Build configuration list for PBXProject \"{PRODUCT}\" */ = {{")
w("\t\t\tisa = XCConfigurationList;")
w("\t\t\tbuildConfigurations = (")
w(f"\t\t\t\t{debug_project} /* Debug */,")
w(f"\t\t\t\t{release_project} /* Release */,")
w("\t\t\t);")
w("\t\t\tdefaultConfigurationIsVisible = 0;")
w("\t\t\tdefaultConfigurationName = Release;")
w("\t\t};")
w("/* End XCConfigurationList section */")

w("\t};")
w(f"\trootObject = {project_obj} /* Project object */;")
w("}")

OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
print(f"Generated {OUT} with {len(files)} Swift files")
