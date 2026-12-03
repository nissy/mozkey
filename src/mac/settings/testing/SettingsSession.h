// Copyright 2026 Mozkey contributors.
// SPDX-License-Identifier: BSD-3-Clause
#import <Foundation/Foundation.h>

// Owns a real session server on private Mach ports and a new profile.
@interface MKTestSession : NSObject
- (instancetype)initWithDirectory:(NSString *)directory;
- (BOOL)verifyOriginalSettings;
- (BOOL)verifyTypingCorrection;
- (BOOL)verifyLiveConversion;
- (BOOL)verifyPersistedSettings;
- (BOOL)verifyHiraganaCommit;
- (void)shutdown;
@end
