// SPDX-License-Identifier: BSD-3-Clause
#import "gui/mac_tools/DictionaryBridge.h"
#include <memory>
#include "client/client.h"
#include "data_manager/pos_list_provider.h"
#include "dictionary/user_dictionary_importer.h"
#include "dictionary/user_dictionary_storage.h"
#include "dictionary/user_dictionary_util.h"
#include "dictionary/user_pos.h"

namespace {
namespace ud = mozc::user_dictionary;
using Dictionary = ud::UserDictionary;
using Storage = mozc::UserDictionaryStorage;
using Pos = mozc::dictionary::UserPos;
NSString *Text(absl::string_view text) {
  return [[NSString alloc] initWithBytes:text.data() length:text.size() encoding:NSUTF8StringEncoding] ?: @"";
}
NSString *Reason(absl::Status status) {
  switch (status.raw_code()) {
    case ud::DICTIONARY_NAME_EMPTY: return @"辞書名を入力してください。";
    case ud::DICTIONARY_NAME_DUPLICATED: return @"同じ名前の辞書があります。";
    case ud::DICTIONARY_NAME_TOO_LONG: return @"辞書名が長すぎます。";
    case ud::DICTIONARY_NAME_CONTAINS_INVALID_CHARACTER: return @"辞書名に使用できない文字が含まれています。";
    case ud::READING_EMPTY: case ud::READING_TOO_LONG: case ud::READING_CONTAINS_INVALID_CHARACTER:
      return @"読みの内容と長さを確認してください。";
    case ud::WORD_EMPTY: case ud::WORD_TOO_LONG: case ud::WORD_CONTAINS_INVALID_CHARACTER:
      return @"単語の内容と長さを確認してください。";
    case ud::COMMENT_TOO_LONG: case ud::COMMENT_CONTAINS_INVALID_CHARACTER:
      return @"コメントの内容と長さを確認してください。";
    case ud::INVALID_POS_TYPE: return @"品詞を選択してください。";
    case ud::IMPORT_NOT_SUPPORTED: case ud::INVALID_FILE_FORMAT: return @"辞書の形式を確認してください。";
    default: break;
  }
  return status.ok() ? nil : [@"辞書の操作に失敗しました。 " stringByAppendingString:Text(status.message())];
}
bool ValidRows(Dictionary *dictionary, NSIndexSet *rows) {
  return dictionary && rows.count && rows.lastIndex < dictionary->entries_size();
}
NSString *const missing = @"辞書または単語が見つかりません。";
void EraseRows(Dictionary *dictionary, NSIndexSet *rows) {
  // Compact once, preserving the order and all protobuf fields of retained entries.
  auto *entries = dictionary->mutable_entries();
  int dest = 0;
  for (int i = 0; i < entries->size(); ++i) {
    if ([rows containsIndex:i]) continue;
    if (dest != i) entries->SwapElements(dest, i);
    ++dest;
  }
  entries->DeleteSubrange(dest, entries->size() - dest);
}
}  // namespace

@implementation MKDictionary {
  std::unique_ptr<Storage> _storage;
  std::unique_ptr<mozc::client::ClientInterface> _client;
  NSString *_notice;
}
- (void)close { _storage.reset(); _client.reset(); }
- (NSString *)notice { return _notice; }
- (NSString *)open {
  _notice = nil;
  if (_storage) return nil;
  auto storage = std::make_unique<Storage>();
  if (!storage->Lock()) return @"ほかのアプリがユーザー辞書を編集中です。辞書ツールまたは単語登録を閉じてください。";
  auto status = storage->Load();
  if (!status.ok() && !absl::IsNotFound(status)) return Reason(status);
  if (storage->dictionaries_size() == 0) {
    auto first = storage->CreateDictionary("ユーザー辞書 1");
    if (!first.ok()) return Reason(first.status());
  }
  _storage = std::move(storage);
  _client = mozc::client::ClientFactory::NewClient();
  _client->set_timeout(absl::Seconds(1));
  return nil;
}
- (NSArray *)dictionaries {
  NSMutableArray *list = [NSMutableArray array];
  if (_storage) for (const auto &d : _storage->GetProto().dictionaries())
    [list addObject:@{@"id":@(d.id()), @"name":Text(d.name())}];
  return list;
}
- (NSArray *)entries:(uint64_t)identifier {
  NSMutableArray *list = [NSMutableArray array];
  auto *d = _storage ? _storage->GetUserDictionary(identifier) : nullptr;
  if (d) for (const auto &e : d->entries()) {
    [list addObject:@[Text(e.key()),Text(e.value()),Text(Pos::GetStringPosType(e.pos())),Text(e.comment())]];
  }
  return list;
}
- (NSArray *)partsOfSpeech {
  NSMutableArray *list = [NSMutableArray array];
  for (const auto &pos : mozc::PosListProvider().GetPosList()) [list addObject:Text(pos)];
  return list;
}
- (NSString *)save {
  _notice = nil;
  auto status = _storage->Save();
  // The storage reports a size warning after it has committed the file.
  if (absl::IsResourceExhausted(status)) _notice = @"保存しました。辞書が大きく、一部の単語が変換に反映されない場合があります。";
  else if (!status.ok()) {
    // Reopen under the same lock before accepting any further edit.
    auto restored = _storage->Load();
    if (!restored.ok()) _storage.reset();
    return Reason(status);
  }
  if (_client->PingServer() && !_client->Reload())
    _notice = @"辞書は保存されました。起動中の変換エンジンに再読み込みを依頼できませんでした。";
  return nil;
}
- (NSString *)create:(NSString *)name {
  if (!_storage) return missing;
  auto id = _storage->CreateDictionary(name.UTF8String);
  return id.ok() ? [self save] : Reason(id.status());
}
- (NSString *)rename:(uint64_t)identifier name:(NSString *)name {
  if (!_storage) return missing;
  auto s = _storage->RenameDictionary(identifier,name.UTF8String);
  return s.ok() ? [self save] : Reason(s);
}
- (NSString *)removeDictionary:(uint64_t)identifier {
  if (!_storage) return missing;
  auto s = _storage->DeleteDictionary(identifier);
  return s.ok() ? [self save] : Reason(s);
}
- (NSString *)writeEntry:(uint64_t)identifier index:(NSInteger)index reading:(NSString *)reading word:(NSString *)word pos:(NSString *)pos comment:(NSString *)comment {
  auto *d = _storage ? _storage->GetUserDictionary(identifier) : nullptr;
  if (!d || index < -1 || index >= d->entries_size()) return missing;
  if (index < 0 && Storage::IsDictionaryFull(*d)) return @"単語数の上限に達しました。";
  Dictionary::Entry e;
  if (index >= 0) e = d->entries(index);
  e.set_key(reading.UTF8String); e.set_value(word.UTF8String);
  e.set_pos(Pos::ToPosType(pos.UTF8String)); e.set_comment(comment.UTF8String);
  if (auto s = ud::ValidateEntry(e); !s.ok()) return Reason(s);
  if (!ud::IsValidReading(e.key())) return @"読みをひらがな・英数字などで入力してください。";
  (index < 0 ? d->add_entries() : d->mutable_entries(index))->Swap(&e);
  return [self save];
}
- (NSString *)updateEntries:(uint64_t)identifier indices:(NSIndexSet *)indices pos:(NSString *)pos comment:(NSString *)comment {
  auto *d = _storage ? _storage->GetUserDictionary(identifier) : nullptr;
  if (!ValidRows(d,indices)) return missing;
  for (NSUInteger i = indices.firstIndex; i != NSNotFound; i = [indices indexGreaterThanIndex:i]) {
    auto e = d->entries(i);
    if (pos) e.set_pos(Pos::ToPosType(pos.UTF8String));
    else if (!e.has_pos()) e.set_pos(e.pos());
    if (comment) e.set_comment(comment.UTF8String);
    if (auto s = ud::ValidateEntry(e); !s.ok()) return Reason(s);
  }
  for (NSUInteger i = indices.firstIndex; i != NSNotFound; i = [indices indexGreaterThanIndex:i]) {
    auto *e = d->mutable_entries(i);
    if (pos) e->set_pos(Pos::ToPosType(pos.UTF8String));
    if (comment) e->set_comment(comment.UTF8String);
  }
  return [self save];
}
- (NSString *)removeEntries:(uint64_t)identifier indices:(NSIndexSet *)indices {
  auto *d = _storage ? _storage->GetUserDictionary(identifier) : nullptr;
  if (!ValidRows(d,indices)) return missing;
  EraseRows(d,indices);
  return [self save];
}
- (NSString *)moveEntries:(uint64_t)identifier indices:(NSIndexSet *)indices to:(uint64_t)destination {
  auto *d = _storage ? _storage->GetUserDictionary(identifier) : nullptr;
  auto *target = _storage ? _storage->GetUserDictionary(destination) : nullptr;
  if (!target || target == d || !ValidRows(d,indices)) return missing;
  if (target->entries_size() + indices.count > Storage::max_entry_size()) return @"移動先の単語数が上限を超えます。";
  for (NSUInteger i = indices.firstIndex; i != NSNotFound; i = [indices indexGreaterThanIndex:i])
    *target->add_entries() = d->entries(i);
  EraseRows(d,indices);
  return [self save];
}
- (NSString *)importFile:(NSURL *)file dictionary:(uint64_t)identifier newName:(NSString *)name format:(NSInteger)format encoding:(NSInteger)encoding {
  if (!_storage) return missing;
  NSError *error = nil;
  NSData *bytes = [NSData dataWithContentsOfURL:file options:NSDataReadingMappedIfSafe error:&error];
  if (!bytes) return error.localizedDescription;
  if (encoding == ud::ENCODING_AUTO_DETECT) encoding = ud::GuessEncodingType(
      absl::string_view(static_cast<const char *>(bytes.bytes),bytes.length));
  NSStringEncoding enc = encoding == ud::UTF16 ? NSUnicodeStringEncoding :
      encoding == ud::SHIFT_JIS ? CFStringConvertEncodingToNSStringEncoding(kCFStringEncodingDOSJapanese) : NSUTF8StringEncoding;
  NSString *text = [[NSString alloc] initWithData:bytes encoding:enc];
  if (!text) return @"読み込めませんでした。文字コードを確認してください。";
  if ([text hasPrefix:@"\uFEFF"]) text = [text substringFromIndex:1];
  std::string source(text.UTF8String);
  ud::StringTextLineIterator lines(source);
  Dictionary imported;
  auto *target = identifier ? _storage->GetUserDictionary(identifier) : nullptr;
  if (identifier && !target) return missing;
  if (target) imported = *target;
  const int before = imported.entries_size();
  const auto status = ud::ImportFromTextLineIterator(static_cast<ud::IMEType>(format), &lines, &imported);
  if (imported.entries_size() == before && !status.ok()) return Reason(status);
  if (!target) {
    auto id = _storage->CreateDictionary(name.UTF8String);
    if (!id.ok()) return Reason(id.status());
    target = _storage->GetUserDictionary(*id);
  }
  target->mutable_entries()->Swap(imported.mutable_entries());
  const int count = target->entries_size() - before;
  NSString *failure = [self save];
  if (!failure) {
    NSString *summary = [NSString stringWithFormat:@"%d 件を読み込みました。",count];
    if (!status.ok()) summary = [summary stringByAppendingFormat:@" 一部の行を読み込めませんでした。%@",Text(status.message())];
    _notice = [summary stringByAppendingString:_notice ?: @""];
  }
  return failure;
}
- (NSString *)exportDictionary:(uint64_t)identifier file:(NSURL *)file {
  if (!_storage) return missing;
  // Export through a temporary sibling so a failed write preserves the destination.
  NSURL *tmp = [[file URLByDeletingLastPathComponent] URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
  auto s = _storage->ExportDictionary(identifier,tmp.fileSystemRepresentation);
  NSFileManager *fm = NSFileManager.defaultManager;
  NSError *error = nil;
  if (s.ok() && rename(tmp.fileSystemRepresentation,file.fileSystemRepresentation) != 0)
    error = [NSError errorWithDomain:NSPOSIXErrorDomain code:errno userInfo:nil];
  [fm removeItemAtURL:tmp error:nil];
  return s.ok() ? error.localizedDescription : Reason(s);
}
- (NSString *)readingForWord:(NSString *)word {
  if (!_client || !word.length || word.length >= 30) return @"";
  mozc::commands::KeyEvent key;
  key.set_special_key(mozc::commands::KeyEvent::ON);
  mozc::commands::Output output;
  if (!_client->SendKey(key,&output)) return @"";
  mozc::commands::SessionCommand command;
  command.set_type(mozc::commands::SessionCommand::CONVERT_REVERSE);
  command.set_text(word.UTF8String);
  if (!_client->SendCommand(command,&output)) return @"";
  command.set_type(mozc::commands::SessionCommand::REVERT);
  mozc::commands::Output ignored;
  _client->SendCommand(command,&ignored);
  std::string reading;
  for (const auto &segment : output.preedit().segment()) reading += segment.key();
  return ud::IsValidReading(reading) ? Text(reading) : @"";
}
@end
