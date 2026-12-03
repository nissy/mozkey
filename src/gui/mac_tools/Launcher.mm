// SPDX-License-Identifier: BSD-3-Clause
#import <Foundation/Foundation.h>
#include <unistd.h>
#include <vector>
#include "base/const.h"
#include "base/run_level.h"

// Standalone MozcTool compatibility entry point. Reuse the dedicated binaries.
int main(int argc, char **argv) {
  @autoreleasepool {
    if (!mozc::RunLevel::IsValidClientRunLevel()) return 1;
    NSString *mode = NSProcessInfo.processInfo.environment[@"FLAGS_mode"];
    NSMutableArray<NSString *> *arguments = [NSMutableArray array];
    for (int i = 1; i < argc; ++i) {
      NSString *arg = @(argv[i]);
      if ([arg hasPrefix:@"--mode="]) mode = [arg substringFromIndex:7];
      else if ([arg isEqualToString:@"--mode"] && i + 1 < argc) mode = @(argv[++i]);
      else [arguments addObject:arg];
    }
    NSDictionary *bundles = @{@"about_dialog":@"AboutDialog", @"config_dialog":@"ConfigDialog",
        @"dictionary_tool":@"DictionaryTool", @"word_register_dialog":@"WordRegisterDialog",
        @"dictionary_cost_inspector":@"DictionaryCostInspector", @"error_message_dialog":@"ErrorMessageDialog",
        @"prelauncher":@kProductPrefix "Prelauncher"};
    NSString *name = mode ? bundles[mode] : nil;
    if (!name) return 2;
    NSURL *parent = [NSBundle.mainBundle.bundleURL URLByDeletingLastPathComponent];
    NSBundle *bundle = [NSBundle bundleWithURL:[parent URLByAppendingPathComponent:[name stringByAppendingString:@".app"]]];
    if (!bundle.executablePath) return 1;
    std::vector<char *> args = {const_cast<char *>(bundle.executablePath.fileSystemRepresentation)};
    for (NSString *arg in arguments) args.push_back(const_cast<char *>(arg.UTF8String));
    args.push_back(nullptr);
    execv(args.front(), args.data());
    return 1;
  }
}
