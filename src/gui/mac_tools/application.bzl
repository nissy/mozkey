"""Native macOS companion applications with the original bundle identities."""

load("@build_bazel_rules_apple//apple:macos.bzl", "macos_application")
load("@rules_swift//swift:swift_library.bzl", "swift_library")
load("//:config.bzl", "MACOS_BUNDLE_ID_PREFIX", "MACOS_MIN_OS_VER")

def mac_swift_library(**kwargs):
    swift_library(target_compatible_with = ["@platforms//os:macos"], **kwargs)

def native_tool(name, bundle_name, deps, strings = []):
    macos_application(
        name = name,
        bundle_name = bundle_name,
        bundle_id = MACOS_BUNDLE_ID_PREFIX + ".Tool." + bundle_name,
        app_icons = ["//data/images/mac:product_icon.icns"],
        infoplists = ["//gui:mozc_tool_info_plist"],
        minimum_os_version = MACOS_MIN_OS_VER,
        version = "//:version_macos",
        tags = ["manual", "notap"],
        visibility = ["//:__subpackages__"],
        strings = strings,
        deps = deps,
    )
