// SPDX-License-Identifier: BSD-3-Clause
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface MKDictionary : NSObject
- (nullable NSString *)open;
- (void)close;
@property(nonatomic, readonly, nullable) NSString *notice;
- (NSArray<NSDictionary<NSString *, id> *> *)dictionaries;
- (NSArray<NSArray<NSString *> *> *)entries:(uint64_t)identifier;
- (NSArray<NSString *> *)partsOfSpeech;
- (nullable NSString *)create:(NSString *)name;
- (nullable NSString *)rename:(uint64_t)identifier name:(NSString *)name;
- (nullable NSString *)removeDictionary:(uint64_t)identifier;
- (nullable NSString *)writeEntry:(uint64_t)identifier index:(NSInteger)index reading:(NSString *)reading word:(NSString *)word pos:(NSString *)pos comment:(NSString *)comment;
- (nullable NSString *)updateEntries:(uint64_t)identifier indices:(NSIndexSet *)indices pos:(nullable NSString *)pos comment:(nullable NSString *)comment;
- (nullable NSString *)removeEntries:(uint64_t)identifier indices:(NSIndexSet *)indices;
- (nullable NSString *)moveEntries:(uint64_t)identifier indices:(NSIndexSet *)indices to:(uint64_t)destination;
- (nullable NSString *)importFile:(NSURL *)file dictionary:(uint64_t)identifier newName:(NSString *)name format:(NSInteger)format encoding:(NSInteger)encoding;
- (nullable NSString *)exportDictionary:(uint64_t)identifier file:(NSURL *)file;
- (NSString *)readingForWord:(NSString *)word;
@end
NS_ASSUME_NONNULL_END
